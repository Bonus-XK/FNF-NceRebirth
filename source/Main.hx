package;

import core.ClientPrefs;
import flixel.FlxGame;
import flixel.FlxG;
import flixel.system.scaleModes.StageSizeScaleMode;
import openfl.display.FPS;
import openfl.display.Sprite;
import states.TitleState;

class Main extends Sprite
{
	public function new()
	{
		super();
		// Parse debug launch shortcuts (--song / --state / --diff, or NC_* env vars)
		// before any game state is created. No effect on normal launches.
		AutoJump.init();
		addChild(new FlxGame(1280, 720, TitleState));
		// flixel 6 defaults to RatioScaleMode, which resamples the whole frame with
		// bilinear filtering -> blurry pixel art and fonts. Use a 1:1 scale mode so
		// the fixed 1280x720 scene renders at native pixel size.
		// Must be set AFTER FlxGame init (FlxG needs a valid game/stage).
		FlxG.scaleMode = new StageSizeScaleMode();

		// Uncapped framerates need per-frame logic updates; the vanilla 0.2.7.1
		// fixed timestep would decouple the game clock from rendering.
		FlxG.fixedTimestep = false;

		// Bind the save before the first state runs so framerate/volume prefs
		// apply on boot. TitleState no longer binds (it used to).
		FlxG.save.bind('funkin', 'ninjamuffin99');
		ClientPrefs.load();

		#if !mobile
		addChild(new FPS(10, 3, 0xFFFFFF));
		#end
	}
}

