package stage.stages;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.group.FlxGroup.FlxTypedGroup;
import stage.BaseStage;
import stage.StageContext;

/** Week7 坦克场景 —— 多层视差 + 云朵漂移 + 烟雾 + 前景组。
 *  从 Meteoric Tank.hx 移植视觉层；35 秒 stress 过场依赖 NCE 缺失的
 *  CutsceneHandler，本实现跳过（谱面自带镜头事件仍可用）。 */
class TankStage extends BaseStage
{
	var clouds:FlxSprite;
	var watchtower:BGSpriteLike;
	var foreground:FlxTypedGroup<FlxSprite>;

	public function new(ctx:StageContext) super(ctx);

	override public function create():Void
	{
		// 天空（静止）
		var sky = new FlxSprite(-400, -400).loadGraphic('assets/images/tankSky.png');
		sky.scrollFactor.set(0, 0);
		ctx.add(sky);

		// 云朵漂移（每帧位移，超出后回卷）
		clouds = new FlxSprite(FlxG.random.int(-700, -100), FlxG.random.int(-20, 20))
			.loadGraphic('assets/images/tankClouds.png');
		clouds.scrollFactor.set(0.1, 0.1);
		clouds.active = true;
		ctx.add(clouds);

		// 远山 / 建筑 / 废墟
		var mountains = new FlxSprite(-300, -20).loadGraphic('assets/images/tankMountains.png');
		mountains.setGraphicSize(Std.int(mountains.width * 1.2));
		mountains.updateHitbox();
		mountains.scrollFactor.set(0.2, 0.2);
		ctx.add(mountains);

		var buildings = new FlxSprite(-200, 0).loadGraphic('assets/images/tankBuildings.png');
		buildings.setGraphicSize(Std.int(buildings.width * 1.1));
		buildings.updateHitbox();
		buildings.scrollFactor.set(0.3, 0.3);
		ctx.add(buildings);

		var ruins = new FlxSprite(-200, 0).loadGraphic('assets/images/tankRuins.png');
		ruins.setGraphicSize(Std.int(ruins.width * 1.1));
		ruins.updateHitbox();
		ruins.scrollFactor.set(0.35, 0.35);
		ctx.add(ruins);

		// 左右烟雾（动画）
		addAnim('assets/images/smokeLeft.png', 'assets/images/smokeLeft.xml', 'SmokeBlurLeft', -200, -100, 0.4);
		addAnim('assets/images/smokeRight.png', 'assets/images/smokeRight.xml', 'SmokeRight', 1100, -100, 0.4);

		// 瞭望塔（动画）
		watchtower = new BGSpriteLike('assets/images/tankWatchtower.png',
			'assets/images/tankWatchtower.xml', 'watchtower gradient color', 100, 50, 0.5);
		ctx.add(watchtower.sprite);

		// 地面
		var ground = new FlxSprite(-200, -100).loadGraphic('assets/images/tankGround.png');
		ground.scrollFactor.set(0.4, 0.4);
		ctx.add(ground);

		// 前景组（大视差，节拍跳舞）
		foreground = new FlxTypedGroup<FlxSprite>();
		addForeground('tank0', -500, 650, 1.7, 1.5, 'fg');
		addForeground('tank1', -300, 750, 2, 0.2, 'fg');
		addForeground('tank2', 450, 940, 1.5, 1.5, 'foreground');
		addForeground('tank3', 1300, 1200, 3.5, 2.5, 'fg');
		addForeground('tank4', 1300, 900, 1.5, 1.5, 'fg');
		addForeground('tank5', 1620, 700, 1.5, 1.5, 'fg');
		ctx.add(foreground);
	}

	function addAnim(png:String, xml:String, prefix:String, x:Float, y:Float, scroll:Float):Void
	{
		var s = new FlxSprite(x, y);
		s.frames = FlxAtlasFrames.fromSparrow(png, xml);
		s.animation.addByPrefix('idle', prefix, 24, true);
		s.animation.play('idle');
		s.scrollFactor.set(scroll, scroll);
		ctx.add(s);
	}

	function addForeground(name:String, x:Float, y:Float, sx:Float, sy:Float, prefix:String):Void
	{
		var s = new FlxSprite(x, y);
		s.frames = FlxAtlasFrames.fromSparrow('assets/images/' + name + '.png', 'assets/images/' + name + '.xml');
		s.animation.addByPrefix('idle', prefix, 24, true);
		s.animation.play('idle');
		s.scrollFactor.set(sx, sy);
		foreground.add(s);
	}

	override public function update(elapsed:Float):Void
	{
		if (clouds != null)
		{
			clouds.x += elapsed * 10;
			if (clouds.x > FlxG.width) clouds.x = -700;
		}
	}

	override public function beat():Void
	{
		if (watchtower != null) watchtower.sprite.animation.play('idle', true);
		foreground.forEach(function(s:FlxSprite) { if (s.animation.getByName('idle') != null) s.animation.play('idle', true); });
	}
}

/** 小型动画背景包装（仅用于瞭望塔）。 */
class BGSpriteLike
{
	public var sprite:FlxSprite;
	public function new(png:String, xml:String, prefix:String, x:Float, y:Float, scroll:Float)
	{
		sprite = new FlxSprite(x, y);
		sprite.frames = FlxAtlasFrames.fromSparrow(png, xml);
		sprite.animation.addByPrefix('idle', prefix, 24, true);
		sprite.animation.play('idle');
		sprite.scrollFactor.set(scroll, scroll);
	}
}
