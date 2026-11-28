package states;

import core.ClientPrefs;
import core.Conductor;
import flash.text.TextField;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.addons.display.FlxGridOverlay;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.math.FlxMath;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import lime.utils.Assets;
import objects.Alphabet;
import core.CoolUtil;
import core.Highscore;
import core.WideLayout;
import core.Lang;
import net.NGio;
import chart.Song;

using StringTools;

/**
 * Freeplay UI stays as-is (vanilla 0.2.7.1 + widescreen). The behavioural
 * logic below is ported from FNF-MeteoricEngine's FreeplayState:
 *   - score text rebuilt only when the displayed number changes (GC pressure)
 *   - per-song difficulty memory across selection changes
 *   - mouse wheel / click selection, HOME/END, held-arrow acceleration
 *   - SPACE preview (play/pause, debounced auto-restart on song change)
 *   - short click-swallow window after closing a substate
 *   - menu beat synced to the actual music clock
 */
class FreeplayState extends MusicBeatState
{
	var songs:Array<String> = [];

	var selector:FlxText;
	var curSelected:Int = 0;
	var curDifficulty:Int = 1;

	var scoreText:FlxText;
	var diffText:FlxText;
	var lerpScore:Float = 0;
	var intendedScore:Int = 0;

	private var grpSongs:FlxTypedGroup<Alphabet>;
	private var curPlaying:Bool = false;

	// --- ported behaviour state ---
	/** 分数文本只在显示值变化时重建（静止菜单零字符串分配） */
	var _lastScoreShown:Float = -1;
	/** 每首歌记住上次选的难度（切歌往返不丢） */
	static var lastDiffPerSong:Map<String, Int> = new Map();
	/** 鼠标导航与键盘/手柄导航互斥，避免轻微抖动误选 */
	var mouseActive:Bool = true;
	var mouseLockX:Float = 0;
	var mouseLockY:Float = 0;
	var holdTime:Float = 0;
	var wheelNextStepTime:Int = 0;
	var justClosedSubState:Float = -9999;
	/** 试听（空格）：inst + optional vocals */
	var previewActive:Bool = false;
	var previewVocals:flixel.sound.FlxSound = null;
	var instPlaying:Int = -1;
	var previewRestartPending:Bool = false;
	var lastSelectionTime:Int = 0;
	static var PREVIEW_DEBOUNCE_MS:Int = 180;

