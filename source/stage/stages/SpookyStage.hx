package stage.stages;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.tweens.FlxTween;
import core.ClientPrefs;
import stage.BaseStage;
import stage.StageContext;
import stage.StageLoader;

/** Week2 —— 万圣节宅邸：闪电固化为 beat 驱动行为（无需事件）。 */
class SpookyStage extends BaseStage
{
	var bg:FlxSprite;
	var white:FlxSprite;
	var strikeBeat:Int = 0;
	var offset:Int = 8;

	public function new(ctx:StageContext) super(ctx);

	override public function create():Void
	{
		// 记录 StageLoader 加载的动画 prop（含 lightning 动画的那个）。
		for (s in StageLoader.animatedProps)
			if (s.animation.getByName('lightning') != null) { bg = s; break; }
		// StageLoader 把所有 prop 设为 active=false，flixel 不会推进动画；
		// 万圣节背景需要播放闪电动画，必须恢复 active。
		if (bg != null) bg.active = true;

		white = new FlxSprite(-800, -400).makeGraphic(FlxG.width * 2, FlxG.height * 2, 0xFFFFFFFF);
		white.alpha = 0;
		white.blend = openfl.display.BlendMode.ADD;
		white.scrollFactor.set(0, 0);
		ctx.add(white);
	}

	override public function update(elapsed:Float):Void
	{
		// 闪电动画播放完后，切回静态背景
		if (bg != null && bg.animation.curAnim != null && bg.animation.curAnim.name == 'lightning' && bg.animation.curAnim.finished)
			bg.animation.play('idle');
	}

	override public function beat():Void
	{
		if (FlxG.random.bool(10) && curBeat > strikeBeat + offset)
			strike();
	}

	function strike():Void
	{
		ctx.playSound('assets/sounds/thunder_' + FlxG.random.int(1, 2));
		if (bg != null)
		{
			bg.animation.play('lightning');
		}
		strikeBeat = curBeat;
		offset = FlxG.random.int(8, 24);

		boyfriend.playAnim('scared', true);
		gf.playAnim('scared', true);
		if (ClientPrefs.flashingLights)
		{
			white.alpha = 0.4;
			FlxTween.tween(white, {alpha: 0.5}, 0.075);
			FlxTween.tween(white, {alpha: 0}, 0.25, {startDelay: 0.15});
		}
	}

	override public function resetForRestart():Void
	{
		strikeBeat = 0;
		offset = 8;
		white.alpha = 0;
		if (bg != null) bg.animation.play('idle');
	}
}
