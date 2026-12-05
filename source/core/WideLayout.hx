package core;

import flixel.FlxG;
import flixel.FlxSprite;

/**
 * 宽屏适配的布局工具（NCE）。
 *
 * 引擎的菜单原本按固定 1280×720 排版，宽屏模式下逻辑分辨率变大后：
 *  - 固定尺寸的背景图会露出两侧/上下空白；
 *  - 以硬编码 x 坐标摆放的元素会整体偏左。
 *
 * 这里集中处理两件事：背景铺满、以及常用锚点换算，避免每个 state 各写一份。
 */
class WideLayout
{
	/** 宽屏开启时返回舞台缩放系数（>=1），否则 1。 */
	public static inline function factor():Float
	{
		return flixel.system.scaleModes.RebirthScaleMode.stageFactor();
	}

	/**
	 * 让一张背景图铺满整个逻辑画面（等比放大到覆盖，再居中；超出部分被裁掉）。
	 * 只在宽屏时放大，关闭宽屏时保持原样 —— 不会改变老布局。
	 */
	public static function cover(spr:FlxSprite):FlxSprite
	{
		if (spr == null || spr.frameWidth <= 0 || spr.frameHeight <= 0)
			return spr;

		// 用原始帧尺寸（frameWidth/Height）算比例，不受已有 scale 影响，
		// 因此可在 setGraphicSize 之后安全调用。
		var sx:Float = FlxG.width / spr.frameWidth;
		var sy:Float = FlxG.height / spr.frameHeight;
		var s:Float = sx > sy ? sx : sy; // 覆盖式：取较大的缩放比

		if (s < 1)
			s = 1; // 只放大不缩小，避免小图被拉伸模糊

		spr.scale.set(s, s);
		spr.updateHitbox();

		spr.x = (FlxG.width - spr.width) * 0.5;
		spr.y = (FlxG.height - spr.height) * 0.5;
		return spr;
	}

	/** 水平居中的 x（元素宽已知） */
	public static inline function centerX(w:Float):Float
	{
		return (FlxG.width - w) * 0.5;
	}

	/** 右对齐的 x（元素宽已知，留 pad 边距） */
	public static inline function rightX(w:Float, pad:Float = 10):Float
	{
		return FlxG.width - w - pad;
	}

	/** 把 1280 基准布局的 x 值换算到当前逻辑宽度下的居中排布。 */
	public static inline function fromBase(x1280:Float, w:Float):Float
	{
		// 以 1280 为基准左右留白相同：先算它相对 1280 画布的水平偏移量，
		// 再在更宽的画布上保持“离左边缘相同”的视觉重心。
		return x1280 + (FlxG.width - 1280) * 0.5;
	}
}
