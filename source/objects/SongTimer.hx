package objects;

import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.math.FlxMath;

/**
 * Song time readout for the HUD: `elapsed / total` plus a thin progress bar.
 *
 * Kept as its own widget (same shape as ScoreDisplay) so PlayState only has to
 * add the segments, point them at camHUD, and feed it the clock each frame.
 *
 * The text is only rebuilt when the displayed second actually changes — a menu
 * that sits still should not allocate a string per frame.
 */
class SongTimer
{
	/** Formatted `mm:ss` labels. */
	var timeText:FlxText;
	/** Progress bar: background track + filled portion. */
	var barBG:FlxSprite;
	var barFill:FlxSprite;

	var font:String;
	var size:Int;

	/** Width of the bar in pixels. */
	public var barWidth(default, null):Float = 220;
	/** Bar thickness. */
	public var barHeight(default, null):Float = 4;

	var anchorX:Float;
	var anchorY:Float;

	/** Last rendered whole second + total, so the text is not rebuilt per frame. */
	var _lastShownSec:Int = -1;
	var _lastShownTotal:Int = -1;
	/** Last bar ratio actually applied, to skip redundant scale work. */
	var _lastRatio:Float = -1;

	/** Right-align the text against the bar's right edge (for a top-right widget). */
	var rightAligned:Bool = false;

	/**
	 * @param x            left edge of the widget (or right edge when rightAligned)
	 * @param y            top edge of the widget
	 * @param font         font path (HUD keeps vcr like the rest of the score area)
	 * @param size         text size
	 * @param rightAligned align the mm:ss text to the right edge of the bar
	 */
	public function new(x:Float, y:Float, ?font:String = "assets/fonts/vcr.ttf", size:Int = 18, ?rightAligned:Bool = false)
	{
		this.font = font;
		this.size = size;
		this.rightAligned = rightAligned;
		anchorY = y;
		// When right-aligned, x is the widget's RIGHT edge; the bar spans
		// [x - barWidth, x] and the text hugs that same right edge.
		anchorX = rightAligned ? (x - barWidth) : x;

		timeText = new FlxText(anchorX, y, 0, "00:00 / 00:00", size);
		timeText.setFormat(font, size, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		// flixel 6 maps antialiasing=false to ADVANCED+sharpness400, which turns
		// font hinting OFF -> blurry at this size. true keeps hinting on.
		timeText.antialiasing = true;
		timeText.scrollFactor.set();

		barBG = new FlxSprite(anchorX, y + size + 6).makeGraphic(Std.int(barWidth), Std.int(barHeight), 0x66000000, true);
		barBG.scrollFactor.set();

		barFill = new FlxSprite(anchorX, y + size + 6).makeGraphic(Std.int(barWidth), Std.int(barHeight), 0xFFFFFFFF, true);
		barFill.scrollFactor.set();
		barFill.scale.x = 0.0001;
		barFill.updateHitbox();
	}

	/** Every drawable segment, so the owning state can add them and set cameras. */
	public function getSegments():Array<FlxSprite>
	{
		return [timeText, barBG, barFill];
	}

	/** Horizontal extent (for right-aligning against a screen edge). */
	public function width():Float
	{
		return barWidth;
	}

	public function setBarWidth(w:Float):Void
	{
		if (w <= 0 || w == barWidth) return;
		barWidth = w;
		barBG.setGraphicSize(Std.int(w), Std.int(barHeight));
		barBG.updateHitbox();
		barFill.setGraphicSize(Std.int(w), Std.int(barHeight));
		barFill.updateHitbox();
		_lastRatio = -1; // force the fill to re-apply at the new width
	}

	/**
	 * Feed the song clock.
	 * @param position  elapsed playback time in seconds
	 * @param total     total song length in seconds (0/unknown => hide the bar)
	 */
	public function update(position:Float, total:Float):Void
	{
		if (position < 0) position = 0;

		var elapsedSec:Int = Math.floor(position);
		var totalSec:Int = (total > 0) ? Math.floor(total) : 0;

		// mm:ss is second-resolution, so only touch the text when the second flips.
		if (elapsedSec != _lastShownSec || totalSec != _lastShownTotal)
		{
			_lastShownSec = elapsedSec;
			_lastShownTotal = totalSec;
			timeText.text = format(elapsedSec) + " / " + (totalSec > 0 ? format(totalSec) : "--:--");
			// Auto-width text: right-align by moving x against the widget's right edge
			// (alignment=RIGHT would need a fixed-width box and can wrap).
			if (rightAligned)
				timeText.x = anchorX + barWidth - timeText.width;
		}

		var ratio:Float = (total > 0) ? FlxMath.bound(position / total, 0, 1) : 0;
		if (Math.abs(ratio - _lastRatio) > 0.0005)
		{
			_lastRatio = ratio;
			// A zero scale would make flixel skip drawing entirely; keep a sliver.
			barFill.scale.x = (ratio <= 0.0001) ? 0.0001 : ratio;
			barFill.updateHitbox();
		}
	}

	/** mm:ss for a whole number of seconds. */
	static function format(totalSeconds:Int):String
	{
		if (totalSeconds < 0) totalSeconds = 0;
		var m:Int = Std.int(totalSeconds / 60);
		var s:Int = totalSeconds % 60;
		return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
	}
}
