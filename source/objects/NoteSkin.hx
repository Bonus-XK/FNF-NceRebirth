package objects;

import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;
import states.PlayState;

using StringTools;

/**
 * One look for the arrows: which files to read, how big to draw them, and
 * whether the art is pixel art.
 *
 * Before this existed, Note and PlayState each carried their own
 * `if (curStage == 'school')` switch. Adding a stage with different arrows
 * meant editing both and hoping they stayed in agreement. Now the stage maps
 * to exactly one skin here and every consumer (Note, StrumNote, NoteSplash)
 * just asks the skin.
 *
 * Two shipped looks:
 *  - `basic` — the smooth arrows, one Sparrow atlas holding notes, receptors
 *    and hold pieces;
 *  - `pixel` — Week 6: 17x17 arrows plus a separate hold sheet, drawn at an
 *    integer zoom so the pixels stay square.
 *
 * Atlases are parsed once per skin and cached. Notes are created in the
 * hundreds when a chart loads, so parsing the XML per note (what 0.2.7.1 did)
 * is the single most expensive thing on the loading screen.
 */
class NoteSkin
{
	/** Smooth arrows, used by every stage that is not pixel art. */
	public static var basic(default, null):NoteSkin = buildBasic();

	/** Week 6's 17x17 arrows. */
	public static var pixel(default, null):NoteSkin = buildPixel();

	/** Arrow sheet (or the first frame of it). */
	public var arrowImage(default, null):String;
	/** Sparrow XML for the arrow sheet; null means "plain grid of cells". */
	public var arrowXml(default, null):String;
	/** Cell size, only used when arrowXml is null. */
	public var frameWidth(default, null):Int = 0;
	public var frameHeight(default, null):Int = 0;

	/** Sustain art when it does not live in the arrow atlas. */
	public var holdImage(default, null):String;
	public var holdXml(default, null):String;
	public var holdFrameWidth(default, null):Int = 0;
	public var holdFrameHeight(default, null):Int = 0;

	/** Splash atlas, shared by every skin that does not ship its own. */
	public var splashImage(default, null):String;
	public var splashXml(default, null):String;

	/** No filtering, no antialiasing, integer scaling. */
	public var pixelArt(default, null):Bool = false;

	/** Drawn width of one arrow, in pixels. This is what lanes are spaced by. */
	public var arrowWidth(default, null):Float = 0;

	/** Scale splashes by this; they are drawn about 1.5x the receptor. */
	public var splashScale(default, null):Float = 0.7;

	var cachedArrows:FlxAtlasFrames;
	var cachedHolds:FlxAtlasFrames;
	var cachedSplashes:FlxAtlasFrames;

	function new() {}

	/** The skin a stage should use. */
	public static function forStage(stage:String):NoteSkin
	{
		if (stage != null && stage.startsWith('school'))
			return pixel;
		return basic;
	}

	/**
	 * Loads the arrow sheet into a sprite. Frames come out unnamed (grid) for
	 * pixel art and named (atlas) otherwise, which is exactly what the two
	 * animation builders expect.
	 */
	public function applyArrows(spr:FlxSprite):Void
	{
		if (arrowXml == null)
			spr.loadGraphic(arrowImage, true, frameWidth, frameHeight);
		else
			spr.frames = arrowFrames();

		spr.antialiasing = !pixelArt;
	}

	/** Loads the sustain sheet, falling back to the arrow atlas. */
	public function applyHolds(spr:FlxSprite):Void
	{
		if (holdImage != null)
			spr.loadGraphic(holdImage, true, holdFrameWidth, holdFrameHeight);
		else if (holdXml != null)
			spr.frames = holdFrames();
		else
			spr.frames = arrowFrames();

		spr.antialiasing = !pixelArt;
	}

	/** Source width of one arrow frame, before scaling. */
	public function arrowFrameWidth():Float
	{
		if (arrowXml == null)
			return frameWidth;
		return arrowFrames().getByIndex(0).sourceSize.x;
	}

	/** Scale that draws an arrow at exactly `arrowWidth`. */
	public function arrowScale():Float
	{
		return arrowWidth / arrowFrameWidth();
	}

	/**
	 * Applies that scale to a sprite, whatever sheet it is currently showing.
	 * Hold pieces are drawn at the arrow's scale, not stretched to fill a lane.
	 */
	public function applyScale(spr:FlxSprite):Void
	{
		var s:Float = arrowScale();
		spr.scale.set(s, s);
		spr.updateHitbox();
	}

	public function arrowFrames():FlxAtlasFrames
	{
		if (cachedArrows == null)
			cachedArrows = FlxAtlasFrames.fromSparrow(arrowImage, arrowXml);
		return cachedArrows;
	}

	public function holdFrames():FlxAtlasFrames
	{
		if (cachedHolds == null)
		{
			if (holdXml != null)
				cachedHolds = FlxAtlasFrames.fromSparrow(holdImage, holdXml);
			else
				cachedHolds = arrowFrames();
		}
		return cachedHolds;
	}

	public function splashFrames():FlxAtlasFrames
	{
		if (cachedSplashes == null)
			cachedSplashes = FlxAtlasFrames.fromSparrow(splashImage, splashXml);
		return cachedSplashes;
	}

	/**
	 * Drop cached frame collections. flixel destroys cached FlxGraphic objects on
	 * every state switch (FlxG.bitmap.clearCache()), which leaves these static
	 * atlases pointing at freed GPU/texture data. A held NoteSkin cache then
	 * makes the next `new NoteSplash` crash in FlxSprite.set_frames with a null
	 * `frames->frames` array. Called once when a PlayState is created.
	 */
	public function invalidateCache():Void
	{
		cachedArrows = null;
		cachedHolds = null;
		cachedSplashes = null;
	}

	/** Invalidate both shared skins after a state switch destroyed their atlases. */
	public static function invalidateAll():Void
	{
		if (basic != null)
			basic.invalidateCache();
		if (pixel != null)
			pixel.invalidateCache();
	}

	static function buildBasic():NoteSkin
	{
		var skin = new NoteSkin();
		skin.arrowImage = 'assets/images/NOTE_assets.png';
		skin.arrowXml = 'assets/images/NOTE_assets.xml';
		skin.splashImage = 'assets/images/noteSplashes.png';
		skin.splashXml = 'assets/images/noteSplashes.xml';
		// one lane is 160 * 0.7 wide; the arrows fill it exactly
		skin.arrowWidth = 160 * 0.7;
		return skin;
	}

	static function buildPixel():NoteSkin
	{
		var skin = new NoteSkin();
		skin.pixelArt = true;
		skin.arrowImage = 'assets/images/weeb/pixelUI/arrows-pixels.png';
		skin.frameWidth = 17;
		skin.frameHeight = 17;
		skin.holdImage = 'assets/images/weeb/pixelUI/arrowEnds.png';
		skin.holdFrameWidth = 7;
		skin.holdFrameHeight = 6;
		skin.splashImage = 'assets/images/noteSplashes.png';
		skin.splashXml = 'assets/images/noteSplashes.xml';
		// integer zoom -> 102 wide, which keeps the pixels square
		skin.arrowWidth = 17 * PlayState.daPixelZoom;
		return skin;
	}
}
