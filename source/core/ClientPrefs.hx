package core;

import flixel.FlxG;

/**
 * Gameplay-feel settings that persist across runs (backed by FlxG.save.data).
 *
 * Kept separate from the Options state so PlayState can read a value without
 * caring where it was configured.
 */
class ClientPrefs
{
	/**
	 * When true, pressing a direction that has no hittable note does nothing
	 * instead of breaking the combo. Every modern engine defaults to this: the
	 * "phantom miss" from a stray tap is the single most complained-about part
	 * of vanilla's judging.
	 */
	public static var ghostTapping:Bool = true;

	/** Read stored values. Safe to call more than once. */
	public static function load():Void
	{
		if (FlxG.save == null || FlxG.save.data == null)
			return;

		if (FlxG.save.data.ghostTapping != null)
			ghostTapping = FlxG.save.data.ghostTapping;
		if (FlxG.save.data.inputOffset != null)
			Conductor.offset = FlxG.save.data.inputOffset;
	}

	/** Write the current values back to disk. */
	public static function save():Void
	{
		if (FlxG.save == null || FlxG.save.data == null)
			return;

		FlxG.save.data.ghostTapping = ghostTapping;
		FlxG.save.data.inputOffset = Conductor.offset;
		FlxG.save.flush();
	}
}
