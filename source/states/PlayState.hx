package states;

import chart.Section.SwagSection;
import chart.Song.SwagSong;
import shaders.WiggleEffect.WiggleEffectType;
import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.FlxG;
import flixel.FlxGame;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.FlxSubState;
import flixel.addons.display.FlxGridOverlay;
import flixel.addons.effects.FlxTrail;
import flixel.addons.effects.FlxTrailArea;
import flixel.addons.effects.chainable.FlxEffectSprite;
import flixel.addons.effects.chainable.FlxWaveEffect;
import flixel.addons.transition.FlxTransitionableState;
import flixel.graphics.atlas.FlxAtlas;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.math.FlxMath;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import flixel.sound.FlxSound;
import flixel.system.scaleModes.RebirthScaleMode;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.ui.FlxBar;
import flixel.util.FlxCollision;
import flixel.util.FlxColor;
import flixel.util.FlxSort;
import flixel.util.FlxStringUtil;
import flixel.util.FlxTimer;
import haxe.Json;
import lime.utils.Assets;
import openfl.display.BlendMode;
import openfl.display.StageQuality;
import openfl.filters.ShaderFilter;
import debug.AnimationDebug;
import objects.BackgroundDancer;
import objects.BackgroundGirls;
import objects.Boyfriend;
import objects.Character;
import core.Conductor;
import core.CoolUtil;
import core.ClientPrefs;
import core.Judgement;
import objects.DialogueBox;
import objects.HealthIcon;
import core.Highscore;
import net.NGio;
import objects.Note;
import objects.NoteSkin;
import objects.NoteSplash;
import objects.StrumNote;
import script.ScriptManager;
import objects.ScoreDisplay;
import chart.Section;
import chart.Song;
import shaders.WiggleEffect;

using StringTools;

class PlayState extends MusicBeatState
{
	public static var curStage:String = '';
	public static var SONG:SwagSong;
	public static var isStoryMode:Bool = false;
	public static var storyWeek:Int = 0;
	public static var storyPlaylist:Array<String> = [];
	public static var storyDifficulty:Int = 1;

	// --- per-frame allocation avoidance (GC pressure at uncapped framerates) ---
	/** Scratch point for the camera-follow midpoint checks; never put() back. */
	static var _camMidpoint:FlxPoint = FlxPoint.get();

	/** Cached `SONG.song.toLowerCase()`; recomputed only when SONG.song changes. */
	var songLower:String = null;
	/** Cached exact-case `SONG.song == 'Tutorial'` (the opponent-sing gate). */
	var songIsTutorial:Bool = false;

	var halloweenLevel:Bool = false;

	private var vocals:FlxSound;

	private var dad:Character;
	private var gf:Character;
	private var boyfriend:Boyfriend;

	private var notes:FlxTypedGroup<Note>;
	private var unspawnNotes:Array<Note> = [];

	private var strumLine:FlxSprite;

	/** "BOTPLAY" badge over the health bar when automatic play is on. */
	private var botplayTxt:FlxText;

	/** Song scripts (script.hx / script.lua in the song folder). */
	public var scripts:ScriptManager;

	private var camFollow:FlxObject;

	private static var prevCamFollow:FlxObject;

	private var strumLineNotes:FlxTypedGroup<StrumNote>;
	private var playerStrums:FlxTypedGroup<StrumNote>;

	private var camZooming:Bool = false;
	private var curSong:String = "";

	private var gfSpeed:Int = 1;
	private var health:Float = 1;
	private var combo:Int = 0;

	private var healthBarBG:FlxSprite;
	private var healthBar:FlxBar;

	private var generatedMusic:Bool = false;
	private var startingSong:Bool = false;

	private var iconP1:HealthIcon;
	private var iconP2:HealthIcon;
	private var camHUD:FlxCamera;
	private var camGame:FlxCamera;

	var dialogue:Array<String> = ['blah blah blah', 'coolswag'];

	var halloweenBG:FlxSprite;
	var isHalloween:Bool = false;

	var phillyCityLights:FlxTypedGroup<FlxSprite>;
	var phillyTrain:FlxSprite;
	var trainSound:FlxSound;

	var limo:FlxSprite;
	var grpLimoDancers:FlxTypedGroup<BackgroundDancer>;
	var fastCar:FlxSprite;

	var upperBoppers:FlxSprite;
	var bottomBoppers:FlxSprite;
	var santa:FlxSprite;

	var bgGirls:BackgroundGirls;
	var wiggleShit:WiggleEffect = new WiggleEffect();

	var talking:Bool = true;
	var songScore:Int = 0;
	var scoreDisplay:ScoreDisplay;
	/** 曲目时间显示（当前/总时长 + 进度条），左上角。 */
	var songTimer:objects.SongTimer;
	/** 歌曲总时长（秒）。0 = 还没拿到（流式音乐的 length 可能要几帧后才可用）。 */
	var songLengthSec:Float = 0;

	public static var campaignScore:Int = 0;

	var defaultCamZoom:Float = 1.05;

	// 宽屏适配：舞台/角色随逻辑分辨率一起放大的系数（非宽屏恒为 1）。
	// 每个 stage 的 defaultCamZoom 在 buildStage*() 里设定，读取时统一乘上本系数，
	// 让 1280×720 基准构图始终铺满画面，不会两侧留空挡板。
	var stageZoomFactor:Float = 1;
	inline function gameZoom():Float { return defaultCamZoom * stageZoomFactor; }

	// how big to stretch the pixel art assets
	public static var daPixelZoom:Float = 6;

	var inCutscene:Bool = false;

	/**
	 * Song time a press is judged against.
	 *
	 * Input is polled once per frame, but the clock has already advanced by a whole
	 * frame by the time keyShit() runs, so naive judging treats every press as
	 * ~16ms later than it really was. Subtracting half a frame centres that
	 * quantisation error instead of biasing everything towards "late".
	 */
	var hitTime:Float = 0;

