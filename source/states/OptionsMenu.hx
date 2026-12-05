package states;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.system.scaleModes.RebirthScaleMode;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.math.FlxMath;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import core.ClientPrefs;
import core.Conductor;
import core.WideLayout;
import core.Highscore;
import core.Lang;

/**
 * Options screen, laid out like the official 0.8 rewrite:
 *
 *  - a root page listing the categories as large centred text, and
 *  - a preferences page where every row is "control + label" (a checkbox sprite
 *    for toggles, a right-aligned value for numbers / enums). The selected row
 *    is indented slightly and highlighted, and a description box is pinned to
 *    the bottom.
 *
 * The old screen was a flat text list with the value glued onto the label, so
 * nothing could be toggled, dragged or scrolled.
 *
 * All values live in ClientPrefs; this file only presents them.
 */
class OptionsMenu extends MusicBeatState
{
	// --- pages -------------------------------------------------------------
	static inline var PAGE_MAIN:Int = 0;
	static inline var PAGE_PREFS:Int = 1;

	// --- row kinds ---------------------------------------------------------
	static inline var KIND_ACTION:Int = 0;
	static inline var KIND_BOOL:Int = 1;
	static inline var KIND_NUMBER:Int = 2;
	static inline var KIND_ENUM:Int = 3;

	/** Remembered so switching language can rebuild the screen in place. */
	static var rememberedPage:Int = PAGE_MAIN;
	static var rememberedIndex:Int = 0;

	/** Debug hook (AutoJump --state=prefs): open straight on a given page. */
	public static var pendingPage:Int = -1;

	// layout, in the 1280x720 design space
	static inline var MAIN_TOP:Float = 130;
	static inline var MAIN_ROW_H:Float = 96;
	static inline var PREF_TOP:Float = 96;
	static inline var PREF_ROW_H:Float = 108;
	static inline var VIEW_TOP:Float = 70;
	static inline var VIEW_BOTTOM:Float = 560;
	/** Label / control columns. Control sits left of the label, like the original. */
	static inline var CTRL_RIGHT:Float = 430;
	static inline var LABEL_X:Float = 466;
	static inline var HIGHLIGHT_X:Float = 258;
	static inline var HIGHLIGHT_W:Float = 764;
	static inline var INDENT:Float = 26;

	var page:Int = PAGE_MAIN;
	var curSelected:Int = 0;

	var rows:Array<OptionRow> = [];
	var content:FlxTypedGroup<FlxSprite>;

	var descBox:FlxSprite;
	var descText:FlxText;
	var hintText:FlxText;

	var scroll:Float = 0;
	var targetScroll:Float = 0;
	var resetArmed:Bool = false;

