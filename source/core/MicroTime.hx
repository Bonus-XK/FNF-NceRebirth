package core;

import flixel.FlxG;

/**
 * Microsecond-precision wall clock and game-clock hook for uncapped framerates.
 *
 * Flixel 6.2 computes `FlxG.elapsed` from `_elapsedMS`, an Int-derived
 * millisecond delta. At 500-1000 fps a whole-millisecond quantum spans many
 * frames, so frame deltas read 0/1/2 ms and motion micro-stutters even though
 * the FPS counter looks healthy.
 *
 * NOTE: haxe.Timer.stamp() cannot be trusted here. This project builds against
 * lime's dev checkout, whose `lime_cffi` Timer.hx overrides stamp() with
 * `System.getTimer()/1000` (whole milliseconds). We call hxcpp's
 * `__time_stamp()` (gettimeofday, microsecond resolution) directly on cpp.
 *
 * The game clock is fixed by hooking flixel's `preUpdate` signal, dispatched
 * AFTER `updateElapsed()` but BEFORE sound/plugins/state/cameras/tweens
 * consume `FlxG.elapsed`. This keeps every consumer on the same clock while
 * leaving the flixel haxelib pristine (no global patch, reproducible from
 * this repo alone).
 *
 * Inert unless the project defines `NCE_MICRO_TIME` (see Project.xml).
 */
class MicroTime
{
	/** Seconds since process start, microsecond resolution on native/cpp. */
	public static inline function stamp():Float
	{
		#if cpp
		return untyped __global__.__time_stamp();
		#else
		return haxe.Timer.stamp(); // fallback platforms
		#end
	}

	static var installed:Bool = false;
	static var lastStamp:Float = 0;

	/** Install once, before the first FlxGame update runs. */
	public static function install():Void
	{
		#if NCE_MICRO_TIME
		if (installed)
			return;
		installed = true;

		// Variable timestep is mandatory: the fixed path ignores FlxG.elapsed.
		FlxG.fixedTimestep = false;

		FlxG.signals.preUpdate.add(function()
		{
			var now:Float = stamp();
			if (lastStamp > 0 && !FlxG.fixedTimestep)
			{
				var elapsed:Float = FlxG.timeScale * (now - lastStamp);
				var max:Float = FlxG.maxElapsed * FlxG.timeScale;
				if (elapsed > max)
					elapsed = max;
				// FlxG.elapsed is (default, null) outside FlxGame. `untyped`
				// bypasses that compile-time restriction and emits a direct
				// static store (no reflection, no haxelib patch needed).
				untyped FlxG.elapsed = elapsed;
			}
			lastStamp = now;
		});
		#end
	}
}
