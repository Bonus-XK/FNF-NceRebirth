package core;

import chart.Song.SwagSong;
import chart.Song;
import flixel.FlxG;

/**
 * ...
 * @author
 */

typedef BPMChangeEvent =
{
	var stepTime:Int;
	var songTime:Float;
	var bpm:Int;
}

class Conductor
{
	public static var bpm:Int = 100;
	public static var crochet:Float = ((60 / bpm) * 1000); // beats in milliseconds
	public static var stepCrochet:Float = crochet / 4; // steps in milliseconds
	public static var songPosition:Float;
	public static var lastSongPos:Float;

	/**
	 * Input offset in milliseconds, applied when the song clock is read from the
	 * audio hardware (see syncFromAudio()).
	 *
	 * Positive values make every press count as *earlier* than it really is,
	 * so use a positive value if you tend to hit late, negative if you hit
	 * early. Calibration in LatencyState writes this field directly, and
	 * ClientPrefs persists it.
	 */
	public static var offset:Float = 0;

	/**
	 * @deprecated Kept only so old mods that read/write it keep compiling; the
	 * hit window now lives in Judgement and this property proxies into it.
	 */
	public static var safeFrames:Int = 10;

	public static var safeZoneOffset(get, set):Float; // proxies Judgement.hitWindow

	static function get_safeZoneOffset():Float
		return Judgement.hitWindow;

	static function set_safeZoneOffset(value:Float):Float
	{
		Judgement.hitWindow = value;
		return value;
	}

	public static var bpmChangeMap:Array<BPMChangeEvent> = [];

	public function new()
	{
	}

	public static function mapBPMChanges(song:SwagSong)
	{
		bpmChangeMap = [];

		var curBPM:Int = song.bpm;
		var totalSteps:Int = 0;
		var totalPos:Float = 0;
		for (i in 0...song.notes.length)
		{
			if(song.notes[i].changeBPM && song.notes[i].bpm != curBPM)
			{
				curBPM = song.notes[i].bpm;
				var event:BPMChangeEvent = {
					stepTime: totalSteps,
					songTime: totalPos,
					bpm: curBPM
				};
				bpmChangeMap.push(event);
			}

			var deltaSteps:Int = song.notes[i].lengthInSteps;
			totalSteps += deltaSteps;
			totalPos += ((60 / curBPM) * 1000 / 4) * deltaSteps;
		}
		trace("new BPM map BUDDY " + bpmChangeMap);
	}

	public static function changeBPM(newBpm:Int)
	{
		bpm = newBpm;

		crochet = ((60 / bpm) * 1000);
		stepCrochet = crochet / 4;
	}

	/**
	 * Advances the song clock by one frame, then pulls it back towards the audio
	 * hardware clock (plus the input offset).
	 *
	 * Vanilla accumulated `FlxG.elapsed * 1000` and never looked at the audio
	 * clock, so a dropped frame or an alt-tab permanently desynced the song from
	 * the music. Reading the audio clock on its own would work too, but its
	 * resolution is coarse enough to make arrows visibly jitter, hence the hybrid:
	 * advance smoothly, then close the gap with the real playback position.
	 */
	public static function advance(elapsed:Float):Void
	{
		songPosition += elapsed * 1000;

		var music = FlxG.sound.music;
		if (music == null || music.time <= 0)
			return;

		var target:Float = music.time + offset;
		var drift:Float = target - songPosition;

		// A big gap is a genuine desync (seek, resume after a hitch): snap to it.
		// Small ones are closed gradually so nothing pops on screen.
		if (Math.abs(drift) > 120)
			songPosition = target;
		else
			songPosition += drift * 0.25;
	}
}
