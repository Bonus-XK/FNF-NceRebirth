package stage;

import chart.Song.SwagSong;
import flixel.group.FlxGroup;
import stage.stages.MainStage;
import stage.stages.SpookyStage;
import stage.stages.PhillyStage;
import stage.stages.LimoStage;
import stage.stages.MallStage;
import stage.stages.MallEvilStage;
import stage.stages.SchoolStage;
import stage.stages.SchoolEvilStage;
import stage.stages.TankStage;
import stage.stages.PhillyStreetsStage;
import stage.stages.PhillyBlazinStage;

/**
 * 舞台调度中枢。PlayState 只跟它打交道，不再认识任何具体舞台。
 *
 * 职责：
 *  1. 唯一一处决定「曲子 → 舞台 id」（resolveId）；
 *  2. 用注册表创建舞台实例 + 加载 JSON props；
 *  3. 每帧/每拍/每步调度（内联循环，无闭包、无逐帧分配）；
 *  4. 持有事件总线，统一驱动事件重放。
 *
 * 加新舞台只改这个文件的一行注册 + 新增一个 BaseStage 子类。
 */
class StageManager
{
	public var current:BaseStage = null;
	public var currentId:String = '';
	public var events:StageEventBus = new StageEventBus();
	var ctx:StageContext;

	public function new(ctx:StageContext)
	{
		this.ctx = ctx;
	}

	/**
	 * 曲子 → 舞台 id。谱面 stage 字段优先；缺省按曲名推断（兼容老谱面）。
	 * 这是全引擎唯一一处舞台决策逻辑。
	 */
	public static function resolveId(song:SwagSong):String
	{
		if (song.stage != null && song.stage.length > 0)
			return normalizeId(song.stage);
		return switch (song.song == null ? '' : song.song.toLowerCase().split(' ').join('-'))
		{
			case 'spookeez' | 'south' | 'monster': 'spooky';
			case 'pico' | 'blammed' | 'philly': 'philly';
			case 'milf' | 'satin-panties' | 'high': 'limo';
			case 'cocoa' | 'eggnog': 'mall';
			case 'winter-horrorland': 'mallEvil';
			case 'senpai' | 'roses': 'school';
			case 'thorns': 'schoolEvil';
			case 'ugh' | 'guns' | 'stress': 'tank';
			default: 'stage';
		};
	}

	/** 官方 stage id → 内部 id（谱面用 mainStage/spookyMansion 等官方名）。 */
	static function normalizeId(id:String):String
	{
		if (id == null) return 'stage';
		return switch (id)
		{
			case 'mainStage': 'stage';
			case 'spookyMansion': 'spooky';
			case 'phillyTrain': 'philly';
			case 'limoRide': 'limo';
			case 'mallXmas': 'mall';
			default: id;
		};
	}

	/** 建立舞台：加载 props → create()。角色尚未创建，依赖角色的逻辑放 createPost()。 */
	public function build(id:String):Void
	{
		currentId = id;
		var stage:BaseStage = createStage(id);
		current = stage;

		// JSON props 加载（失败时各舞台自己兜底硬编码）。
		var propsId:String = propsIdFor(id);
		if (propsId != null)
		{
			var skip:Array<String> = stage.skipProps();
			var loaded = StageLoader.load(propsId, ctx.asGroup(), skip);
			stage.onPropsLoaded(StageLoader.lastLoaded);
		}

		stage.create();
		events.subscribe(stage);
	}

	/** 角色创建完成后调用。 */
	public function postCreate():Void
	{
		if (current != null) current.createPost();
	}

	public function start():Void
	{
		events.reset();
		if (current != null) current.start();
	}

	// --- 每帧调度：直接内联，无闭包分配 ---
	public function update(elapsed:Float):Void
	{
		if (current != null) current.update(elapsed);
	}

	/** 推进事件游标（在 update 之后、基于歌曲时钟调用）。 */
	public function tickEvents(songPosition:Float):Void events.tick(songPosition);

	public function beat(beat:Int):Void
	{
		if (current == null) return;
		current.curBeat = beat;
		current.beat();
	}

	public function step(step:Int):Void
	{
		if (current == null) return;
		current.curStep = step;
		current.curSection = Math.floor(step / 16);
		current.step();
	}

	public function section(section:Int):Void
	{
		if (current == null) return;
		current.curSection = section;
		current.section();
	}

	public function resetForRestart():Void
	{
		events.reset();
		if (current != null) current.resetForRestart();
	}

	public function dispose():Void
	{
		if (current != null) current.dispose();
		current = null;
	}

	// --- 注册表：加舞台只改这里 ---
	function createStage(id:String):BaseStage
	{
		return switch (id)
		{
			case 'stage': new MainStage(ctx);
			case 'spooky': new SpookyStage(ctx);
			case 'philly': new PhillyStage(ctx);
			case 'limo': new LimoStage(ctx);
			case 'mall': new MallStage(ctx);
			case 'mallEvil': new MallEvilStage(ctx);
			case 'school': new SchoolStage(ctx);
			case 'schoolEvil': new SchoolEvilStage(ctx);
			case 'tank': new TankStage(ctx);
			case 'phillyStreets': new PhillyStreetsStage(ctx);
			case 'phillyBlazin': new PhillyBlazinStage(ctx);
			default: new MainStage(ctx); // 未知舞台安全兜底
		};
	}

	/** props JSON 的 id（与舞台 id 可能不同）。null = 不加载 props。 */
	public static function propsId(id:String):String
	{
		return propsIdFor(id);
	}

	static function propsIdFor(id:String):String
	{
		return switch (id)
		{
			case 'stage': 'mainStage';
			case 'spooky': 'spookyMansion';
			case 'philly': 'phillyTrain';
			case 'limo': 'limoRide';
			case 'mall': 'mallXmas';
			case 'mallEvil': 'mallEvil';
			case 'school': 'school';
			case 'schoolEvil': 'schoolEvil';
			default: null;
		};
	}
}
