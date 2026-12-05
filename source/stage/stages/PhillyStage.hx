package stage.stages;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.sound.FlxSound;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.group.FlxGroup.FlxTypedGroup;
import core.Conductor;
import core.ClientPrefs;
import stage.BaseStage;
import stage.StageContext;
import stage.StageEvent;
import stage.StageLoader;

/** Week3 —— 费城：火车经过 + Philly Glow 事件。 */
class PhillyStage extends BaseStage
{
	var lights:FlxTypedGroup<FlxSprite>;
	var train:FlxSprite;
	var trainSound:FlxSound;
	var curLight:Int = 0;

	// train state
	var trainMoving:Bool = false;
	var trainFrameTiming:Float = 0;
	var trainCars:Int = 8;
	var trainFinishing:Bool = false;
	var trainCooldown:Int = 0;
	var startedMoving:Bool = false;

	// glow state
	var glowBlack:FlxSprite;
	var glowWindow:FlxSprite;
	var glowActive:Bool = false;
	var glowColors:Array<FlxColor> = [0xFF31A2FD, 0xFF31FD8C, 0xFFFB33F5, 0xFFFD4531, 0xFFFBA633];

	public function new(ctx:StageContext) super(ctx);

	override public function skipProps():Array<String> return ['philly/win', 'philly/train'];

	override public function create():Void
	{
		// 城市灯光：必须用与 city 配套的 philly/win（2119x414），坐标取 JSON 的 lights 项。
		// 旧实现用 philly/win0-4（1729x955，另一套素材），与 Stages/philly/city 不同基准 => 必然错位。
		var lightX:Float = -184, lightY:Float = 155, lightScale:Float = 0.9;
		var sd = StageLoader.lastLoaded;
		if (sd != null && sd.props != null)
		{
			for (pd in sd.props)
			{
				if (pd.assetPath == 'philly/win')
				{
					if (pd.position != null && pd.position.length >= 2) { lightX = pd.position[0]; lightY = pd.position[1]; }
					if (pd.scale != null && pd.scale.length >= 1) lightScale = pd.scale[0];
					break;
				}
			}
		}

		lights = new FlxTypedGroup<FlxSprite>();
		ctx.add(lights);
		for (i in 0...5)
		{
			var light = new FlxSprite(lightX, lightY).loadGraphic('assets/images/stages/philly/win.png');
			light.scrollFactor.set(0.3, 0.3);
			light.scale.set(lightScale, lightScale);
			light.updateHitbox();
			light.visible = false;
			light.antialiasing = true;
			light.color = glowColors[i];
			lights.add(light);
		}
		train = new FlxSprite(2000, 360).loadGraphic('assets/images/stages/philly/train.png');
		ctx.add(train);

		trainSound = new FlxSound().loadEmbedded('assets/sounds/train_passes' + states.TitleState.soundExt);
		FlxG.sound.list.add(trainSound);

		// Glow 遮罩
		glowBlack = new FlxSprite(-FlxG.width / 2, -FlxG.height / 2)
			.makeGraphic(FlxG.width * 2, FlxG.height * 2, FlxColor.BLACK);
		glowBlack.visible = false;
		glowBlack.scrollFactor.set(0, 0);
		ctx.add(glowBlack);
		glowWindow = new FlxSprite(-255).loadGraphic('assets/images/philly/win0.png');
		glowWindow.visible = false;
		glowWindow.scrollFactor.set(0.3, 0.3);
		ctx.add(glowWindow);
	}

	override public function update(elapsed:Float):Void
	{
		if (trainMoving)
		{
			trainFrameTiming += elapsed;
			if (trainFrameTiming >= 1 / 24)
			{
				updateTrainPos();
				trainFrameTiming = 0;
			}
		}
	}

	override public function beat():Void
	{
		if (!trainMoving) trainCooldown++;
		if (curBeat % 4 == 0)
		{
			lights.forEach(function(l:FlxSprite) l.visible = false);
			curLight = FlxG.random.int(0, lights.length - 1);
			lights.members[curLight].visible = true;
		}
		if (curBeat % 8 == 4 && FlxG.random.bool(30) && !trainMoving && trainCooldown > 8)
		{
			trainCooldown = FlxG.random.int(-4, 0);
			trainStart();
		}
	}

	function trainStart():Void
	{
		trainMoving = true;
		if (!trainSound.playing) trainSound.play(true);
	}

	function updateTrainPos():Void
	{
		if (trainSound.time >= 4700)
		{
			startedMoving = true;
			gf.playAnim('hairBlow');
		}
		if (startedMoving)
		{
			train.x -= 400;
			if (train.x < -2000 && !trainFinishing)
			{
				train.x = -1150;
				trainCars--;
				if (trainCars <= 0) trainFinishing = true;
			}
			if (train.x < -3000)
			{
				train.x = 2000;
				trainMoving = false;
				trainFinishing = false;
				startedMoving = false;
				trainCars = 8;
			}
		}
	}

	override public function wantsEvent(name:String):Bool return name == 'Philly Glow';

	override public function onEvent(e:StageEvent):Void
	{
		var id:Int = Math.round(e.f1);
		if (id <= 0)
		{
			glowBlack.visible = glowWindow.visible = glowActive = false;
			return;
		}
		if (id == 1)
		{
			var color:FlxColor = glowColors[FlxG.random.int(0, glowColors.length - 1)];
			if (!glowActive)
			{
				if (ClientPrefs.flashingLights) FlxG.camera.flash(FlxColor.WHITE, 0.15, null, true);
				glowBlack.visible = true;
				glowWindow.visible = true;
				glowWindow.color = color;
				glowActive = true;
			}
			boyfriend.color = dad.color = gf.color = color;
		}
	}

	override public function resetForRestart():Void
	{
		trainMoving = false;
		trainFinishing = false;
		startedMoving = false;
		trainCars = 8;
		train.x = 2000;
		glowBlack.visible = glowWindow.visible = false;
		glowActive = false;
		boyfriend.color = dad.color = gf.color = FlxColor.WHITE;
	}
}