	override public function create()
	{
		// 大纹理显存预提交 + CPU 副本释放（SeiunEngine/Meteoric GfxPolicy 移植）
		core.GfxPolicy.onPlayStateCreate(SONG != null && SONG.song != null ? SONG.song : 'unknown');

		// var gameCam:FlxCamera = FlxG.camera;
		camGame = new FlxCamera();
		camHUD = new FlxCamera();
		camHUD.bgColor.alpha = 0;

		FlxG.cameras.reset(camGame);
		FlxG.cameras.add(camHUD);

		// flixel 6: defaultCameras is private; FlxG.cameras.reset() above already
		// made camGame the default camera, so keep parity with the old explicit set.
		@:privateAccess FlxCamera._defaultCameras = [camGame];

		persistentUpdate = true;
		persistentDraw = true;

		if (SONG == null)
			SONG = Song.loadFromJson('tutorial');

		ClientPrefs.load();

		Conductor.mapBPMChanges(SONG);
		Conductor.changeBPM(SONG.bpm);

		switch (SONG.song.toLowerCase())
		{
			case 'tutorial':
				dialogue = ["Hey you're pretty cute.", 'Use the arrow keys to keep up \nwith me singing.'];
			case 'bopeebo':
				dialogue = [
					'HEY!',
					"You think you can just sing\nwith my daughter like that?",
					"If you want to date her...",
					"You're going to have to go \nthrough ME first!"
				];
			case 'fresh':
				dialogue = ["Not too shabby boy.", ""];
			case 'dadbattle':
				dialogue = [
					"gah you think you're hot stuff?",
					"If you can beat me here...",
					"Only then I will even CONSIDER letting you\ndate my daughter!"
				];
			case 'senpai':
				dialogue = CoolUtil.coolTextFile('assets/data/senpai/senpaiDialogue.txt');
			case 'roses':
				dialogue = CoolUtil.coolTextFile('assets/data/roses/rosesDialogue.txt');
			case 'thorns':
				dialogue = CoolUtil.coolTextFile('assets/data/thorns/thornsDialogue.txt');
		}

		// ---- stage scenery ----
		// The chart's official stage id (FunkinCrew metadata) decides which stage
		// to build; the song-name chain below is only a fallback for charts that
		// predate the stage field.
		switch (SONG.stage)
		{
			case 'spookyMansion': buildStageSpooky();
			case 'phillyTrain': buildStagePhilly();
			case 'limoRide': buildStageLimo();
			case 'mallXmas': buildStageMall();
			case 'mallEvil': buildStageMallEvil();
			case 'school': buildStageSchool();
			case 'schoolEvil': buildStageSchoolEvil();
			case 'mainStage': buildStageStage();
			default:
			{
				var s:String = SONG.song.toLowerCase();
				if (s == 'spookeez' || s == 'monster' || s == 'south')
					buildStageSpooky();
				else if (s == 'pico' || s == 'blammed' || s == 'philly')
					buildStagePhilly();
				else if (s == 'milf' || s == 'satin-panties' || s == 'high')
					buildStageLimo();
				else if (s == 'cocoa' || s == 'eggnog')
					buildStageMall();
				else if (s == 'winter-horrorland')
					buildStageMallEvil();
				else if (s == 'senpai' || s == 'roses')
					buildStageSchool();
				else if (s == 'thorns')
					buildStageSchoolEvil();
				else
					buildStageStage();
			}
		}

		// Girlfriend variant: the chart metadata from the official song data wins;
		// fall back to the per-stage default only when the chart has none.
		var gfVersion:String = SONG.gfVersion != null && SONG.gfVersion.length > 0 ? SONG.gfVersion : 'gf';

		if (SONG.gfVersion == null || SONG.gfVersion.length == 0)
		{
			switch (curStage)
			{
				case 'limo':
					gfVersion = 'gf-car';
				case 'mall' | 'mallEvil':
					gfVersion = 'gf-christmas';
				case 'school' | 'schoolEvil':
					gfVersion = 'gf-pixel';
			}
		}

		// Character positions come from the stage data (FunkinCrew stage JSON)
		// when available, so the layout matches the new stages; otherwise keep
		// this engine's original offsets.
		var stageData = stage.StageLoader.lastLoaded;
		var bfPos:Array<Float> = stage.StageLoader.charPos(stageData, 'bf');
		var dadPos:Array<Float> = stage.StageLoader.charPos(stageData, 'dad');
		var gfPos:Array<Float> = stage.StageLoader.charPos(stageData, 'gf');

		// Official stage data stores the character's FEET position; this engine
		// places sprites by their top-left corner, so subtract half the width
		// and the full height once the sprite has its frame size.
		var useStagePos:Bool = stageData != null;

		gf = new Character(400, 130, gfVersion);
		gf.scrollFactor.set(0.95, 0.95);

		dad = new Character(100, 100, SONG.player2);

		if (useStagePos && gfPos.length >= 2)
			placeAtFeet(gf, gfPos);

		if (useStagePos && dadPos.length >= 2)
			placeAtFeet(dad, dadPos);

		var camPos:FlxPoint = new FlxPoint(dad.getGraphicMidpoint().x, dad.getGraphicMidpoint().y);

		// Only the character-swap special cases remain; every per-stage manual
		// nudyt that used to live here is gone because the stage JSON now
		// provides the exact positions.
		switch (SONG.player2)
		{
			case 'gf':
				dad.setPosition(gf.x, gf.y);
				gf.visible = false;
				if (isStoryMode)
				{
					camPos.x += 600;
					tweenCamIn();
				}
		}

		boyfriend = new Boyfriend(770, 450, SONG.player1);
		if (useStagePos && bfPos.length >= 2)
			placeAtFeet(boyfriend, bfPos);

		// Per-stage extras. Character positions now come from the stage JSON, so
		// the old hand-tuned nudges are gone; only props that must exist for a
		// specific stage are created here.
		switch (curStage)
		{
			case 'limo':
				resetFastCar();
				add(fastCar);

			case 'schoolEvil':
				var evilTrail = new FlxTrail(dad, null, 4, 24, 0.3, 0.069);
				add(evilTrail);
		}

		add(gf);

		// Shitty layering but whatev it works LOL
		if (curStage == 'limo')
			add(limo);

		add(dad);
		add(boyfriend);

		var doof:DialogueBox = new DialogueBox(false, dialogue);
		// doof.x += 70;
		// doof.y = FlxG.height * 0.5;
		doof.scrollFactor.set();
		doof.finishThing = startCountdown;

		if (AutoJump.enabled && AutoJump.botplay)
			ClientPrefs.botplay = true; // debug launch override (--botplay / NC_BOTPLAY=1)
		if (ClientPrefs.botplay)
			SONG.validScore = false; // botplay runs are for fun, not for highscores

		Conductor.songPosition = -5000;

		// Song scripts: assets/data/<song>/script.hx + script.lua (both optional).
		scripts = new ScriptManager();
		scripts.loadSongScripts(SONG.song);
		scripts.bindGame(this, boyfriend, dad, gf, camHUD, SONG.song, storyDifficulty);
		scripts.setGlobal("bpm", Conductor.bpm);
		scripts.setGlobal("crochet", Conductor.crochet);
		scripts.setGlobal("stepCrochet", Conductor.stepCrochet);
		scripts.setGlobal("strums", playerStrums); // receptor group, e.g. strums.members[0].animation.play(..)

		strumLine = new FlxSprite(0, strumLineTargetY()).makeGraphic(FlxG.width, 10);
		strumLine.scrollFactor.set();

		strumLineNotes = new FlxTypedGroup<StrumNote>();
		add(strumLineNotes);

		playerStrums = new FlxTypedGroup<StrumNote>();

		// startCountdown();

		// Arrow art is a per-stage decision, made once: every note and receptor
		// built from here on reads it from Note.skin. flixel destroys cached
		// bitmaps on every state switch, so the static skin atlases must be
		// rebuilt too -- otherwise the first NoteSplash created by a hit gets a
		// dangling FlxAtlasFrames and segfaults in FlxSprite.set_frames.
		NoteSkin.invalidateAll();
		Note.skin = NoteSkin.forStage(curStage);

		generateSong(SONG.song);

		// add(strumLine);

		camFollow = new FlxObject(0, 0, 1, 1);

		camFollow.setPosition(camPos.x, camPos.y);

		if (prevCamFollow != null)
		{
			camFollow = prevCamFollow;
			prevCamFollow = null;
		}

		add(camFollow);

		// 宽屏适配：舞台随逻辑分辨率一起缩放，铺满画面。
		stageZoomFactor = RebirthScaleMode.stageFactor();
		FlxG.camera.follow(camFollow, LOCKON, 0.04);
		// FlxG.camera.setScrollBounds(0, FlxG.width, 0, FlxG.height);
		FlxG.camera.zoom = gameZoom();
		FlxG.camera.focusOn(camFollow.getPosition());

		FlxG.worldBounds.set(0, 0, FlxG.width, FlxG.height);

		FlxG.fixedTimestep = false;

		healthBarBG = new FlxSprite(0, FlxG.height * 0.9).loadGraphic('assets/images/healthBar.png');
		healthBarBG.screenCenter(X);
		healthBarBG.scrollFactor.set();
		add(healthBarBG);

		healthBar = new FlxBar(healthBarBG.x + 4, healthBarBG.y + 4, RIGHT_TO_LEFT, Std.int(healthBarBG.width - 8), Std.int(healthBarBG.height - 8), this,
			'health', 0, 2);
		healthBar.scrollFactor.set();
		healthBar.createFilledBar(0xFFFF0000, 0xFF66FF33);
		// healthBar
		add(healthBar);

		// Detailed score HUD (Score / Combo Breaks / Accuracy - Rank).
		// Right-aligned to the health bar's right edge, like vanilla's score text.
		scoreDisplay = new ScoreDisplay(healthBarBG.x + healthBarBG.width, healthBarBG.y + 42,
			"assets/fonts/vcr.ttf", 16, true); // HUD stays English in every language
		for (seg in scoreDisplay.getSegments()) add(seg);

		// Song time readout (elapsed / total + progress bar), top-left. The top
		// centre is taken by the BOTPLAY badge and the top-right by the score,
		// so the left edge is the only free corner.
		songTimer = new objects.SongTimer(12, 12, "assets/fonts/vcr.ttf", 18);
		for (seg in songTimer.getSegments()) add(seg);

		// BOTPLAY badge, top-centre of the screen (the health bar row is already
		// crowded: icons meet there at 50% health and the score text sits below).
		botplayTxt = new FlxText(0, 16, FlxG.width, "BOTPLAY", 20);
		botplayTxt.setFormat("assets/fonts/vcr.ttf", 20, 0xFFFFDD66, CENTER);
		botplayTxt.scrollFactor.set();
		add(botplayTxt);
		botplayTxt.visible = ClientPrefs.botplay;

		iconP1 = new HealthIcon(SONG.player1, true);
		iconP1.y = healthBar.y - (iconP1.height / 2);
		add(iconP1);

		iconP2 = new HealthIcon(SONG.player2, false);
		iconP2.y = healthBar.y - (iconP2.height / 2);
		add(iconP2);

		strumLineNotes.cameras = [camHUD];
		notes.cameras = [camHUD];
		healthBar.cameras = [camHUD];
		healthBarBG.cameras = [camHUD];
		iconP1.cameras = [camHUD];
		iconP2.cameras = [camHUD];
		for (seg in scoreDisplay.getSegments()) seg.cameras = [camHUD];
		for (seg in songTimer.getSegments()) seg.cameras = [camHUD];
		botplayTxt.cameras = [camHUD];
		doof.cameras = [camHUD];

		// if (SONG.song == 'South')
		// FlxG.camera.alpha = 0.7;
		// UI_camera.zoom = 1;

		// cameras = [FlxG.cameras.list[1]];
		startingSong = true;

		if (isStoryMode)
		{
			switch (curSong.toLowerCase())
			{
				case "winter-horrorland":
					var blackScreen:FlxSprite = new FlxSprite(0, 0).makeGraphic(Std.int(FlxG.width * 2), Std.int(FlxG.height * 2), FlxColor.BLACK);
					add(blackScreen);
					blackScreen.scrollFactor.set();
					camHUD.visible = false;

					new FlxTimer().start(0.1, function(tmr:FlxTimer)
					{
						remove(blackScreen);
						ClientPrefs.playSfx('assets/sounds/Lights_Turn_On' + TitleState.soundExt);
						camFollow.y = -2050;
						camFollow.x += 200;
						FlxG.camera.focusOn(camFollow.getPosition());
						FlxG.camera.zoom = 1.5;

						new FlxTimer().start(0.8, function(tmr:FlxTimer)
						{
							camHUD.visible = true;
							remove(blackScreen);
							FlxTween.tween(FlxG.camera, {zoom: gameZoom()}, 2.5, {
								ease: FlxEase.quadInOut,
								onComplete: function(twn:FlxTween)
								{
									startCountdown();
								}
							});
						});
					});
				case 'senpai':
					schoolIntro(doof);
				case 'roses':
					ClientPrefs.playSfx('assets/sounds/ANGRY' + TitleState.soundExt);
					schoolIntro(doof);
				case 'thorns':
					schoolIntro(doof);
				default:
					startCountdown();
			}
		}
		else
		{
			switch (curSong.toLowerCase())
			{
				default:
					startCountdown();
			}
		}

		super.create();

		// 大纹理 GPU 预提交 + CPU 副本释放：消除进曲头几秒的贴图上传卡顿，
		// 同时把每张大图集的 CPU RGBA 副本（4096² = 64MB）从内存里去掉。
		core.GfxPolicy.preloadWarm();

		#if cpp
		if (core.GfxPolicy.enabledInline())
		{
			// 加载期临时对象（谱面解析/帧构造）在此时收集并压实堆，
			// 避免游玩中的第一次分配触发大 GC 造成掉帧。
			cpp.vm.Gc.run(true);
			cpp.vm.Gc.compact();
		}
		#end
	}

	/** Stage scenery for SONG.song.toLowerCase() == 'spookeez' || SONG.song.toLowe... — extracted from create(). */

	/**
	 * Camera focus for the given step: true = look at the player.
	 * New charts carry `cameraOnPlayer` (from FocusCamera events); charts that
	 * predate it fall back to mustHitSection, which is how vanilla did it.
	 */
	inline function focusOnPlayer(step:Int):Bool
	{
		var idx:Int = Std.int(step / 16);
		if (idx < 0 || idx >= SONG.notes.length)
			return true;
		var sec = SONG.notes[idx];
		return sec.cameraOnPlayer != null ? sec.cameraOnPlayer : sec.mustHitSection;
	}

	/**
	 * Place a character using the official stage data, which stores the FEET
	 * position (bottom-centre). This engine positions sprites by their top-left
	 * corner, and pixel characters are drawn with a scale factor, so the
	 * displayed size is width*scaleX / height*scaleY.
	 */
	/**
	 * Rendered centre in WORLD space. Flixel scales sprites around their
	 * origin (the frame centre by default), so the visible box is centred on
	 * spr.x/y + frame/2 — NOT spr.x/y + (frame*scale)/2. Using the latter
	 * shifts tall scaled characters hundreds of pixels upward.
	 */
	/**
	 * 相机跟随用的角色中心点。
	 *
	 * 注意：不要用 spr.frameWidth/frameHeight —— 这两个值随「当前帧」变化，
	 * sing 姿势的帧比 idle 帧大，会导致角色一唱歌 getGraphicMidpoint 就跳，
	 * camFollow 被重设、相机跟着微微移动（「按下音符后镜头轻微晃」）。
	 * 这里用精灵的世界坐标 + 一个稳定尺寸缓存：首次取到有效尺寸后固定下来，
	 * 后续帧只跟 x/y 走，帧尺寸变化不再影响相机。
	 */
	private function charCenter(spr:FlxSprite, out:FlxPoint):FlxPoint
	{
		var cached:Array<Float> = _camCenterSize.get(spr);
		if (cached == null || cached[0] <= 0 || cached[1] <= 0)
		{
			var fw:Float = spr.frameWidth > 0 ? spr.frameWidth : spr.width;
			var fh:Float = spr.frameHeight > 0 ? spr.frameHeight : spr.height;
			cached = [fw, fh];
			_camCenterSize.set(spr, cached);
		}
		out.set(spr.x + cached[0] * 0.5, spr.y + cached[1] * 0.5);
		return out;
	}

	/** 相机中心点用的稳定尺寸缓存（按精灵对象缓存，避免帧尺寸变化带动相机）。 */
	var _camCenterSize:Map<flixel.FlxSprite, Array<Float>> = new Map();

