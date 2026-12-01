package objects;

import flixel.FlxSprite;
import flixel.math.FlxPoint;

/**
 * One receptor on the strum line.
 *
 * Before this, receptors were bare FlxSprites whose animations PlayState
 * poked by name, plus a per-frame `offset.x -= 13` hack to stop them jumping
 * when the confirm clip (a bigger frame) played. The jump is really just
 * "frames of different sizes are centred on different points", so this class
 * keeps every clip centred on the idle arrow instead, and PlayState only ever
 * has to say press / confirm / release.
 *
 * Directions match noteData: 0 left, 1 down, 2 up, 3 right.
 */
class StrumNote extends FlxSprite
{
	public static inline var IDLE:String = 'static';
	public static inline var PRESSED:String = 'pressed';
	public static inline var CONFIRM:String = 'confirm';

	static var ARROW_PREFIX:Array<String> = ['arrowLEFT', 'arrowDOWN', 'arrowUP', 'arrowRIGHT'];
	static var PRESS_PREFIX:Array<String> = ['left press', 'down press', 'up press', 'right press'];
	static var CONFIRM_PREFIX:Array<String> = ['left confirm', 'down confirm', 'up confirm', 'right confirm'];

	public var direction(default, null):Int;

	/** Source-rect size of the idle frame; other clips are centred against it. */
	var idleFrameWidth:Float = 0;
	var idleFrameHeight:Float = 0;

	public function new(direction:Int, x:Float, y:Float, skin:NoteSkin)
	{
		super(x, y);

		this.direction = direction;
		skin.applyArrows(this);

		if (skin.pixelArt)
		{
			// the pixel sheet is a grid: idle / press / confirm are frame bands
			animation.add(IDLE, [direction]);
			animation.add(PRESSED, [4 + direction, 8 + direction], 12, false);
			animation.add(CONFIRM, [12 + direction, 16 + direction], 24, false);
		}
		else
		{
			animation.addByPrefix(IDLE, ARROW_PREFIX[direction]);
			animation.addByPrefix(PRESSED, PRESS_PREFIX[direction], 24, false);
			animation.addByPrefix(CONFIRM, CONFIRM_PREFIX[direction], 24, false);
		}

		skin.applyScale(this);

		animation.play(IDLE);
		updateHitbox();
		idleFrameWidth = frameWidth;
		idleFrameHeight = frameHeight;

		scrollFactor.set();
	}

	/** Plays a clip and re-centres it on the idle arrow. */
	public function playAnim(name:String, restart:Bool = false):Void
	{
		if (animation.name == name)
		{
			if (!restart)
				return;
		}

		animation.play(name, restart);
		updateHitbox();
		keepCentred();
	}

	/** Key went down: show the pressed (non-glowing) arrow. */
	public function press():Void
	{
		// a confirm is already playing; don't cut it short
		if (animation.name == CONFIRM)
			return;
		playAnim(PRESSED);
	}

	/** Note was hit: flash the confirm clip. */
	public function confirm():Void
	{
		// Meteoric 同款节流：confirm 动画还在播时不重复重播。
		// 同一箭头连打（或 botplay 一帧内批量命中）时，若每次都 playAnim(CONFIRM, true)
		// 会把动画重置到第 0 帧，看起来像同一个箭头反复闪多次。
		if (animation.name == CONFIRM && animation.curAnim != null && !animation.curAnim.finished)
			return;
		playAnim(CONFIRM, true);
	}

	/** Back to the idle arrow. */
	public function release():Void
	{
		playAnim(IDLE);
	}

	/** Drawn centre of the arrow, which is not the same as x + width / 2. */
	public function centre(?point:FlxPoint):FlxPoint
	{
		if (point == null)
			point = FlxPoint.get();
		return point.set(x - offset.x + width * 0.5, y - offset.y + height * 0.5);
	}

	override public function update(elapsed:Float):Void
	{
		super.update(elapsed);

		// The confirm glow is a one-shot flourish; drop back to idle on its own
		// so neither normal play nor botplay has to babysit the animation.
		if (animation.curAnim != null && animation.name == CONFIRM && animation.finished)
			release();
	}

	/**
	 * updateHitbox() recentres each clip on its own source rect, and the confirm
	 * art is a much bigger box than the idle arrow, so without this the receptor
	 * shifts by half the difference and reads as a jump on every hit.
	 *
	 * With the origin at the frame centre, the drawn centre lands at
	 * `x - offset + frameWidth / 2` no matter the scale, so matching it to the
	 * idle arrow is a matter of nudging offset by half the width difference,
	 * scaled.
	 */
	function keepCentred():Void
	{
		offset.x += (frameWidth - idleFrameWidth) * scale.x * 0.5;
		offset.y += (frameHeight - idleFrameHeight) * scale.y * 0.5;
	}
}
