package script;

/**
 * Common surface every script runtime exposes, so the game (and ScriptManager)
 * never cares which language a script was written in.
 */
interface Script
{
	var name(default, null):String;

	/** Runs the top level of the script (defines its functions/variables). */
	function execute():Void;

	/** Sets/overrides a global variable inside the script. */
	function set(name:String, value:Dynamic):Void;

	/** True when the script defines this global (e.g. an event callback). */
	function has(name:String):Bool;

	/** Calls a script function; returns null when it does not exist. */
	function call(name:String, args:Array<Dynamic>):Dynamic;

	function destroy():Void;
}