	override function create()
	{
		ClientPrefs.load();

		var bg:FlxSprite = new FlxSprite(-80).loadGraphic('assets/images/menuDesat.png');
		bg.scrollFactor.set();
		bg.setGraphicSize(Std.int(bg.width * 1.1));
		bg.updateHitbox();
		bg.color = 0xFF8f6bd8;
		// 宽屏：铺满逻辑画面
		WideLayout.cover(bg);
		add(bg);

		content = new FlxTypedGroup<FlxSprite>();
		add(content);

		descBox = new FlxSprite((FlxG.width - 1040) * 0.5, 586).makeGraphic(1, 1, FlxColor.BLACK);
		descBox.alpha = 0.55;
		descBox.setGraphicSize(1040, 74);
		descBox.updateHitbox();
		descBox.scrollFactor.set();
		add(descBox);

		descText = new FlxText(120, 604, 1040, "", 22);
		descText.setFormat(Lang.font(), 22, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		descText.antialiasing = true;
		descText.scrollFactor.set();
		add(descText);

		hintText = new FlxText(0, FlxG.height - 34, FlxG.width, "", 15);
		hintText.setFormat(Lang.font(), 15, 0xFFB0B0B0, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		hintText.antialiasing = true;
		hintText.scrollFactor.set();
		add(hintText);

		page = (pendingPage >= 0) ? pendingPage : rememberedPage;
		pendingPage = -1;
		buildPage();

		super.create();

		changeSelection(rememberedIndex, 0);
	}

	// =====================================================================
	// pages
	// =====================================================================

	function buildPage():Void
	{
		for (row in rows)
			row.dispose();
		content.clear();
		rows = [];

		scroll = 0;
		targetScroll = 0;

		if (page == PAGE_MAIN)
			buildMainPage();
		else
			buildPrefsPage();

		layoutRows();
		refreshTexts();
	}

	function buildMainPage():Void
	{
		addAction(Lang.t("opt.preferences"), Lang.t("desc.preferences"), function()
		{
			page = PAGE_PREFS;
			rememberedPage = PAGE_PREFS;
			buildPage();
			changeSelection(0, 0);
		}, 42);

		addAction(Lang.t("opt.lag"), Lang.t("desc.lag"), function()
		{
			ClientPrefs.save();
			FlxG.switchState(new LatencyState());
		}, 42);

		addAction(Lang.t("opt.reset"), Lang.t("desc.reset"), function()
		{
			if (!resetArmed)
			{
				resetArmed = true;
				ClientPrefs.playSfx('assets/sounds/confirmMenu' + TitleState.soundExt, 0.7);
				rows[curSelected].desc = Lang.t("desc.resetArmed");
			}
			else
			{
				Highscore.songScores = new Map();
				FlxG.save.data.songScores = null;
				FlxG.save.flush();
				resetArmed = false;
				ClientPrefs.playSfx('assets/sounds/confirmMenu' + TitleState.soundExt, 0.7);
				rows[curSelected].desc = Lang.t("desc.resetDone");
			}
			refreshTexts();
		}, 42);

		addAction(Lang.t("opt.exit"), Lang.t("desc.exit"), function()
		{
			leave();
		}, 42);
	}

	function buildPrefsPage():Void
	{
		// ---- gameplay ----
		addToggle(Lang.t("opt.downscroll"), Lang.t("desc.downscroll"), function() return ClientPrefs.downscroll, function(v:Bool)
		{
			ClientPrefs.downscroll = v;
			if (v) ClientPrefs.middlescroll = false; // the two layouts are exclusive
			ClientPrefs.save();
		});

		addToggle(Lang.t("opt.middlescroll"), Lang.t("desc.middlescroll"), function() return ClientPrefs.middlescroll, function(v:Bool)
		{
			ClientPrefs.middlescroll = v;
			if (v) ClientPrefs.downscroll = false;
			ClientPrefs.save();
		});

		addToggle(Lang.t("opt.ghost"), Lang.t("desc.ghost"), function() return ClientPrefs.ghostTapping, function(v:Bool)
		{
			ClientPrefs.ghostTapping = v;
			ClientPrefs.save();
		});

		addToggle(Lang.t("opt.botplay"), Lang.t("desc.botplay"), function() return ClientPrefs.botplay, function(v:Bool)
		{
			ClientPrefs.botplay = v;
			ClientPrefs.save();
		});

		addToggle(Lang.t("opt.splashes"), Lang.t("desc.splashes"), function() return ClientPrefs.noteSplashes, function(v:Bool)
		{
			ClientPrefs.noteSplashes = v;
			ClientPrefs.save();
		});

		addToggle(Lang.t("opt.flash"), Lang.t("desc.flash"), function() return ClientPrefs.flashingLights, function(v:Bool)
		{
			ClientPrefs.flashingLights = v;
			ClientPrefs.save();
		});

		addToggle(Lang.t("opt.hitsound"), Lang.t("desc.hitsound"), function() return ClientPrefs.hitsounds, function(v:Bool)
		{
			ClientPrefs.hitsounds = v;
			ClientPrefs.save();
			if (v) ClientPrefs.playHitSound();
		});

		// ---- audio ----
		addPercent(Lang.t("opt.hitsoundvol"), Lang.t("desc.hitsoundvol"), function() return ClientPrefs.hitsoundVolume,
			function(v:Float)
			{
				ClientPrefs.hitsoundVolume = v;
				ClientPrefs.save();
				ClientPrefs.playHitSound();
			});

		addPercent(Lang.t("opt.volume"), Lang.t("desc.volume"), function() return ClientPrefs.masterVolume, function(v:Float)
		{
			ClientPrefs.masterVolume = v;
			ClientPrefs.applyVolumes();
			ClientPrefs.save();
		});

		addPercent(Lang.t("opt.musicvol"), Lang.t("desc.musicvol"), function() return ClientPrefs.musicVolume, function(v:Float)
		{
			ClientPrefs.musicVolume = v;
			ClientPrefs.applyVolumes();
			ClientPrefs.save();
		});

		addPercent(Lang.t("opt.sfxvol"), Lang.t("desc.sfxvol"), function() return ClientPrefs.sfxVolume, function(v:Float)
		{
			ClientPrefs.sfxVolume = v;
			ClientPrefs.save();
			ClientPrefs.playSfx('assets/sounds/scrollMenu' + TitleState.soundExt, 0.5);
		});

		// ---- timing ----
		addNumber(Lang.t("opt.offset"), Lang.t("desc.offset"), function() return Conductor.offset, function(v:Float)
		{
			Conductor.offset = v;
			ClientPrefs.save();
		}, -200, 200, 1, function(v:Float) return (v > 0 ? "+" : "") + Std.int(v) + " ms");

		// ---- video ----
		addToggle(Lang.t("opt.showfps"), Lang.t("desc.showfps"), function() return ClientPrefs.showFPS, function(v:Bool)
		{
			ClientPrefs.showFPS = v;
			ClientPrefs.save();
			#if !mobile
			if (Main.fpsHud != null)
				Main.fpsHud.visible = v;
			#end
		});

		addToggle(Lang.t("opt.unlockfps"), Lang.t("desc.unlockfps"), function() return ClientPrefs.unlockedFramerate, function(v:Bool)
		{
			ClientPrefs.unlockedFramerate = v;
			ClientPrefs.applyFramerate();
			ClientPrefs.save();
		});

		addNumber(Lang.t("opt.targetfps"), Lang.t("desc.targetfps"), function() return ClientPrefs.targetFramerate, function(v:Float)
		{
			ClientPrefs.targetFramerate = Std.int(v);
			ClientPrefs.applyFramerate();
			ClientPrefs.save();
		}, 60, 1000, 10, function(v:Float) return Std.int(v) + " fps");

		addToggle(Lang.t("opt.widescreen"), Lang.t("desc.widescreen"), function() return ClientPrefs.wideScreen, function(v:Bool)
		{
			ClientPrefs.wideScreen = v;
			// 立即切换缩放模式；新打开的界面按新逻辑分辨率排版。
			RebirthScaleMode.apply();
			ClientPrefs.save();
		});

		#if desktop
		addToggle(Lang.t("opt.highdpi"), Lang.t("desc.highdpi"), function() return ClientPrefs.highDPIRender, function(v:Bool)
		{
			ClientPrefs.highDPIRender = v;
			ClientPrefs.applyHighDPIRenderMode();
			ClientPrefs.save();
		});

		addToggle(Lang.t("opt.gfxmem"), Lang.t("desc.gfxmem"), function() return ClientPrefs.gfxCpuRelease, function(v:Bool)
		{
			ClientPrefs.gfxCpuRelease = v;
			ClientPrefs.save();
		});
		#end

		// ---- misc ----
		addEnum(Lang.t("opt.diff"), Lang.t("desc.diff"), [Lang.t("diff.easy"), Lang.t("diff.normal"), Lang.t("diff.hard")], function()
		{
			var saved:Dynamic = FlxG.save.data.defaultDiff;
			return (saved == null) ? 1 : (saved : Int);
		}, function(i:Int)
		{
			FlxG.save.data.defaultDiff = i;
			FlxG.save.flush();
		});

		addEnum(Lang.t("opt.lang"), Lang.t("desc.lang"), [Lang.displayName("en"), Lang.displayName("zh")], function()
		{
			return Lang.current == "zh" ? 1 : 0;
		}, function(i:Int)
		{
			var code:String = (i == 1) ? "zh" : "en";
			if (code == Lang.current)
				return;

			// rebuild the whole state so the font and every label follow the language
			rememberedPage = PAGE_PREFS;
			rememberedIndex = curSelected;
			Lang.current = code;
			FlxG.resetState();
		});
	}

	// =====================================================================
	// row construction
	// =====================================================================

	function addAction(label:String, desc:String, onActivate:Void->Void, size:Int = 28):Void
	{
		var row = newRow(KIND_ACTION, label, desc, size);
		row.onActivate = onActivate;
	}

	function addToggle(label:String, desc:String, get:Void->Bool, set:Bool->Void):Void
	{
		var row = newRow(KIND_BOOL, label, desc);
		row.isChecked = get;
		row.onActivate = function()
		{
			var value:Bool = !row.isChecked();
			set(value);
			row.setCheck(value);
			ClientPrefs.playSfx('assets/sounds/scrollMenu' + TitleState.soundExt, 0.5);
		};
		row.setCheck(row.isChecked());
	}

	function addNumber(label:String, desc:String, get:Void->Float, set:Float->Void, min:Float, max:Float, step:Float,
			fmt:Float->String):Void
	{
		var row = newRow(KIND_NUMBER, label, desc);
		row.min = min;
		row.max = max;
		row.step = step;
		row.getValue = get;
		row.setValue = set;
		row.format = fmt;
		row.onAdjust = function(dir:Int)
		{
			var next:Float = get() + dir * step;
			if (next > max) next = max;
			if (next < min) next = min;
			if (next == get()) return;
			set(next);
			ClientPrefs.playSfx('assets/sounds/scrollMenu' + TitleState.soundExt, 0.35);
		};
	}

	function addPercent(label:String, desc:String, get:Void->Float, set:Float->Void):Void
	{
		addNumber(label, desc, get, set, 0, 1, 0.05, function(v:Float) return Std.int(Math.round(v * 100)) + "%");
	}

	function addEnum(label:String, desc:String, options:Array<String>, getIndex:Void->Int, setIndex:Int->Void):Void
	{
		var row = newRow(KIND_ENUM, label, desc);
		row.options = options;
		row.getIndex = getIndex;
		row.setIndex = setIndex;
		row.onAdjust = function(dir:Int)
		{
			var count:Int = options.length;
			var next:Int = (getIndex() + dir) % count;
			if (next < 0) next += count;
			setIndex(next);
			ClientPrefs.playSfx('assets/sounds/scrollMenu' + TitleState.soundExt, 0.35);
		};
	}

	function newRow(kind:Int, label:String, desc:String, size:Int = 28):OptionRow
	{
		var row = new OptionRow();
		row.kind = kind;
		row.desc = desc;
		row.mainRow = (page == PAGE_MAIN);

		var count:Int = rows.length;
		row.y = row.mainRow ? (MAIN_TOP + count * MAIN_ROW_H) : (PREF_TOP + count * PREF_ROW_H);

		row.highlight = new FlxSprite(0, 0).makeGraphic(1, 1, FlxColor.WHITE);
		row.highlight.alpha = 0;
		row.highlight.setGraphicSize(row.mainRow ? 780 : HIGHLIGHT_W, row.mainRow ? 72 : 64);
		row.highlight.updateHitbox();
		row.highlight.scrollFactor.set();
		content.add(row.highlight);

		row.label = new FlxText(0, 0, 0, label, size);
		row.label.setFormat(Lang.font(), size, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		row.label.antialiasing = true;
		row.label.scrollFactor.set();
		content.add(row.label);

		if (kind == KIND_NUMBER || kind == KIND_ENUM)
		{
			row.valueText = new FlxText(0, 0, 0, "", 26);
			row.valueText.setFormat(Lang.font(), 26, 0xFFFFFFFF, RIGHT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			row.valueText.antialiasing = true;
			row.valueText.scrollFactor.set();
			content.add(row.valueText);
		}
		else if (kind == KIND_BOOL)
		{
			// Drawn rather than using the checkboxThingie atlas: those frames are
			// authored for the official row metrics (140x225 with a tick that
			// overshoots the box), which collides with neighbouring rows here.
			row.check = new FlxSprite();
			row.check.scrollFactor.set();
			content.add(row.check);
			row.setCheck(false);
		}

		rows.push(row);
		return row;
	}

	// =====================================================================
	// layout / rendering
	// =====================================================================

	function layoutRows(?elapsed:Float = 0):Void
	{
		// Framerate-independent highlight fade. The old fixed 0.35 per call
		// snapped at 1000fps because layoutRows runs every frame here.
		var fade:Float = (elapsed > 0)
			? 1 - Math.pow(1 - 0.35, elapsed * 60)
			: 0.35;
		for (i in 0...rows.length)
		{
			var row = rows[i];
			var selected:Bool = (i == curSelected);
			var indent:Float = selected ? INDENT : 0;
			var ry:Float = row.y - scroll;

			row.label.color = selected ? FlxColor.WHITE : 0xFFADADAD;
			row.label.y = ry + (row.mainRow ? 0 : 8);

			if (row.mainRow)
			{
				row.label.x = (FlxG.width - row.label.width) * 0.5 + indent;
				row.highlight.x = (FlxG.width - row.highlight.width) * 0.5;
				row.highlight.y = ry - 6;
			}
			else
			{
				row.label.x = LABEL_X + indent;
				row.highlight.x = HIGHLIGHT_X;
				row.highlight.y = ry - 6;
			}

			// highlight fades in for the selected row only
			row.highlight.alpha = FlxMath.lerp(row.highlight.alpha, selected ? 0.14 : 0, fade);

			if (row.valueText != null)
			{
				row.valueText.text = (row.kind == KIND_ENUM)
					? row.options[Std.int(FlxMath.bound(row.getIndex(), 0, row.options.length - 1))]
					: row.format(row.getValue());
				row.valueText.color = selected ? FlxColor.WHITE : 0xFFADADAD;
				row.valueText.y = ry + 10;
				row.valueText.x = CTRL_RIGHT - row.valueText.width - indent;
			}

			if (row.check != null)
			{
				row.check.x = CTRL_RIGHT - row.check.width - 20 - indent;
				row.check.y = ry - 3;
				row.check.alpha = selected ? 1 : 0.75;
			}
		}
	}

	function refreshTexts():Void
	{
		if (curSelected >= 0 && curSelected < rows.length)
			descText.text = rows[curSelected].desc;

		hintText.text = (page == PAGE_MAIN)
			? Lang.t("hint.main")
			: Lang.t("hint.prefs");
	}

	// =====================================================================
	// input
	// =====================================================================

	function changeSelection(delta:Int, ?playSound:Int = 1):Void
	{
		if (rows.length == 0)
			return;

		curSelected += delta;
		if (curSelected < 0) curSelected = rows.length - 1;
		if (curSelected >= rows.length) curSelected = 0;
		rememberedIndex = curSelected;

		if (playSound == 1)
			ClientPrefs.playSfx('assets/sounds/scrollMenu' + TitleState.soundExt, 0.4);

		layoutRows();
		refreshTexts();
	}

	/** Keeps the selected row inside the visible band by scrolling the group. */
	function updateScroll(elapsed:Float):Void
	{
		if (curSelected < 0 || curSelected >= rows.length)
			return;

		var row = rows[curSelected];
		var top:Float = row.y - scroll;
		var bottom:Float = top + (row.mainRow ? 64 : 68);

		if (top < VIEW_TOP)
			targetScroll = row.y - VIEW_TOP;
		else if (bottom > VIEW_BOTTOM)
			targetScroll = row.y + (bottom - top) - VIEW_BOTTOM;

		if (targetScroll < 0) targetScroll = 0;

		scroll = FlxMath.lerp(scroll, targetScroll, Math.min(1, elapsed * 12));
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (controls.UP_P)
			changeSelection(-1);
		if (controls.DOWN_P)
			changeSelection(1);

		if (controls.LEFT_P || controls.RIGHT_P)
		{
			var dir:Int = controls.RIGHT_P ? 1 : -1;
			var row = rows[curSelected];
			if (row.onAdjust != null)
			{
				row.onAdjust(dir);
				layoutRows();
			}
		}

		if (controls.ACCEPT)
		{
			var row = rows[curSelected];
			if (row.onActivate != null)
				row.onActivate();
			layoutRows();
			refreshTexts();
		}

		if (controls.BACK)
		{
			ClientPrefs.playSfx('assets/sounds/cancelMenu' + TitleState.soundExt, 0.7);
			if (page == PAGE_PREFS)
			{
				page = PAGE_MAIN;
				rememberedPage = PAGE_MAIN;
				buildPage();
				changeSelection(0, 0);
			}
			else
				leave();
			return;
		}

		layoutRows(elapsed);
		updateScroll(elapsed);
	}

	function leave():Void
	{
		ClientPrefs.save();
		ClientPrefs.playSfx('assets/sounds/confirmMenu' + TitleState.soundExt, 0.7);
		FlxG.switchState(new MainMenuState());
	}
}

/**
 * One line of the options list. Holds the sprites and the callbacks needed to
 * draw and change a single setting; OptionsMenu owns layout and input.
 */
class OptionRow
{
	public var kind:Int = 0;
	public var y:Float = 0;
	public var desc:String = "";
	public var mainRow:Bool = false;

	public var label:FlxText;
	public var highlight:FlxSprite;
	public var valueText:FlxText;
	public var check:FlxSprite;

	// number
	public var min:Float = 0;
	public var max:Float = 1;
	public var step:Float = 0.05;
	public var getValue:Void->Float;
	public var setValue:Float->Void;
	public var format:Float->String;

	// enum
	public var options:Array<String>;
	public var getIndex:Void->Int;
	public var setIndex:Int->Void;

	// shared
	public var isChecked:Void->Bool;
	public var onAdjust:Int->Void;
	public var onActivate:Void->Void;

	public function new() {}

	/** Redraws the checkbox: dark border, white when off, gold when on. */
	public function setCheck(on:Bool):Void
	{
		if (check == null)
			return;

		check.makeGraphic(48, 48, FlxColor.BLACK, true);
		flixel.util.FlxSpriteUtil.drawRect(check, 3, 3, 42, 42, on ? 0xFFFFD34D : 0xFFEDEDED);
		check.updateHitbox();
	}

	public function dispose():Void
	{
		if (label != null) label.destroy();
		if (highlight != null) highlight.destroy();
		if (valueText != null) valueText.destroy();
		if (check != null) check.destroy();
	}
}