	private function placeAtFeet(spr:FlxSprite, feet:Array<Float>):Void
	{
		if (spr == null || feet == null || feet.length < 2)
			return;
		// Use WORLD-space math only. getScreenBounds() is in screen space (it
		// includes camera scroll/zoom) and made characters drift whenever the
		// camera moved. The rendered size of a sprite is frame * scale, and
		// flixel scales around the origin (frame centre by default).
		var fw:Float = spr.frameWidth * spr.scale.x;
		var fh:Float = spr.frameHeight * spr.scale.y;
		var renderW:Float = fw > 0 ? fw : spr.width;
		var renderH:Float = fh > 0 ? fh : spr.height;

		// origin is normally the frame centre, so the sprite's drawn bottom is
		// spr.y + renderH * (1 + (origin.y / spr.frameHeight - 0.5) * 2) / 2...
		// simpler and robust: position the CENTRE on the foot point minus half
		// the rendered height, which is independent of camera state.
		// Flixel scales around the origin (frame centre by default). The visible
		// box is therefore centred on (spr.x+origin.x, spr.y+origin.y); its size
		// grows with scale but its centre does NOT move. The rendered bottom is
		// spr.y + origin.y + (frameHeight-origin.y)*scale. Solving for spr.y to
		// put the rendered bottom on the foot point:
		var fw:Float = spr.frameWidth > 0 ? spr.frameWidth : spr.width;
		var fh:Float = spr.frameHeight > 0 ? spr.frameHeight : spr.height;
		var ox:Float = spr.origin.x;
		var oy:Float = spr.origin.y;
		spr.x = feet[0] - ox;
		spr.y = feet[1] - oy - (fh - oy) * spr.scale.y;
	}

	private function buildStageSpooky():Void
	{
		curStage = "spooky";
		halloweenLevel = true;
		isHalloween = true;
		defaultCamZoom = stage.StageLoader.cameraZoom('spookyMansion', 1);

		// Data-driven from FunkinCrew v0.8.x spookyMansion.json. The official
		// prop is an Adobe-Animate atlas, so StageLoader maps it onto this
		// engine's equivalent sparrow export (same art, no flxanimate needed).
		if (stage.StageLoader.load('spookyMansion', this) == null)
		{
			var fbTex = FlxAtlasFrames.fromSparrow('assets/images/halloween_bg.png', 'assets/images/halloween_bg.xml');
			halloweenBG = new FlxSprite(-200, -100);
			halloweenBG.frames = fbTex;
			halloweenBG.animation.addByPrefix('idle', 'halloweem bg0');
			halloweenBG.animation.addByPrefix('lightning', 'halloweem bg lightning strike', 24, false);
			halloweenBG.animation.play('idle');
			halloweenBG.antialiasing = true;
			add(halloweenBG);
		}

		// keep the reference the beat logic uses to trigger lightning
		halloweenBG = null;
		for (s in stage.StageLoader.animatedProps)
			if (s.animation.getByName('lightning') != null)
			{
				halloweenBG = s;
				break;
			}

		if (halloweenBG == null)
		{
			// fallback: previous hardcoded layout
			var hallowTex = FlxAtlasFrames.fromSparrow('assets/images/halloween_bg.png', 'assets/images/halloween_bg.xml');
			halloweenBG = new FlxSprite(-200, -100);
			halloweenBG.frames = hallowTex;
			halloweenBG.animation.addByPrefix('idle', 'halloweem bg0');
			halloweenBG.animation.addByPrefix('lightning', 'halloweem bg lightning strike', 24, false);
			halloweenBG.animation.play('idle');
			halloweenBG.antialiasing = true;
			add(halloweenBG);
		}
	}

	/** Stage scenery for SONG.song.toLowerCase() == 'pico' || SONG.song.toLowerCas... — extracted from create(). */
	private function buildStagePhilly():Void
	{
		curStage = 'philly';
		defaultCamZoom = stage.StageLoader.cameraZoom('phillyTrain', 1.1);

		// Data-driven background props (FunkinCrew v0.8.x phillyTrain.json).
		// sky/city/behindTrain/street come from the JSON; the city-light layers
		// and the passing train keep their dedicated members because the beat
		// logic and the train tween drive them directly.
		if (stage.StageLoader.load('phillyTrain', this, ['philly/win', 'philly/train']) == null)
		{
			var fbSky:FlxSprite = new FlxSprite(-100).loadGraphic('assets/images/philly/sky.png');
			fbSky.scrollFactor.set(0.1, 0.1);
			add(fbSky);
			var fbCity:FlxSprite = new FlxSprite(-10).loadGraphic('assets/images/philly/city.png');
			fbCity.scrollFactor.set(0.3, 0.3);
			add(fbCity);
			var fbBehind:FlxSprite = new FlxSprite(-40, 50).loadGraphic('assets/images/philly/behindTrain.png');
			add(fbBehind);
			var fbStreet:FlxSprite = new FlxSprite(-40, 50).loadGraphic('assets/images/philly/street.png');
			add(fbStreet);
		}

		phillyCityLights = new FlxTypedGroup<FlxSprite>();
		add(phillyCityLights);

		// city-light layers sit at the city prop's x (-255 in the stage JSON)
		for (i in 0...5)
		{
			var light:FlxSprite = new FlxSprite(-255).loadGraphic('assets/images/philly/win' + i + '.png');
			light.scrollFactor.set(0.3, 0.3);
			light.visible = false;
			light.updateHitbox();
			light.antialiasing = true;
			phillyCityLights.add(light);
		}

		phillyTrain = new FlxSprite(2000, 360).loadGraphic('assets/images/philly/train.png');
		add(phillyTrain);

		trainSound = new FlxSound().loadEmbedded('assets/sounds/train_passes' + TitleState.soundExt);
		FlxG.sound.list.add(trainSound);
	}

	/** Stage scenery for SONG.song.toLowerCase() == 'milf' || SONG.song.toLowerCas... — extracted from create(). */
	private function buildStageLimo():Void
	{
		curStage = 'limo';
		defaultCamZoom = stage.StageLoader.cameraZoom('limoRide', 0.9);

		// Data-driven background props (FunkinCrew v0.8.x limoRide.json).
		// The dancing henchmen keep their BackgroundDancer class because the beat
		// logic drives them directly.
		if (stage.StageLoader.load('limoRide', this, ['limo/henchmen', 'limo/limoDrive', 'limo/fastCarLol']) == null)
		{
			var skyBG:FlxSprite = new FlxSprite(-120, -50).loadGraphic('assets/images/limo/limoSunset.png');
			skyBG.scrollFactor.set(0.1, 0.1);
			add(skyBG);

			var bgFallback:FlxSprite = new FlxSprite(-200, 480);
			bgFallback.frames = FlxAtlasFrames.fromSparrow('assets/images/limo/bgLimo.png', 'assets/images/limo/bgLimo.xml');
			bgFallback.animation.addByPrefix('drive', "background limo pink", 24);
			bgFallback.animation.play('drive');
			bgFallback.scrollFactor.set(0.4, 0.4);
			add(bgFallback);
		}

		// the limo overlay the stage scrolls behind the dancers
		var bgLimo:FlxSprite = new FlxSprite(-200, 480);
		bgLimo.scrollFactor.set(0.4, 0.4);

		grpLimoDancers = new FlxTypedGroup<BackgroundDancer>();
		add(grpLimoDancers);

		// henchmen positions from the official stage data
		for (i in 0...5)
		{
			var dancer:BackgroundDancer = new BackgroundDancer((300 * i) + 100, 100);
			dancer.scrollFactor.set(0.4, 0.4);
			grpLimoDancers.add(dancer);
		}

		var overlayShit:FlxSprite = new FlxSprite(-500, -600).loadGraphic('assets/images/limo/limoOverlay.png');
		overlayShit.alpha = 0.5;
		// add(overlayShit);

		// var shaderBullshit = new BlendModeEffect(new OverlayShader(), FlxColor.RED);

		// FlxG.camera.setFilters([new ShaderFilter(cast shaderBullshit.shader)]);

		// overlayShit.shader = shaderBullshit;

		var limoTex = FlxAtlasFrames.fromSparrow('assets/images/limo/limoDrive.png', 'assets/images/limo/limoDrive.xml');

		limo = new FlxSprite(-120, 550);
		limo.frames = limoTex;
		limo.animation.addByPrefix('drive', "Limo stage", 24);
		limo.animation.play('drive');
		limo.antialiasing = true;

		fastCar = new FlxSprite(-300, 160).loadGraphic('assets/images/limo/fastCarLol.png');
		// add(limo);
		}

	/** Stage scenery for SONG.song.toLowerCase() == 'cocoa' || SONG.song.toLowerCa... — extracted from create(). */
	private function buildStageMall():Void
	{
		curStage = 'mall';
		defaultCamZoom = stage.StageLoader.cameraZoom('mallXmas', 0.8);

		// Data-driven background props (FunkinCrew v0.8.x mallXmas.json).
		// The bop-animated props keep their dedicated members below because the
		// beat logic drives them directly.
		if (stage.StageLoader.load('mallXmas', this, ['christmas/upperBop', 'christmas/bottomBop', 'christmas/santa']) == null)
		{
			var walls:FlxSprite = new FlxSprite(-1000, -500).loadGraphic('assets/images/christmas/bgWalls.png');
			walls.antialiasing = true;
			walls.scrollFactor.set(0.2, 0.2);
			walls.setGraphicSize(Std.int(walls.width * 0.8));
			walls.updateHitbox();
			add(walls);
		}

		upperBoppers = new FlxSprite(-240, -90);
		upperBoppers.frames = FlxAtlasFrames.fromSparrow('assets/images/christmas/upperBop.png', 'assets/images/christmas/upperBop.xml');
		upperBoppers.animation.addByPrefix('bop', "Upper Crowd Bob", 24, false);
		upperBoppers.antialiasing = true;
		upperBoppers.scrollFactor.set(0.33, 0.33);
		upperBoppers.setGraphicSize(Std.int(upperBoppers.width * 0.85));
		upperBoppers.updateHitbox();
		add(upperBoppers);

		bottomBoppers = new FlxSprite(-300, 140);
		bottomBoppers.frames = FlxAtlasFrames.fromSparrow('assets/images/christmas/bottomBop.png', 'assets/images/christmas/bottomBop.xml');
		bottomBoppers.animation.addByPrefix('bop', 'Bottom Level Boppers', 24, false);
		bottomBoppers.antialiasing = true;
		bottomBoppers.scrollFactor.set(0.9, 0.9);
		bottomBoppers.setGraphicSize(Std.int(bottomBoppers.width * 1));
		bottomBoppers.updateHitbox();
		add(bottomBoppers);

		santa = new FlxSprite(-840, 150);
		santa.frames = FlxAtlasFrames.fromSparrow('assets/images/christmas/santa.png', 'assets/images/christmas/santa.xml');
		santa.animation.addByPrefix('idle', 'santa idle in fear', 24, false);
		santa.antialiasing = true;
		add(santa);
		}

