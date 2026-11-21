package script;

import hscript.Expr;

enum LuaTok
{
	TIdent(v:String);
	TInt(v:Int);
	TFloat(v:Float);
	TString(v:String);
	TKw(k:String);
	TOp(o:String);
	TEof;
}

/**
 * Our own Lua-subset parser.
 *
 * Parses a practical Lua dialect straight into hscript AST, so Lua scripts run
 * on the same interpreter as .hx scripts (hscript-meteoric) with zero native
 * dependencies (no luajit).
 *
 * Supported surface (documented in Modding.md):
 *  - local / assignment / compound assignment (+= -= *= /=)
 *  - if / elseif / else, while, repeat..until, numeric for, generic for
 *    (`for k, v in pairs(t)`) and break / return
 *  - function declarations: global, local, `t.f`, `t:m` (implicit self)
 *  - tables: `{1, 2}` arrays, `{a = 1}` objects, `{[expr] = v}` maps
 *  - operators incl. `..` (concat), `#` (length), `^` (power), `~=` (not-equal)
 *  - calls `f(x)` / `f"x"` / `f{x}` / method `obj:m(x)`
 *
 * Deliberate deviations from real Lua:
 *  - arrays are 0-based (Haxe arrays), ipairs/pairs start at index 0
 *  - `and`/`or`/`not` use Lua truthiness (false/nil falsy, everything else
 *    truthy) but are compiled to engine helpers to get short-circuiting back
 *  - functions return a single value (no multiple returns)
 */
class LuaParser
{
	static var KEYWORDS:Array<String> = [
		"local", "function", "end", "if", "then", "elseif", "else", "while", "do",
		"for", "in", "return", "break", "nil", "true", "false", "repeat", "until",
		"not", "and", "or"
	];

	var toks:Array<LuaTok>;
	var pos:Int = 0;

	public function new() {}

	public function parse(code:String):Array<Expr>
	{
		toks = [];
		tokenize(code, 0);
		pos = 0;

		var block = parseBlock([]);
		return block;
	}

	// ------------------------------------------------------------------
	// lexer
	// ------------------------------------------------------------------

	function tokenize(code:String, start:Int):Void
	{
		var i:Int = start;
		var n:Int = code.length;

		while (i < n)
		{
			var c:String = code.charAt(i);

			// whitespace
			if (c == " " || c == "\t" || c == "\r" || c == "\n")
			{
				i++;
				continue;
			}

			// comments
			if (c == "-" && code.substr(i, 2) == "--")
			{
				if (code.substr(i, 4) == "--[[")
				{
					var close:Int = code.indexOf("]]", i + 4);
					i = (close < 0) ? n : close + 2;
				}
				else
				{
					var nl:Int = code.indexOf("\n", i);
					i = (nl < 0) ? n : nl;
				}
				continue;
			}

			// long strings [[ ... ]]
			if (c == "[" && code.substr(i, 2) == "[[")
			{
				var close:Int = code.indexOf("]]", i + 2);
				var body:String = (close < 0) ? code.substr(i + 2) : code.substr(i + 2, close - i - 2);
				toks.push(TString(body));
				i = (close < 0) ? n : close + 2;
				continue;
			}

			// identifiers / keywords
			var cCode:Int = code.charCodeAt(i);
			if (isIdentStart(cCode))
			{
				var j:Int = i + 1;
				while (j < n && isIdentPart(code.charCodeAt(j))) j++;
				var word:String = code.substr(i, j - i);
				i = j;
				if (KEYWORDS.indexOf(word) >= 0)
					toks.push(TKw(word));
				else
					toks.push(TIdent(word));
				continue;
			}

			// numbers
			if (cCode >= "0".code && cCode <= "9".code)
			{
				var j:Int = i;
				var isHex:Bool = false;
				if (c == "0" && j + 1 < n && (code.charAt(j + 1) == "x" || code.charAt(j + 1) == "X"))
				{
					isHex = true;
					j += 2;
					while (j < n && isHexDigit(code.charCodeAt(j))) j++;
					toks.push(TInt(Std.parseInt("0x" + code.substr(i + 2, j - i - 2))));
					i = j;
					continue;
				}
				while (j < n && code.charCodeAt(j) >= "0".code && code.charCodeAt(j) <= "9".code) j++;
				if (j < n && code.charAt(j) == ".")
				{
					j++;
					while (j < n && code.charCodeAt(j) >= "0".code && code.charCodeAt(j) <= "9".code) j++;
					toks.push(TFloat(Std.parseFloat(code.substr(i, j - i))));
				}
				else if (j < n && (code.charAt(j) == "e" || code.charAt(j) == "E"))
				{
					j++;
					if (j < n && (code.charAt(j) == "+" || code.charAt(j) == "-")) j++;
					while (j < n && code.charCodeAt(j) >= "0".code && code.charCodeAt(j) <= "9".code) j++;
					toks.push(TFloat(Std.parseFloat(code.substr(i, j - i))));
				}
				else
				{
					toks.push(TInt(Std.parseInt(code.substr(i, j - i))));
				}
				i = j;
				continue;
			}

			// strings
			if (c == "\"" || c == "'")
			{
				var quote:String = c;
				var j:Int = i + 1;
				var buf:StringBuf = new StringBuf();
				while (j < n)
				{
					var sc:String = code.charAt(j);
					if (sc == "\\")
					{
						var esc:String = code.charAt(j + 1);
						switch (esc)
						{
							case "n": buf.add("\n");
							case "t": buf.add("\t");
							case "r": buf.add("\r");
							case "\\": buf.add("\\");
							case "\"": buf.add("\"");
							case "'": buf.add("'");
							default: buf.add(esc);
						}
						j += 2;
						continue;
					}
					if (sc == quote)
						break;
					if (sc == "\n")
						break; // unterminated
					buf.add(sc);
					j++;
				}
				toks.push(TString(buf.toString()));
				i = j + 1;
				continue;
			}

			// operators (longest match first)
			var two:String = code.substr(i, 2);
			if (two == "==" || two == "~=" || two == "<=" || two == ">=" || two == ".." || two == "//"
				|| two == "+=" || two == "-=" || two == "*=" || two == "/=" || two == "%=" || two == "^=")
			{
				toks.push(TOp(two));
				i += 2;
				continue;
			}

			toks.push(TOp(c));
			i++;
		}

		toks.push(TEof);
	}

