package stage;

import flixel.FlxBasic;
import flixel.FlxSprite;
import flixel.math.FlxPoint;
import objects.Character;
import objects.Boyfriend;

/**
 * 所有舞台的基类。
 *
 * 设计要点：
 *  - 生命周期方法全部空实现，子类按需 override（不用接口强制实现一堆空方法）。
 *  - 只注入一个 StageContext，不碰 PlayState 私有字段，不用全局单例。
 *  - 事件走 wantsEvent/onEvent 订阅制：未订阅的事件总线直接跳过（零开销）。
 *  - 不继承 FlxBasic（舞台不是可绘制对象，只是行为容器），避免被误加入场景图。
 */
class BaseStage
{
	public var ctx:StageContext;

	/** 供 HUD 判断像素判定图风格，取代 `curStage.startsWith('school')`。 */
	public var isPixelStage:Bool = false;

	/** 由 StageManager 在每次节拍派发前同步。 */
	public var curBeat:Int = 0;
	public var curStep:Int = 0;
	public var curSection:Int = 0;

	public function new(ctx:StageContext)
	{
		this.ctx = ctx;
	}

	// --- 生命周期 ---
	public function create():Void {}
	/** 角色创建/JSON props 加载之后调用，适合依赖角色的图层 z 序调整。 */
	public function createPost():Void {}
	/** 歌曲开始（倒计时结束）时调用。 */
	public function start():Void {}
	public function update(elapsed:Float):Void {}
	public function beat():Void {}
	public function step():Void {}
	public function section():Void {}
	/** 快速重开时复位舞台侧状态（不重建实例）。 */
	public function resetForRestart():Void {}
	public function dispose():Void {}

	// --- 事件 ---
	/** 本舞台关心的事件名；返回 false 的事件不会派发到 onEvent。 */
	public function wantsEvent(name:String):Bool return false;
	public function onEvent(e:StageEvent):Void {}

	// --- props ---
	/** 告诉 StageLoader 跳过哪些由本类自行管理的 prop（assetPath 列表）。 */
	public function skipProps():Array<String> return [];
	/** JSON props 加载完的回调（可读取 StageLoader.animatedProps 等）。 */
	public function onPropsLoaded(data:StageData):Void {}

	// --- 便捷代理 ---
	inline function get_boyfriend():Boyfriend return ctx.boyfriend;
	inline function get_dad():Character return ctx.dad;
	inline function get_gf():Character return ctx.gf;
	inline function get_lowQuality():Bool return ctx.lowQuality;
	inline function get_songName():String return ctx.songName;

	var boyfriend(get, never):Boyfriend;
	var dad(get, never):Character;
	var gf(get, never):Character;
	var lowQuality(get, never):Bool;
	var songName(get, never):String;

	/** z 序：插到角色之前。PlayState 的 add 是尾插，这里用 remove+add 重建顺序代价高，
	 *  所以只在 createPost 里由具体舞台调用 ctx.add 控制先后；此助手留给需要重排的场景。 */
	function addBehind(obj:FlxBasic, target:Character):Void
	{
		// 无角色组概念：默认直接 add，具体舞台在 createPost 里按顺序 add 即可覆盖。
		ctx.add(obj);
	}

	function sound(path:String, ?volume:Float):Void ctx.playSound(path, volume);
	function focus(point:FlxPoint):Void ctx.focusOn(point);
}
