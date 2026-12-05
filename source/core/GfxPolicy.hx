package core;

import flixel.FlxG;
import flixel.graphics.FlxGraphic;
import openfl.display.BitmapData;
import openfl.utils.Assets as OpenFlAssets;

#if sys
import sys.FileSystem;
#end

/**
 * 大纹理显存提交与 CPU 副本释放（移植自 SeiunEngine / FNF-MeteoricEngine 的 GfxPolicy）。
 *
 * 解决的问题：角色图集（数张 2048/4096+ 的 PNG）解码后，openfl 的纹理上传是
 * 惰性的 —— 直到精灵第一次被绘制才 glTexImage2D。后果：进曲头几秒每遇到新
 * 图集都卡一下，且 CPU 侧 RGBA + 显存侧 RGBA 双份常驻（一张 4096² 就是 64MB×2）。
 *
 * 做法（纯 Haxe + openfl 私有 API，不碰 ndll）：
 *   1. create 结束时对本局所有 >= minDimension 的大纹理立即 getTexture(ctx)
 *      —— 上传提前到加载阶段，游玩中不再有新上传（消除卡顿）
 *   2. 上传成功后立刻 disposeImage() 丢掉 CPU 副本 —— 硬件纹理仍挂在
 *      BitmapData 上，渲染结果完全一致，CPU 内存立即少一份
 *   3. 只处理"已上传显存"的图；没上过显存的绝不释放（否则没数据可画）
 *
 * 开关：ClientPrefs.gfxCpuRelease，默认 false —— 完全关闭，零行为变化。
 * 可在 Options 里打开（Mac 上经 Meteoric 验证可用）。
 */
class GfxPolicy
{
	/** 只处理长或宽 >= 此值的纹理 */
	public static var minDimension:Int = 2048;

	/** create 后延迟多久做首次 sweep（ms），给首帧渲染留出上传时间 */
	public static var initialSweepDelayMs:Float = 600;
	public static var sweepIntervalMs:Float = 5000;

	public static var releasedCountTotal:Int = 0;
	public static var releasedBytesTotal:Float = 0;
	public static var releasedBytesLive:Float = 0;
	public static var lastSweepCostMs:Float = 0;
	public static var lastSweepReleased:Int = 0;
	public static var sweepCountTotal:Int = 0;

	static var excludedKeys:Map<String, Bool> = [];
	/** key -> 被释放 CPU 副本的图的来源（context 丢失时可重载） */
	static var cpuReleased:Map<String, {assetId:String, realPath:String, bytes:Float}> = [];

	static var playAccumMs:Float = 0;
	static var nextSweepAtMs:Float = Math.POSITIVE_INFINITY;

	public static function exclude(key:String):Void
	{
		if (key != null) excludedKeys.set(key, true);
	}

	public static function unexclude(key:String):Void
	{
		if (key != null) excludedKeys.remove(key);
	}

	/** 进入 PlayState.create 时调用：重置计时器 */
	public static function onPlayStateCreate(songName:String):Void
	{
		playAccumMs = 0;
		nextSweepAtMs = enabled() ? initialSweepDelayMs : Math.POSITIVE_INFINITY;
	}

	static inline function enabled():Bool
	{
		return ClientPrefs.gfxCpuRelease;
	}

	/** 供 PlayState 判断（GC 压缩等附加动作要不要做） */
	public static inline function enabledInline():Bool
	{
		return enabled();
	}

	/** 每帧调用：按间隔做一次 sweep（处理 create 期间漏掉的图） */
	public static function onPlayUpdate(elapsed:Float):Void
	{
		if (!enabled()) return;
		playAccumMs += elapsed * 1000;
		if (playAccumMs >= nextSweepAtMs)
		{
			nextSweepAtMs = playAccumMs + sweepIntervalMs;
			var freed = sweepCpuReleases();
			if (freed > 0)
				trace('[GfxPolicy] sweep #' + sweepCountTotal + ': reclaimed ' + freed
					+ ' large textures (' + Math.round(releasedBytesLive / 1048576) + ' MB live)');
		}
	}

	/**
	 * 预加载阶段一次性提交：把本局所有大纹理立即推上显存并丢掉 CPU 副本。
	 * 在 PlayState.create 末尾调用。
	 */
	public static function preloadWarm():Void
	{
		if (!enabled()) return;
		var ctx = FlxG.stage != null ? FlxG.stage.context3D : null;
		if (ctx == null) return;

		var t0 = core.MicroTime.stamp();
		var uploaded:Int = 0;

		for (key => g in cachedGraphics())
			uploaded += warmOne(key, g, ctx);

		var freed = sweepCpuReleases();
		trace('[GfxPolicy] preloadWarm: ' + uploaded + ' textures uploaded, ' + freed
			+ ' CPU copies released in ' + Math.round((core.MicroTime.stamp() - t0) * 1000) + ' ms');
	}

