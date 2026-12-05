package stage.stages;

import flixel.addons.effects.FlxTrail;
import stage.BaseStage;
import stage.StageContext;

/** Week6 邪恶校园 —— 像素舞台：dad 拖尾。背景 props 由 schoolEvil.json 提供。 */
class SchoolEvilStage extends BaseStage
{
	var trail:FlxTrail;

	public function new(ctx:StageContext)
	{
		super(ctx);
		isPixelStage = true;
	}

	override public function createPost():Void
	{
		trail = new FlxTrail(dad, null, 4, 24, 0.3, 0.069);
		ctx.add(trail); // 角色创建后才能建拖尾
	}

	override public function dispose():Void
	{
		if (trail != null) { trail.destroy(); trail = null; }
	}
}
