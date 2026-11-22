package objects;

import flixel.FlxSprite;
import flixel.math.FlxMath;
import flixel.math.FlxRect;
import core.Conductor;
import core.Judgement;

/**
 * One arrow, or one segment of a hold, scrolling toward the strum line.
 *
 * The note owns what used to be smeared across PlayState: where it sits for a
 * given song time, how a hold is stretched over one step, and how much of a
 * hold is hidden once it has reached the line. PlayState only drives judgement
 * and lifetime now.
 *
 * Art comes from `Note.skin`, which PlayState switches per stage, so this class
 * no longer needs to know that Week 6 exists.
 */
class Note extends FlxSprite
{
	/** Distance between lanes. Receptors use the same value. */
	public static var swagWidth:Float = 160 * 0.7;

	public static var PURP_NOTE:Int = 0;
	public static var BLUE_NOTE:Int = 1;
	public static var GREEN_NOTE:Int = 2;
	public static var RED_NOTE:Int = 3;

	/** Skin new notes are built with. PlayState sets this from the stage. */
	public static var skin:NoteSkin = NoteSkin.basic;

	/** Chart scroll multiplier. PlayState sets it when a song loads. */
	public static var speed:Float = 1;

	/** Pixels a note travels per millisecond at speed 1. The scroll constant. */
	public static inline var PIXELS_PER_MS:Float = 0.45;

	public var strumTime:Float = 0;

	public var mustPress:Bool = false;
	public var noteData:Int = 0;
	public var canBeHit:Bool = false;
	public var tooLate:Bool = false;
	public var wasGoodHit:Bool = false;
	/** Set once this note has been booked as a miss, so it can't be counted twice. */
	public var missed:Bool = false;
	public var prevNote:Note;

	public var sustainLength:Float = 0;
	public var isSustainNote:Bool = false;

	public var noteScore:Float = 1;

	/** Lane name per direction: 0 left, 1 down, 2 up, 3 right. */
	static var LANES:Array<String> = ['purple', 'blue', 'green', 'red'];

	/** Hold-cap frame names. The "pruple" typo is in the atlas itself. */
	static var HOLD_END:Array<String> = ['pruple end hold', 'blue hold end', 'green hold end', 'red hold end'];

	/** Source width of the arrow frame; hold pieces are centred against it. */
	var headFrameWidth:Float = 0;

	/** Scratch rect, so clipping a hold does not allocate on every frame. */
	var holdClip:FlxRect;

	/** Lane this note belongs to, always 0-3. */
	var lane:Int = 0;

	public function new(strumTime:Float, noteData:Int, ?prevNote:Note, ?sustainNote:Bool = false)
	{
		super();

		if (prevNote == null)
			prevNote = this;

		this.prevNote = prevNote;
		this.isSustainNote = sustainNote;
		this.strumTime = strumTime;
		this.noteData = noteData;

		lane = noteData % 4;
		if (lane < 0)
			lane += 4;

		// Keeps the vanilla HUD inset, so existing layouts and charts still line up,
		// then shifts into this note's lane.
		x += 50 + swagWidth * lane;
		y -= 2000; // off screen until the first scroll update

		// hold pieces are much narrower than arrows and get centred against this
		headFrameWidth = skin.arrowFrameWidth();

		if (isSustainNote)
		{
			skin.applyHolds(this);
			addHoldAnimations();
			skin.applyScale(this);

			animation.play(LANES[lane] + 'holdend');
			noteScore *= 0.2;
			alpha = 0.6;

			// The segment before this one now has a neighbour, so it stops being
			// the cap and becomes a body piece of exactly one step.
			if (prevNote != this && prevNote.isSustainNote)
				prevNote.becomeHoldBody();
		}
		else
		{
			skin.applyArrows(this);
			skin.applyScale(this);

			if (skin.arrowXml == null)
				animation.add(LANES[lane] + 'Scroll', [4 + lane]); // pixel: second frame band
			else
				animation.addByPrefix(LANES[lane] + 'Scroll', LANES[lane] + '0');

			animation.play(LANES[lane] + 'Scroll');
		}

		// applyScale() measured whatever frame the sheet happened to show first,
		// which is an arrow. A hold cap is 51x64, so the box has to be re-fitted
		// to the frame that is actually playing before anything is centred.
		updateHitbox();
		centreInLane();
	}