	/** 遍历 flixel 图形缓存（@:privateAccess 读 _cache） */
	static function cachedGraphics():Map<String, FlxGraphic>
	{
		@:privateAccess return FlxG.bitmap._cache;
	}

	static function warmOne(key:String, g:FlxGraphic, ctx:Dynamic):Int
	{
		if (key == null || g == null || g.bitmap == null || !g.bitmap.readable) return 0;
		if (excludedKeys.exists(key)) return 0;
		if (g.bitmap.width < minDimension && g.bitmap.height < minDimension) return 0;
		if (hasLiveTexture(g.bitmap)) return 0;
		try
		{
			g.bitmap.getTexture(ctx);
		}
		catch (e:Dynamic)
		{
			return 0;
		}
		return 1;
	}

	public static function sweepCpuReleases():Int
	{
		if (!enabled()) return 0;
		var t0 = core.MicroTime.stamp();

		if (FlxG.stage == null || FlxG.stage.context3D == null)
			return 0;

		lastSweepReleased = 0;

		for (key => g in cachedGraphics())
			if (tryRelease(key, g))
				lastSweepReleased++;

		lastSweepCostMs = (core.MicroTime.stamp() - t0) * 1000;
		sweepCountTotal++;
		return lastSweepReleased;
	}

	/** 释放单张图的 CPU 副本（前提：已上传显存，否则返回 false 不动它） */
	public static function tryRelease(key:String, g:FlxGraphic):Bool
	{
		if (key == null || key.length == 0 || g == null) return false;
		var regKey:String = g.key != null && g.key.length > 0 ? g.key : key;
		if (excludedKeys.exists(key) || excludedKeys.exists(regKey)) return false;
		if (cpuReleased.exists(regKey)) return false;

		var bmp = g.bitmap;
		if (bmp == null || !bmp.readable) return false;
		if (bmp.width < minDimension && bmp.height < minDimension) return false;
		if (!hasLiveTexture(bmp)) return false; // 没上过显存 -> 不能丢 CPU 数据

		var resolved = resolveSource(regKey);
		if (resolved == null) return false;

		var bytes:Float = bmp.width * bmp.height * 4;
		try
		{
			bmp.disposeImage();
		}
		catch (e:Dynamic)
		{
			return false;
		}

		cpuReleased.set(regKey, {assetId: regKey, realPath: resolved, bytes: bytes});
		releasedCountTotal++;
		releasedBytesTotal += bytes;
		releasedBytesLive += bytes;
		return true;
	}

	static function resolveSource(key:String):String
	{
		#if sys
		if (FileSystem.exists(key)) return key;
		var ci = key.indexOf(':');
		if (ci > 0)
		{
			var stripped = key.substr(ci + 1);
			if (stripped.length > 0 && FileSystem.exists(stripped)) return stripped;
		}
		#end

		try
		{
			if (OpenFlAssets.exists(key))
				return key;
		}
		catch (e:Dynamic) {}

		return null;
	}

	public static function hasLiveTexture(bmp:BitmapData):Bool
	{
		return @:privateAccess (bmp.__isValid && bmp.__texture != null);
	}

	static function findGraphicByKey(key:String):FlxGraphic
	{
		var cache = cachedGraphics();
		var g = cache.get(key);
		if (g != null) return g;
		for (candidate in cache)
			if (candidate != null && candidate.key == key) return candidate;
		return null;
	}

	/** 清理已失效的登记（图被销毁 / CPU 副本又回来了） */
	public static function pruneRegistry():Void
	{
		if (Lambda.count(cpuReleased) == 0) return;
		var dead:Array<String> = [];
		for (key => entry in cpuReleased)
		{
			var stale = false;
			var g = findGraphicByKey(key);
			if (g == null)
				stale = true;
			else if (g.bitmap != null && g.bitmap.readable)
				stale = true;

			if (stale)
			{
				releasedBytesLive -= entry.bytes;
				dead.push(key);
			}
		}
		for (k in dead)
			cpuReleased.remove(k);
		if (releasedBytesLive < 0) releasedBytesLive = 0;
	}

	public static function forgetReleased(key:String):Void
	{
		if (key == null) return;
		var entry = cpuReleased.get(key);
		if (entry != null)
		{
			releasedBytesLive -= entry.bytes;
			cpuReleased.remove(key);
			if (releasedBytesLive < 0) releasedBytesLive = 0;
		}
	}
}