	function isIdentStart(c:Int):Bool
	{
		return (c >= "a".code && c <= "z".code) || (c >= "A".code && c <= "Z".code) || c == "_".code;
	}

	function isIdentPart(c:Int):Bool
	{
		return isIdentStart(c) || (c >= "0".code && c <= "9".code);
	}

	function isHexDigit(c:Int):Bool
	{
		return (c >= "0".code && c <= "9".code) || (c >= "a".code && c <= "f".code) || (c >= "A".code && c <= "F".code);
	}

	// ------------------------------------------------------------------
	// token helpers
	// ------------------------------------------------------------------

	function peek():LuaTok
	{
		return toks[pos];
	}

	function next():LuaTok
	{
		var t:LuaTok = toks[pos];
		if (pos < toks.length - 1) pos++;
		return t;
	}

	function isKw(k:String):Bool
	{
		return switch (peek())
		{
			case TKw(v): v == k;
			default: false;
		};
	}

	function eatKw(k:String):Bool
	{
		if (isKw(k))
		{
			next();
			return true;
		}
		return false;
	}

	function isOp(o:String):Bool
	{
		return switch (peek()) { case TOp(v): v == o; default: false; };
	}

	function eatOp(o:String):Bool
	{
		if (isOp(o))
		{
			next();
			return true;
		}
		return false;
	}

	function err(msg:String):Dynamic
	{
		throw '[LuaParser] $msg';
		return null;
	}

	// ------------------------------------------------------------------
	// statements
	// ------------------------------------------------------------------

	/** Parses statements until one of `stopKw` (not consumed) or EOF. */
	function parseBlock(stopKw:Array<String>):Array<Expr>
	{
		var out:Array<Expr> = [];
		while (true)
		{
			var t:LuaTok = peek();
			var stop:Bool = false;
			switch (t)
			{
				case TKw(k): stop = stopKw.indexOf(k) >= 0;
				case TEof: stop = true;
				default:
			}
			if (stop)
				break;
			parseStatement(out);
		}
		return out;
	}

