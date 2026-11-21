package script;

import hscript.Expr;

/**
 * Shared game API bound into every script runtime (hscript and Lua alike).
 *
 * The design is deliberately small: scripts reach game objects through the
 * bound variables (`game`, `boyfriend`, ...) and plain field access, so most
 * things need no wrapper at all. These helpers only cover what plain field
 * access cannot express: Lua semantics glue (`__and`, `__concat`, ...) and a
 * couple of conveniences.
 */
class GameApi
{
	/** How long a failing script function stays silenced (seconds). */
	static inline var ERROR_THROTTLE:Float = 5;

	/** script key ("file.lua:onBeat") -> last error timestamp */
	static var lastError:Map<String, Float> = new Map();

	public static function bind(vars:Map<String, Dynamic>):Void
	{
		// Lua semantics glue (the LuaParser compiles and/or/not/../#/^ to these)
		vars.set("__truth", __truth);
		vars.set("__and", __and);
		vars.set("__or", __or);
		vars.set("__not", __not);
		vars.set("__concat", __concat);
		vars.set("__len", __len);
		vars.set("__pow", __pow);
		vars.set("__pairsEach", __pairsEach);
		vars.set("pairs", pairsKeys);
		vars.set("ipairs", pairsKeys);

		// general helpers
		vars.set("log", Reflect.makeVarArgs(function(rest:Array<Dynamic>):Void {
			var parts:Array<String> = [];
			for (v in rest)
				parts.push(toLuaString(v));
			trace("[script] " + parts.join(" "));
		}));
		vars.set("print", vars.get("log"));
		vars.set("tostring", toLuaString);
		vars.set("tonumber", function(v:Dynamic):Dynamic {
			var f:Float = Std.parseFloat(Std.string(v));
			return Math.isFinite(f) ? f : null;
		});
		// abstracts can't be bound as values, so expose the useful bits as plain
		// function objects instead (math.floor(...) / string.trim(...) etc.)
		vars.set("math", {
			pi: Math.PI,
			floor: Math.floor,
			ceil: Math.ceil,
			abs: Math.abs,
			sqrt: Math.sqrt,
			sin: Math.sin,
			cos: Math.cos,
			tan: Math.tan,
			random: Math.random,
			max: Math.max,
			min: Math.min,
			pow: Math.pow,
			round: Math.round
		});
		vars.set("string", {
			sub: function(s:String, a:Int, ?b:Int):String return s.substr(a, b == null ? s.length - a : b - a),
			replace: function(s:String, a:String, b:String):String return StringTools.replace(s, a, b),
			trim: function(s:String):String return StringTools.trim(s),
			upper: function(s:String):String return s.toUpperCase(),
			lower: function(s:String):String return s.toLowerCase(),
			len: function(s:String):Int return s.length,
			charAt: function(s:String, i:Int):String return s.charAt(i),
			split: function(s:String, sep:String):Array<String> return s.split(sep),
			startsWith: function(s:String, p:String):Bool return StringTools.startsWith(s, p),
			endsWith: function(s:String, p:String):Bool return StringTools.endsWith(s, p),
			contains: function(s:String, p:String):Bool return s.indexOf(p) >= 0
		});
		vars.set("json", {
			parse: function(s:String):Dynamic return haxe.Json.parse(s),
			stringify: function(v:Dynamic):String return haxe.Json.stringify(v)
		});
	}

	// ------------------------------------------------------------------
	// Lua truthiness / operators
	// ------------------------------------------------------------------

	/** Lua truthiness: false and null are falsy, everything else truthy. */
	static function __truth(v:Dynamic):Bool
	{
		return !(v == null || v == false);
	}

	static function __and(a:Dynamic, bThunk:Dynamic):Dynamic
	{
		return __truth(a) ? bThunk() : a;
	}

	static function __or(a:Dynamic, bThunk:Dynamic):Dynamic
	{
		return __truth(a) ? a : bThunk();
	}

	static function __not(a:Dynamic):Bool
	{
		return !__truth(a);
	}

	static function __concat(a:Dynamic, b:Dynamic):String
	{
		return toLuaString(a) + toLuaString(b);
	}

