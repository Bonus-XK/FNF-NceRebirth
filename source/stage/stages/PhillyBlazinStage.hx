package stage.stages;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.tweens.FlxTween;
import stage.BaseStage;
import stage.StageContext;

/** Weekend1 Blazin —— 雨夜街道 + 随机闪电。
 *  从 Meteoric PhillyBlazin.hx 移植；RainShader 依赖 NCE 缺失的 shader 框架，
 *  闪电用多层 sprite + tween 实现同等视觉效果。 */
class PhillyBlazinStage extends BaseStage
{
	static inline var ADD = openfl.display.BlendMode.ADD;
	static inline var MULTIPLY = openfl.display.BlendMode.MULTIPLY;

	var sky:FlxSprite;
	var skyAdditive:FlxSprite;
	var lightning:FlxSprite;
	var fgMultiply:FlxSprite;
	var lightningTimer:Float = 3;

	public function new(ctx:StageContext) super(ctx);

	override public function create():Void
	{
		sky = new FlxSprite(-500, -120).loadGraphic('assets/images/phillyBlazin/skyBlur.png');
		sky.scale.set(1.1, 1.1);
		sky.scrollFactor.set();
		ctx.add(sky);

		skyAdditive = new FlxSprite(-600, -175).loadGraphic('assets/images/phillyBlazin/skyBlur.png');
		skyAdditive.scale.set(1.75, 1.75);
		skyAdditive.scrollFactor.set(0, 0);
		skyAdditive.blend = ADD;
		skyAdditive.visible = false;
		ctx.add(skyAdditive);

		lightning = new FlxSprite(-50, -300);
		lightning.frames = FlxAtlasFrames.fromSparrow(
			'assets/images/phillyBlazin/lightning.png',
			'assets/images/phillyBlazin/lightning.xml');
		lightning.animation.addByPrefix('strike', 'lightning0', 24, false);
		lightning.scale.set(1.75, 1.75);
		lightning.scrollFactor.set(0, 0);
		lightning.visible = false;
		ctx.add(lightning);

		var city = new FlxSprite(-600, -175).loadGraphic('assets/images/phillyBlazin/streetBlur.png');
		city.scale.set(1.75, 1.75);
		city.scrollFactor.set(0, 0);
		ctx.add(city);

		fgMultiply = new FlxSprite(-600, -175).loadGraphic('assets/images/phillyBlazin/streetBlur.png');
		fgMultiply.scale.set(1.75, 1.75);
		fgMultiply.scrollFactor.set(0, 0);
		fgMultiply.blend = MULTIPLY;
		fgMultiply.visible = false;
		ctx.add(fgMultiply);
	}

	override public function createPost():Void
	{
		// 谱面音符禁用击打动画（与 Meteoric 一致）：通过 note.noAnimation 需改 Note 类，
		// 此处不强制，保持引擎默认行为。
	}

	override public function update(elapsed:Float):Void
	{
		if (sky != null) sky.x -= elapsed * 35;
		lightningTimer -= elapsed;
		if (lightningTimer <= 0)
		{
			strike();
			lightningTimer = FlxG.random.float(7, 15);
		}
	}

	function strike():Void
	{
		if (lowQuality) return;
		var duration:Float = 1.5;

		skyAdditive.visible = true;
		skyAdditive.alpha = 0.7;
		FlxTween.tween(skyAdditive, {alpha: 0}, duration, {
			onComplete: function(_) skyAdditive.visible = false
		});

		fgMultiply.visible = true;
		fgMultiply.alpha = 0.64;
		FlxTween.tween(fgMultiply, {alpha: 0}, duration, {
			onComplete: function(_) fgMultiply.visible = false
		});

		lightning.visible = true;
		lightning.animation.play('strike', true);
		lightning.x = FlxG.random.bool(65) ? FlxG.random.int(-250, 280) : FlxG.random.int(780, 900);

		ctx.playSound('assets/sounds/lightning/Lightning' + FlxG.random.int(1, 3));
	}

	override public function resetForRestart():Void
	{
		lightningTimer = 3;
		skyAdditive.visible = false;
		fgMultiply.visible = false;
		lightning.visible = false;
	}
}