	/** Stage scenery for SONG.song.toLowerCase() == 'winter-horrorland' — extracted from create(). */
	private function buildStageMallEvil():Void
	{
		curStage = 'mallEvil';
		defaultCamZoom = stage.StageLoader.cameraZoom('mallEvil', 1);

		// Data-driven props (FunkinCrew v0.8.x mallEvil.json): the solid colour
		// backdrop plus the evil mall scenery.
		if (stage.StageLoader.load('mallEvil', this) == null)
		{
			var bg:FlxSprite = new FlxSprite(-400, -500).loadGraphic('assets/images/christmas/evilBG.png');
			bg.antialiasing = true;
			bg.scrollFactor.set(0.2, 0.2);
			add(bg);
		}
	}

	/** Stage scenery for SONG.song.toLowerCase() == 'senpai' || SONG.song.toLowerC... — extracted from create(). */
	private function buildStageSchool():Void
	{
		curStage = 'school';

		// defaultCamZoom = 0.9;

		defaultCamZoom = stage.StageLoader.cameraZoom('school', 1);

		// Data-driven background props from FunkinCrew v0.8.x school.json.
		// bgFreaks is skipped here: it is driven by BackgroundGirls below, which
		// keeps the danceLeft/Right + scared behaviour the song logic relies on.
		if (stage.StageLoader.load('school', this, ['weeb/bgFreaks']) == null)
		{
			var skyFallback:FlxSprite = new FlxSprite(-626, -78).loadGraphic('assets/images/stages/weeb/weebSky.png');
			skyFallback.scale.set(6, 6);
			skyFallback.updateHitbox();
			skyFallback.scrollFactor.set(0.2, 0.2);
			add(skyFallback);
		}

		bgGirls = new BackgroundGirls(-100, 190);
		bgGirls.scrollFactor.set(0.9, 0.9);

		if (SONG.song.toLowerCase() == 'roses')
		{
			bgGirls.getScared();
		}

		bgGirls.setGraphicSize(Std.int(bgGirls.width * daPixelZoom));
		bgGirls.updateHitbox();
		add(bgGirls);
		}

	/** Stage scenery for SONG.song.toLowerCase() == 'thorns' — extracted from create(). */
	private function buildStageSchoolEvil():Void
	{
		curStage = 'schoolEvil';
		defaultCamZoom = stage.StageLoader.cameraZoom('schoolEvil', 1);

		// data-driven props (FunkinCrew v0.8.x schoolEvil.json)
		var loaded = stage.StageLoader.load('schoolEvil', this);
		if (loaded == null)
		{
			// fallback when the stage JSON is missing: reuse the school art
			var bg:FlxSprite = new FlxSprite(400, 200).loadGraphic('assets/images/stages/weeb/evil/weebSchool.png');
			bg.scrollFactor.set(0.8, 0.9);
			bg.scale.set(6, 6);
			bg.updateHitbox();
			add(bg);
		}

		/* 
			var bg:FlxSprite = new FlxSprite(posX, posY).loadGraphic('assets/images/weeb/evilSchoolBG.png');
			bg.scale.set(6, 6);
			// bg.setGraphicSize(Std.int(bg.width * 6));
			// bg.updateHitbox();
			add(bg);

			var fg:FlxSprite = new FlxSprite(posX, posY).loadGraphic('assets/images/weeb/evilSchoolFG.png');
			fg.scale.set(6, 6);
			// fg.setGraphicSize(Std.int(fg.width * 6));
			// fg.updateHitbox();
			add(fg);

			wiggleShit.effectType = WiggleEffectType.DREAMY;
			wiggleShit.waveAmplitude = 0.01;
			wiggleShit.waveFrequency = 60;
			wiggleShit.waveSpeed = 0.8;
		 */

		// bg.shader = wiggleShit.shader;
		// fg.shader = wiggleShit.shader;

		/* 
			var waveSprite = new FlxEffectSprite(bg, [waveEffectBG]);
			var waveSpriteFG = new FlxEffectSprite(fg, [waveEffectFG]);

			// Using scale since setGraphicSize() doesnt work???
			waveSprite.scale.set(6, 6);
			waveSpriteFG.scale.set(6, 6);
			waveSprite.setPosition(posX, posY);
			waveSpriteFG.setPosition(posX, posY);

			waveSprite.scrollFactor.set(0.7, 0.8);
			waveSpriteFG.scrollFactor.set(0.9, 0.8);

			// waveSprite.setGraphicSize(Std.int(waveSprite.width * 6));
			// waveSprite.updateHitbox();
			// waveSpriteFG.setGraphicSize(Std.int(fg.width * 6));
			// waveSpriteFG.updateHitbox();

			add(waveSprite);
			add(waveSpriteFG);
		 */
		}

	/** Stage scenery for any other song — extracted from create(). */
	private function buildStageStage():Void
	{
		curStage = 'stage';
		defaultCamZoom = stage.StageLoader.cameraZoom('mainStage', 0.9);

		// data-driven props (FunkinCrew v0.8.x mainStage.json);
		// falls back to the hardcoded layout if the JSON is missing.
		var loaded = stage.StageLoader.load('mainStage', this);
		if (loaded == null)
		{
			var bg:FlxSprite = new FlxSprite(-600, -200).loadGraphic('assets/images/stageback.png');
			bg.antialiasing = true;
			bg.scrollFactor.set(0.9, 0.9);
			bg.active = false;
			add(bg);

			var stageFront:FlxSprite = new FlxSprite(-650, 600).loadGraphic('assets/images/stagefront.png');
			stageFront.setGraphicSize(Std.int(stageFront.width * 1.1));
			stageFront.updateHitbox();
			stageFront.antialiasing = true;
			stageFront.scrollFactor.set(0.9, 0.9);
			stageFront.active = false;
			add(stageFront);

			var stageCurtains:FlxSprite = new FlxSprite(-500, -300).loadGraphic('assets/images/stagecurtains.png');
			stageCurtains.setGraphicSize(Std.int(stageCurtains.width * 0.9));
			stageCurtains.updateHitbox();
			stageCurtains.antialiasing = true;
			stageCurtains.scrollFactor.set(1.3, 1.3);
			stageCurtains.active = false;
			add(stageCurtains);
		}
	}

	function schoolIntro(?dialogueBox:DialogueBox):Void
	{
		var black:FlxSprite = new FlxSprite(-100, -100).makeGraphic(FlxG.width * 2, FlxG.height * 2, FlxColor.BLACK);
		black.scrollFactor.set();
		add(black);

		var red:FlxSprite = new FlxSprite(-100, -100).makeGraphic(FlxG.width * 2, FlxG.height * 2, 0xFFff1b31);
		red.scrollFactor.set();

		var senpaiEvil:FlxSprite = new FlxSprite();
		senpaiEvil.frames = FlxAtlasFrames.fromSparrow('assets/images/weeb/senpaiCrazy.png', 'assets/images/weeb/senpaiCrazy.xml');
		senpaiEvil.animation.addByPrefix('idle', 'Senpai Pre Explosion', 24, false);
		senpaiEvil.setGraphicSize(Std.int(senpaiEvil.width * 6));
		senpaiEvil.scrollFactor.set();
		senpaiEvil.updateHitbox();
		senpaiEvil.screenCenter();

		if (SONG.song.toLowerCase() == 'roses' || SONG.song.toLowerCase() == 'thorns')
		{
			remove(black);

			if (SONG.song.toLowerCase() == 'thorns')
			{
				add(red);
			}
		}

		new FlxTimer().start(0.3, function(tmr:FlxTimer)
		{
			black.alpha -= 0.15;

			if (black.alpha > 0)
			{
				tmr.reset(0.3);
			}
			else
			{
				if (dialogueBox != null)
				{
					inCutscene = true;

					if (SONG.song.toLowerCase() == 'thorns')
					{
						add(senpaiEvil);
						senpaiEvil.alpha = 0;
						new FlxTimer().start(0.3, function(swagTimer:FlxTimer)
						{
							senpaiEvil.alpha += 0.15;
							if (senpaiEvil.alpha < 1)
							{
								swagTimer.reset();
							}
							else
							{
								senpaiEvil.animation.play('idle');
								FlxG.sound.play('assets/sounds/Senpai_Dies' + TitleState.soundExt, 1, false, null, true, function()
								{
									remove(senpaiEvil);
									remove(red);
									FlxG.camera.fade(FlxColor.WHITE, 0.01, true, function()
									{
										add(dialogueBox);
									}, true);
								});
								new FlxTimer().start(3.2, function(deadTime:FlxTimer)
								{
									FlxG.camera.fade(FlxColor.WHITE, 1.6, false);
								});
							}
						});
					}
					else
					{
						add(dialogueBox);
					}
				}
				else
					startCountdown();

				remove(black);
			}
		});
	}

	var startTimer:FlxTimer;
	var perfectMode:Bool = false;

	function startCountdown():Void
	{
		inCutscene = false;

		generateStaticArrows(0);
		generateStaticArrows(1);

		talking = false;
		startedCountdown = true;
		Conductor.songPosition = 0;
		Conductor.songPosition -= Conductor.crochet * 5;

		var swagCounter:Int = 0;

		startTimer = new FlxTimer().start(Conductor.crochet / 1000, function(tmr:FlxTimer)
		{
			dad.dance();
			gf.dance();
			boyfriend.playAnim('idle');

			var introAssets:Map<String, Array<String>> = new Map<String, Array<String>>();
			introAssets.set('default', ['ready.png', "set.png", "go.png"]);
			introAssets.set('school', [
				'weeb/pixelUI/ready-pixel.png',
				'weeb/pixelUI/set-pixel.png',
				'weeb/pixelUI/date-pixel.png'
			]);
			introAssets.set('schoolEvil', [
				'weeb/pixelUI/ready-pixel.png',
				'weeb/pixelUI/set-pixel.png',
				'weeb/pixelUI/date-pixel.png'
			]);

			var introAlts:Array<String> = introAssets.get('default');
			var altSuffix:String = "";

			for (value in introAssets.keys())
			{
				if (value == curStage)
				{
					introAlts = introAssets.get(value);
					altSuffix = '-pixel';
				}
			}

			switch (swagCounter)

			{
				case 0:
					ClientPrefs.playSfx('assets/sounds/intro3' + altSuffix + TitleState.soundExt, 0.6);
				case 1:
					var ready:FlxSprite = new FlxSprite().loadGraphic('assets/images/' + introAlts[0]);
					ready.scrollFactor.set();
					ready.updateHitbox();

					if (curStage.startsWith('school'))
						ready.setGraphicSize(Std.int(ready.width * daPixelZoom));

					ready.screenCenter();
					add(ready);
					FlxTween.tween(ready, {y: ready.y += 100, alpha: 0}, Conductor.crochet / 1000, {
						ease: FlxEase.cubeInOut,
						onComplete: function(twn:FlxTween)
						{
							ready.destroy();
						}
					});
					ClientPrefs.playSfx('assets/sounds/intro2' + altSuffix + TitleState.soundExt, 0.6);
				case 2:
					var set:FlxSprite = new FlxSprite().loadGraphic('assets/images/' + introAlts[1]);
					set.scrollFactor.set();

					if (curStage.startsWith('school'))
						set.setGraphicSize(Std.int(set.width * daPixelZoom));

					set.screenCenter();
					add(set);
					FlxTween.tween(set, {y: set.y += 100, alpha: 0}, Conductor.crochet / 1000, {
						ease: FlxEase.cubeInOut,
						onComplete: function(twn:FlxTween)
						{
							set.destroy();
						}
					});
					ClientPrefs.playSfx('assets/sounds/intro1' + altSuffix + TitleState.soundExt, 0.6);
				case 3:
					var go:FlxSprite = new FlxSprite().loadGraphic('assets/images/' + introAlts[2]);
					go.scrollFactor.set();

					if (curStage.startsWith('school'))
						go.setGraphicSize(Std.int(go.width * daPixelZoom));

					go.updateHitbox();

					go.screenCenter();
					add(go);
					FlxTween.tween(go, {y: go.y += 100, alpha: 0}, Conductor.crochet / 1000, {
						ease: FlxEase.cubeInOut,
						onComplete: function(twn:FlxTween)
						{
							go.destroy();
						}
					});
					ClientPrefs.playSfx('assets/sounds/introGo' + altSuffix + TitleState.soundExt, 0.6);
				case 4:
			}

			swagCounter += 1;
			// generateSong('fresh');
		}, 5);
	}

