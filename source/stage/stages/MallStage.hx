package stage.stages;

import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;
import stage.BaseStage;
import stage.StageContext;
import stage.StageEvent;

using StringTools;

/** Week5 圣诞商场 —— bopper 跳舞 + Hey 事件。 */
class MallStage extends BaseStage
{
	var upper:FlxSprite;
	var bottom:FlxSprite;
	var santa:FlxSprite;

	public function new(ctx:StageContext) super(ctx);

	override public function skipProps():Array<String>
	{
		return ['christmas/upperBop', 'christmas/bottomBop', 'christmas/santa'];
	}

	override public function create():Void
	{
		// 上排人群站在二楼扶手后：由本类自建（JSON 同款坐标 -240,-55），
		// create() 时尾插在扶梯 prop 之后、角色之前 —— z 序正确且稳定。
		upper = bopper(-240, -55, 'assets/images/christmas/upperBop.png',
			'assets/images/christmas/upperBop.xml', 'Upper Crowd Bob', 0.33, 0.85);
		ctx.add(upper);

		bottom = bopper(-300, 200, 'assets/images/christmas/bottomBop.png',
			'assets/images/christmas/bottomBop.xml', 'Bottom Level Boppers', 0.9, 1);
		bottom.animation.addByPrefix('hey', 'Bottom Level Boppers Hey', 24, false);
		ctx.add(bottom);

		santa = bopper(-840, 150, 'assets/images/christmas/santa.png',
			'assets/images/christmas/santa.xml', 'santa idle in fear', 1, 1);
		ctx.add(santa);
	}

	static function bopper(x:Float, y:Float, png:String, xml:String, prefix:String,
		scroll:Float, scale:Float):FlxSprite
	{
		var s = new FlxSprite(x, y);
		s.frames = FlxAtlasFrames.fromSparrow(png, xml);
		s.animation.addByPrefix('bop', prefix, 24, false);
		s.antialiasing = true;
		s.scrollFactor.set(scroll, scroll);
		s.setGraphicSize(Std.int(s.width * scale));
		s.updateHitbox();
		return s;
	}

	override public function beat():Void everyoneDance();

	function everyoneDance():Void
	{
		if (upper != null) upper.animation.play('bop', true);
		bottom.animation.play('bop', true);
		santa.animation.play('bop', true);
	}

	override public function wantsEvent(name:String):Bool return name == 'Hey!';

	override public function onEvent(e:StageEvent):Void
	{
		var v:String = e.s1.toLowerCase().trim();
		if (v == 'bf' || v == 'boyfriend' || v == '0') return;
		bottom.animation.play('hey', true);
	}
}
