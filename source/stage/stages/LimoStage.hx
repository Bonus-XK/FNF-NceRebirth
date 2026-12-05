package stage.stages;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import objects.BackgroundDancer;
import stage.BaseStage;
import stage.StageContext;
import stage.StageEvent;

/** Week4 —— 豪华轿车：舞者 + 飞车 + Kill Henchmen 事件。 */
class LimoStage extends BaseStage
{
	var dancers:FlxTypedGroup<BackgroundDancer>;
	var fastCar:FlxSprite;
	var fastCarCanDrive:Bool = true;
	var carTimer:flixel.util.FlxTimer;
	var limo:FlxSprite;

	public function new(ctx:StageContext) super(ctx);

	override public function skipProps():Array<String>
	{
		return ['limo/henchmen', 'limo/limoDrive', 'limo/fastCarLol'];
	}

	override public function create():Void
	{
		dancers = new FlxTypedGroup<BackgroundDancer>();
		ctx.add(dancers);
		for (i in 0...5)
		{
			var d = new BackgroundDancer((300 * i) + 100, 100);
			d.scrollFactor.set(0.4, 0.4);
			dancers.add(d);
		}

		limo = new FlxSprite(-120, 550);
		limo.frames = flixel.graphics.frames.FlxAtlasFrames.fromSparrow(
			'assets/images/stages/limo/limoDrive.png', 'assets/images/stages/limo/limoDrive.xml');
		limo.animation.addByPrefix('drive', 'Limo stage', 24);
		limo.animation.play('drive');

		fastCar = new FlxSprite(-300, 160).loadGraphic('assets/images/stages/limo/fastCarLol.png');
		resetFastCar();
		ctx.add(fastCar);
	}

	override public function createPost():Void
	{
		ctx.add(limo); // z 序：limo 在舞者/角色之上
	}

	override public function beat():Void
	{
		dancers.forEach(function(d:BackgroundDancer) d.dance());
		if (FlxG.random.bool(10) && fastCarCanDrive) fastCarDrive();
	}

	function resetFastCar():Void
	{
		fastCar.x = -12600;
		fastCar.y = FlxG.random.int(140, 250);
		fastCar.velocity.x = 0;
		fastCarCanDrive = true;
	}

	function fastCarDrive():Void
	{
		ctx.playSound('assets/sounds/carPass' + FlxG.random.int(0, 1), 0.7);
		fastCar.velocity.x = (FlxG.random.int(170, 220) / FlxG.elapsed) * 3;
		fastCarCanDrive = false;
		carTimer = new flixel.util.FlxTimer().start(2, function(_) { resetFastCar(); carTimer = null; });
	}

	override public function wantsEvent(name:String):Bool return name == 'Kill Henchmen';

	override public function onEvent(e:StageEvent):Void
	{
		// Kill Henchmen 的完整动画（金属杆扫过 + 血迹粒子 + 加速）依赖 gore 素材，
		// 素材到位后在此实现；当前先做飞车加速的可见反馈。
		if (fastCarCanDrive) fastCarDrive();
	}

	override public function resetForRestart():Void
	{
		resetFastCar();
		if (carTimer != null) { carTimer.cancel(); carTimer = null; }
	}

	override public function dispose():Void
	{
		if (carTimer != null) { carTimer.cancel(); carTimer = null; }
	}
}
