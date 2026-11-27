package flixel.system.scaleModes;

import core.ClientPrefs;
import flixel.FlxG;

/**
 * 宽屏适配（从 FNF-MeteoricEngine 的 MeteoricScaleMode 移植）：按窗口比例自适应
 * 逻辑分辨率，宽窄两个方向都铺满。
 *
 *   - 窗口比 16:9 更宽（宽屏/超宽屏）：高度锁 720，宽度 = 720 × 窗口比例，
 *     夹取 [1280, 1600]（16:9 ~ 20:9）→ 水平方向多显示内容；
 *   - 窗口比 16:9 更窄（MacBook 内屏/竖屏）：宽度锁 1280，高度 = 1280 ÷ 窗口比例，
 *     夹取 [720, 1440]（最高 2×720）→ 垂直方向多显示内容；
 *   - 比例在区间内 → 精确铺满、无黑边、不变形；
 *   - 超出夹取上限 → 回退等比缩放 + 居中黑边。
 *
 * 以 FlxG.width/height 为锚的 HUD/轨道/菜单布局自动展开。
 * 由 ClientPrefs.wideScreen 控制（默认关闭 = 保持 1:1 的 StageSizeScaleMode）。
 *
 * 注意：必须放在 flixel.system.scaleModes 包内 —— FlxG.width/height 是
 * @:allow(flixel.system.scaleModes) 的只读字段，包外无法在 onMeasure 里写。
 */
class RebirthScaleMode extends BaseScaleMode
{
	public static inline var MIN_WIDTH:Int = 1280;
	public static inline var MAX_WIDTH:Int = 1600;
	public static inline var BASE_HEIGHT:Int = 720;
	public static inline var MAX_HEIGHT:Int = 1440;

	override public function onMeasure(Width:Int, Height:Int):Void
	{
		if (Width <= 0) Width = MIN_WIDTH;
		if (Height <= 0) Height = BASE_HEIGHT;

		var aspect:Float = Width / Height;
		var baseRatio:Float = MIN_WIDTH / BASE_HEIGHT; // 16:9 分界

		var gameW:Float;
		var gameH:Float;
		if (aspect >= baseRatio)
		{
			gameH = BASE_HEIGHT;
			gameW = BASE_HEIGHT * aspect;
			if (gameW < MIN_WIDTH) gameW = MIN_WIDTH;
			else if (gameW > MAX_WIDTH) gameW = MAX_WIDTH;
		}
		else
		{
			gameW = MIN_WIDTH;
			gameH = MIN_WIDTH / aspect;
			if (gameH < BASE_HEIGHT) gameH = BASE_HEIGHT;
			else if (gameH > MAX_HEIGHT) gameH = MAX_HEIGHT;
		}

		// 不要调 super.onMeasure()：BaseScaleMode 会先把 FlxG.width/height 重置回
		// initialWidth/initialHeight（恒定值），动态尺寸即刻失效。
		FlxG.width = Math.round(gameW);
		FlxG.height = Math.round(gameH);

		updateGameSize(Width, Height);
		updateDeviceSize(Width, Height);
		updateScaleOffset();
		updateGamePosition();
	}

	/** 按动态后的游戏比例等比适配窗口：区间内 gameSize == 窗口尺寸（精确铺满）；
	 *  超出夹取区间则居中留黑边，画面始终不变形。 */
	override function updateGameSize(Width:Int, Height:Int):Void
	{
		var gameRatio:Float = FlxG.width / FlxG.height;
		var windowRatio:Float = Width / Height;

		if (windowRatio < gameRatio)
		{
			gameSize.x = Width;
			gameSize.y = Math.floor(Width / gameRatio);
		}
		else
		{
			gameSize.y = Height;
			gameSize.x = Math.floor(Height * gameRatio);
		}
	}

	/**
	 * 舞台缩放系数：宽屏模式下，世界（舞台 + 角色）随逻辑分辨率一起放大，
	 * 让 1280×720 基准构图始终铺满画面，不再出现两侧空挡板。
	 * 关闭宽屏时恒为 1（原行为）。
	 */
	public static function stageFactor():Float
	{
		if (!(FlxG.scaleMode is RebirthScaleMode))
			return 1;
		var fx:Float = FlxG.width / MIN_WIDTH;
		var fy:Float = FlxG.height / BASE_HEIGHT;
		var f:Float = fx > fy ? fx : fy;
		return f > 1 ? f : 1;
	}

	/** 默认（宽屏关闭）用的 1:1 模式：保持原 StageSizeScaleMode 的清晰像素渲染。 */
	static function defaultMode():BaseScaleMode
	{
		return new StageSizeScaleMode();
	}

	/** 按 ClientPrefs.wideScreen 安装/卸载宽屏模式。
	 *  @return FlxG.width 是否因本次切换发生变化（变化时需要重建已打开界面布局）。 */
	public static function apply():Bool
	{
		if (FlxG.game == null) return false; // FlxG 尚未初始化，等 TitleState 后再应用

		// Debug override: NC_WIDE=1 / NC_WIDE=0 forces the mode on/off for a launch
		// without editing the save file (same style as AutoJump's NC_* env vars).
		var want:Bool = ClientPrefs.wideScreen;
		#if sys
		var env = Sys.getEnv('NC_WIDE');
		if (env == '1') want = true;
		else if (env == '0') want = false;
		#end

		var before:Int = FlxG.width;
		if (want)
		{
			if (!(FlxG.scaleMode is RebirthScaleMode))
				FlxG.scaleMode = new RebirthScaleMode();
		}
		else
		{
			if (FlxG.scaleMode is RebirthScaleMode)
				FlxG.scaleMode = defaultMode();
		}
		return FlxG.width != before;
	}
}
