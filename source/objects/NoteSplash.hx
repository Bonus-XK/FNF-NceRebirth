package objects;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.math.FlxMath;

/**
 * The burst that pops on the receptor when a note is hit.
 *
 * The atlas holds two variants per colour — "note splash <colour> 1" and
 * "... 2" — four frames each, so repeats don't look stamped.
 *
 * Splashes are pooled (one per lane, created once by PlayState) and
 * repositioned and replayed per hit, never destroyed:
 *  - parsing the atlas XML on every hit was the hitch players felt on each
 *    keypress, and
 *  - destroying a sprite tears down the FlxFrame it is showing, which belongs
 *    to a shared atlas — that was a segfault waiting to happen.
 *
 * The fade runs in update() instead of a tween so a reused splash can reset
 * itself with two assignments.
 */
class NoteSplash extends FlxSprite
{
	static var COLORS:Array<String> = ['purple', 'blue', 'green', 'red'];

	/** Total seconds the burst stays on screen. */
	static inline var LIFE:Float = 0.3;

	var lifeLeft:Float = 0;

	public function new(skin:NoteSkin)
	{
		super(0, 0);

		frames = skin.splashFrames();

		for (colour in COLORS)
		{
			for (variant in 1...3)
				animation.addByPrefix(colour + variant, 'note splash ' + colour + ' ' + variant, 24, false);
		}

		antialiasing = !skin.pixelArt;
		scale.set(skin.splashScale, skin.splashScale);
		updateHitbox();

		scrollFactor.set();
		visible = false;
		active = false;
	}

	/**
	 * Restarts the burst, centred on the given point.
	 * @param noteData lane that was hit; picks the colour.
	 */
	public function playAt(centreX:Float, centreY:Float, noteData:Int):Void
	{
		var lane:Int = Std.int(Math.abs(noteData)) % COLORS.length;
		animation.play(COLORS[lane] + FlxG.random.int(1, 2), true);

		x = centreX - width * 0.5;
		y = centreY - height * 0.5;

		alpha = 1;
		lifeLeft = LIFE;
		visible = true;
		active = true;
	}

	override public function update(elapsed:Float):Void
	{
		super.update(elapsed);

		if (lifeLeft <= 0)
			return;

		lifeLeft -= elapsed;
		alpha = FlxMath.bound(lifeLeft / LIFE, 0, 1);

		if (lifeLeft <= 0)
		{
			visible = false;
			active = false;
		}
	}

	override public function destroy():Void
	{
		// Same shared-atlas hazard as Note: drop the frame reference before the
		// base class releases it.
		@:privateAccess _frame = null;
		super.destroy();
	}
}
