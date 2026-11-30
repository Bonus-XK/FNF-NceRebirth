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
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import lime.utils.Assets;
import objects.Alphabet;
import objects.HealthIcon;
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
	// ===== 视觉布局常量（移植自 Meteoric 的 Freeplay 外观） =====
	// 右上信息面板：歌名 / 角色·周目·序号 / 评级 / 分数 / 难度 / 进度条
	static inline var PANEL_R_W:Float = 500;
	static inline var PANEL_R_H:Float = 160;
	static inline var COL_L_X:Float = 24;    // 左列相对面板的缩进
	static inline var COL_R_X:Float = 300;   // 右列相对面板的缩进
	static inline var COL_R_W:Float = 180;
	// 底部提示条
	static inline var PANEL_B_MARGIN:Float = 40;
	static inline var PANEL_B_H:Float = 48;
	/** 分数条参考满分（引擎无统一满分概念，取 100 万档做相对刻度，不写存档） */
	static inline var SCORE_BAR_MAX:Float = 1000000;
	/** 曲目列表居中时距可用区间左右边缘的留白 */
	static inline var LIST_MARGIN:Float = 20;

	var songs:Array<String> = [];

	var curSelected:Int = 0;
	var curDifficulty:Int = 1;

	var scoreText:FlxText;
	var diffText:FlxText;
	var lerpScore:Float = 0;
	var intendedScore:Int = 0;

	// ===== Meteoric 风格视觉元素 =====
	var songTitleText:FlxText;   // 歌名
	var metaText:FlxText;        // 角色 · 周目 · 序号
	var rankBadge:FlxSprite;     // 评级色块
	var rankText:FlxText;        // 评级字母
	var scoreBarBG:FlxSprite;    // 分数进度条底
	var scoreBarFill:FlxSprite;  // 分数进度条填充
	var bottomPanel:FlxSprite;   // 底部磨砂提示条
	var bottomHint:FlxText;      // 底部提示文字
	var backBtn:FlxSprite;       // 返回按钮（圆形）
	var backBtnLabel:FlxSprite;  // 返回按钮箭头（图形绘制）
	var backBtnGlow:FlxSprite;   // 返回按钮悬停发光
	var bg:FlxSprite;            // 背景（随歌曲颜色染色）
	var intendedColor:Int = 0xFFA9A9B8;
	var colorTween:FlxTween;
	var iconArray:Array<HealthIcon> = [];
	var lerpScoreBar:Float = 0;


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

	/**
	 * 圆角磨砂面板（移植自 Meteoric 的 makePanel）。
	 * unique = true：面板独立位图，避免与同尺寸面板共享位图被重复绘制叠加。
	 */
	function makePanel(x:Float, y:Float, w:Float, h:Float, ?radius:Float = 20, ?fill:Int = null, ?border:Int = null):FlxSprite
	{
		if (fill == null) fill = 0xB4101020;
		if (border == null) border = 0x66FFFFFF;

		// 用像素直接画圆角矩形：与 Meteoric 的 FlxSpriteUtil.drawRoundRect 等价，
		// 但不依赖 Graphics API，宽屏/HD 缩放下边缘更可控。
		var iw:Int = Std.int(w);
		var ih:Int = Std.int(h);
		var bmp = new openfl.display.BitmapData(iw, ih, true, 0x00000000);
		var r0:Float = radius;
		var py:Int = 0;
		while (py < ih)
		{
			var px:Int = 0;
			while (px < iw)
			{
				// 圆角判定：四个角用圆心距离，其余直边
				var inside:Bool = true;
				var cx:Float = -1, cy:Float = -1;
				if (px < r0 && py < r0) { cx = r0 - 0.5; cy = r0 - 0.5; }
				else if (px >= iw - r0 && py < r0) { cx = iw - r0 - 0.5; cy = r0 - 0.5; }
				else if (px < r0 && py >= ih - r0) { cx = r0 - 0.5; cy = ih - r0 - 0.5; }
				else if (px >= iw - r0 && py >= ih - r0) { cx = iw - r0 - 0.5; cy = ih - r0 - 0.5; }

				if (cx >= 0)
				{
					var ddx:Float = px - cx;
					var ddy:Float = py - cy;
					inside = (ddx * ddx + ddy * ddy) <= r0 * r0;
				}

				if (inside)
				{
					// 边缘 1.5px 用描边色
					var edge:Bool = (px < 2 || py < 2 || px >= iw - 2 || py >= ih - 2);
					if (cx >= 0)
					{
						var ddx2:Float = px - cx;
						var ddy2:Float = py - cy;
						var d2:Float = Math.sqrt(ddx2 * ddx2 + ddy2 * ddy2);
						edge = (d2 >= r0 - 1.5);
					}
					bmp.setPixel32(px, py, edge ? border : fill);
				}
				px++;
			}
			py++;
		}

		var spr:FlxSprite = new FlxSprite(x, y);
		spr.loadGraphic(bmp);
		spr.scrollFactor.set();
		return spr;
	}

	/**
	 * 读取歌曲的对手角色名，用于列表行的 HealthIcon。
	 * 直接解析谱面 JSON 的 opponent 字段；读不到就用 'dad'（原版默认）。
	 * 结果缓存，避免每次切歌都读文件。
	 */
	static var _opponentCache:Map<String, String> = new Map();

	function opponentOf(songName:String):String
	{
		if (_opponentCache.exists(songName))
			return _opponentCache.get(songName);

		var result:String = 'dad';
		var lower:String = songName.toLowerCase();
		var path:String = 'assets/data/' + lower + '/' + lower + '.json';
		try
		{
			if (Assets.exists(path))
			{
				var raw:Dynamic = haxe.Json.parse(Assets.getText(path));
				if (raw != null && raw.opponent != null && (raw.opponent : String).length > 0)
					result = raw.opponent;
			}
		}
		catch (e:Dynamic)
		{
			trace('[Freeplay] could not read opponent for ' + songName);
		}
		_opponentCache.set(songName, result);
		return result;
	}

	/** 该歌所属周目序号（-1 = 不在任何周目里）。 */
	function weekOf(songName:String):Int
	{
		for (i in 0...StoryMenuState.weekDataStatic.length)
		{
			var list:Array<Dynamic> = StoryMenuState.weekDataStatic[i];
			for (s in list)
				if (Std.string(s).toLowerCase() == songName.toLowerCase())
					return i;
		}
		return -1;
	}

	/** 同步右上面板的歌名 / 元信息 / 评级徽标 / 难度 / 分数条。 */
	function syncPanel():Void
	{
		// create() 里 changeSelection 可能早于视觉元素建好，逐个判空
		if (songs.length < 1 || curSelected < 0 || curSelected >= songs.length)
			return;
		if (songTitleText == null || metaText == null || rankText == null || rankBadge == null)
			return;

		var songName:String = songs[curSelected];
		songTitleText.text = songName.toUpperCase();
		// 先赋值再量宽，超宽按比例截断（不折行，避免顶掉下一行）
		var maxW:Float = PANEL_R_W - COL_L_X - 20;
		if (songTitleText.width > maxW)
		{
			var keep:Int = Math.floor(songName.length * (maxW / songTitleText.width) * 0.92) - 1;
			if (keep < 4) keep = 4;
			if (keep > songName.length - 1) keep = songName.length - 1;
			songTitleText.text = songName.substr(0, keep) + "...";
		}

		var w:Int = weekOf(songName);
		var weekLabel:String = (w >= 0) ? Lang.t("freeplay.week") + ' ' + (w + 1) : "-";
		metaText.text = opponentOf(songName) + '  ·  ' + weekLabel + '  ·  ' + (curSelected + 1) + '/' + songs.length;

		// 评级：本引擎只存分数，按分数档位给一个相对评级（不新增存档字段）
		var score:Int = intendedScore;
		var rank:String = 'F';
		var rankColor:Int = 0xFF9A9AA8;
		if (score >= 950000) { rank = 'S'; rankColor = 0xFFFFD166; }
		else if (score >= 850000) { rank = 'A'; rankColor = 0xFF5DD39E; }
		else if (score >= 700000) { rank = 'B'; rankColor = 0xFF4A90E2; }
		else if (score >= 500000) { rank = 'C'; rankColor = 0xFFFFB27A; }
		else if (score > 0) { rank = 'D'; rankColor = 0xFFB79CFF; }
		rankText.text = rank;
		rankBadge.color = rankColor;

		// 分数进度条
		var ratio:Float = FlxMath.bound(score / SCORE_BAR_MAX, 0, 1);
		scoreBarFill.scale.x = (ratio <= 0.001) ? 0.001 : ratio;
		scoreBarFill.updateHitbox();

		// 背景染色：按周目取颜色，读不到就用默认灰蓝
		var newColor:Int = weekColor(w);
		if (newColor != intendedColor)
		{
			if (colorTween != null) colorTween.cancel();
			intendedColor = newColor;
			colorTween = FlxTween.color(bg, 0.6, bg.color, intendedColor, {
				onComplete: function(_) colorTween = null
			});
		}
	}

	/** 周目主题色（Meteoric songColors 的等效实现，不引入 mod 系统）。 */
	static var WEEK_COLORS:Array<Int> = [
		0xFF4A3A6B, // tutorial
		0xFF6B4A9E, // week 1
		0xFF9E5A3A, // week 2
		0xFF3A5A8C, // week 3
		0xFF8C3A6B, // week 4
		0xFF3A6B6B, // week 5
		0xFF6B6B3A  // week 6
	];

	function weekColor(w:Int):Int
	{
		if (w < 0 || w >= WEEK_COLORS.length)
			return 0xFF7A7A9E;
		return WEEK_COLORS[w];
	}

	/** 建一个自动宽度、不折行的 FlxText（Meteoric UI 规范 §2.1）。 */
	function makeText(x:Float, y:Float, size:Int, color:FlxColor, ?border:Int = 2):FlxText
	{
		var t:FlxText = new FlxText(x, y, 0, "", size);
		t.setFormat(Lang.font(), size, color, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		t.borderSize = border;
		t.wordWrap = false;
		t.textField.x = 1;
		t.textField.y = 1;
		t.antialiasing = true;
		t.scrollFactor.set();
		return t;
	}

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

		// 背景：随歌曲颜色染色（Meteoric songColors 效果）
		bg = new FlxSprite().loadGraphic('assets/images/menuDesat.png');
		WideLayout.cover(bg);
		bg.color = intendedColor;
		add(bg);

		grpSongs = new FlxTypedGroup<Alphabet>();
		add(grpSongs);

		for (i in 0...songs.length)
		{
			var songText:Alphabet = new Alphabet(0, (70 * i) + 30, songs[i], true, false);
			songText.isMenuItem = true;
			songText.targetY = i;
			// 列表在左上方面板之外的水平区间居中（右上方板占 x>=FlxG.width-500）
			// 居中基准 = 整个逻辑画面正中（用户要求：列表在屏幕最中间）。
			songText.centerLeft = 0;
			songText.centerRight = FlxG.width;
			songText.centerBetween = true;
			grpSongs.add(songText);

			// 每首歌的对手图标跟随该行（移植 Meteoric 的 HealthIcon 列表）
			var icon:HealthIcon = new HealthIcon(opponentOf(songs[i]));
			icon.visible = false;
			iconArray.push(icon);
			add(icon);
		}

		// ---- 右上信息面板：歌名 / 角色·周目·序号 / 评级 / 分数 / 难度 / 进度条 ----
		var panelX:Float = FlxG.width - PANEL_R_W;
		var rPanel:FlxSprite = makePanel(panelX, 0, PANEL_R_W, PANEL_R_H, 0, 0x99000000, FlxColor.TRANSPARENT);
		add(rPanel);

		songTitleText = makeText(panelX + COL_L_X, 14, 24, FlxColor.WHITE);
		add(songTitleText);

		metaText = makeText(panelX + COL_L_X, 50, 15, 0xFFA9A9B8, 1);
		add(metaText);

		rankBadge = new FlxSprite(panelX + COL_L_X, 78).makeGraphic(44, 44, 0xFF9A9AA8, true);
		rankBadge.scrollFactor.set();
		add(rankBadge);

		rankText = makeText(panelX + COL_L_X + 8, 84, 26, FlxColor.WHITE);
		add(rankText);

		scoreText = makeText(panelX + COL_R_X, 14, 19, 0xFFFFD166);
		add(scoreText);

		diffText = makeText(panelX + COL_R_X, 44, 17, FlxColor.WHITE);
		add(diffText);

		// 分数进度条
		scoreBarBG = new FlxSprite(panelX + COL_R_X, 78).makeGraphic(Std.int(COL_R_W), 8, 0x40FFFFFF, true);
		scoreBarBG.scrollFactor.set();
		add(scoreBarBG);
		scoreBarFill = new FlxSprite(panelX + COL_R_X, 78).makeGraphic(1, 8, 0xFFFFD166, true);
		scoreBarFill.scrollFactor.set();
		add(scoreBarFill);

		// ---- 底部磨砂提示条 ----
		bottomPanel = makePanel(PANEL_B_MARGIN, FlxG.height - PANEL_B_H - 10, FlxG.width - PANEL_B_MARGIN * 2, PANEL_B_H, 14);
		add(bottomPanel);
		bottomHint = makeText(PANEL_B_MARGIN + 20, FlxG.height - PANEL_B_H - 10 + 14, 14, 0xFFA9A9B8, 1);
		bottomHint.text = Lang.t("freeplay.hint");
		add(bottomHint);

		// ---- 返回按钮（圆形，悬停发光） ----
		backBtnGlow = new FlxSprite(34, 6);
		var glowBmp = new openfl.display.BitmapData(76, 76, true, 0x00000000);
		var gy:Int = 0;
		while (gy < 76)
		{
			var gx:Int = 0;
			while (gx < 76)
			{
				var dx2:Float = gx - 37.5;
				var dy2:Float = gy - 37.5;
				var d2:Float = Math.sqrt(dx2 * dx2 + dy2 * dy2);
				if (d2 <= 28)
					glowBmp.setPixel32(gx, gy, 0x4AFFFFFF);
				else if (d2 <= 35)
					glowBmp.setPixel32(gx, gy, 0x18FFFFFF);
				gx++;
			}
			gy++;
		}
		backBtnGlow.loadGraphic(glowBmp);
		backBtnGlow.alpha = 0;
		backBtnGlow.scrollFactor.set();
		add(backBtnGlow);

		// 圆形按钮同样直接写像素，避免 Graphics API 在 HD 缩放下发虚。
		backBtn = new FlxSprite(44, 16);
		var btnBmp = new openfl.display.BitmapData(56, 56, true, 0x00000000);
		var by:Int = 0;
		while (by < 56)
		{
			var bx:Int = 0;
			while (bx < 56)
			{
				var ddx:Float = bx - 27.5;
				var ddy:Float = by - 27.5;
				var dist:Float = Math.sqrt(ddx * ddx + ddy * ddy);
				if (dist <= 27.5)
				{
					// 边缘 1.5px 画亮边，内部填低透明白底
					var px32:Int = (dist >= 26) ? 0x8CFFFFFF : 0x22FFFFFF;
					btnBmp.setPixel32(bx, by, px32);
				}
				bx++;
			}
			by++;
		}
		backBtn.loadGraphic(btnBmp);
		backBtn.scrollFactor.set();
		add(backBtn);

		// 箭头用像素直接填充绘制：makeGraphic+drawLine 在该引擎的位图复用下会残留彩色伪影。
		backBtnLabel = new FlxSprite(44 + 20, 16 + 24);
		var arrowBmp = new openfl.display.BitmapData(16, 16, true, 0x00000000);
		var idx:Int = 0;
		while (idx < 7)
		{
			arrowBmp.setPixel32(10 - idx, 3 + idx, 0xFFFFFFFF);
			arrowBmp.setPixel32(10 - idx, 11 + idx, 0xFFFFFFFF);
			arrowBmp.setPixel32(9 - idx, 3 + idx, 0xFFFFFFFF);
			arrowBmp.setPixel32(9 - idx, 11 + idx, 0xFFFFFFFF);
			idx++;
		}
		backBtnLabel.loadGraphic(arrowBmp);
		backBtnLabel.scrollFactor.set();
		add(backBtnLabel);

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

		// 图标跟随 / 分数条插值 / 返回按钮悬停
		updateVisuals(elapsed);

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

	/**
	 * 每帧同步视觉元素：图标跟随歌曲行、分数条插值、返回按钮悬停发光。
	 * 所有位移都基于真实 elapsed，避免帧率变化时快慢不一。
	 */
	function updateVisuals(elapsed:Float):Void
	{
		// [probe] 一次性打印所有行的居中误差
		// 图标跟着对应歌曲行移动，仅显示可见范围内的行
		for (i in 0...grpSongs.members.length)
		{
			if (i >= iconArray.length) break;
			var item:Alphabet = grpSongs.members[i];
			var icon:HealthIcon = iconArray[i];
			if (item == null || icon == null) continue;

			// 行在屏幕外就不显示图标（Alphabet 的 y 已由平滑曲线驱动）
			var onScreen:Bool = item.y > -80 && item.y < FlxG.height + 80;
			icon.visible = onScreen && item.alpha > 0.05;
			if (icon.visible)
			{
				// 图标贴在行文字左缘（居中后仍跟随该行，不会跑到列表外）
				icon.setPosition(item.x - icon.width - 8, item.y + (item.height - icon.height) * 0.5);
				icon.alpha = item.alpha;
			}
		}

		// 分数条平滑逼近目标比例
		if (scoreBarFill != null)
		{
			var target:Float = FlxMath.bound(intendedScore / SCORE_BAR_MAX, 0, 1);
			lerpScoreBar = FlxMath.lerp(lerpScoreBar, target, Math.min(1, elapsed * 10));
			var sx:Float = (lerpScoreBar <= 0.001) ? 0.001 : lerpScoreBar;
			if (Math.abs(scoreBarFill.scale.x - sx) > 0.0005)
			{
				scoreBarFill.scale.x = sx;
				scoreBarFill.updateHitbox();
			}
		}

		// 返回按钮：鼠标悬停发光 + 点击返回
		if (backBtn != null)
		{
			var mx:Float = FlxG.mouse.x;
			var my:Float = FlxG.mouse.y;
			var dx:Float = mx - (backBtn.x + 28);
			var dy:Float = my - (backBtn.y + 28);
			var over:Bool = (dx * dx + dy * dy) <= 28 * 28;
			backBtnGlow.alpha = FlxMath.lerp(backBtnGlow.alpha, over ? 1 : 0, Math.min(1, elapsed * 14));

			if (over && FlxG.mouse.justPressed && (openfl.Lib.getTimer() - justClosedSubState) >= 300)
			{
				ClientPrefs.playSfx('assets/sounds/cancelMenu' + TitleState.soundExt, 0.7);
				if (previewActive) stopPreview();
				FlxG.switchState(new MainMenuState());
			}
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
			// 命中区按行的实际左右缘扩展（居中后行宽随歌名变化，不能用固定 400）
			if (item.visible && FlxG.mouse.y >= item.y - 35 && FlxG.mouse.y <= item.y + 35
				&& FlxG.mouse.x >= item.x - 56 && FlxG.mouse.x <= item.x + item.width + 40)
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

		// 难度变了，对应难度的最高分不同 → 刷新面板与进度条
		syncPanel();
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
			item.targetAlpha = (item.targetY == 0) ? 1 : 0.6;
		}

		// 面板信息 / 评级 / 分数条 / 背景色 全部随选择刷新
		syncPanel();

		if (previewActive && instPlaying != curSelected)
		{
			previewRestartPending = true;
			lastSelectionTime = openfl.Lib.getTimer();
		}
	}
}
