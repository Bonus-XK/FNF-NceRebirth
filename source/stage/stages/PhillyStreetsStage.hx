package stage.stages;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;
import stage.BaseStage;
import stage.StageContext;

/** Weekend1 街道 —— 滚动天空 + 车流 + 红绿灯状态机。
 *  从 Meteoric PhillyStreets.hx 移植视觉层；RainShader 与 Nene 举刀状态机
 *  依赖 NCE 缺失的 shader / Character 扩展，暂不移植（不阻塞玩法）。 */
class PhillyStreetsStage extends BaseStage
{
	static inline var ADD = openfl.display.BlendMode.ADD;

	var sky:FlxSprite;
	var car1:FlxSprite;
	var car2:FlxSprite;
	var traffic:FlxSprite;
	var lightsStop:Bool = false;
	var lastChange:Int = 0;
	var changeInterval:Int = 8;

	public function new(ctx:StageContext) super(ctx);

	override public function create():Void
	{
		sky = new FlxSprite(-650, -375).loadGraphic('assets/images/phillyStreets/phillySkybox.png');
		sky.scrollFactor.set(0.1, 0.1);
		sky.scale.set(0.65, 0.65);
		ctx.add(sky);

		addStatic('phillySkyline', -545, -273, 0.2);
		addStatic('phillyForegroundCity', 625, 94, 0.3);
		addStatic('phillyConstruction', 1800, 364, 0.7);
		addStatic('phillyHighwayLights', 284, 305, 1);
		addStatic('phillyHighwayLights_lightmap', 284, 305, 1, ADD);
		addStatic('phillyHighway', 139, 209, 1);
		addStatic('phillySmog', -6, 245, 0.8);

		car1 = addCar();
		car2 = addCar();
		car2.flipX = true;

		traffic = new FlxSprite(1840, 608);
		traffic.frames = FlxAtlasFrames.fromSparrow(
			'assets/images/phillyStreets/phillyTraffic.png',
			'assets/images/phillyStreets/phillyTraffic.xml');
		traffic.animation.addByPrefix('green', 'greentored', 24, false);
		traffic.animation.addByPrefix('red', 'redtogreen', 24, false);
		traffic.scrollFactor.set(0.9, 1);
		ctx.add(traffic);

		addStatic('phillyTraffic_lightmap', 1840, 608, 0.9, ADD);
		addStatic('phillyForeground', 88, 317, 1);
	}

	function addStatic(name:String, x:Float, y:Float, scroll:Float, ?blend:openfl.display.BlendMode):Void
	{
		var s = new FlxSprite(x, y).loadGraphic('assets/images/phillyStreets/' + name + '.png');
		s.scrollFactor.set(scroll, 1);
		if (blend != null) { s.blend = blend; s.alpha = 0.6; }
		ctx.add(s);
	}

	function addCar():FlxSprite
	{
		var s = new FlxSprite(1200, 818);
		s.frames = FlxAtlasFrames.fromSparrow(
			'assets/images/phillyStreets/phillyCars.png',
			'assets/images/phillyStreets/phillyCars.xml');
		for (i in 1...5) s.animation.addByPrefix('car' + i, 'car' + i, 24, false);
		s.scrollFactor.set(0.9, 1);
		ctx.add(s);
		return s;
	}

	override public function update(elapsed:Float):Void
	{
		if (sky != null) sky.x -= elapsed * 2;
	}

	override public function beat():Void
	{
		if (curBeat == lastChange + changeInterval) changeLights();
		if (FlxG.random.bool(10)) driveCar(car1);
		if (FlxG.random.bool(10)) driveCar(car2);
	}

	function changeLights():Void
	{
		lastChange = curBeat;
		lightsStop = !lightsStop;
		traffic.animation.play(lightsStop ? 'red' : 'green', true);
		changeInterval = lightsStop ? 20 : 30;
	}

	function driveCar(car:FlxSprite):Void
	{
		if (car == null) return;
		FlxTween.cancelTweensOf(car);
		var v = FlxG.random.int(1, 4);
		car.animation.play('car' + v);
		var duration = FlxG.random.float(1.0, 2.5);
		var dest = car.x + (car.flipX ? -1400 : 1400);
		FlxTween.tween(car, {x: dest}, duration, {ease: FlxEase.cubeOut});
	}

	override public function resetForRestart():Void
	{
		lightsStop = false;
		lastChange = 0;
		changeInterval = 8;
	}
}