	function startSong():Void
	{
		startingSong = false;

		if (scripts != null)
			scripts.onSongStart();

		if (!paused)
		{
			// 内存：伴奏同样改流式（一首 3 分钟的 OGG 整段解码约 60~90 MB）。
			#if desktop
			if (TitleState.soundExt == '.ogg')
			{
				FlxG.sound.music = new FlxSound();
				FlxG.sound.music.loadStreamed('assets/music/' + SONG.song + '_Inst');
				FlxG.sound.list.add(FlxG.sound.music);
				FlxG.sound.music.play();
			}
			else
				FlxG.sound.playMusic('assets/music/' + SONG.song + '_Inst' + TitleState.soundExt, 1, false);
			#else
			FlxG.sound.playMusic('assets/music/' + SONG.song + '_Inst' + TitleState.soundExt, 1, false);
			#end
		}
		FlxG.sound.music.volume = ClientPrefs.musicVolume;
		FlxG.sound.music.onComplete = endSong;
		vocals.play();
	}

	private function generateSong(dataPath:String):Void
	{
		// FlxG.log.add(ChartParser.parse());

		var songData = SONG;
		Conductor.changeBPM(songData.bpm);

		curSong = songData.song;

		// scroll speed is read by every Note for the rest of the song
		Note.speed = FlxMath.roundDecimal(songData.speed, 2);

		// 内存：人声整轨解码进内存会占几十 MB；native 上用 OGG 流式播放
		// （按块读盘，几乎不占额外内存）。web 端退回整段加载。
		if (SONG.needsVoices)
		{
			vocals = new FlxSound();
			#if desktop
			if (TitleState.soundExt == '.ogg')
				vocals.loadStreamed('assets/music/' + curSong + '_Voices');
			else
				vocals.loadEmbedded('assets/music/' + curSong + '_Voices' + TitleState.soundExt);
			#else
			vocals.loadEmbedded('assets/music/' + curSong + '_Voices' + TitleState.soundExt);
			#end
		}
		else
			vocals = new FlxSound();

		FlxG.sound.list.add(vocals);

		notes = new FlxTypedGroup<Note>();
		add(notes);

		var noteData:Array<SwagSection>;

		// NEW SHIT
		noteData = songData.notes;

		var playerCounter:Int = 0;

		var daBeats:Int = 0; // Not exactly representative of 'daBeats' lol, just how much it has looped
		for (section in noteData)
		{
			var coolSection:Int = Std.int(section.lengthInSteps / 4);

			for (songNotes in section.sectionNotes)
			{
				var daStrumTime:Float = songNotes[0];
				var daNoteData:Int = Std.int(songNotes[1] % 4);

				var gottaHitNote:Bool = section.mustHitSection;

				if (songNotes[1] > 3)
				{
					gottaHitNote = !section.mustHitSection;
				}

				var oldNote:Note;
				if (unspawnNotes.length > 0)
					oldNote = unspawnNotes[Std.int(unspawnNotes.length - 1)];
				else
					oldNote = null;

				var swagNote:Note = new Note(daStrumTime, daNoteData, oldNote);
				swagNote.sustainLength = songNotes[2];
				swagNote.scrollFactor.set(0, 0);

				var susLength:Float = swagNote.sustainLength;

				susLength = susLength / Conductor.stepCrochet;
				unspawnNotes.push(swagNote);

				for (susNote in 0...Math.floor(susLength))
				{
					oldNote = unspawnNotes[Std.int(unspawnNotes.length - 1)];

					var sustainNote:Note = new Note(daStrumTime + (Conductor.stepCrochet * susNote) + Conductor.stepCrochet, daNoteData, oldNote, true);
					sustainNote.scrollFactor.set();
					unspawnNotes.push(sustainNote);

					sustainNote.mustPress = gottaHitNote;

					if (sustainNote.mustPress)
					{
						sustainNote.x += FlxG.width / 2; // general offset
					}
				}

				swagNote.mustPress = gottaHitNote;

				if (swagNote.mustPress)
				{
					swagNote.x += FlxG.width / 2; // general offset
				}
				else
				{
				}
			}
			daBeats += 1;
		}

		// trace(unspawnNotes.length);
		// playerCounter += 1;

		unspawnNotes.sort(sortByShit);

		generatedMusic = true;
	}

	function sortByShit(Obj1:Note, Obj2:Note):Int
	{
		return FlxSort.byValues(FlxSort.ASCENDING, Obj1.strumTime, Obj2.strumTime);
	}

	/**
	 * Where the receptors sit, based on the scroll direction preference:
	 * upscroll is the vanilla top strip, downscroll parks the line just above the
	 * HUD, middlescroll centres it.
	 */
	function strumLineTargetY():Float
	{
		if (ClientPrefs.downscroll)
			return FlxG.height - 210;
		if (ClientPrefs.middlescroll)
			return FlxG.height * 0.5 - 55;
		return 50;
	}

	/**
	 * Builds one four-lane strum line: `player` 0 is the opponent's, 1 is the
	 * player's. Called from startCountdown, so the receptors only exist once the
	 * song is actually about to begin.
	 */
	private function generateStaticArrows(player:Int):Void
	{
		for (i in 0...4)
		{
			var strum = new StrumNote(i, 50 + Note.swagWidth * i + (FlxG.width / 2) * player, strumLine.y, Note.skin);
			strum.ID = i;

			// Freeplay slides the receptors up into place; story mode doesn't.
			if (!isStoryMode)
			{
				strum.y -= 10;
				strum.alpha = 0;
				FlxTween.tween(strum, {y: strum.y + 10, alpha: 1}, 1, {ease: FlxEase.circOut, startDelay: 0.5 + (0.2 * i)});
			}

			if (player == 1)
				playerStrums.add(strum);

			strumLineNotes.add(strum);
		}
	}

	function tweenCamIn():Void
	{
		FlxTween.tween(FlxG.camera, {zoom: 1.3}, (Conductor.stepCrochet * 4 / 1000), {ease: FlxEase.elasticInOut});
	}

	override function openSubState(SubState:FlxSubState)
	{
		if (paused)
		{
			if (FlxG.sound.music != null)
			{
				FlxG.sound.music.pause();
				vocals.pause();
			}

			if (!startTimer.finished)
				startTimer.active = false;
		}

		super.openSubState(SubState);
	}

	override function closeSubState()
	{
		if (paused)
		{
			if (FlxG.sound.music != null && !startingSong)
			{
				resyncVocals();
			}

			if (!startTimer.finished)
				startTimer.active = true;
			paused = false;
		}

		super.closeSubState();
	}

	function resyncVocals():Void
	{
		vocals.pause();

		FlxG.sound.music.play();
		Conductor.songPosition = FlxG.sound.music.time + Conductor.offset;
		vocals.time = Conductor.songPosition;
		vocals.play();
	}

	private var paused:Bool = false;
	var startedCountdown:Bool = false;
	var canPause:Bool = true;