	function parseStatement(out:Array<Expr>):Void
	{
		switch (peek())
		{
			case TKw("local"):
				next();
				if (eatKw("function"))
				{
					var fname:String = expectIdent();
					var fn:Expr = parseFunctionBody([]);
					// Pre-declare the name, then assign: hscript closures capture
					// the scope they were created in, so a plain `var f = function`
					// could not see itself and recursion would fail.
					out.push(EVar(fname, null, null));
					out.push(EBinop("=", EIdent(fname), fn));
				}
				else
					parseLocalAssign(out);

			case TKw("function"):
				next();
				// function f(...) / function t.f(...) / function t:m(...)
				var fname:String = expectIdent();
				var target:Expr = EIdent(fname);
				var selfArg:String = null;
				while (isOp(".") || isOp(":"))
				{
					var isMethod:Bool = isOp(":");
					next();
					var field:String = expectIdent();
					target = EField(target, field);
					if (isMethod)
						selfArg = "self";
				}
				var fn:Expr = parseFunctionBody(selfArg != null ? [selfArg] : []);
				out.push(EBinop("=", target, fn));

			case TKw("if"):
				out.push(parseIf());

			case TKw("while"):
				next();
				var cond:Expr = wrapTruth(parseExpr());
				expectKw("do");
				var body:Array<Expr> = parseBlock(["end"]);
				expectKw("end");
				out.push(EWhile(cond, EBlock(body)));

			case TKw("repeat"):
				next();
				var body:Array<Expr> = parseBlock(["until"]);
				expectKw("until");
				var cond:Expr = wrapTruth(parseExpr());
				// repeat runs the body once before testing: while true { body; if cond break }
				out.push(EWhile(EIdent("true"), EBlock(body.concat([EIf(cond, EBreak, null)]))));

			case TKw("for"):
				out.push(parseFor());

			case TKw("return"):
				next();
				// return is the last statement of a block; an expression may follow
				var hasValue:Bool = !switch (peek())
				{
					case TKw("end") | TKw("else") | TKw("elseif") | TEof: true;
					default: false;
				};
				out.push(hasValue ? EReturn(parseExpr()) : EReturn(null));
				eatOp(";");

			case TKw("break"):
				next();
				out.push(EBreak);
				eatOp(";");

			case TKw("do"):
				next();
				var body:Array<Expr> = parseBlock(["end"]);
				expectKw("end");
				out.push(EBlock(body));

			case TOp(";"):
				next();

			default:
				parseExprStatement(out);
		}
	}

	function parseLocalAssign(out:Array<Expr>):Void
	{
		var names:Array<String> = [expectIdent()];
		while (eatOp(","))
			names.push(expectIdent());

		if (!eatOp("="))
		{
			// plain declaration: local a, b
			for (n in names)
				out.push(EVar(n, null, null));
			return;
		}

		var values:Array<Expr> = [parseExpr()];
		while (eatOp(","))
			values.push(parseExpr());

		for (k in 0...names.length)
			out.push(EVar(names[k], null, k < values.length ? values[k] : null));
	}

	function expectIdent():String
	{
		return switch (next())
		{
			case TIdent(v): v;
			default: err("expected identifier");
		}
	}

	function expectKw(k:String):Void
	{
		if (!eatKw(k))
			err('expected "$k"');
	}

	function parseIf():Expr
	{
		next(); // if
		var cond:Expr = wrapTruth(parseExpr());
		expectKw("then");
		var thenBody:Array<Expr> = parseBlock(["elseif", "else", "end"]);
		var thenExpr:Expr = EBlock(thenBody);

		var elseExpr:Expr = null;
		if (eatKw("elseif"))
			elseExpr = parseIf();
		else if (eatKw("else"))
		{
			elseExpr = EBlock(parseBlock(["end"]));
			expectKw("end");
		}
		else
			expectKw("end");

		return EIf(cond, thenExpr, elseExpr);
	}

