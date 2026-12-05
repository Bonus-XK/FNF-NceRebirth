package script;

import hscript.Expr;
import hscript.Interp;
import hscript.Parser;

/**
 * Haxe-script runtime backed by hscript-meteoric (regex literals, string
 * interpolation, destructuring, script classes, ...).
 *
 * Script files can `import` engine classes and use everything the bound
 * variables expose; uncaught errors are throttled through GameApi.scriptError.
 */
class HScriptRuntime implements Script
{
	public var name(default, null):String;

	var interp:Interp;
	var program:Expr;
	var executed:Bool = false;

	public function new(name:String, code:String)
	{
		this.name = name;

		var parser:Parser = new Parser();
		parser.allowTypes = true;
		parser.allowMetadata = true;
		parser.allowJSON = true;
		program = parser.parseString(code);

		interp = new Interp();
		interp.errorHandler = function(e:Dynamic):Void
		{
			GameApi.scriptError(name, "execute", e);
		};
		GameApi.bind(interp.variables);
	}

	public function execute():Void
	{
		if (executed)
			return;
		executed = true;
		interp.execute(program);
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
