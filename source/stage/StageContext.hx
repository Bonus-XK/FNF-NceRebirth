package stage;

import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxObject;
import flixel.group.FlxGroup;
import flixel.math.FlxPoint;
import objects.Character;
import objects.Boyfriend;

/**
 * 舞台与 PlayState 之间的窄接口。PlayState 实现它，舞台只依赖此接口，
 * 因此舞台可独立测试、复用，且不接触 PlayState 的私有状态。
 *
 * 刻意不用 `PlayState.instance` 单例（NCE 没有，也不该有）——显式注入更可控。
 * NCE 也没有 Meteoric 的角色组概念（boyfriend/dad/gf 都是单个 Character），
 * 所以这里只暴露三个角色本体。
 */
interface StageContext
{
	// --- 角色 ---
	var boyfriend(get, never):Boyfriend;
	var dad(get, never):Character;
	var gf(get, never):Character;

	// --- 相机 ---
	var camGame(get, never):FlxCamera;
	var camHUD(get, never):FlxCamera;
	var camFollow(get, never):FlxObject;
	var defaultCamZoom(get, set):Float;

	// --- 场景图操作 ---
	function add(obj:FlxBasic):FlxBasic;
	function remove(obj:FlxBasic, splice:Bool = false):FlxBasic;
	/** 自身作为 FlxGroup 传给 StageLoader.load。 */
	function asGroup():FlxGroup;

	// --- 状态 ---
	var curBeat(get, set):Int;
	var curStep(get, set):Int;
	var songName(get, never):String;
	function storyMode():Bool;
	var lowQuality(get, never):Bool;
	var pixelZoom(get, never):Float;

	// --- 行为 ---
	function playSound(path:String, ?volume:Float):Void;
	function requestStartCountdown():Void;
	function focusOn(point:FlxPoint):Void;
	function moveCamera(isDad:Bool):Void;
}