	override public function update(elapsed:Float)
	{
		core.GfxPolicy.onPlayUpdate(elapsed); // 周期性回收漏掉的大纹理 CPU 副本

	#if !debug
	perfectMode = false;
	#end

	// Keep the per-frame string caches in sync with SONG.song (a pointer-compare
	// in hxcpp, free in the steady state). toLowerCase() allocates a new string
	// every call, so it must never run per frame.
	if (songLower != SONG.song)
	{
		songLower = SONG.song.toLowerCase();
		songIsTutorial = (SONG.song == 'Tutorial');
	}

	if (FlxG.keys.justPressed.NINE)
		{
			if (iconP1.animation.curAnim.name == 'bf-old')
				iconP1.animation.play(SONG.player1);
			else
				iconP1.animation.play('bf-old');
		}

		switch (curStage)
		{
			case 'philly':
				if (trainMoving)
				{
					trainFrameTiming += elapsed;

					if (trainFrameTiming >= 1 / 24)
					{
						updateTrainPos();
						trainFrameTiming = 0;
					}
				}
				// phillyCityLights.members[curLight].alpha -= (Conductor.crochet / 1000) * FlxG.elapsed;
		}

		super.update(elapsed);

		scoreDisplay.score = songScore;
		updateSongTimer();

		if (FlxG.keys.justPressed.ENTER && startedCountdown && canPause)
		{
			persistentUpdate = false;
			persistentDraw = true;
			paused = true;

			openSubState(new PauseSubState(boyfriend.getScreenPosition().x, boyfriend.getScreenPosition().y));
		}

		if (FlxG.keys.justPressed.SEVEN)
		{
			FlxG.switchState(new ChartingState());
		}

		// FlxG.watch.addQuick('VOL', vocals.amplitudeLeft);
		// FlxG.watch.addQuick('VOLRight', vocals.amplitudeRight);

		iconP1.setGraphicSize(Std.int(FlxMath.lerp(150, iconP1.width, 0.50)));
		iconP2.setGraphicSize(Std.int(FlxMath.lerp(150, iconP2.width, 0.50)));

		iconP1.updateHitbox();
		iconP2.updateHitbox();

		var iconOffset:Int = 26;

		iconP1.x = healthBar.x + (healthBar.width * (FlxMath.remapToRange(healthBar.percent, 0, 100, 100, 0) * 0.01) - iconOffset);
		iconP2.x = healthBar.x + (healthBar.width * (FlxMath.remapToRange(healthBar.percent, 0, 100, 100, 0) * 0.01)) - (iconP2.width - iconOffset);

		if (health > 2)
			health = 2;

		if (healthBar.percent < 20)
			iconP1.animation.curAnim.curFrame = 1;
		else
			iconP1.animation.curAnim.curFrame = 0;

		if (healthBar.percent > 80)
			iconP2.animation.curAnim.curFrame = 1;
		else
			iconP2.animation.curAnim.curFrame = 0;

		/* if (FlxG.keys.justPressed.NINE)
			FlxG.switchState(new Charting()); */

		#if debug
		if (FlxG.keys.justPressed.EIGHT)
			FlxG.switchState(new AnimationDebug(SONG.player2));
		#end

		if (startingSong)
		{
			if (startedCountdown)
			{
				Conductor.songPosition += FlxG.elapsed * 1000;
				if (Conductor.songPosition >= 0)
					startSong();
			}
		}
		else
		{
			// Follow the audio clock (plus the player's input offset) instead of
			// blindly integrating frame deltas. The old `+= FlxG.elapsed * 1000`
			// drifted a few ms per second and, after any frame hitch, stayed
			// permanently out of sync with the music — the classic "everything is
			// off beat by the second half of the song" complaint.
			Conductor.advance(FlxG.elapsed);
		}

		if (generatedMusic && PlayState.SONG.notes[Std.int(curStep / 16)] != null)
		{
			if (curBeat % 4 == 0)
			{
				// trace(PlayState.SONG.notes[Std.int(curStep / 16)].mustHitSection);
			}

			// Original camera behaviour: midpoint-based offsets, driven by the
			// section's camera focus. See focusOnPlayer() - it reads the chart's
			// FocusCamera data (cameraOnPlayer) and falls back to mustHitSection.
			// Meteoric moveCamera(isDad) 格式：vanilla 基础点 + 附加偏移。
			// 官方 stage cameraOffsets 映射为附加项时减去 vanilla 基准
			// （mainStage [150,-100]/[-100,-100]），使 mainStage 附加项为 0。
			var stageData = stage.StageLoader.lastLoaded;
			var dadOff:Array<Float> = stage.StageLoader.cameraOffsets(stageData, 'dad');
			var bfOff:Array<Float> = stage.StageLoader.cameraOffsets(stageData, 'bf');
			// 无 stage 数据（或 mainStage）时附加项为 0 —— 基础点本身就是 vanilla 值
			var dadDx:Float = dadOff.length >= 2 && stageData != null ? dadOff[0] - 150 : 0;
			var dadDy:Float = dadOff.length >= 2 && stageData != null ? dadOff[1] - (-100) : 0;
			var bfDx:Float = bfOff.length >= 2 && stageData != null ? bfOff[0] - (-100) : 0;
			var bfDy:Float = bfOff.length >= 2 && stageData != null ? bfOff[1] - (-100) : 0;

			var dadMid:FlxPoint = charCenter(dad, _camMidpoint);
			// The guard must compare against the SAME point that gets set below.
			// With a stage-dependent extra offset (dadDx) a vanilla-baseline guard
			// never matches, so camFollow was re-set every frame from the current
			// animation frame's midpoint - the camera visibly wobbled upward on
			// stages like phillyTrain (Pico) whose frame sizes vary per animation.
			if (camFollow.x != dadMid.x + 150 + dadDx && !focusOnPlayer(curStep))
			{
				camFollow.setPosition(dadMid.x + 150, dadMid.y - 100);
				camFollow.x += dadDx;
				camFollow.y += dadDy;

				if (dad.curCharacter == 'mom')
					vocals.volume = ClientPrefs.musicLevel();
				if (songLower == 'tutorial')
					tweenCamIn();
			}

			var bfMid:FlxPoint = charCenter(boyfriend, _camMidpoint);
			if (focusOnPlayer(curStep) && camFollow.x != bfMid.x - 100 + bfDx)
			{
				camFollow.setPosition(bfMid.x - 100, bfMid.y - 100);
				camFollow.x += bfDx;
				camFollow.y += bfDy;

				if (songLower == 'tutorial')
					FlxTween.tween(FlxG.camera, {zoom: 1}, (Conductor.stepCrochet * 4 / 1000), {ease: FlxEase.elasticInOut});
			}
		}

		if (camZooming)
		{
			FlxG.camera.zoom = FlxMath.lerp(gameZoom(), FlxG.camera.zoom, 0.95);
			camHUD.zoom = FlxMath.lerp(1, camHUD.zoom, 0.95);
		}

		FlxG.watch.addQuick("beatShit", curBeat);
		FlxG.watch.addQuick("stepShit", curStep);

		if (curSong == 'Fresh')
		{
			switch (curBeat)
			{
				case 16:
					camZooming = true;
					gfSpeed = 2;
				case 48:
					gfSpeed = 1;
				case 80:
					gfSpeed = 2;
				case 112:
					gfSpeed = 1;
				case 163:
					// FlxG.sound.music.stop();
					// FlxG.switchState(new TitleState());
			}
		}

		if (curSong == 'Bopeebo')
		{
			switch (curBeat)
			{
				case 128, 129, 130:
					vocals.volume = 0;
					// FlxG.sound.music.stop();
					// FlxG.switchState(new PlayState());
			}
		}
		// better streaming of shit

		// RESET = Quick Game Over Screen
		if (controls.RESET)
		{
			health = 0;
			trace("RESET = True");
		}

		// CHEAT = brandon's a pussy
		if (controls.CHEAT)
		{
			health += 1;
			trace("User is cheating!");
		}

		if (health <= 0)
		{
			boyfriend.stunned = true;

			persistentUpdate = false;
			persistentDraw = false;
			paused = true;

			vocals.stop();
			FlxG.sound.music.stop();

			// 1 / 1000 chance for Gitaroo Man easter egg
			if (FlxG.random.bool(0.1))
			{
				// gitaroo man easter egg
				FlxG.switchState(new GitarooPause());
			}
			else
				openSubState(new GameOverSubstate(boyfriend.getScreenPosition().x, boyfriend.getScreenPosition().y));

			// FlxG.switchState(new GameOverState(boyfriend.getScreenPosition().x, boyfriend.getScreenPosition().y));
		}

		// Spawn everything that is about to enter the screen this frame. Vanilla
		// popped one note per frame, which starved the screen at high note
		// densities (notes appearing mid-scroll) and on slow hardware.
		while (unspawnNotes.length > 0 && unspawnNotes[0].strumTime - Conductor.songPosition < 1500)
			notes.add(unspawnNotes.shift());

		if (generatedMusic)
		{
			// Only one miss sound / miss animation per frame, however many notes of
			// a chord slip through together.
			var missedThisFrame:Bool = false;

			// Plain for-in over members instead of forEachAlive: identical
			// iteration semantics (the guard below is exactly forEachAlive's
			// null/exists/alive check) without allocating a closure object
			// every single frame.
			for (daNote in notes.members)
			{
				if (daNote == null || !daNote.exists || !daNote.alive)
					continue;

				if (daNote.y > FlxG.height)
				{
					daNote.active = false;
					daNote.visible = false;
				}
				else
				{
					daNote.visible = true;
					daNote.active = true;
				}

				// Scroll direction is the note's business; PlayState only says
				// where the line is and when the song is.
				daNote.scrollTo(strumLine.y, Conductor.songPosition, ClientPrefs.downscroll);

				// A hold gets eaten by the receptor once its head is settled: for
				// the opponent that is the moment it plays, for the player the
				// moment the head was hit (or can no longer be).
				if (daNote.isSustainNote
					&& (!daNote.mustPress || daNote.wasGoodHit || (daNote.prevNote.wasGoodHit && !daNote.canBeHit)))
				{
					daNote.clipSustain(strumLine.y + Note.swagWidth / 2, ClientPrefs.downscroll);
				}

				if (!daNote.mustPress && daNote.wasGoodHit)
				{
					if (!songIsTutorial)
						camZooming = true;

					var altAnim:String = "";

					if (SONG.notes[Math.floor(curStep / 16)] != null)
					{
						if (SONG.notes[Math.floor(curStep / 16)].altAnim)
							altAnim = '-alt';
					}

					switch (Math.abs(daNote.noteData))
					{
						case 0:
							dad.playAnim('singLEFT' + altAnim, true);
						case 1:
							dad.playAnim('singDOWN' + altAnim, true);
						case 2:
							dad.playAnim('singUP' + altAnim, true);
						case 3:
							dad.playAnim('singRIGHT' + altAnim, true);
					}

					dad.holdTimer = 0;

					if (SONG.needsVoices)
						vocals.volume = ClientPrefs.musicLevel();

					daNote.kill();
					notes.remove(daNote, true);
					daNote.destroy();
				}

				// Botplay: note heads and sustain segments hit themselves the
				// moment they cross the line; the player's keys only animate
				// the strums.
				if (ClientPrefs.botplay && daNote.mustPress && !daNote.wasGoodHit
					&& daNote.strumTime <= Conductor.songPosition
					&& (!daNote.isSustainNote || (daNote.prevNote != null && daNote.prevNote.wasGoodHit)))
					goodNoteHit(daNote);

				// Book the miss the moment the note leaves the hit window rather
				// than when it finally slides off screen. Waiting for the sprite to
				// exit meant health/combo reacted ~200ms after the mistake, which
				// reads as input lag to the player.
				if (daNote.mustPress && !ClientPrefs.botplay && !daNote.isSustainNote && !daNote.wasGoodHit && !daNote.missed
					&& daNote.strumTime < Conductor.songPosition - Judgement.hitWindow)
				{
					daNote.missed = true;
					noteMissPass(daNote.noteData, !missedThisFrame);
					missedThisFrame = true;
				}

				var offScreen:Bool = ClientPrefs.downscroll
					? (daNote.y > FlxG.height + daNote.height)
					: (daNote.y < -daNote.height);

				if (offScreen)
				{
					if (daNote.isSustainNote && daNote.wasGoodHit)
					{
						daNote.kill();
						notes.remove(daNote, true);
						daNote.destroy();
					}
					else
					{
						// Only note heads that were never judged get punished here.
						// Vanilla also drained 0.0475 hp per *sustain segment* sliding
						// off, so dropping a single long note could empty the bar.
						if (daNote.mustPress && !ClientPrefs.botplay && !daNote.isSustainNote && !daNote.wasGoodHit && !daNote.missed)
						{
							daNote.missed = true;
							noteMissPass(daNote.noteData, !missedThisFrame);
							missedThisFrame = true;
						}

						daNote.active = false;
						daNote.visible = false;

						daNote.kill();
						notes.remove(daNote, true);
						daNote.destroy();
					}
				}
			}
		}

		if (!inCutscene)
			keyShit();

		#if debug
		if (FlxG.keys.justPressed.ONE)
			endSong();
		#end
	}

	function endSong():Void
	{
		if (scripts != null)
			scripts.onEnd();

		canPause = false;
		FlxG.sound.music.volume = 0;
		vocals.volume = 0;
		if (SONG.validScore)
		{
			#if !switch
			Highscore.saveScore(SONG.song, songScore, storyDifficulty);
			#end
		}

		if (isStoryMode)
		{
			campaignScore += songScore;

			storyPlaylist.remove(storyPlaylist[0]);

			if (storyPlaylist.length <= 0)
			{
				FlxG.sound.playMusic('assets/music/freakyMenu' + TitleState.soundExt);

				transIn = FlxTransitionableState.defaultTransIn;
				transOut = FlxTransitionableState.defaultTransOut;

				FlxG.switchState(new StoryMenuState());

				// if ()
				StoryMenuState.weekUnlocked[Std.int(Math.min(storyWeek + 1, StoryMenuState.weekUnlocked.length - 1))] = true;

				if (SONG.validScore)
				{
					NGio.unlockMedal(60961);
					Highscore.saveWeekScore(storyWeek, campaignScore, storyDifficulty);
				}

				FlxG.save.data.weekUnlocked = StoryMenuState.weekUnlocked;
				FlxG.save.flush();
			}
			else
			{
				var difficulty:String = "";

				if (storyDifficulty == 0)
					difficulty = '-easy';

				if (storyDifficulty == 2)
					difficulty = '-hard';

				trace('LOADING NEXT SONG');
				trace(PlayState.storyPlaylist[0].toLowerCase() + difficulty);

				if (SONG.song.toLowerCase() == 'eggnog')
				{
					var blackShit:FlxSprite = new FlxSprite(-FlxG.width * FlxG.camera.zoom,
						-FlxG.height * FlxG.camera.zoom).makeGraphic(FlxG.width * 3, FlxG.height * 3, FlxColor.BLACK);
					blackShit.scrollFactor.set();
					add(blackShit);
					camHUD.visible = false;

					ClientPrefs.playSfx('assets/sounds/Lights_Shut_off' + TitleState.soundExt);
				}

				FlxTransitionableState.skipNextTransIn = true;
				FlxTransitionableState.skipNextTransOut = true;
				prevCamFollow = camFollow;

				PlayState.SONG = Song.loadFromJson(PlayState.storyPlaylist[0].toLowerCase() + difficulty, PlayState.storyPlaylist[0]);
				FlxG.sound.music.stop();

				FlxG.switchState(new PlayState());
			}
		}
		else
		{
			trace('WENT BACK TO FREEPLAY??');
			FlxG.switchState(new FreeplayState());
		}
	}

