package script;

import hscript.Expr;
import hscript.Interp;

/**
 * Lua runtime: parses our Lua dialect with LuaParser and runs the result on the
 * same hscript-meteoric interpreter the .hx scripts use.
 */
class LuaRuntime implements Script
{
	public var name(default, null):String;

	var interp:Interp;
	var program:Array<Expr>;
	var executed:Bool = false;

	public function new(name:String, code:String)
	{
		this.name = name;

		var parser:LuaParser = new LuaParser();
		program = parser.parse(code);

		interp = new Interp();
		GameApi.bind(interp.variables);
	}

	public function execute():Void
	{
		if (executed)
			return;
		executed = true;

		try
		{
			for (e in program)
				interp.expr(e);
		}
		catch (e:Dynamic)
		{
			GameApi.scriptError(name, "execute", e);
		}
	}

	public function set(n:String, v:Dynamic):Void
	{
		interp.variables.set(n, v);
	}

	public function has(n:String):Bool
	{
		return interp.variables.exists(n);
	}

	public function call(n:String, args:Array<Dynamic>):Dynamic
	{
		var fn:Dynamic = interp.variables.get(n);
		if (fn == null || !Reflect.isFunction(fn))
			return null;

		try
		{
			return Reflect.callMethod(null, fn, args);
		}
		catch (e:Dynamic)
		{
			GameApi.scriptError(name, n, e);
			return null;
		}
	}

	public function destroy():Void
	{
		if (interp != null)
			interp.variables.clear();
		interp = null;
		program = null;
	}
}
