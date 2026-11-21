package script;

import openfl.utils.Assets as OpenFLAssets;

/**
 * Per-song script host: discovers the song's scripts, binds the game context
 * and forwards game events into every script.
 *
 * Files looked up in `assets/data/<song>/`:
 *   script.hx   — Haxe script (hscript-meteoric)
 *   script.lua  — Lua script (LuaParser dialect)
 *
 * Event callbacks a script can define (all optional):
 *   onSongStart()  onBeat(beat)  onStep(step)  onEvent(name, v1, v2)
 *   onNoteHit(lane, rating)  onNoteMiss(lane)  onEnd()
 *
 * Design note: events that don't exist in a script are skipped by a cheap
 * `has()` check, so an idle script costs nothing per frame.
 */
class ScriptManager
{
	var scripts:Array<Script> = [];

	public function new() {}

	// ------------------------------------------------------------------
	// loading
	// ------------------------------------------------------------------

	public 	function loadSongScripts(song:String):Void
	{
		// chart JSON's `song` field is capitalized ("Tutorial") while the data
		// folder is lowercase ("tutorial") — follow the folder convention
		var folder:String = song.toLowerCase();
		loadOne('assets/data/$folder/script.hx', HScriptRuntime);
		loadOne('assets/data/$folder/script.lua', LuaRuntime);
	}

	function loadOne(path:String, runtimeClass:Class<Dynamic>):Void
	{
		var code:String = null;
		try
		{
			if (OpenFLAssets.exists(path))
				code = OpenFLAssets.getText(path);
		}
		catch (e:Dynamic)
			code = null;

		if (code == null)
			return;

		trace('[script] loaded $path (' + code.length + ' chars)');
		var script:Script = Type.createInstance(runtimeClass, [path, code]);
		// run the top level now so its event callbacks get registered
		script.execute();
		scripts.push(script);
	}

	public function destroy():Void
	{
		for (s in scripts)
			s.destroy();
		scripts = [];
	}

	// ------------------------------------------------------------------
	// game context
	// ------------------------------------------------------------------

	/** Binds the game context as script globals (game, dad, gf, ...). */
	public function bindGame(game:Dynamic, boyfriend:Dynamic, dad:Dynamic, gf:Dynamic, camHud:Dynamic,
			songName:String, difficulty:Int):Void
	{
		setGlobal("game", game);
		setGlobal("boyfriend", boyfriend);
		setGlobal("dad", dad);
		setGlobal("gf", gf);
		setGlobal("hud", camHud);
		setGlobal("songName", songName);
		setGlobal("difficulty", difficulty);
	}

	public function setGlobal(name:String, value:Dynamic):Void
	{
		for (s in scripts)
			s.set(name, value);
	}

	// ------------------------------------------------------------------
	// events
	// ------------------------------------------------------------------

	public function onSongStart():Void
	{
		call("onSongStart");
	}

	public function onBeat(beat:Int):Void
	{
		call("onBeat", [beat]);
	}

	public function onStep(step:Int):Void
	{
		call("onStep", [step]);
	}

	public function onEvent(name:String, v1:Dynamic, v2:Dynamic):Void
	{
		call("onEvent", [name, v1, v2]);
	}

	public function onNoteHit(lane:Int, rating:String):Void
	{
		call("onNoteHit", [lane, rating]);
	}

	public function onNoteMiss(lane:Int):Void
	{
		call("onNoteMiss", [lane]);
	}

	public function onEnd():Void
	{
		call("onEnd");
	}

	function call(fn:String, ?args:Array<Dynamic>):Dynamic
	{
		var result:Dynamic = null;
		for (s in scripts)
		{
			if (!s.has(fn))
				continue;
			var r:Dynamic = s.call(fn, args == null ? [] : args);
			if (r != null)
				result = r;
		}
		return result;
	}
}
