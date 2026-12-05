package stage.stages;

import stage.BaseStage;
import stage.StageContext;

/** Week5 邪恶商场 —— 背景由 StageLoader 加载，此舞台主要托管开场过场。 */
class MallEvilStage extends BaseStage
{
	public function new(ctx:StageContext) super(ctx);

	// props 已由 mallEvil.json 提供，无需额外行为层。
}