	/** Places the note for the current song position. */
	public function scrollTo(lineY:Float, songPosition:Float, downscroll:Bool):Void
	{
		var travelled:Float = (songPosition - strumTime) * PIXELS_PER_MS * speed;
		y = downscroll ? lineY + travelled : lineY - travelled;
	}

	/**
	 * Hides the part of a hold that has already crossed the strum line, so a
	 * held note is eaten by the receptor instead of sliding over it.
	 *
	 * clipRect is measured in frame pixels, so the sprite's scale is undone on
	 * the way in.
	 */
	public function clipSustain(lineY:Float, downscroll:Bool):Void
	{
		if (holdClip == null)
			holdClip = new FlxRect();

		// how far down the frame the line sits
		var strip:Float = (lineY - (y - offset.y)) / scale.y;

		if (downscroll)
			holdClip.set(0, 0, frameWidth, FlxMath.bound(strip, 0, frameHeight));
		else
		{
			var cut:Float = FlxMath.bound(strip, 0, frameHeight);
			holdClip.set(0, cut, frameWidth, frameHeight - cut);
		}

		clipRect = holdClip;
	}

	/** Turns a hold cap into a body piece that spans exactly one step. */
	public function becomeHoldBody():Void
	{
		animation.play(LANES[lane] + 'hold');
		fitToStep();
	}

	/** Stretches this segment to the pixel length of one chart step. */
	public function fitToStep():Void
	{
		scale.y = (Conductor.stepCrochet * PIXELS_PER_MS * speed) / frameHeight;
		updateHitbox();
		centreInLane();
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);

		if (mustPress)
		{
			// Symmetric window: the old code gave 166ms of lateness but only 83ms
			// of earliness, which made early presses feel "ignored". Judgement owns
			// the numbers, and PlayState judges against the live clock instead of
			// relying on this flag (Note.update runs a frame behind).
			var diff:Float = strumTime - Conductor.songPosition;
			canBeHit = Judgement.canHit(diff);
			tooLate = diff < -Judgement.hitWindow;

			if (tooLate && alpha > 0.3)
				alpha = 0.3;
		}
		else
		{
			canBeHit = false;

			if (strumTime <= Conductor.songPosition)
				wasGoodHit = true;
		}
	}

	override public function destroy():Void
	{
		// Frames come from an atlas shared by every note in the song. Letting the
		// base class release the current one would pull pooled rects out from
		// under every other note still on screen.
		@:privateAccess _frame = null;

		if (holdClip != null)
		{
			clipRect = null;
			holdClip.put();
			holdClip = null;
		}

		super.destroy();
	}

	function addHoldAnimations():Void
	{
		if (skin.arrowXml == null)
		{
			// pixel hold sheet: body row, then cap row
			animation.add(LANES[lane] + 'hold', [lane]);
			animation.add(LANES[lane] + 'holdend', [4 + lane]);
		}
		else
		{
			animation.addByPrefix(LANES[lane] + 'hold', LANES[lane] + ' hold piece');
			animation.addByPrefix(LANES[lane] + 'holdend', HOLD_END[lane]);
		}
	}

	/**
	 * Keeps the drawn frame centred in its lane.
	 *
	 * Switching sheets changes the frame's source width (an arrow is ~155px, a
	 * hold piece ~50px) and updateHitbox() centres each frame on its own box, so
	 * without this the hold would hang off to one side of the arrow above it.
	 */
	function centreInLane():Void
	{
		offset.x += (frameWidth - headFrameWidth) * scale.x * 0.5;
	}
}
