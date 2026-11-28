package core;

import openfl.display.BitmapData;
import openfl.media.Sound;
import openfl.text.Font;
import openfl.utils.AssetCache;
import flixel.FlxG;
#if lime
import lime.utils.Assets as LimeAssets;
#end

/**
 * 双层资源缓存（移植自 Codename Engine 的 FunkinCache）。
 *
 * openfl 默认缓存永不释放；flixel 的 bitmap 缓存会在场景切换时清掉一部分。
 * 本类把 BitmapData/Font/Sound 分成两层：
 *   - 第一层：当前场景正在用的资源
 *   - 第二层：上一场景的资源（仍可被新场景命中复用）
 * 每次场景切换前把第一层挪到第二层；切换后新场景若再次用到某资源，
 * getXxx() 会把它"晋升"回第一层；切换结束时第二层里没被用到的资源
 * 连同 Lime 底层缓存一起彻底释放。
 *
 * 效果：跨场景复用（角色立绘不必反复解码） + 不用的资源及时释放，
 * 避免 openfl 默认缓存"只增不减"的内存泄漏式增长。
 */
class DualLayerCache extends AssetCache
{
	public static var instance:DualLayerCache;

	/** 上一层场景资源（内部用） */
	@:noCompletion @:dox(hide) public var bitmapData2:Map<String, BitmapData>;
	@:noCompletion @:dox(hide) public var font2:Map<String, Font>;
	@:noCompletion @:dox(hide) public var sound2:Map<String, Sound>;

	public function new()
	{
		super();
		moveToSecondLayer();
		instance = this;
	}

	public static function init():Void
	{
		openfl.utils.Assets.cache = new DualLayerCache();
		FlxG.signals.preStateSwitch.add(function() {
			if (instance != null) instance.clearSecondLayer();
		});
		FlxG.signals.postStateSwitch.add(function() {
			if (instance != null) instance.moveToSecondLayer();
		});
	}

	/** 当前层 -> 上一层，当前层清空 */
	public function moveToSecondLayer():Void
	{
		bitmapData2 = bitmapData;
		font2 = font;
		sound2 = sound;
		bitmapData = [];
		font = [];
		sound = [];
	}

	/** 彻底释放上一层（连同 Lime 底层缓存） */
	public function clearSecondLayer():Void
	{
		for (k => b in bitmapData2) LimeAssets.cache.image.remove(k);
		for (k => f in font2) LimeAssets.cache.font.remove(k);
		for (k => s in sound2) LimeAssets.cache.audio.remove(k);

		bitmapData2 = [];
		font2 = [];
		sound2 = [];
	}

	public override function getBitmapData(id:String):BitmapData
	{
		var s = bitmapData.get(id);
		if (s != null) return s;
		var s2 = bitmapData2.get(id);
		if (s2 != null) {
			bitmapData2.remove(id);
			bitmapData.set(id, s2);
		}
		return s2;
	}

	public override function getFont(id:String):Font
	{
		var s = font.get(id);
		if (s != null) return s;
		var s2 = font2.get(id);
		if (s2 != null) {
			font2.remove(id);
			font.set(id, s2);
		}
		return s2;
	}

	public override function getSound(id:String):Sound
	{
		var s = sound.get(id);
		if (s != null) return s;
		var s2 = sound2.get(id);
		if (s2 != null) {
			sound2.remove(id);
			sound.set(id, s2);
		}
		return s2;
	}

	public override function hasBitmapData(id:String):Bool
	{
		return bitmapData.exists(id) || bitmapData2.exists(id);
	}

	public override function hasFont(id:String):Bool
	{
		return font.exists(id) || font2.exists(id);
	}

	public override function hasSound(id:String):Bool
	{
		return sound.exists(id) || sound2.exists(id);
	}

	public override function removeBitmapData(id:String):Bool
	{
		LimeAssets.cache.image.remove(id);
		return bitmapData.remove(id) || bitmapData2.remove(id);
	}

	public override function removeFont(id:String):Bool
	{
		LimeAssets.cache.font.remove(id);
		return font.remove(id) || font2.remove(id);
	}

	public override function removeSound(id:String):Bool
	{
		LimeAssets.cache.audio.remove(id);
		return sound.remove(id) || sound2.remove(id);
	}
}
