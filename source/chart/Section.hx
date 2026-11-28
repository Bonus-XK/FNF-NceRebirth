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