	static function __len(v:Dynamic):Int
	{
		if (v == null) return 0;
		if (v is Array) return (v : Array<Dynamic>).length;
		if (v is String) return (v : String).length;
		if (isMapLike(v)) {
			var n:Int = 0;
			var it:Iterator<Dynamic> = Reflect.callMethod(v, Reflect.field(v, "keys"), []);
			for (_ in it) n++;
			return n;
		}
		return Reflect.fields(v).length;
	}

	/**
	 * Haxe `Map` is an abstract, so `v is Map` won't compile. Maps are
	 * recognised by their keys()/get() surface instead (arrays and strings are
	 * excluded first).
	 */
	static function isMapLike(v:Dynamic):Bool
	{
		if (v == null || v is Array || v is String || v is Bool || !Reflect.isObject(v))
			return false;
		if (Type.typeof(v) == TObject && Type.getClassName(Type.getClass(v)) == null)
		{
			// anonymous object: keys()/get() would only exist by coincidence
			return false;
		}
		return Reflect.isFunction(Reflect.field(v, "keys")) && Reflect.isFunction(Reflect.field(v, "get"));
	}

	static function __pow(a:Float, b:Float):Float
	{
		return Math.pow(a, b);
	}

	/**
	 * Generic-for iteration with Lua semantics: arrays iterate index → value,
	 * maps iterate key → value, anonymous objects iterate field → value.
	 * The callback always receives (key, value) — the LuaParser pads one-variable
	 * `for k in pairs(t)` bodies with a second dummy parameter.
	 */
	static function __pairsEach(t:Dynamic, cb:Dynamic):Void
	{
		if (t == null || cb == null)
			return;

		if (t is Array)
		{
			var arr:Array<Dynamic> = t;
			for (i in 0...arr.length)
				call2(cb, i, arr[i]);
			return;
		}

		if (isMapLike(t))
		{
			var keys:Array<Dynamic> = Reflect.callMethod(t, Reflect.field(t, "keys"), []);
			for (k in (keys : Array<Dynamic>))
				call2(cb, k, Reflect.callMethod(t, Reflect.field(t, "get"), [k]));
			return;
		}

		for (f in Reflect.fields(t))
			call2(cb, f, Reflect.field(t, f));
	}

	static function call2(cb:Dynamic, k:Dynamic, v:Dynamic):Void
	{
		Reflect.callMethod(null, cb, [k, v]);
	}

	static function pairsKeys(t:Dynamic):Array<Dynamic>
	{
		if (t == null) return [];
		if (t is Array)
		{
			var out:Array<Dynamic> = [];
			for (i in 0...(t : Array<Dynamic>).length) out.push(i);
			return out;
		}
		if (isMapLike(t)) {
			var out:Array<Dynamic> = [];
			var it:Iterator<Dynamic> = Reflect.callMethod(t, Reflect.field(t, "keys"), []);
			for (k in it) out.push(k);
			return out;
		}
		return Reflect.fields(t);
	}

	/** Lua-flavoured to-string: floats keep one decimal, arrays/maps summarize. */
	public static function toLuaString(v:Dynamic):String
	{
		if (v == null) return "nil";
		if (v is String) return v;
		if (v is Bool) return v ? "true" : "false";
		if (v is Float)
		{
			var f:Float = v;
			if (f == Math.floor(f) && Math.abs(f) < 1e15)
				return Std.string(Math.round(f));
			return Std.string(f);
		}
		if (v is Array)
		{
			var parts:Array<String> = [];
			for (item in (v : Array<Dynamic>)) parts.push(toLuaString(item));
			return "{ " + parts.join(", ") + " }";
		}
		return Std.string(v);
	}

	// ------------------------------------------------------------------
	// error reporting
	// ------------------------------------------------------------------

	/** One trace per failing script function per ERROR_THROTTLE seconds. */
	public static function scriptError(script:String, where:String, error:Dynamic):Void
	{
		var key:String = script + ":" + where;
		var now:Float = haxe.Timer.stamp();
		var last:Null<Float> = lastError.get(key);
		if (last != null && now - last < ERROR_THROTTLE)
			return;
		lastError.set(key, now);
		trace('[script] error in $script.$where: $error');
	}
}