	var endingSong:Bool = false;

	/**
	 * Pops the floating judgement text and books the score for a hit.
	 *
	 * @param daRating result of Judgement.rate(); the window maths lives there now,
	 *                 so this function is presentation + bookkeeping only.
	 */
	private function popUpScore(daRating:String):Void
	{
		vocals.volume = ClientPrefs.musicLevel();

		// botplay runs keep the rating popups but add no score
		if (!ClientPrefs.botplay)
			songScore += Judgement.score(daRating);
		scoreDisplay.registerHit(daRating);

		var placement:String = Std.string(combo);

		var coolText:FlxText = new FlxText(0, 0, 0, placement, 32);
		coolText.screenCenter();
		coolText.x = FlxG.width * 0.55;
		//

		var rating:FlxSprite = new FlxSprite();

		var pixelShitPart1:String = "";
		var pixelShitPart2:String = '';

		if (curStage.startsWith('school'))
		{
			pixelShitPart1 = 'weeb/pixelUI/';
			pixelShitPart2 = '-pixel';
		}

		rating.loadGraphic('assets/images/' + pixelShitPart1 + daRating + pixelShitPart2 + ".png");
		rating.screenCenter();
		rating.x = coolText.x - 40;
		rating.y -= 60;
		rating.acceleration.y = 550;
		rating.velocity.y -= FlxG.random.int(140, 175);
		rating.velocity.x -= FlxG.random.int(0, 10);

		var comboSpr:FlxSprite = new FlxSprite().loadGraphic('assets/images/' + pixelShitPart1 + 'combo' + pixelShitPart2 + '.png');
		comboSpr.screenCenter();
		comboSpr.x = coolText.x;
		comboSpr.acceleration.y = 600;
		comboSpr.velocity.y -= 150;

		comboSpr.velocity.x += FlxG.random.int(1, 10);
		add(rating);

		if (!curStage.startsWith('school'))
		{
			rating.setGraphicSize(Std.int(rating.width * 0.7));
			rating.antialiasing = true;
			comboSpr.setGraphicSize(Std.int(comboSpr.width * 0.7));
			comboSpr.antialiasing = true;
		}
		else
		{
			rating.setGraphicSize(Std.int(rating.width * daPixelZoom * 0.7));
			comboSpr.setGraphicSize(Std.int(comboSpr.width * daPixelZoom * 0.7));
		}

		comboSpr.updateHitbox();
		rating.updateHitbox();

		var seperatedScore:Array<Int> = [];

		seperatedScore.push(Math.floor(combo / 100));
		seperatedScore.push(Math.floor((combo - (seperatedScore[0] * 100)) / 10));
		seperatedScore.push(combo % 10);

		var daLoop:Int = 0;
		for (i in seperatedScore)
		{
			var numScore:FlxSprite = new FlxSprite().loadGraphic('assets/images/' + pixelShitPart1 + 'num' + Std.int(i) + pixelShitPart2 + '.png');
			numScore.screenCenter();
			numScore.x = coolText.x + (43 * daLoop) - 90;
			numScore.y += 80;

			if (!curStage.startsWith('school'))
			{
				numScore.antialiasing = true;
				numScore.setGraphicSize(Std.int(numScore.width * 0.5));
			}
			else
			{
				numScore.setGraphicSize(Std.int(numScore.width * daPixelZoom));
			}
			numScore.updateHitbox();

			numScore.acceleration.y = FlxG.random.int(200, 300);
			numScore.velocity.y -= FlxG.random.int(140, 160);
			numScore.velocity.x = FlxG.random.float(-5, 5);

			if (combo >= 10 || combo == 0)
				add(numScore);

			FlxTween.tween(numScore, {alpha: 0}, 0.2, {
				onComplete: function(tween:FlxTween)
				{
					numScore.destroy();
				},
				startDelay: Conductor.crochet * 0.002
			});

			daLoop++;
		}
		/* 
			trace(combo);
			trace(seperatedScore);
		 */

		coolText.text = Std.string(seperatedScore);
		// add(coolText);

		FlxTween.tween(rating, {alpha: 0}, 0.2, {
			startDelay: Conductor.crochet * 0.001
		});

		FlxTween.tween(comboSpr, {alpha: 0}, 0.2, {
			onComplete: function(tween:FlxTween)
			{
				coolText.destroy();
				comboSpr.destroy();

				rating.destroy();
			},
			startDelay: Conductor.crochet * 0.001
		});

		// NOTE: vanilla incremented `curSection` here, once per hit, which made the
		// camera-follow section index race ahead of the song. Removed.
	}

	/**
	 * Resolves input into judgements.
	 *
	 * Vanilla gathered *every* hittable note on screen, sorted them by time, and
	 * judged press #1 against the oldest one — so pressing the correct key could
	 * still register a miss just because another lane had an older note inside
	 * its window. For chords it then looped over all of them, which is how one
	 * tap could burn through several notes, drain health and lock input.
	 *
	 * Now every newly pressed direction resolves exactly one lane, chords fall
	 * out of that naturally, and an empty press only counts as a miss when ghost
	 * tapping is turned off.
	 */
	private function keyShit():Void
	{
		// HOLDING
		var up:Bool = controls.UP;
		var right:Bool = controls.RIGHT;
		var down:Bool = controls.DOWN;
		var left:Bool = controls.LEFT;

		var upP:Bool = controls.UP_P;
		var rightP:Bool = controls.RIGHT_P;
		var downP:Bool = controls.DOWN_P;
		var leftP:Bool = controls.LEFT_P;

		var upR:Bool = controls.UP_R;
		var rightR:Bool = controls.RIGHT_R;
		var downR:Bool = controls.DOWN_R;
		var leftR:Bool = controls.LEFT_R;

		var pressed:Array<Bool> = [leftP, downP, upP, rightP];
		var held:Array<Bool> = [left, down, up, right];

		hitTime = Conductor.songPosition - FlxG.elapsed * 500;

		// FlxG.watch.addQuick('asdfa', upP);
		if (generatedMusic && !ClientPrefs.botplay) // botplay: keys only animate the strums
		{
			if (upP || rightP || downP || leftP)
			{
				boyfriend.holdTimer = 0;

				// At most one empty-press penalty per frame, however many keys
				// were mashed at once.
				var ghostMissed:Bool = false;

				for (data in 0...4)
				{
					if (!pressed[data] && !perfectMode)
						continue;

					var note:Note = findHittableNote(data);

					if (note != null)
						goodNoteHit(note);
					else if (!perfectMode && !ClientPrefs.ghostTapping && !ghostMissed)
					{
						noteMiss(data);
						ghostMissed = true;
					}
				}
			}

			// Sustains: only the segment that has actually reached the strum line,
			// and only once its head was hit.
			for (data in 0...4)
			{
				if (!held[data])
					continue;

				var sustain:Note = findHeldSustain(data);
				if (sustain != null)
					goodNoteHit(sustain);
			}
		}

		// 回 idle 阈值改用 singDuration（Meteoric 同款），与 Character.update 的
		// 兜底逻辑一致，避免两处魔数不一致导致动作时长忽长忽短。
		var bfSingThreshold:Float = Conductor.stepCrochet * 0.0011 * boyfriend.singDuration;
		if (boyfriend.holdTimer > bfSingThreshold && !up && !down && !right && !left)
		{
			if (boyfriend.animation.curAnim != null
				&& boyfriend.animation.curAnim.name.startsWith('sing')
				&& !boyfriend.animation.curAnim.name.endsWith('miss'))
			{
				boyfriend.playAnim('idle');
			}
		}

		// Receptors animate themselves: press/release follow the key, and the
		// confirm clip drops back to idle on its own (see StrumNote.update).
		// Botplay never presses, so its receptors need nothing from here.
		if (!ClientPrefs.botplay)
		{
			playerStrums.forEach(function(strum:StrumNote)
			{
				switch (strum.direction)
				{
					case 0:
						if (leftP) strum.press();
						if (leftR) strum.release();
					case 1:
						if (downP) strum.press();
						if (downR) strum.release();
					case 2:
						if (upP) strum.press();
						if (upR) strum.release();
					case 3:
						if (rightP) strum.press();
						if (rightR) strum.release();
				}
			});
		}
	}

	/**
	 * Closest un-hit note of this direction that sits inside the hit window.
	 *
	 * "Closest" rather than "oldest" on purpose: on a fast jack the player is
	 * almost always aiming at the nearest note, and picking the oldest one is
	 * what made jacks feel like they ate inputs.
	 */
	function findHittableNote(data:Int):Note
	{
		var best:Note = null;
		var bestDist:Float = 0;

		for (note in notes.members)
		{
			if (note == null || !note.alive || !note.exists)
				continue;
			if (!note.mustPress || note.isSustainNote || note.wasGoodHit || note.missed)
				continue;
			if (note.noteData != data)
				continue;

			var diff:Float = note.strumTime - hitTime;
			if (!Judgement.canHit(diff))
				continue;

			var dist:Float = Math.abs(diff);
			if (best == null || dist < bestDist)
			{
				best = note;
				bestDist = dist;
			}
		}

		return best;
	}

	/**
	 * The sustain segment currently under the strum line for a held direction.
	 * Segments only become holdable as they arrive, so holding a key can't
	 * vacuum up the rest of the note in one frame.
	 */
	function findHeldSustain(data:Int):Note
	{
		for (note in notes.members)
		{
			if (note == null || !note.alive || !note.exists)
				continue;
			if (!note.mustPress || !note.isSustainNote || note.wasGoodHit)
				continue;
			if (note.noteData != data)
				continue;
			if (note.prevNote == null || !note.prevNote.wasGoodHit)
				continue;
			if (note.strumTime > Conductor.songPosition + 10)
				continue;
			if (note.strumTime < Conductor.songPosition - Conductor.stepCrochet * 3)
				continue;

			return note;
		}

		return null;
	}

	/** A miss the player caused by pressing a direction with nothing to hit. */
	function noteMiss(direction:Int = 1):Void
	{
		health -= 0.04;
		if (combo > 5)
			gf.playAnim('sad');
		combo = 0;

		songScore -= 10;
		scoreDisplay.registerMiss();

		playMissSound();
		playPlayerMiss(direction);

		if (scripts != null)
			scripts.onNoteMiss(direction);

		// `stunned` is kept for compatibility but no longer gates key handling:
		// vanilla froze input for 5 frames after every miss, which made the next
		// note literally unhittable and turned one mistake into a chain.
		boyfriend.stunned = true;
		new FlxTimer().start(5 / 60, function(tmr:FlxTimer)
		{
			boyfriend.stunned = false;
		});
	}