	override function create()
	{
		songs = CoolUtil.coolTextFile('assets/data/freeplaySonglist.txt');

		var isDebug:Bool = false;
		#if debug
		isDebug = true;
		#end

		if (StoryMenuState.weekUnlocked[2] || isDebug)
		{
			songs.push('Spookeez');
			songs.push('South');
		}
		if (StoryMenuState.weekUnlocked[3] || isDebug)
		{
			songs.push('Pico');
			songs.push('Philly');
			songs.push('Blammed');
		}
		if (StoryMenuState.weekUnlocked[4] || isDebug)
		{
			songs.push('Satin-Panties');
			songs.push('High');
			songs.push('Milf');
		}
		if (StoryMenuState.weekUnlocked[5] || isDebug)
		{
			songs.push('Cocoa');
			songs.push('Eggnog');
			songs.push('Winter-Horrorland');
		}
		if (StoryMenuState.weekUnlocked[6] || isDebug)
		{
			songs.push('Senpai');
			songs.push('Roses');
			songs.push('Thorns');
		}

		var bg:FlxSprite = new FlxSprite().loadGraphic('assets/images/menuBGBlue.png');
		// 宽屏：铺满逻辑画面
		WideLayout.cover(bg);
		add(bg);

		grpSongs = new FlxTypedGroup<Alphabet>();
		add(grpSongs);

		for (i in 0...songs.length)
		{
			var songText:Alphabet = new Alphabet(0, (70 * i) + 30, songs[i], true, false);
			songText.isMenuItem = true;
			songText.targetY = i;
			grpSongs.add(songText);
		}

		// 宽屏：靠右对齐（右边缘留 12px），不再用 0.7 比例硬算。
		var scoreW:Float = 320;
		scoreText = new FlxText(FlxG.width - scoreW - 12, 5, scoreW, "", 32);
		scoreText.setFormat(Lang.font(), 32, FlxColor.WHITE, RIGHT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		scoreText.antialiasing = true;

		var scoreBG:FlxSprite = new FlxSprite(scoreText.x - 6, 0).makeGraphic(Std.int(scoreW + 16), 66, 0xFF000000);
		scoreBG.alpha = 0.6;
		add(scoreBG);

		diffText = new FlxText(scoreText.x, scoreText.y + 36, 0, "", 24);
		diffText.font = scoreText.font;
		add(diffText);

		add(scoreText);

		if (FlxG.save.data.defaultDiff != null)
			curDifficulty = FlxG.save.data.defaultDiff;

		if (curSelected >= songs.length)
			curSelected = 0;

		// 每首歌恢复上次难度（Meteoric：切歌往返不丢难度选择）
		var key:String = songs[curSelected];
		if (lastDiffPerSong.exists(key))
			curDifficulty = lastDiffPerSong.get(key);

		changeSelection(0, false);
		changeDiff();

		selector = new FlxText();
		selector.size = 40;
		selector.text = ">";

		FlxG.mouse.visible = true;
		super.create();

		// 复位菜单节拍：打完 BPM 不同的歌回来，整屏节拍不跟着那首歌跑。
		Conductor.changeBPM(102);
	}

	override function openSubState(SubState:flixel.FlxSubState)
	{
		super.openSubState(SubState);
	}

	override function closeSubState()
	{
		FlxG.mouse.visible = true;
		changeSelection(0, false);
		justClosedSubState = openfl.Lib.getTimer(); // 关闭后 300ms 内吞掉父界面点击，防穿透
		super.closeSubState();
	}

	override function beatHit()
	{
		super.beatHit();
		// 试听中不做整屏节拍跳动（试听曲目 BPM 与菜单曲不同）
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (FlxG.sound.music != null && FlxG.sound.music.volume < 0.7)
			FlxG.sound.music.volume += 0.5 * FlxG.elapsed;

		// 分数 lerp + 文本变化缓存（性能：静止时完全不重建字符串）
		lerpScore = Math.floor(FlxMath.lerp(lerpScore, intendedScore, FlxMath.bound(elapsed * 24, 0, 1)));
		if (Math.abs(lerpScore - intendedScore) <= 10)
			lerpScore = intendedScore;

		if (lerpScore != _lastScoreShown)
		{
			_lastScoreShown = lerpScore;
			scoreText.text = Lang.t("freeplay.best") + lerpScore;
		}

		var shiftMult:Int = FlxG.keys.pressed.SHIFT ? 3 : 1;

		// 进入曲目只绑 ENTER（键盘）/ ACCEPT（手柄）；空格留给试听。
		var accepted:Bool = FlxG.keys.justPressed.ENTER
			|| (FlxG.gamepads.anyInput() && controls.ACCEPT);

		if (songs.length > 1)
		{
			if (FlxG.keys.justPressed.HOME)
			{
				lockMouse(); curSelected = 0; changeSelection(); holdTime = 0;
			}
			else if (FlxG.keys.justPressed.END)
			{
				lockMouse(); curSelected = songs.length - 1; changeSelection(); holdTime = 0;
			}
			if (controls.UP_P) { lockMouse(); changeSelection(-shiftMult); holdTime = 0; }
			if (controls.DOWN_P) { lockMouse(); changeSelection(shiftMult); holdTime = 0; }

			var holding:Bool = controls.UP || controls.DOWN;
			if (holding)
			{
				lockMouse();
				var checkLastHold:Int = Math.floor((holdTime - 0.5) * 10);
				holdTime += elapsed;
				var checkNewHold:Int = Math.floor((holdTime - 0.5) * 10);
				if (holdTime > 0.5 && checkNewHold - checkLastHold > 0)
					changeSelection((checkNewHold - checkLastHold) * (controls.UP ? -shiftMult : shiftMult));
			}
			else
				holdTime = 0;

			if (FlxG.mouse.wheel != 0)
			{
				mouseActive = true;
				var wd:Int = Std.int(FlxG.mouse.wheel);
				var steps:Int = Std.int(Math.abs(wd));
				if (steps < 1) steps = 1;
				if (steps > 2) steps = 2;
				var dir:Int = wd > 0 ? -1 : 1;
				var now:Int = openfl.Lib.getTimer();
				if (now >= wheelNextStepTime)
				{
					changeSelection(shiftMult * dir * steps);
					wheelNextStepTime = now + 70;
				}
			}

			if (!FlxG.gamepads.anyInput())
			{
				var clickPressed:Bool = FlxG.mouse.justPressed;
				if (openfl.Lib.getTimer() - justClosedSubState < 300)
					clickPressed = false;

				if (!mouseActive)
				{
					var dx:Float = FlxG.mouse.x - mouseLockX;
					var dy:Float = FlxG.mouse.y - mouseLockY;
					if (dx * dx + dy * dy > 10 * 10)
						mouseActive = true;
				}

				var hovered:Int = getHoveredSongID();
				if (hovered >= 0 && clickPressed)
				{
					mouseActive = true;
					if (hovered != curSelected)
					{
						changeSelection(hovered - curSelected);
						holdTime = 0;
					}
					accepted = true;
				}
			}
		}

		if (controls.LEFT_P) changeDiff(-1);
		if (controls.RIGHT_P) changeDiff(1);

		if (controls.BACK)
		{
			if (previewActive) stopPreview();
			FlxG.switchState(new MainMenuState());
		}

		// 空格试听：同曲再按 = 播放/暂停；异曲 = 切歌试听
		if (FlxG.keys.justPressed.SPACE)
		{
			if (previewActive && instPlaying == curSelected)
				togglePreviewPlayPause();
			else
				startPreview();
		}

		// 试听中切歌：180ms 去抖后自动重启（滚轮连滚不每格重载音频）
		if (previewRestartPending && (openfl.Lib.getTimer() - lastSelectionTime) >= PREVIEW_DEBOUNCE_MS)
		{
			previewRestartPending = false;
			if (previewActive) startPreview();
		}

		if (accepted)
		{
			var songLower:String = songs[curSelected].toLowerCase();
			var poop:String = Highscore.formatSong(songLower, curDifficulty);
			PlayState.SONG = Song.loadFromJson(poop, songLower);
			PlayState.isStoryMode = false;
			PlayState.storyDifficulty = curDifficulty;
			if (previewActive) stopPreview(false);
			FlxG.switchState(new PlayState());
			if (FlxG.sound.music != null) FlxG.sound.music.stop();
		}
	}

	inline function lockMouse():Void
	{
		mouseActive = false;
		mouseLockX = FlxG.mouse.x;
		mouseLockY = FlxG.mouse.y;
	}

	/** 鼠标悬停的歌曲下标（-1 = 无），按 Alphabet 行的可视位置判定 */
	function getHoveredSongID():Int
	{
		var i:Int = 0;
		for (item in grpSongs.members)
		{
			if (item.visible && FlxG.mouse.y >= item.y - 35 && FlxG.mouse.y <= item.y + 35
				&& FlxG.mouse.x >= item.x - 40 && FlxG.mouse.x <= item.x + 400)
				return i;
			i++;
		}
		return -1;
	}

	// --- 试听（Meteoric 空格试听，适配本引擎的音频路径） ---
	function startPreview():Void
	{
		previewRestartPending = false;
		if (previewActive && instPlaying == curSelected) return;
		destroyPreviewVocals();
		if (FlxG.sound.music != null) FlxG.sound.music.stop();

		var song:String = songs[curSelected].toLowerCase();
		try
		{
			FlxG.sound.playMusic('assets/music/' + song + '_Inst' + TitleState.soundExt, 0.7);
		}
		catch (e:Dynamic)
		{
			trace('[Freeplay] preview inst not found: ' + song);
			return;
		}

		var vp:String = 'assets/music/' + song + '_Voices' + TitleState.soundExt;
		if (Assets.exists(vp))
		{
			previewVocals = new flixel.sound.FlxSound().loadEmbedded(vp);
			FlxG.sound.list.add(previewVocals);
			previewVocals.volume = 0.7;
			previewVocals.play();
		}
		instPlaying = curSelected;
		previewActive = true;
	}

	function togglePreviewPlayPause():Void
	{
		var m = FlxG.sound.music;
		if (m == null) return;
		if (m.playing)
		{
			m.pause();
			if (previewVocals != null) previewVocals.pause();
		}
		else
		{
			m.resume();
			if (previewVocals != null) previewVocals.resume();
		}
	}

	function stopPreview(restoreMenu:Bool = true):Void
	{
		if (!previewActive) return;
		previewActive = false;
		previewRestartPending = false;
		instPlaying = -1;
		destroyPreviewVocals();
		if (FlxG.sound.music != null) FlxG.sound.music.stop();
		if (restoreMenu)
			FlxG.sound.playMusic('assets/music/freakyMenu' + TitleState.soundExt, 0.7);
	}

	function destroyPreviewVocals():Void
	{
		if (previewVocals != null)
		{
			previewVocals.stop();
			previewVocals.destroy();
		}
		previewVocals = null;
	}

	override function destroy()
	{
		if (previewActive) stopPreview(false); else destroyPreviewVocals();
		FlxG.mouse.visible = false;
		super.destroy();
	}

	function changeDiff(change:Int = 0)
	{
		curDifficulty += change;
		if (curDifficulty < 0) curDifficulty = 2;
		if (curDifficulty > 2) curDifficulty = 0;

		if (songs.length > 0)
			lastDiffPerSong.set(songs[curSelected], curDifficulty);

		#if !switch
		intendedScore = Highscore.getScore(songs[curSelected], curDifficulty);
		#end

		switch (curDifficulty)
		{
			case 0: diffText.text = Lang.t("diff.easy");
			case 1: diffText.text = Lang.t("diff.normal");
			case 2: diffText.text = Lang.t("diff.hard");
		}
	}

	function changeSelection(change:Int = 0, playSound:Bool = true)
	{
		#if !switch
		NGio.logEvent('Fresh');
		#end
		if (playSound)
			ClientPrefs.playSfx('assets/sounds/scrollMenu' + TitleState.soundExt, 0.4);

		curSelected += change;
		if (curSelected < 0) curSelected = songs.length - 1;
		if (curSelected >= songs.length) curSelected = 0;

		#if !switch
		intendedScore = Highscore.getScore(songs[curSelected], curDifficulty);
		#end

		// 每首歌恢复上次难度
		if (lastDiffPerSong.exists(songs[curSelected]))
		{
			curDifficulty = lastDiffPerSong.get(songs[curSelected]);
			diffText.text = switch (curDifficulty)
			{
				case 0: Lang.t("diff.easy");
				case 2: Lang.t("diff.hard");
				default: Lang.t("diff.normal");
			};
		}

		var bullShit:Int = 0;
		for (item in grpSongs.members)
		{
			item.targetY = bullShit - curSelected;
			bullShit++;
			item.alpha = (item.targetY == 0) ? 1 : 0.6;
		}

		if (previewActive && instPlaying != curSelected)
		{
			previewRestartPending = true;
			lastSelectionTime = openfl.Lib.getTimer();
		}
	}
}
