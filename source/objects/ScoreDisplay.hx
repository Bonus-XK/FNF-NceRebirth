package objects;

import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import core.Lang;

/**
 * Detailed score HUD: Score / Combo Breaks / Accuracy - Rank.
 *
 * Vanilla FNF only shows "Score:xxx". This widget keeps the same look but
 * splits the line into several FlxText segments so each part can carry its
 * own color (breaks red when present, rank colored by grade).
 */
class ScoreDisplay
{
	// Judgement weights (FNF community accuracy model).
	static inline var W_SICK:Float = 1.0;
	static inline var W_GOOD:Float = 0.7;
	static inline var W_BAD:Float = 0.4;
	static inline var W_SHIT:Float = 0.1;
	static inline var W_MISS:Float = 0.0;

	public var score(default, set):Int = 0;
	public var comboBreaks(default, set):Int = 0;

	var totalNotes:Int = 0;
	var weightSum:Float = 0;

	var font:String;
	var size:Int;

	var segScore:FlxText;
	var segComboLabel:FlxText;
	var segComboValue:FlxText;
	var segAccLabel:FlxText;
	var segAccValue:FlxText;
	var segRankLabel:FlxText;
	var segRankValue:FlxText;

	var segments:Array<FlxText> = [];
	var anchorX:Float;
	var anchorY:Float;
	var rightAlign:Bool = false;

	public function new(x:Float, y:Float, ?font:String = "assets/fonts/vcr.ttf", size:Int = 16, ?rightAligned:Bool = false)
	{
		this.font = font;
		this.size = size;
		anchorX = x;
		anchorY = y;
		rightAlign = rightAligned;

		segScore = makeSeg(Lang.t("hud.score") + "0", FlxColor.WHITE);
		segComboLabel = makeSeg(Lang.t("hud.breaks"), FlxColor.WHITE);
		segComboValue = makeSeg("0", FlxColor.WHITE);
		segAccLabel = makeSeg(Lang.t("hud.accuracy"), FlxColor.WHITE);
		segAccValue = makeSeg("100%", FlxColor.WHITE);
		segRankLabel = makeSeg(Lang.t("hud.rank"), FlxColor.WHITE);
		segRankValue = makeSeg("S", rankColor("S"));

		layout(x, y);
	}

	function makeSeg(text:String, color:Int):FlxText
	{
		var t = new FlxText(0, 0, 0, text, size);
		t.setFormat(font != null ? font : Lang.font(), size, color, LEFT, flixel.text.FlxTextBorderStyle.OUTLINE, flixel.util.FlxColor.BLACK);
		// flixel 6 maps antialiasing=false to ADVANCED+sharpness400, which turns OFF
		// font hinting (OpenFL: autoHint = AA!=ADVANCED || sharpness<400) -> blurry at
		// small sizes. true gives NORMAL+sharpness100, i.e. hinting ON -> crisp pixels.
		t.antialiasing = true;
		t.scrollFactor.set();
		segments.push(t);
		return t;
	}

	/** All text segments, so the owning state can add them / set cameras. */
	public function getSegments():Array<FlxText>
	{
		return segments;
	}

	/** Record a successful hit with its rating id (sick/good/bad/shit). */
	public function registerHit(rating:String):Void
	{
		totalNotes++;
		var w = switch (rating.toLowerCase())
		{
			case 'sick': W_SICK;
			case 'good': W_GOOD;
			case 'bad': W_BAD;
			case 'shit': W_SHIT;
			default: W_SICK;
		};
		weightSum += w;
		render();
	}

	/** Record a miss (combo break). */
	public function registerMiss():Void
	{
		totalNotes++;
		weightSum += W_MISS;
		comboBreaks++;
		render();
	}

	function set_score(v:Int):Int
	{
		var changed = v != score;
		score = v;
		if (changed) render();
		return v;
	}

	function set_comboBreaks(v:Int):Int
	{
		var changed = v != comboBreaks;
		comboBreaks = v;
		if (changed) render();
		return v;
	}

	public function accuracy():Float
	{
		if (totalNotes == 0) return 100;
		return (weightSum / totalNotes) * 100;
	}

	public function rank():String
	{
		var a = accuracy();
		if (a >= 95) return 'S';
		if (a >= 90) return 'A';
		if (a >= 80) return 'B';
		if (a >= 70) return 'C';
		return 'D';
	}

	public static function rankColor(rank:String):Int
	{
		return switch (rank.toUpperCase())
		{
			case 'S': 0xFFF2C14E; // gold
			case 'A': 0xFF66FF33; // green
			case 'B': 0xFF33CCFF; // sky blue
			case 'C': 0xFFFF9933; // orange
			case 'D': 0xFFFF4444; // red
			default: FlxColor.WHITE;
		};
	}

	public function render():Void
	{
		var acc = accuracy();
		var rk = rank();
		var colorBreaks = comboBreaks > 0 ? 0xFFFF4444 : FlxColor.WHITE;
		var accStr = acc >= 100 ? '100%' : (Math.round(acc * 10) / 10) + '%';

		segScore.text = Lang.t("hud.score") + score;
		segComboLabel.text = Lang.t("hud.breaks");
		segComboValue.text = '$comboBreaks';
		segAccLabel.text = Lang.t("hud.accuracy");
		segAccValue.text = accStr;
		segRankLabel.text = Lang.t("hud.rank");
		segRankValue.text = rk;

		segScore.color = FlxColor.WHITE;
		segComboLabel.color = FlxColor.WHITE;
		segComboValue.color = colorBreaks;
		segAccLabel.color = FlxColor.WHITE;
		segAccValue.color = FlxColor.WHITE;
		segRankLabel.color = FlxColor.WHITE;
		segRankValue.color = rankColor(rk);

		layout(anchorX, anchorY);
	}

	/** Set the anchor. When rightAligned, x is the RIGHT edge of the whole line. */
	public function lockAnchor(x:Float, ?y:Float):Void
	{
		anchorX = x;
		if (y != null) anchorY = y;
		layout(anchorX, anchorY);
	}

	function totalWidth():Float
	{
		var w:Float = 0;
		for (s in segments) w += s.width;
		return w;
	}

	function layout(x:Float, y:Float):Void
	{
		// Snap to whole pixels: fractional coordinates push glyphs onto subpixel
		// positions, which reintroduces the blur we just fixed via hinting.
		var cx = rightAlign ? x - totalWidth() : x;
		var ry = Math.round(y);
		for (s in segments)
		{
			s.x = Math.round(cx);
			s.y = ry;
			cx += s.width;
		}
	}
}
