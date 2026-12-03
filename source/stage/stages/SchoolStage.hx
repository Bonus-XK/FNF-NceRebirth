package stage.stages;

import objects.BackgroundGirls;
import stage.BaseStage;
import stage.StageContext;
import stage.StageEvent;

/** Week6 校园 —— 像素舞台：bgGirls 跳舞 + BG Freaks Expression 事件。 */
class SchoolStage extends BaseStage
{
	var bgGirls:BackgroundGirls;

	public function new(ctx:StageContext)
	{
		super(ctx);
		isPixelStage = true;
	}

	override public function skipProps():Array<String> return ['weeb/bgFreaks'];

	override public function create():Void
	{
		bgGirls = new BackgroundGirls(-100, 190);
		bgGirls.scrollFactor.set(0.9, 0.9);
		if (songName.toLowerCase() == 'roses') bgGirls.getScared();
		bgGirls.setGraphicSize(Std.int(bgGirls.width * ctx.pixelZoom));
		bgGirls.updateHitbox();
		ctx.add(bgGirls);
	}

	override public function beat():Void
	{
		if (bgGirls != null) bgGirls.dance();
	}

	override public function wantsEvent(name:String):Bool return name == 'BG Freaks Expression';

	override public function onEvent(e:StageEvent):Void
	{
		if (bgGirls != null) bgGirls.swapDanceType();
	}

	override public function resetForRestart():Void
	{
		if (bgGirls != null) bgGirls.resetState();
	}
}
