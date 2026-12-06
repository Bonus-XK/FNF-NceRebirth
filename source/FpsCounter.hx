package;

import openfl.display.Sprite;
import openfl.events.Event;
import openfl.filters.GlowFilter;
import openfl.text.TextField;
import openfl.text.TextFormat;

#if cpp
#if windows
@:cppFileCode('
#include <windows.h>
#include <psapi.h>
static double ncr_cpu_time() {
	FILETIME create, exit, kernel, user;
	if (!GetProcessTimes(GetCurrentProcess(), &create, &exit, &kernel, &user)) return -1.0;
	ULARGE_INTEGER k, u;
	k.LowPart = kernel.dwLowDateTime; k.HighPart = kernel.dwHighDateTime;
	u.LowPart = user.dwLowDateTime; u.HighPart = user.dwHighDateTime;
	return (double)(k.QuadPart + u.QuadPart) / 10000000.0;
}
static int ncr_cpu_cores() {
	SYSTEM_INFO si; GetSystemInfo(&si);
	return si.dwNumberOfProcessors;
}
static double ncr_rss_bytes() {
	PROCESS_MEMORY_COUNTERS pmc;
	if (!GetProcessMemoryInfo(GetCurrentProcess(), &pmc, sizeof(pmc))) return -1.0;
	return (double)pmc.WorkingSetSize;
}
')
#else
@:cppFileCode('
#include <sys/resource.h>
#include <unistd.h>
static double ncr_cpu_time() {
	struct rusage ru;
	if (getrusage(RUSAGE_SELF, &ru) != 0) return -1.0;
	return (double)ru.ru_utime.tv_sec + (double)ru.ru_utime.tv_usec / 1e6
	+ (double)ru.ru_stime.tv_sec + (double)ru.ru_stime.tv_usec / 1e6;
}
static int ncr_cpu_cores() {
	long n = sysconf(_SC_NPROCESSORS_ONLN);
	return (n > 0) ? (int)n : 0;
}
static double ncr_rss_bytes() {
	struct rusage ru;
	if (getrusage(RUSAGE_SELF, &ru) != 0) return -1.0;
	// Linux reports ru_maxrss as the PEAK; prefer statm for the current RSS.
	return -1.0;
}
')
#end
#end

/**
 * FPS display ported from the NovaComet engine (source/openfl/display/FPS.hx).
 *
 * A translucent rounded badge in the top-left corner: big FPS number with
 * frame-rate colour coding, and a compact stat line (MEM / PEAK / CPU) below.
 * Refreshes every 100 ms using wall-clock time — lime's per-frame deltaTime is
 * millisecond-quantised, which makes naive counters read 4-8x too high at high
 * framerates (same pitfall NovaComet documented).
 *
 * Differences from the original:
 *  - drawn as one Sprite container so layering (badge under text) is internal
 *  - process RSS is read from /proc/self/statm on Linux instead of NovaComet's
 *    PerfProbe sampling thread (same OS-level figure, no extra thread)
 *  - no style/stats editor; the stat set is fixed (MEM/PEAK/CPU)
 */
class FpsCounter extends Sprite
{
	// badge geometry (desktop pixels), straight from NovaComet's design
	static inline var BG_SIDE:Float = 72; // 0 stat lines (number only)
	static inline var BG_SIDE_2:Float = 88; // 1-2 stat lines
	static inline var BG_SIDE_MAX:Float = 104; // 3+ stat lines, hard cap
	static inline var BG_CORNER:Float = 10;
	static inline var BG_ALPHA:Float = 0.28;
	static inline var BG_RGB:Int = 0x0E0E16;
	static inline var BG_LINE_A:Float = 0.18;
	static inline var BG_LINE_RGB:Int = 0xFFFFFF;
	/** FPS/stat badge refresh period, in microseconds. The original 100 ms
	    (100000 µs) was fine at 60 fps but too coarse for uncapped rates: the
	    count drifts and colour coding lags. 20 ms = 50 refreshes per second.
	    The clock itself is MicroTime.stamp() (hxcpp µs); only the unit changed. */
	static inline var REFRESH_US:Float = 20000;
	static inline var STATS_PER_CPU_SAMPLE:Int = 10; // 10 ticks = 1s

	var numTxt:TextField;
	var subTxt:TextField;
	var bg:Sprite;

	var lastSide:Float = -1;
	var lastBadgeH:Float = -1;
	var baseX:Float;
	var baseY:Float = 6;

	var frameCount:Int = 0;
	var elapsedUs:Float = 0;
	var lastStamp:Float = 0;

	var peakMem:Float = 0;

	#if sys
	var cpuPct:Float = 0;
	var cpuTick:Float = 0;
	var cpuTime:Float = -1;
	var cpuSamples:Int = 0;
	#end

	public function new(x:Float, y:Float, color:Int = 0xFFFFFFFF)
	{
		super();

		baseX = x;
		baseY = 6;
		this.x = x;
		this.y = y;
		mouseEnabled = false;
		mouseChildren = false;

		numTxt = new TextField();
		numTxt.selectable = false;
		numTxt.mouseEnabled = false;
		numTxt.defaultTextFormat = new TextFormat("_sans", 24, color);
		numTxt.autoSize = LEFT;
		numTxt.text = "0";
		// translucent badge over game footage: black outer glow works as outline
		numTxt.filters = [new GlowFilter(0x000000, 0.92, 2, 2, 3, 1, false, false)];
		addChild(numTxt);

		subTxt = new TextField();
		subTxt.selectable = false;
		subTxt.mouseEnabled = false;
		subTxt.defaultTextFormat = new TextFormat("_sans", 11, 0xFFD7D7E0);
		subTxt.autoSize = LEFT;
		subTxt.multiline = true;
		subTxt.filters = [new GlowFilter(0x000000, 0.9, 1.5, 1.5, 2, 1, false, false)];
		addChild(subTxt);

		bg = new Sprite();
		bg.mouseEnabled = false;
		addChild(bg); // badge sits underneath both text fields

		#if sys
		cpuTime = readCpuTime(); // prime the diff baseline
		cpuTick = Sys.time();
		#end

		addEventListener(Event.ENTER_FRAME, onEnterFrame);
	}

	function onEnterFrame(_:Event):Void
	{
		if (!visible)
			return;

		frameCount++;

		// Wall-clock delta in microseconds: ENTER_FRAME deltaTime is Int-ms
		// quantised, so use hxcpp's µs-resolution __time_stamp() directly.
		var now:Float = core.MicroTime.stamp();
		if (lastStamp > 0)
			elapsedUs += (now - lastStamp) * 1000000.0;
		lastStamp = now;

		if (elapsedUs < REFRESH_US)
			return;

		var currentFPS:Int = Math.round(frameCount / (elapsedUs / 1000000.0));
		frameCount = 0;
		elapsedUs = 0;

		var mem:Float = currentMemoryBytes();
		if (mem > peakMem)
			peakMem = mem;

		#if sys
		cpuSamples++;
		if (cpuSamples % STATS_PER_CPU_SAMPLE == 0)
			sampleCpu();
		#end

		numTxt.text = Std.string(currentFPS);
		numTxt.textColor = fpsColor(currentFPS);

		var gcMem:Float = gcMemoryBytes();
		// Compact single-line layout: everything on one thin strip so the
		// overlay barely covers the game. GC is the Haxe heap (the number CNE
		// shows as its "MEM"); OS is the real process RSS (task manager).
		var memPart:String = gcMem >= 0
			? 'GC ' + formatMem(gcMem) + ' | OS ' + formatMem(mem)
			: 'MEM ' + formatMem(mem);
		// Keep the strip short: version info was dropped from the HUD (it is
		// still in GitVersion for logs/crash reports) because it made the bar
		// span a third of the screen and defeated the "barely occludes" goal.
		var extra:String = ' PEAK ' + formatMem(peakMem)
			#if sys
			+ ' CPU ' + Math.round(cpuPct) + '%'
			#end
			;
		// single line, but keep subTxt multiline-capable in case a future build
		// re-enables the tall layout
		subTxt.text = memPart + extra;

		layoutBadge(0);
	}

	/** Green when smooth, yellow when dipping, red when struggling. */
	function fpsColor(fps:Int):Int
	{
		if (fps >= 55) return 0xFF00FF00;
		if (fps >= 30) return 0xFFFFFF00;
		return 0xFFFF0000;
	}

	function layoutBadge(subLines:Int):Void
	{
		// Horizontal strip: big FPS number on the left, stats on one line to
		// its right. Height is driven by the FPS font, not by line count, so
		// the overlay stays a thin bar instead of a big occluding square.
		var padX:Float = 6;
		var gap:Float = 8;
		var badgeH:Float = Math.round(Math.max(numTxt.textHeight, subTxt.textHeight) + 6);
		var badgeW:Float = Math.round(padX * 2 + numTxt.width + gap + subTxt.width);
		redrawBadge(badgeW, badgeH);

		// vertically centre both fields
		var numY:Float = (badgeH - numTxt.textHeight) * 0.5;
		if (numY < 0) numY = 0;
		if (numTxt.x != padX) numTxt.x = padX;
		if (numTxt.y != numY) numTxt.y = numY;

		var subX:Float = Math.round(padX + numTxt.width + gap);
		var subY:Float = (badgeH - subTxt.textHeight) * 0.5;
		if (subY < 0) subY = 0;
		if (subTxt.x != subX) subTxt.x = subX;
		if (subTxt.y != subY) subTxt.y = subY;
	}

	/** Badge bitmap is only redrawn when its size changes. */
	function redrawBadge(w:Float, h:Float):Void
	{
		var rw:Float = Math.round(w);
		var rh:Float = Math.round(h);
		if (rw == lastSide && rh == lastBadgeH)
			return;
		lastSide = rw;
		lastBadgeH = rh;

		bg.graphics.clear();
		bg.graphics.beginFill(BG_RGB, BG_ALPHA);
		bg.graphics.drawRoundRect(0, 0, rw, rh, BG_CORNER, BG_CORNER);
		bg.graphics.lineStyle(1, BG_LINE_RGB, BG_LINE_A);
		bg.graphics.drawRoundRect(0.5, 0.5, rw - 1, rh - 1, BG_CORNER, BG_CORNER);
		bg.graphics.endFill();
	}

	// ------------------------------------------------------------------
	// system stats
	// ------------------------------------------------------------------

	/**
	 * Haxe GC heap usage, i.e. only objects allocated through Haxe.
	 * This is the SAME counter Codename Engine shows as its primary "MEM"
	 * number (Gc.MEM_INFO_USAGE); it deliberately excludes textures, audio,
	 * native DLLs and everything else the GC does not manage.
	 * Shown next to the OS figure so the two are never confused again.
	 */
	static function gcMemoryBytes():Float
	{
		#if cpp
		try
		{
			return cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_USAGE);
		}
		catch (e:Dynamic) {}
		#end
		return -1;
	}

	/**
	 * "Memory" as the OS sees it (resident set), so the number actually
	 * reflects textures/audio instead of only the Haxe GC heap.
	 */
	static function currentMemoryBytes():Float
	{
		#if linux
		try
		{
			// statm: size resident shared ... (in pages)
			var statm:String = sys.io.File.getContent('/proc/self/statm');
			var pages:Float = Std.parseFloat(statm.split(' ')[1]);
			if (Math.isFinite(pages) && pages > 0)
				return pages * 4096;
		}
		catch (e:Dynamic) {}
		#end

		#if windows
		if (true)
		{
			// Task-manager-equivalent working set: includes native allocations
			// (textures, audio PCM, hxcpp heap) that the Haxe GC knows nothing about.
			var rss:Float = untyped __cpp__("::ncr_rss_bytes()");
			if (rss > 0)
				return rss;
		}
		#end

		var mem:Float = openfl.system.System.totalMemory;
		if (mem < 0) mem += 4294967296; // Int overflow past 2GB
		return mem;
	}

	#if sys
	function readCpuTime():Float
	{
		#if cpp
		return untyped __cpp__("::ncr_cpu_time()");
		#else
		return -1;
		#end
	}

	/** Process-wide CPU time delta over wall time (single-core scale). */
	function sampleCpu():Void
	{
		var now:Float = Sys.time();
		var t:Float = readCpuTime();
		if (t >= 0 && cpuTime >= 0)
		{
			var dt:Float = now - cpuTick;
			var dc:Float = t - cpuTime;
			if (dt > 0 && dc >= 0)
				cpuPct = dc / dt * 100;
		}
		cpuTick = now;
		cpuTime = t;
	}
	#end

	function formatMem(mem:Float):String
	{
		if (mem >= 1024 * 1024 * 1024)
			return Math.round(mem / (1024 * 1024 * 1024) * 100) / 100 + ' GB';
		else if (mem > 1024 * 1024)
			return Math.round(mem / (1024 * 1024)) + ' MB';
		else
			return Math.round(mem / 1024) + ' KB';
	}
}
