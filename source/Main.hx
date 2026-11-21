package;

import core.ClientPrefs;
import flixel.FlxGame;
import flixel.FlxG;
import flixel.system.scaleModes.StageSizeScaleMode;
import openfl.display.Sprite;
import openfl.events.Event;
import states.TitleState;

class Main extends Sprite
{
	/** NovaComet-style FPS badge; visibility is driven by the options screen. */
	public static var fpsHud:FpsCounter;

	/** Temporary profiler: build with -Ddebug_fps to print real fps every 2s. */
	static inline var FPS_TRACE_INTERVAL:Float = 2;
	static var traceFrames:Int = 0;
	static var traceTime:Float = 0;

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
		fpsHud = new FpsCounter(10, 6, 0xFFFFFF);
		addChild(fpsHud);
		fpsHud.visible = ClientPrefs.showFPS;
		#end

		#if debug_fps
		addEventListener(Event.ENTER_FRAME, onEnterFrame);
		#end
	}

	#if debug_fps
	function onEnterFrame(_:Event):Void
	{
		traceFrames++;
		var now:Float = openfl.Lib.getTimer() / 1000;

		if (traceTime == 0)
			traceTime = now;

		if (now - traceTime >= FPS_TRACE_INTERVAL)
		{
			var fps:Float = traceFrames / (now - traceTime);
			Sys.println('[fps] ${Math.round(fps)} in ${Type.getClassName(Type.getClass(FlxG.state))}');
			traceFrames = 0;
			traceTime = now;
		}
	}
	#end
}
