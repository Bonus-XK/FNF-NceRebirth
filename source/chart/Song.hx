package chart;

import chart.Section.SwagSection;
import haxe.Json;
import haxe.format.JsonParser;
import lime.utils.Assets;

using StringTools;

/**
 * Runtime chart structure. Kept as the old section-based layout so PlayState,
 * note judgement and rendering do not need to change.
 *
 * The on-disk format is our own flat, one-file-per-difficulty format:
 *   { "version":1, "song":"Bopeebo", "bpm":100, "speed":1.3,
 *     "notes":[ [time_ms, dir, sustain_steps?], ... ] }
 * See tools/convert-charts.py. Note data comes from FunkinCrew's official
 * v0.8.x charts, so note counts and placement match the new game.
 */
typedef SwagSong =
{
	var song:String;
	var notes:Array<SwagSection>;
	var bpm:Int;
	var needsVoices:Bool;
	var speed:Float;

	var player1:String;
	var player2:String;
	var validScore:Bool;
	/** Stage id from the official metadata (e.g. "mainStage", "school"). */
	@:optional var stage:String;
	/** Girlfriend variant from the official metadata (e.g. "gf-pixel"). */
	@:optional var gfVersion:String;
}

class Song
{
	public var song:String;
	public var notes:Array<SwagSection>;
	public var bpm:Int;
	public var needsVoices:Bool = true;
	public var speed:Float = 1;

	public var player1:String = 'bf';
	public var player2:String = 'dad';

	public function new(song, notes, bpm)
	{
		this.song = song;
		this.notes = notes;
		this.bpm = bpm;
	}

	public static function loadFromJson(jsonInput:String, ?folder:String):SwagSong
	{
		if (folder == null)
			folder = jsonInput;

		// jsonInput is the difficulty file name from Highscore.formatSong(),
		// e.g. "bopeebo-easy", "bopeebo-hard", "bopeebo" (normal).
		var path:String = 'assets/data/' + folder.toLowerCase() + '/' + jsonInput.toLowerCase() + '.json';
		var raw:String = Assets.getText(path).trim();

		// tolerate trailing garbage left by old chart editors
		while (raw.length > 0 && !raw.endsWith("}"))
			raw = raw.substr(0, raw.length - 1);

		var data:Dynamic = Json.parse(raw);

		if (data.version == 1 && data.notes != null)
			return fromFlat(data, folder);

		// legacy section-based chart (kept so old mods still load)
		return parseJSONshit(raw);
	}

