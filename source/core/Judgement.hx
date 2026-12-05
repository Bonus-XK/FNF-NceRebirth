package core;

/**
 * Single source of truth for "was that press good?".
 *
 * Vanilla 0.2.7.1 derived every timing number from `Conductor.safeZoneOffset`
 * and got the shape of the window wrong: a note could be hit 166ms late but
 * only 83ms early, while the rating bands were taken as fractions of the same
 * constant. The result was that early presses were almost always rated "shit"
 * or rejected outright.
 *
 * Here the window is defined as an absolute distance from the note and it is
 * symmetric: being 100ms early and being 100ms late get the same judgement.
 *
 *   0 ..... 45 ..... 90 ..... 135 ..... 160
 *   | sick  | good  |   bad   |  shit  |  -> outside this = not hittable
 *
 * Every consumer (Note.canBeHit, PlayState's key handling, ScoreDisplay) reads
 * the values from here, so the hitbox and the ratings can never drift apart.
 */
class Judgement
{
	/** Widest distance (ms) at which a press still counts as a hit. */
	public static var hitWindow:Float = 160;

	/** Inner bands; must stay ordered: sick < good < bad < hitWindow. */
	public static var sickWindow:Float = 45;
	public static var goodWindow:Float = 90;
	public static var badWindow:Float = 135;

	public static inline var SICK:String = "sick";
	public static inline var GOOD:String = "good";
	public static inline var BAD:String = "bad";
	public static inline var SHIT:String = "shit";

	/** Rewards on the vanilla scale, so existing scores stay comparable. */
	public static inline var SCORE_SICK:Int = 350;
	public static inline var SCORE_GOOD:Int = 200;
	public static inline var SCORE_BAD:Int = 100;
	public static inline var SCORE_SHIT:Int = 50;

	/**
	 * Turns a signed timing difference into a rating.
	 * @param diff note.strumTime - Conductor.songPosition (positive = pressed early)
	 */
	public static function rate(diff:Float):String
	{
		var d:Float = Math.abs(diff);
		if (d <= sickWindow) return SICK;
		if (d <= goodWindow) return GOOD;
		if (d <= badWindow) return BAD;
		return SHIT;
	}

	/** True when a press at this distance is allowed to consume the note. */
	public static function canHit(diff:Float):Bool
	{
		return diff <= hitWindow && diff >= -hitWindow;
	}

	public static function score(rating:String):Int
	{
		if (rating == SICK) return SCORE_SICK;
		if (rating == GOOD) return SCORE_GOOD;
		if (rating == BAD) return SCORE_BAD;
		if (rating == SHIT) return SCORE_SHIT;
		return 0;
	}

	/** Accuracy weight of a rating (Psych-style, sums to a 0-1 score). */
	public static function weight(rating:String):Float
	{
		if (rating == SICK) return 1.0;
		if (rating == GOOD) return 0.67;
		if (rating == BAD) return 0.34;
		return 0.0;
	}
}