	function parseFor():Expr
	{
		next(); // for
		var first:String = expectIdent();

		if (eatOp("="))
		{
			// numeric for: for i = a, b[, step]
			var from:Expr = parseExpr();
			expectOp(",", "numeric for range");
			var to:Expr = parseExpr();
			var step:Expr = null;
			if (eatOp(","))
				step = parseExpr();
			expectKw("do");
			var body:Array<Expr> = parseBlock(["end"]);
			expectKw("end");
			return buildNumericFor(first, from, to, step, body);
		}

		// generic for: for k[, v] in pairs(t) do
		var second:String = null;
		if (eatOp(","))
			second = expectIdent();
		expectKw("in");
		var src:Expr = parseExpr();
		expectKw("do");
		var body:Array<Expr> = parseBlock(["end"]);
		expectKw("end");

		// the iteration helper always passes (key, value); pad a one-variable
		// loop body with a dummy parameter so the callback arity stays 2
		var fnArgs:Array<Argument> = [{name: first}, {name: second != null ? second : "__value"}];
		var fn:Expr = EFunction(fnArgs, EBlock(body));

		// only pairs()/ipairs() are supported iterators; the helper takes the table
		return switch (src)
		{
			case ECall(EIdent(ite), args) if (ite == "pairs" || ite == "ipairs"):
				if (args.length != 1)
					err('$ite() takes one argument');
				ECall(EIdent("__pairsEach"), [args[0], fn]);
			default:
				err('generic for only supports pairs(t) / ipairs(t)');
		}
	}

	function expectOp(o:String, ctx:String):Void
	{
		if (!eatOp(o))
			err('expected "$o" in $ctx');
	}

	function parseFunctionBody(extraArgs:Array<String>):Expr
	{
		expectOp("(", "call");
		var args:Array<Argument> = [];
		for (a in extraArgs)
			args.push({name: a});
		if (!isOp(")"))
		{
			while (true)
			{
				args.push({name: expectIdent()});
				if (!eatOp(",")) break;
			}
		}
		expectOp(")", "call");
		var body:Array<Expr> = parseBlock(["end"]);
		expectKw("end");
		return EFunction(args, EBlock(body));
	}

	/** Expression statement: a call, or an assignment (single / compound / multiple). */
	function parseExprStatement(out:Array<Expr>):Void
	{
		var first:Expr = parseExpr();

		if (isOp("="))
		{
			next();
			var value:Expr = parseExpr();
			out.push(EBinop("=", first, value));
			eatOp(";");
			return;
		}

		// compound assignment: x += e  ==>  x = x + e
		var compound:String = switch (peek())
		{
			case TOp(v) if (v.length == 2 && v.charAt(1) == "=" && v.charAt(0) != "="): v;
			default: null;
		};
		if (compound != null)
		{
			next();
			out.push(EBinop("=", first, EBinop(compound.charAt(0), first, parseExpr())));
			eatOp(";");
			return;
		}

		if (isOp(","))
		{
			// multiple assignment: a, b = 1, 2
			var targets:Array<Expr> = [first];
			while (eatOp(","))
				targets.push(parseAssignTarget());

			expectOp("=", "multiple assignment");
			var values:Array<Expr> = [parseExpr()];
			while (eatOp(","))
				values.push(parseExpr());

			out.push(buildMultiAssign(targets, values));
			eatOp(";");
			return;
		}

		out.push(first);
		eatOp(";");
	}

	/** An lvalue (identifier / field / index). */
	function parseAssignTarget():Expr
	{
		return parseExpr();
	}

	/**
	 * Lua evaluates the whole right side before assigning, so with more than one
	 * pair the values are stashed in temporaries first (makes `a, b = b, a`
	 * swaps behave like real Lua).
	 */
	function buildMultiAssign(targets:Array<Expr>, values:Array<Expr>):Expr
	{
		var stmts:Array<Expr> = [];

		if (targets.length > 1 && values.length > 1)
		{
			var temps:Array<String> = [];
			for (k in 0...values.length)
			{
				var tmp:String = "__mv" + k;
				temps.push(tmp);
				stmts.push(EVar(tmp, null, values[k]));
			}
			for (k in 0...targets.length)
				stmts.push(EBinop("=", targets[k], k < temps.length ? EIdent(temps[k]) : null));
		}
		else
		{
			for (k in 0...targets.length)
				stmts.push(EBinop("=", targets[k], k < values.length ? values[k] : null));
		}

		return EBlock(stmts);
	}

	// ------------------------------------------------------------------
	// expressions
	// ------------------------------------------------------------------

	function parseExpr():Expr
	{
		return parseOr();
	}

	function parseOr():Expr
	{
		var left:Expr = parseAnd();
		while (eatKw("or"))
		{
			var right:Expr = parseAnd();
			left = orExpr(left, right);
		}
		return left;
	}

