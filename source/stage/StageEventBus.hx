package stage;

/**
 * 轻量事件总线：一次编译 + 游标推进 + 订阅过滤。
 * 空闲帧零开销（只有一个 `while` 判断），不为每个事件建对象池外的垃圾。
 *
 * 比 Meteoric 的 EventNote 逐帧遍历好在：
 *  - 按时间排序后只需维护一个游标，无需每帧扫描全部事件；
 *  - stage 用 wantsEvent() 声明订阅，总线跳过无订阅者事件；
 *  - 数值/字符串在构造时解析一次，回调里直接读字段。
 */
class StageEventBus
{
	var events:Array<StageEvent> = [];
	var cursor:Int = 0;
	var subscriber:BaseStage = null;

	public function new() {}

	/** 解析扁平事件数组；raw 形如 [[ms, "name", v1, v2], ...]。 */
	public function compile(raw:Array<Dynamic>):Void
	{
		reset();
		if (raw == null) return;
		var i:Int = 0;
		for (e in raw)
		{
			if (e == null || e.length < 2) { i++; continue; }
			var t:Float = Std.parseFloat(Std.string(e[0]));
			if (!Math.isFinite(t)) { i++; continue; }
			events.push(new StageEvent(t, Std.string(e[1]),
				e.length > 2 ? e[2] : null, e.length > 3 ? e[3] : null, i));
			i++;
		}
		// 稳定排序：时间相同按谱面顺序。Array.sort 在 haxe 不保证稳定，显式带 order。
		events.sort(function(a:StageEvent, b:StageEvent):Int
		{
			if (a.time < b.time) return -1;
			if (a.time > b.time) return 1;
			return a.order - b.order;
		});
	}

	/** 注册当前舞台（只订阅一个舞台；如需多舞台可改成数组，当前引擎一次只有一个）。 */
	public function subscribe(stage:BaseStage):Void subscriber = stage;

	/** 重开/回滚：游标归零，事件从头重放。 */
	public function reset():Void cursor = 0;

	/** 推进到 songPosition(毫秒)，派发所有到点的事件。 */
	public function tick(songPosition:Float):Void
	{
		if (subscriber == null) return;
		while (cursor < events.length && events[cursor].time <= songPosition)
		{
			var e:StageEvent = events[cursor++];
			if (subscriber.wantsEvent(e.name))
				subscriber.onEvent(e);
		}
	}

	/** 倒带：把游标移回给定时点之前（歌词/谱面回滚用）。 */
	public function seek(songPosition:Float):Void
	{
		cursor = 0;
		while (cursor < events.length && events[cursor].time < songPosition) cursor++;
	}
}
