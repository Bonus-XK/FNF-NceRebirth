package stage;

/**
 * 扁平谱面事件：谱面 JSON 里 "events": [[ms, "name", v1, v2], ...]。
 * v1/v2 同时保留数值与字符串视图——脚本/谱面常把数字写成字符串，
 * 编译期解析一次，运行时无需再 parse。
 */
class StageEvent
{
	public var time:Float;      // 毫秒
	public var name:String;
	public var f1:Float;
	public var f2:Float;
	public var s1:String;
	public var s2:String;
	public var order:Int;       // 同时间戳保持稳定顺序

	public function new(time:Float, name:String, v1:Dynamic = null, v2:Dynamic = null, order:Int = 0)
	{
		this.time = time;
		this.name = name;
		this.f1 = toFloat(v1);
		this.f2 = toFloat(v2);
		this.s1 = v1 == null ? '' : Std.string(v1);
		this.s2 = v2 == null ? '' : Std.string(v2);
		this.order = order;
	}

	static inline function toFloat(v:Dynamic):Float
	{
		if (v == null) return 0;
		if (Std.isOfType(v, Float) || Std.isOfType(v, Int)) return v;
		return Std.parseFloat(Std.string(v));
	}
}
