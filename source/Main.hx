package;

import core.ClientPrefs;
import core.DualLayerCache;
import core.MicroTime;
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

		// Microsecond-precision game clock (NCE_MICRO_TIME). Hooks flixel's
		// preUpdate signal so FlxG.elapsed is recomputed from haxe.Timer.stamp()
		// before any game logic consumes it. No haxelib patch required.
		MicroTime.install();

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

		// A background-launched window never gains focus, and flixel's autoPause
		// would freeze the whole update loop (headless/automation runs would never
		// even reach the first beat). NC_NO_AUTOPAUSE=1 / --no-autopause opts out;
		// normal launches keep flixel's focus-lost pause.
		if (AutoJump.noAutopause)
			FlxG.autoPause = false;

		// 双层资源缓存：跨场景复用 Image/Font/Sound，切换时释放上一场景
		// 不再使用的资源（Codename Engine 同款，避免 openfl 缓存只增不减）。
		DualLayerCache.init();

		#if cpp
		// 场景切换是天然的 GC 间隙：在这里做完整回收 + 堆压缩，
		// 避免玩家在游玩中遭遇加载期垃圾触发的大 GC 卡顿。
		FlxG.signals.postStateSwitch.add(function() {
			cpp.vm.Gc.run(true);
			cpp.vm.Gc.compact();
		});
		#end

		// 高清渲染：把当前档位写入 mode 文件（补丁版 lime 启动时读取，重启生效）。
		ClientPrefs.applyHighDPIRenderMode();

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
		// hxcpp __time_stamp() is µs-resolution; Lib.getTimer()/lime's
		// Timer.stamp() quantise to whole ms and read 2x+ off at 1000fps.
		var now:Float = MicroTime.stamp();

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