	/** Convert our flat note list into the runtime section layout. */
	static function fromFlat(data:Dynamic, folder:String):SwagSong
	{
		var bpm:Int = Std.int(data.bpm != null ? data.bpm : 120);
		var speed:Float = data.speed != null ? data.speed : 1.0;
		var stepCrochet:Float = (60 / bpm) * 1000 / 4;
		var flat:Array<Dynamic> = cast data.notes;

		// Group notes into 16-step sections so camera-focus / gf-animation code
		// that indexes SONG.notes[step/16] keeps working.
		var sectionMap:Map<Int, SwagSection> = new Map();

		// Camera focus per section, from the official chart's FocusCamera events.
		// Entry shape: [sectionIndex, charId, offsetX, offsetY]
		//   charId 0 = player, 1 = opponent, 2 = girlfriend, -1 = fixed position
		var cameraMap:Map<Int, Array<Float>> = new Map();
		var cameraEaseMap:Map<Int, String> = new Map();
		var rawCamera:Array<Dynamic> = data.camera;
		if (rawCamera != null)
			for (c in rawCamera)
			{
				var cv:Array<Dynamic> = c;
				var entry:Array<Float> = [cv.length > 1 ? cv[1] : 0];
				entry.push(cv.length > 2 ? cv[2] : 0);
				entry.push(cv.length > 3 ? cv[3] : 0);
				entry.push(cv.length > 6 ? cv[6] : 0);
				cameraMap.set(Std.int(cv[0]), entry);
				// ease name is kept separately (strings do not fit the Float array)
				if (cv.length > 4 && cv[4] != null)
				{
					var base:String = cv[4];
					var dir:String = cv.length > 5 && cv[5] != null ? cv[5] : '';
					cameraEaseMap.set(Std.int(cv[0]), base == 'CLASSIC' || base == 'INSTANT' || base == 'linear' ? base : base + dir);
				}
			}

		for (n in flat)
		{
			var t:Float = n[0];
			var d:Int = Std.int(n[1]);
			var sus:Float = n.length > 2 && n[2] != null ? n[2] : 0;
			var stepIndex:Int = Math.floor((t / stepCrochet) / 16);
			if (stepIndex < 0) stepIndex = 0;

			var sec:SwagSection = sectionMap.get(stepIndex);
			if (sec == null)
			{
				sec = {
					sectionNotes: [],
					lengthInSteps: 16,
					typeOfSection: 0,
					// mustHitSection stays TRUE: our note data already encodes the
					// side in `dir` (0-3 player, 4-7 opponent), so PlayState's
					// `dir > 3` flip gives the right owner. Camera focus is separate.
					mustHitSection: true,
					cameraChar: cameraMap.exists(stepIndex) ? Std.int(cameraMap.get(stepIndex)[0]) : 0,
					cameraOffsetX: cameraMap.exists(stepIndex) ? cameraMap.get(stepIndex)[1] : 0,
					cameraOffsetY: cameraMap.exists(stepIndex) ? cameraMap.get(stepIndex)[2] : 0,
					cameraOnPlayer: cameraMap.exists(stepIndex) ? (cameraMap.get(stepIndex)[0] == 0) : true,
					bpm: bpm,
					changeBPM: false,
					altAnim: false
				};
				sectionMap.set(stepIndex, sec);
			}

			// mustHitSection=true: d<4 => boyfriend, d>=4 => opponent.
			// PlayState flips mustPress for d>3, so keep d as-is.
			sec.sectionNotes.push([t, d, sus]);
		}

		// rebuild in step order, filling gaps with empty sections
		var ordered:Array<SwagSection> = [];
		var maxStep:Int = 0;
		for (k in sectionMap.keys()) if (k > maxStep) maxStep = k;
		// camera events can extend past the last note section
		for (k in cameraMap.keys()) if (k > maxStep) maxStep = k;

		// carry the previous section's camera focus into empty gaps
		var lastChar:Int = 0;
		var lastOffX:Float = 0;
		var lastOffY:Float = 0;
		var lastEase:String = 'CLASSIC';
		var lastDur:Float = 0;
		for (i in 0...(maxStep + 1))
		{
			var s:SwagSection = sectionMap.get(i);
			if (s == null)
			{
				var entry:Array<Float> = cameraMap.get(i);
				var cid:Int = entry != null ? Std.int(entry[0]) : lastChar;
				var cox:Float = entry != null ? entry[1] : lastOffX;
				var coy:Float = entry != null ? entry[2] : lastOffY;
				s = {
					sectionNotes: [],
					lengthInSteps: 16,
					typeOfSection: 0,
					mustHitSection: true,
					cameraChar: cid,
					cameraOffsetX: cox,
					cameraOffsetY: coy,
					cameraEase: cameraEaseMap.exists(i) ? cameraEaseMap.get(i) : lastEase,
					cameraDuration: entry != null && entry.length > 3 ? entry[3] : 0,
					cameraOnPlayer: cid == 0,
					bpm: bpm,
					changeBPM: false,
					altAnim: false
				};
			}
			lastChar = s.cameraChar != null ? s.cameraChar : lastChar;
			lastOffX = s.cameraOffsetX != null ? s.cameraOffsetX : lastOffX;
			lastOffY = s.cameraOffsetY != null ? s.cameraOffsetY : lastOffY;
			lastEase = s.cameraEase != null ? s.cameraEase : lastEase;
			lastDur = s.cameraDuration != null ? s.cameraDuration : lastDur;
			ordered.push(s);
		}

		var songName:String = data.song != null ? data.song : folder;
		// Characters come from the official song metadata (playData.characters),
		// carried through by tools/convert-charts.py. Without this every song
		// fell back to bf/dad regardless of the week.
		return {
			song: songName,
			notes: ordered,
			bpm: bpm,
			needsVoices: true,
			speed: speed,
			player1: data.player != null ? data.player : 'bf',
			player2: data.opponent != null ? data.opponent : 'dad',
			stage: data.stage != null ? data.stage : null,
			gfVersion: data.girlfriend != null ? data.girlfriend : 'gf',
			validScore: true
		};
	}

	public static function parseJSONshit(rawJson:String):SwagSong
	{
		var swagShit:SwagSong = cast Json.parse(rawJson).song;
		swagShit.validScore = true;
		return swagShit;
	}
}