	function parseAnd():Expr
	{
		var left:Expr = parseCmp();
		while (eatKw("and"))
		{
			var right:Expr = parseAnd();
			left = andExpr(left, right);
		}
		return left;
	}

	function parseCmp():Expr
	{
		var left:Expr = parseConcat();
		while (true)
		{
			var op:String = switch (peek())
			{
				case TOp(v) if (v == "<" || v == ">" || v == "<=" || v == ">=" || v == "==" || v == "~="): v;
				default: null;
			};
			if (op == null)
				break;
			next();
			left = EBinop(op == "~=" ? "!=" : op, left, parseConcat());
		}
		return left;
	}

	function parseConcat():Expr
	{
		var left:Expr = parseAdd();
		if (eatOp(".."))
		{
			// right associative in Lua
			var right:Expr = parseConcat();
			return concatExpr(left, right);
		}
		return left;
	}

	function parseAdd():Expr
	{
		var left:Expr = parseMul();
		while (true)
		{
			if (eatOp("+"))
				left = EBinop("+", left, parseMul());
			else if (eatOp("-"))
				left = EBinop("-", left, parseMul());
			else
				break;
		}
		return left;
	}

	function parseMul():Expr
	{
		var left:Expr = parseUnary();
		while (true)
		{
			if (eatOp("*"))
				left = EBinop("*", left, parseUnary());
			else if (eatOp("/"))
				left = EBinop("/", left, parseUnary());
			else if (eatOp("%"))
				left = EBinop("%", left, parseUnary());
			else
				break;
		}
		return left;
	}

	function parseUnary():Expr
	{
		if (eatKw("not"))
			return ECall(EIdent("__not"), [parseUnary()]);
		if (eatOp("-"))
			return EUnop("-", true, parseUnary());
		if (eatOp("#"))
			return ECall(EIdent("__len"), [parseUnary()]);
		return parsePow();
	}

	function parsePow():Expr
	{
		var base:Expr = parsePostfix();
		if (eatOp("^"))
		{
			var exp:Expr = parseUnary(); // right associative, allows x^-2
			return ECall(EIdent("__pow"), [base, exp]);
		}
		return base;
	}

	function parsePostfix():Expr
	{
		var e:Expr = parsePrimary();

		while (true)
		{
			if (eatOp("."))
			{
				e = EField(e, expectIdent());
				continue;
			}
			if (eatOp("["))
			{
				// a literal string index is a field access: t["x"] == t.x
				// (hscript can't index anonymous objects dynamically)
				switch (peek())
				{
					case TString(s):
						next();
						e = EField(e, s);
						expectOp("]", "index");
						continue;
					default:
				}
				var index:Expr = parseExpr();
				expectOp("]", "index");
				e = EArray(e, index);
				continue;
			}
			if (isOp(":"))
			{
				next();
				var method:String = expectIdent();
				var args:Array<Expr> = parseCallArgs();
				// obj:m(a, b) == obj.m(obj, a, b)
				e = ECall(EField(e, method), [e].concat(args));
				continue;
			}
			if (isOp("("))
			{
				e = ECall(e, parseCallArgs());
				continue;
			}
			// Lua sugar: f "str" and f {table}
			switch (peek())
			{
				case TString(s):
					next();
					e = ECall(e, [EConst(CString(s))]);
					continue;
				case TOp("{"):
					var tbl:Expr = parseTable();
					e = ECall(e, [tbl]);
					continue;
				default:
			}
			break;
		}
		return e;
	}

	function parseCallArgs():Array<Expr>
	{
		expectOp("(", "call");
		var args:Array<Expr> = [];
		if (!isOp(")"))
		{
			while (true)
			{
				args.push(parseExpr());
				if (!eatOp(",")) break;
			}
		}
		expectOp(")", "call");
		return args;
	}

	function parsePrimary():Expr
	{
		switch (next())
		{
			case TIdent(v):
				return EIdent(v);
			case TInt(v):
				return EConst(CInt(v));
			case TFloat(v):
				return EConst(CFloat(v));
			case TString(v):
				return EConst(CString(v));
			case TKw("nil"):
				return EIdent("null");
			case TKw("true"):
				return EIdent("true");
			case TKw("false"):
				return EIdent("false");
			case TKw("function"):
				return parseFunctionBody([]);
			case TKw("if"):
				// Lua 5.4-ish if expression? Not standard; keep parser strict.
				err("unexpected 'if' in expression");
				return null;
			case TOp("("):
				var e:Expr = parseExpr();
				expectOp(")", "parenthesis");
				return e;
			case TOp("{"):
				pos--; // hand the '{' back to parseTable
				return parseTable();
			default:
				err("unexpected token in expression");
				return null;
		}
	}

