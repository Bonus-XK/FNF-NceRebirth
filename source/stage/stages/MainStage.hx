package stage.stages;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import stage.BaseStage;
import stage.StageContext;
import stage.StageEvent;

/** Week1 —— 主舞台 + Dadbattle Spotlight 事件。 */
class MainStage extends BaseStage
{
	var black:FlxSprite;
	var light:FlxSprite;
	var lightTween:FlxTween;

	public function new(ctx:StageContext) super(ctx);

	override public function create():Void
	{
		// 背景 props 由 StageLoader 从 mainStage.json 加载；这里只建事件用的图层。
		black = new FlxSprite(-800, -400).makeGraphic(FlxG.width * 2, FlxG.height * 2, FlxColor.BLACK);
		black.alpha = 0.25;
		black.visible = false;
		black.scrollFactor.set(0, 0);
		ctx.add(black);

		light = new FlxSprite(400, -400).loadGraphic('assets/images/stage_light.png');
		if (light.width > 0)
		{
			light.setGraphicSize(Std.int(light.width * 1.1));
			light.updateHitbox();
		}
		light.alpha = 0.375;
		light.blend = openfl.display.BlendMode.ADD;
		light.visible = false;
		ctx.add(light);
	}

	override public function wantsEvent(name:String):Bool
	{
		return name == 'Dadbattle Spotlight';
	}

	override public function onEvent(e:StageEvent):Void
	{
		var val:Int = Math.round(e.f1);
		switch (val)
		{
			case 1, 2, 3:
				if (val == 1)
				{
					black.visible = true;
					light.visible = true;
					ctx.defaultCamZoom += 0.12;
				}
				var who = val > 2 ? boyfriend : dad;
				light.alpha = 0;
				if (lightTween != null) lightTween.cancel();
				lightTween = FlxTween.tween(light, {alpha: 0.375}, 0.12);
				light.setPosition(who.getGraphicMidpoint().x - light.width / 2,
					who.y + who.height - light.height + 50);
			default:
				black.visible = false;
				light.visible = false;
				ctx.defaultCamZoom -= 0.12;
		}
	}

	override public function resetForRestart():Void
	{
		black.visible = false;
		light.visible = false;
	}
}
