package chart;

typedef SwagSection =
{
	var sectionNotes:Array<Dynamic>;
	var lengthInSteps:Int;
	var typeOfSection:Int;
	var mustHitSection:Bool;
	/** Camera focus for this section: true = look at the player, false = the opponent.
	 *  Kept separate from mustHitSection because chart note data already carries
	 *  absolute sides (dir 0-3 player, 4-7 opponent). Optional: old charts fall
	 *  back to mustHitSection. */
	@:optional var cameraOnPlayer:Bool;
	/** Camera target char id: 0 player, 1 opponent, 2 girlfriend, -1 fixed. */
	@:optional var cameraChar:Int;
	/** Camera offset added on top of the target character's focus point. */
	@:optional var cameraOffsetX:Float;
	@:optional var cameraOffsetY:Float;
	/** Camera ease name (FlxEase field, e.g. "quadInOut"); CLASSIC = snap. */
	@:optional var cameraEase:String;
	/** Duration in STEPS for the camera tween. */
	@:optional var cameraDuration:Float;
	var bpm:Int;
	var changeBPM:Bool;
	var altAnim:Bool;
}

class Section
{
	public var sectionNotes:Array<Dynamic> = [];

	public var lengthInSteps:Int = 16;
	public var typeOfSection:Int = 0;
	public var mustHitSection:Bool = true;

	/**
	 *	Copies the first section into the second section!
	 */
	public static var COPYCAT:Int = 0;

	public function new(lengthInSteps:Int = 16)
	{
		this.lengthInSteps = lengthInSteps;
	}
}