	function parseTable():Expr
	{
		expectOp("{", "table");
		var arrayItems:Array<Expr> = [];
		var objectFields:Array<{name: String, e: Expr}> = [];
		var mapPairs:Array<Expr> = [];
		var autoKey:Int = 1;

		if (!isOp("}"))
		{
			while (true)
			{
				if (eatOp("["))
				{
					// { [expr] = value }
					var key:Expr = parseExpr();
					expectOp("]", "table key");
					expectOp("=", "table key value");
					mapPairs.push(EBinop("=>", key, parseExpr()));
				}
				else
				{
					// try "name = value"
					var isField:Bool = false;
					switch (peek())
					{
						case TIdent(v):
							// lookahead: ident followed by '='
							if (pos + 1 < toks.length && toks[pos + 1].match(TOp("=")))
							{
								next();
								next(); // '='
								objectFields.push({name: v, e: parseExpr()});
								isField = true;
							}
						default:
					}
					if (!isField)
					{
						// array-style item (or mixed: gets an auto numeric key)
						var item:Expr = parseExpr();
						if (mapPairs.length == 0 && objectFields.length == 0)
							arrayItems.push(item);
						else
						{
							// promote to map: earlier plain items become auto keys
							for (prev in arrayItems)
								mapPairs.push(EBinop("=>", EConst(CInt(autoKey++)), prev));
							arrayItems = [];
							mapPairs.push(EBinop("=>", EConst(CInt(autoKey++)), item));
						}
					}
				}

				if (!eatOp(",") && !eatOp(";"))
					break;
			}
		}
		expectOp("}", "table");

		// decide the representation: array / object / map
		if (mapPairs.length > 0)
		{
			if (objectFields.length == 0)
				return EArrayDecl(mapPairs);
			// object fields + map pairs can't merge into one value; prefer the map
			// with the object flattened in (rare; document instead)
			err("a table cannot mix [expr]=value with name=value entries");
			return null;
		}
		if (objectFields.length > 0)
			return EObject(objectFields);
		return EArrayDecl(arrayItems);
	}

	// ------------------------------------------------------------------
	// semantic helpers (compile to engine builtins)
	// ------------------------------------------------------------------

	function wrapTruth(e:Expr):Expr
	{
		return ECall(EIdent("__truth"), [e]);
	}

	function andExpr(a:Expr, b:Expr):Expr
	{
		// Lua: a and b == truthy(a) ? b : a (b evaluated lazily)
		return ECall(EIdent("__and"), [a, EFunction([], EReturn(b))]);
	}

	function orExpr(a:Expr, b:Expr):Expr
	{
		return ECall(EIdent("__or"), [a, EFunction([], EReturn(b))]);
	}

	function concatExpr(a:Expr, b:Expr):Expr
	{
		return ECall(EIdent("__concat"), [a, b]);
	}

	function buildNumericFor(varName:String, from:Expr, to:Expr, step:Null<Expr>, body:Array<Expr>):Expr
	{
		var fa:String = "__for_a";
		var fb:String = "__for_b";
		var fs:String = "__for_s";

		var stmts:Array<Expr> = [
			EVar(fa, null, from),
			EVar(fb, null, to),
			EVar(fs, null, step != null ? step : EConst(CInt(1))),
			EVar(varName, null, EIdent(fa)),
			EWhile(
				EBinop("||",
					EBinop("&&", EBinop(">", EIdent(fs), EConst(CInt(0))), EBinop("<=", EIdent(varName), EIdent(fb))),
					EBinop("&&", EBinop("<", EIdent(fs), EConst(CInt(0))), EBinop(">=", EIdent(varName), EIdent(fb)))
				),
				EBlock(body.concat([
					EBinop("=", EIdent(varName), EBinop("+", EIdent(varName), EIdent(fs)))
				]))
			)
		];
		return EBlock(stmts);
	}
}
