import script.GameApi;
import script.LuaRuntime;
import script.HScriptRuntime;

/**
 * Standalone sanity tests for the script layer (no flixel needed).
 * Run: bash tools/test_scripts.sh
 */
class ScriptTest
{
	static var failed:Int = 0;
	static var total:Int = 0;

	static function main()
	{
		// ---- arithmetic & precedence ----
		eqLua("local x = 2 + 3 * 4; return x", 14);
		eqLua("return 10 - 2 - 3", 5);
		eqLua("local x = 2 ^ 3 ^ 2; return x", 512); // right assoc: 2^(3^2)
		eqLua("local x = -2 ^ 2; return x", -4); // unary binds looser than ^
		eqLua("local x = 7 % 3; return x", 1);
		eqLua("local x = 0x10; return x", 16);
		eqLua("local x = 1.5 + 1; return x", 2.5);

		// ---- strings ----
		eqLua("local s = 'a' .. 'b' .. 3; return s", "ab3");
		eqLua('return "quote \\" ok"', 'quote " ok');

		// ---- locals & multiple assignment ----
		eqLua("local a, b = 1, 2; return a + b", 3);
		eqLua("local a, b = 1, 2; a, b = b, a; return a * 10 + b", 21);
		eqLua("local a = 5; a += 3; return a", 8);

		// ---- control flow ----
		eqLua("local r = 0; if 1 then r = 1 end; return r", 1);
		eqLua("local r = 0; if nil then r = 1 else r = 2 end; return r", 2);
		eqLua("local r = ''; for i = 1, 3 do r = r .. i end; return r", "123");
		eqLua("local r = ''; for i = 3, 1, -1 do r = r .. i end; return r", "321");
		eqLua("local r = 0; for i = 1, 10 do if i > 3 then break end; r = r + i end; return r", 6);
		eqLua("local r = 0; local i = 5; repeat r = r + 1; i = i - 1 until i == 0; return r", 5);
		eqLua("local r = ''; if true then r = 'a'; r = r .. 'b' end; return r", "ab");

		// ---- Lua truthiness ----
		eqLua("local r = 0; if 0 then r = 1 end; return r", 1); // 0 is truthy in Lua
		eqLua("local a = false; local b = a and 1 or 2; return b", 2); // ternary idiom
		eqLua("local a = true; local b = a and 1 or 2; return b", 1);
		eqLua("local x = nil; local y = x or 'fallback'; return y", "fallback");
		eqLua("return not nil", true);

		// ---- functions ----
		eqLua("function add(a, b) return a + b end; return add(2, 3)", 5);
		eqLua("local function fib(n) if n < 2 then return n end; return fib(n-1) + fib(n-2) end; return fib(10)", 55);
		eqLua("local f = function(x) return x * 2 end; return f(4)", 8);
		eqLua("function outer() local n = 0; local function inc() n = n + 1; return n end; inc(); inc(); return n end; return outer()", 2);

		// ---- tables ----
		eqLua("local t = {10, 20, 30}; return t[0] + t[2]", 40); // 0-based arrays (documented deviation)
		eqLua("local t = {x = 3, y = 4}; return t.x * t['y']", 12);
		eqLua("local t = {x = 1}; t.x = 9; t.y = 2; return t.x + t.y", 11);
		eqLua("local t = {[3] = 'k'}; return t[3]", "k");
		eqLua("local t = {1, 2, 3}; return #t", 3);
		eqLua('local s = "hello"; return #s', 5);

		// ---- methods ----
		eqLua("local t = {v = 5, add = function(self, d) self.v = self.v + d; return self.v end}; return t:add(3)", 8);

		// ---- pairs iteration ----
		eqLua("local t = {10, 20, 30}; local s = 0; for i, v in pairs(t) do s = s + v end; return s", 60);
		eqLua("local t = {a = 1, b = 2}; local s = 0; for k, v in pairs(t) do s = s + v end; return s", 3);
		eqLua("local t = {7, 8}; local s = 0; for k in pairs(t) do s = s + k end; return s", 1); // indices 0+1

		// ---- calls without parens ----
		eqLua("function f(x) return x .. '!' end; return f 'hi'", "hi!");

		// ---- game api glue ----
		eqLua("return tostring(42)", "42");
		eqLua("return tonumber('7') + 1", 8);
		eqLua("return math.floor(3.7)", 3);

		// ---- hscript (hscript-meteoric) ----
		eqHs("var x = 5; x += 3; return x;", 8);
		eqHs("var arr = [1, 2, 3]; return arr[1] * 10;", 20);
		eqHs("var obj = {name: 'nc'}; return 'Hello ${obj.name}';", "Hello nc"); // string interpolation
		eqHs("var m = ['a' => 1, 'b' => 2]; return m['a'] + m['b'];", 3); // map literal
		eqHs("function fact(n) { if (n <= 1) return 1; return n * fact(n - 1); } return fact(5);", 120);

		Sys.println('\n$total tests, $failed failed');
		Sys.exit(failed > 0 ? 1 : 0);
	}

	static function eqLua(code:String, expected:Dynamic)
	{
		// wrap so top-level `return` behaves like a function body
		var wrapped:String = "function __main()\n" + code + "\nend";
		eqRun(new LuaRuntime("test.lua", wrapped), code, expected);
	}

	static function eqHs(code:String, expected:Dynamic)
	{
		var wrapped:String = "function __main() {\n" + code + "\n}";
		eqRun(new HScriptRuntime("test.hx", wrapped), code, expected);
	}

	static function eqRun(script:Dynamic, code:String, expected:Dynamic)
	{
		total++;
		var actual:Dynamic = null;
		var threw:Dynamic = null;
		try
		{
			script.execute();
			actual = script.call("__main", []);
		}
		catch (e:Dynamic)
			threw = e;

		if (threw != null)
		{
			failed++;
			Sys.println('FAIL  $code\n      threw: $threw');
			return;
		}

		if (cmp(actual, expected))
			Sys.println("ok    " + code);
		else
		{
			failed++;
			Sys.println('FAIL  $code\n      expected $expected (${Type.typeof(expected)}), got $actual (${Type.typeof(actual)})');
		}
	}

	static function cmp(a:Dynamic, b:Dynamic):Bool
	{
		if (a is Float && b is Float)
			return Math.abs(a - b) < 1e-9;
		return a == b;
	}
}