	/**
	 * A note that scrolled past without being hit. Note-level penalty only: no
	 * input lock, and no per-segment drain for long notes.
	 */
	function noteMissPass(direction:Int = 1, playFeedback:Bool = true):Void
	{
		health -= 0.0475;
		combo = 0;

		songScore -= 10;
		scoreDisplay.registerMiss();

		vocals.volume = 0;

		if (scripts != null)
			scripts.onNoteMiss(direction);

		if (playFeedback)
		{
			playMissSound();
			playPlayerMiss(direction);
		}
	}

	function playMissSound():Void
	{
		ClientPrefs.playSfx('assets/sounds/missnote' + FlxG.random.int(1, 3) + TitleState.soundExt, FlxG.random.float(0.1, 0.2));
	}

	function playPlayerSing(data:Int):Void
	{
		boyfriend.holdTimer = 0; // keeps long notes holding even without keys (botplay)

		switch (data)
		{
			case 0:
				boyfriend.playAnim('singLEFT', true);
			case 1:
				boyfriend.playAnim('singDOWN', true);
			case 2:
				boyfriend.playAnim('singUP', true);
			case 3:
				boyfriend.playAnim('singRIGHT', true);
		}
	}

	function playPlayerMiss(data:Int):Void
	{
		switch (data)
		{
			case 0:
				boyfriend.playAnim('singLEFTmiss', true);
			case 1:
				boyfriend.playAnim('singDOWNmiss', true);
			case 2:
				boyfriend.playAnim('singUPmiss', true);
			case 3:
				boyfriend.playAnim('singRIGHTmiss', true);
		}
	}

	function playerStrumsConfirm(data:Int):Void
	{
		for (strum in playerStrums.members)
		{
			if (strum.direction == data)
				strum.confirm();
		}
	}

	/** One reusable splash per lane — created lazily, never destroyed (see NoteSplash). */
	var splashPool:Array<NoteSplash> = [null, null, null, null];

	function spawnNoteSplash(data:Int):Void
	{
		if (!ClientPrefs.noteSplashes)
			return;

		if (data < 0 || data >= splashPool.length)
			return;

		var strum:StrumNote = playerStrums.members[data];
		if (strum == null)
			return;

		if (splashPool[data] == null)
		{
			splashPool[data] = new NoteSplash(Note.skin);
			splashPool[data].cameras = [camHUD];
			add(splashPool[data]);
		}

		var centre = strum.centre();
		splashPool[data].playAt(centre.x, centre.y, data);
		centre.put();
	}

	function goodNoteHit(note:Note):Void
	{
		if (note.wasGoodHit)
			return;

		var diff:Float = note.strumTime - hitTime;
		note.wasGoodHit = true;
		vocals.volume = ClientPrefs.musicLevel();

		// Sustain segments carry no judgement of their own — they just keep the
		// hold alive and refresh the sing animation.
		if (note.isSustainNote)
		{
			health += 0.002;
			if (health > 2)
				health = 2;
			playPlayerSing(note.noteData);
			playerStrumsConfirm(note.noteData);
			return;
		}

		combo += 1;
		health += 0.023;
		if (health > 2)
			health = 2;

		// Judge against the live clock, not a frame-old cached flag.
		var rating:String = Judgement.rate(diff);
		popUpScore(rating);

		playPlayerSing(note.noteData);
		playerStrumsConfirm(note.noteData);
		ClientPrefs.playHitSound();
		spawnNoteSplash(note.noteData);

		if (scripts != null)
			scripts.onNoteHit(note.noteData, rating);

		note.kill();
		notes.remove(note, true);
		note.destroy();
	}

	var fastCarCanDrive:Bool = true;

	function resetFastCar():Void
	{
		fastCar.x = -12600;
		fastCar.y = FlxG.random.int(140, 250);
		fastCar.velocity.x = 0;
		fastCarCanDrive = true;
	}

	function fastCarDrive()
	{
		ClientPrefs.playSfx('assets/sounds/carPass' + FlxG.random.int(0, 1) + TitleState.soundExt, 0.7);

		fastCar.velocity.x = (FlxG.random.int(170, 220) / FlxG.elapsed) * 3;
		fastCarCanDrive = false;
		new FlxTimer().start(2, function(tmr:FlxTimer)
		{
			resetFastCar();
		});
	}

	var trainMoving:Bool = false;
	var trainFrameTiming:Float = 0;

	var trainCars:Int = 8;
	var trainFinishing:Bool = false;
	var trainCooldown:Int = 0;

	function trainStart():Void
	{
		trainMoving = true;
		if (!trainSound.playing)
			trainSound.play(true);
	}

	var startedMoving:Bool = false;

	/**
	 * Feeds the song-clock readout. `Conductor.songPosition` is milliseconds and
	 * OpenFL reports `FlxSound.length` in milliseconds too, but a streamed track
	 * can answer 0 for the first few frames — so the total is latched once it
	 * becomes positive and never re-read afterwards.
	 */
	function updateSongTimer():Void
	{
		if (songTimer == null)
			return;

		if (songLengthSec <= 0 && FlxG.sound.music != null && FlxG.sound.music.length > 0)
			songLengthSec = FlxG.sound.music.length / 1000;

		var pos:Float = Conductor.songPosition / 1000;
		// The countdown runs the clock negative; clamp so the readout never shows
		// a negative time (the bar stays empty until the song actually starts).
		if (pos < 0) pos = 0;

		songTimer.update(pos, songLengthSec);
	}

	function updateTrainPos():Void
	{
		if (trainSound.time >= 4700)
		{
			startedMoving = true;
			gf.playAnim('hairBlow');
		}

		if (startedMoving)
		{
			phillyTrain.x -= 400;

			if (phillyTrain.x < -2000 && !trainFinishing)
			{
				phillyTrain.x = -1150;
				trainCars -= 1;

				if (trainCars <= 0)
					trainFinishing = true;
			}

			if (phillyTrain.x < -4000 && trainFinishing)
				trainReset();
		}
	}

	function trainReset():Void
	{
		gf.playAnim('hairFall');
		phillyTrain.x = FlxG.width + 200;
		trainMoving = false;
		// trainSound.stop();
		// trainSound.time = 0;
		trainCars = 8;
		trainFinishing = false;
		startedMoving = false;
	}

	function lightningStrikeShit():Void
	{
		ClientPrefs.playSfx('assets/sounds/thunder_' + FlxG.random.int(1, 2) + TitleState.soundExt);
		// the flash itself is what photosensitive players need to be able to turn off
		if (ClientPrefs.flashingLights)
			halloweenBG.animation.play('lightning');

		lightningStrikeBeat = curBeat;
		lightningOffset = FlxG.random.int(8, 24);

		boyfriend.playAnim('scared', true);
		gf.playAnim('scared', true);
	}

	override function stepHit()
	{
		super.stepHit();
		if (SONG.needsVoices)
		{
			if (vocals.time > Conductor.songPosition + 20 || vocals.time < Conductor.songPosition - 20)
			{
				resyncVocals();
			}
		}

		if (scripts != null)
			scripts.onStep(curStep);

		if (dad.curCharacter == 'spooky' && curStep % 4 == 2)
		{
			// dad.dance();
		}
	}

	var lightningStrikeBeat:Int = 0;
	var lightningOffset:Int = 8;

	override function beatHit()
	{
		super.beatHit();

		if (scripts != null)
			scripts.onBeat(curBeat);

		if (generatedMusic)
		{
			notes.sort(FlxSort.byY, FlxSort.DESCENDING);
		}

		if (SONG.notes[Math.floor(curStep / 16)] != null)
		{
			if (SONG.notes[Math.floor(curStep / 16)].changeBPM)
			{
				Conductor.changeBPM(SONG.notes[Math.floor(curStep / 16)].bpm);
				FlxG.log.add('CHANGED BPM!');
			}
			// else
			// Conductor.changeBPM(SONG.bpm);

			// Dad doesnt interupt his own notes：必须检查 dad 当前是否正在 sing，
			// 否则每个 beat 的强制 dance 会把 sing 姿势截断（120BPM 下最多撑 500ms，
			// 表现为「动画播放时间超级短」）。
			if (SONG.notes[Math.floor(curStep / 16)].mustHitSection
				&& (dad.animation.curAnim == null || !dad.animation.curAnim.name.startsWith('sing')))
				dad.dance();
		}
		// FlxG.log.add('change bpm' + SONG.notes[Std.int(curStep / 16)].changeBPM);
		wiggleShit.update(Conductor.crochet);

		// HARDCODING FOR MILF ZOOMS!
		if (curSong.toLowerCase() == 'milf' && curBeat >= 168 && curBeat < 200 && camZooming && FlxG.camera.zoom < 1.35)
		{
			FlxG.camera.zoom += 0.015;
			camHUD.zoom += 0.03;
		}

		if (camZooming && FlxG.camera.zoom < 1.35 && curBeat % 4 == 0)
		{
			FlxG.camera.zoom += 0.015;
			camHUD.zoom += 0.03;
		}

		iconP1.setGraphicSize(Std.int(iconP1.width + 30));
		iconP2.setGraphicSize(Std.int(iconP2.width + 30));

		iconP1.updateHitbox();
		iconP2.updateHitbox();

		// 同样不要打断 GF 自己的歌唱动作
		if (curBeat % gfSpeed == 0
			&& (gf.animation.curAnim == null || !gf.animation.curAnim.name.startsWith('sing')))
		{
			gf.dance();
		}

		if (!boyfriend.animation.curAnim.name.startsWith("sing"))
		{
			boyfriend.playAnim('idle');
		}

		if (curBeat % 8 == 7 && curSong == 'Bopeebo')
		{
			boyfriend.playAnim('hey', true);

			if (SONG.song == 'Tutorial' && dad.curCharacter == 'gf')
			{
				dad.playAnim('cheer', true);
			}
		}

		switch (curStage)
		{
			case 'school':
				bgGirls.dance();

			case 'mall':
				upperBoppers.animation.play('bop', true);
				bottomBoppers.animation.play('bop', true);
				santa.animation.play('idle', true);

			case 'limo':
				grpLimoDancers.forEach(function(dancer:BackgroundDancer)
				{
					dancer.dance();
				});

				if (FlxG.random.bool(10) && fastCarCanDrive)
					fastCarDrive();
			case "philly":
				if (!trainMoving)
					trainCooldown += 1;

				if (curBeat % 4 == 0)
				{
					phillyCityLights.forEach(function(light:FlxSprite)
					{
						light.visible = false;
					});

					curLight = FlxG.random.int(0, phillyCityLights.length - 1);

					phillyCityLights.members[curLight].visible = true;
					// phillyCityLights.members[curLight].alpha = 1;
				}

				if (curBeat % 8 == 4 && FlxG.random.bool(30) && !trainMoving && trainCooldown > 8)
				{
					trainCooldown = FlxG.random.int(-4, 0);
					trainStart();
				}
		}

		if (isHalloween && FlxG.random.bool(10) && curBeat > lightningStrikeBeat + lightningOffset)
		{
			lightningStrikeShit();
		}
	}

	var curLight:Int = 0;
}
