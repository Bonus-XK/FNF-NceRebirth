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
	/** 舞台事件扁平数组：[[ms, "name", v1, v2], ...]。 */
	@:optional var events:Array<Dynamic>;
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

		// Camera state carries forward until the next FocusCamera event, exactly
		// like the official game (camera starts on the opponent and only moves
		// when an event says so). Sections without events inherit the previous
		// state — hardcoding a default here made the camera snap back to bf one
		// section after every move.
		var lastChar:Int = 1; // official PlayState.create aims the camera at dad
		var lastOffX:Float = 0;
		var lastOffY:Float = 0;
		var lastEase:String = 'CLASSIC';
		var lastDur:Float = 0;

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
				var entry:Array<Float> = cameraMap.get(stepIndex);
				var cid:Int = entry != null ? Std.int(entry[0]) : lastChar;
				var cox:Float = entry != null ? entry[1] : lastOffX;
				var coy:Float = entry != null ? entry[2] : lastOffY;
				var ce:String = cameraEaseMap.exists(stepIndex) ? cameraEaseMap.get(stepIndex) : lastEase;
				var cd:Float = entry != null && entry.length > 3 ? entry[3] : lastDur;
				sec = {
					sectionNotes: [],
					lengthInSteps: 16,
					typeOfSection: 0,
					// mustHitSection stays TRUE: our note data already encodes the
					// side in `dir` (0-3 player, 4-7 opponent), so PlayState's
					// `dir > 3` flip gives the right owner. Camera focus is separate.
					mustHitSection: true,
					cameraChar: cid,
					cameraOffsetX: cox,
					cameraOffsetY: coy,
					cameraEase: ce,
					cameraDuration: cd,
					cameraOnPlayer: cid == 0,
					bpm: bpm,
					changeBPM: false,
					altAnim: false
				};
				lastChar = cid;
				lastOffX = cox;
				lastOffY = coy;
				lastEase = ce;
				lastDur = cd;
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

		// walk every section in index order and apply the carry-forward camera
		// state (starts on the opponent, like the official game's create());
		// existing note sections get their camera fields filled here too, so
		// sections without events inherit the previous event's state.
		var carryChar:Int = 1;
		var carryOffX:Float = 0;
		var carryOffY:Float = 0;
		var carryEase:String = 'CLASSIC';
		var carryDur:Float = 0;
		for (i in 0...(maxStep + 1))
		{
			var s:SwagSection = sectionMap.get(i);
			if (s == null)
			{
				var entry:Array<Float> = cameraMap.get(i);
				var cid:Int = entry != null ? Std.int(entry[0]) : carryChar;
				var cox:Float = entry != null ? entry[1] : carryOffX;
				var coy:Float = entry != null ? entry[2] : carryOffY;
				s = {
					sectionNotes: [],
					lengthInSteps: 16,
					typeOfSection: 0,
					mustHitSection: true,
					cameraChar: cid,
					cameraOffsetX: cox,
					cameraOffsetY: coy,
					cameraEase: cameraEaseMap.exists(i) ? cameraEaseMap.get(i) : carryEase,
					cameraDuration: entry != null && entry.length > 3 ? entry[3] : carryDur,
					cameraOnPlayer: cid == 0,
					bpm: bpm,
					changeBPM: false,
					altAnim: false
				};
			}
			else
			{
				// note section created earlier: fill/override camera fields with the
				// carry-forward state so gaps and note sections stay consistent
				var entry:Array<Float> = cameraMap.get(i);
				s.cameraChar = entry != null ? Std.int(entry[0]) : carryChar;
				s.cameraOffsetX = entry != null ? entry[1] : carryOffX;
				s.cameraOffsetY = entry != null ? entry[2] : carryOffY;
				s.cameraEase = cameraEaseMap.exists(i) ? cameraEaseMap.get(i) : carryEase;
				s.cameraDuration = entry != null && entry.length > 3 ? entry[3] : carryDur;
				s.cameraOnPlayer = s.cameraChar == 0;
			}
			carryChar = s.cameraChar != null ? s.cameraChar : carryChar;
			carryOffX = s.cameraOffsetX != null ? s.cameraOffsetX : carryOffX;
			carryOffY = s.cameraOffsetY != null ? s.cameraOffsetY : carryOffY;
			carryEase = s.cameraEase != null ? s.cameraEase : carryEase;
			carryDur = s.cameraDuration != null ? s.cameraDuration : carryDur;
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
			events: data.events != null ? data.events : [],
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
