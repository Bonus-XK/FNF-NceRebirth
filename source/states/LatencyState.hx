package states;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import core.ClientPrefs;
import core.Conductor;
import objects.Note;
import objects.NoteSkin;

/**
 * Tap-to-measure input latency calibration.
 *
 * Notes fall on a steady 120 BPM grid; the player taps SPACE on the beat and the
 * state averages how late/early those taps land in *song* time. Pressing ENTER
 * applies the average as a negative correction to Conductor.offset and saves it,
 * so the whole game (judging and arrow timing alike) lines up with what the
 * player actually hears.
 *
 * Replaces the old screen that only let you nudge a number with the arrow keys
 * and never applied it anywhere.
 */
class LatencyState extends FlxState
{
	static inline var CAL_BPM:Int = 120;
	static inline var SAMPLE_COUNT:Int = 12;
	/** How far from a beat a tap still counts as "aimed at that beat". */
	static inline var MATCH_RANGE:Float = 320;

	var noteGrp:FlxTypedGroup<Note>;
	var strumLine:FlxSprite;

	var title:FlxText;
	var stats:FlxText;
	var result:FlxText;
	var hint:FlxText;

	/** How far ahead (ms of scroll) notes are put on screen. */
	var spawnAhead:Float = 1200;

	/** Song time of the first beat; every note sits on this grid. */
	var gridStart:Float = 0;
	var nextNoteTime:Float = 0;

	// taps are stored as (songPosition - strumTime): positive = late
	static var samples:Array<Float> = [];

	override function create()
	{
		// always the smooth arrows here, even if a school song ran last
		Note.skin = NoteSkin.basic;

		Conductor.changeBPM(CAL_BPM);
		Conductor.songPosition = 0;
		gridStart = Conductor.crochet * 2;
		nextNoteTime = gridStart;

		FlxG.sound.playMusic('assets/sounds/soundTest' + TitleState.soundExt);
		FlxG.sound.music.onComplete = function()
		{
			FlxG.resetState();
		};

		strumLine = new FlxSprite(0, FlxG.height * 0.62).makeGraphic(FlxG.width, 4, FlxColor.WHITE);
		add(strumLine);

		noteGrp = new FlxTypedGroup<Note>();
		add(noteGrp);

		title = makeText(0, 40, "INPUT OFFSET CALIBRATION", 40);
		title.screenCenter(X);
		add(title);

		stats = makeText(0, 120, "", 22);
		stats.screenCenter(X);
		add(stats);

		result = makeText(0, FlxG.height - 170, "", 26);
		result.screenCenter(X);
		add(result);

		hint = makeText(0, FlxG.height - 90, "SPACE  tap on the beat     < >  adjust     ENTER  apply & save     ESC  cancel", 16);
		hint.screenCenter(X);
		add(hint);

		refreshText();

		super.create();
	}

	function makeText(x:Float, y:Float, txt:String, size:Int):FlxText
	{
		var t = new FlxText(x, y, 0, txt, size);
		t.setFormat("assets/fonts/vcr.ttf", size, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		t.antialiasing = true; // hinting ON -> crisp
		t.scrollFactor.set();
		return t;
	}

	override function update(elapsed:Float)
	{
		Conductor.advance(elapsed);

		if (Math.abs(Conductor.offset) > 500)
			Conductor.offset = (Conductor.offset > 0) ? 500 : -500;

		// keep ~1.6s of notes queued so the player always sees the next beats
		while (nextNoteTime < Conductor.songPosition + spawnAhead)
		{
			noteGrp.add(new Note(nextNoteTime, FlxG.random.int(0, 3)));
			nextNoteTime += Conductor.crochet;
		}

		noteGrp.forEachAlive(function(note:Note)
		{
			note.scrollTo(strumLine.y, Conductor.songPosition, false);
			note.x = FlxG.width * 0.5 - Note.swagWidth * 1.5 + Note.swagWidth * note.noteData;

			// Recycle by song time, not by pixel position: notes spawn below the
			// screen on purpose (that's where they scroll in from), so a "below the
			// screen" test would kill them the frame they appear.
			if (Conductor.songPosition - note.strumTime > 400)
			{
				note.kill();
				noteGrp.remove(note, true);
				note.destroy();
			}
		});

		if (FlxG.keys.justPressed.SPACE)
			tap();

		if (FlxG.keys.pressed.LEFT)
			Conductor.offset -= FlxG.keys.pressed.SHIFT ? 10 : 1;
		if (FlxG.keys.pressed.RIGHT)
			Conductor.offset += FlxG.keys.pressed.SHIFT ? 10 : 1;

		if (FlxG.keys.justPressed.ENTER)
		{
			applySuggestion();
			ClientPrefs.save();
			ClientPrefs.playSfx('assets/sounds/confirmMenu' + TitleState.soundExt, 0.7);
			exitToOptions();
			return;
		}

		if (FlxG.keys.justPressed.ESCAPE || FlxG.keys.justPressed.BACKSPACE)
		{
			ClientPrefs.playSfx('assets/sounds/cancelMenu' + TitleState.soundExt, 0.7);
			exitToOptions();
			return;
		}

		refreshText();

		super.update(elapsed);
	}

	/** Hand the menu track back and leave the calibration screen. */
	function exitToOptions()
	{
		Conductor.songPosition = 0;
		FlxG.sound.playMusic('assets/music/freakyMenu' + TitleState.soundExt);
		FlxG.switchState(new OptionsMenu());
	}

	function tap()
	{
		// snap to the nearest beat on the grid and measure how far off we were
		var beatIndex:Float = Math.round((Conductor.songPosition - gridStart) / Conductor.crochet);
		var target:Float = gridStart + beatIndex * Conductor.crochet;
		var diff:Float = Conductor.songPosition - target;

		if (Math.abs(diff) > MATCH_RANGE)
			return;

		samples.push(diff);
		while (samples.length > SAMPLE_COUNT)
			samples.shift();

		ClientPrefs.playSfx('assets/sounds/confirmMenu' + TitleState.soundExt, 0.4);
	}

	function average():Float
	{
		if (samples.length == 0)
			return 0;
		var sum:Float = 0;
		for (s in samples)
			sum += s;
		return sum / samples.length;
	}

	/** The offset that would have made the average tap land exactly on the beat. */
	function suggestedOffset():Float
	{
		var v:Float = Conductor.offset - average();
		if (v > 500) v = 500;
		if (v < -500) v = -500;
		return v;
	}

	function applySuggestion()
	{
		if (samples.length >= 3)
			Conductor.offset = Math.round(suggestedOffset());
		samples = [];
	}

	function refreshText()
	{
		var avg:Float = average();
		var last:Float = samples.length > 0 ? samples[samples.length - 1] : 0;

		stats.text = samples.length == 0
			? "Tap SPACE in time with the beat to start measuring"
			: 'samples: ${samples.length}   average: ${Std.int(avg)} ms   last: ${Std.int(last)} ms (${last > 0 ? "late" : "early"})';

		result.text = 'current: ${Std.int(Conductor.offset)} ms      suggested: '
			+ (samples.length >= 3 ? Std.int(suggestedOffset()) + " ms" : "---");
	}
}
