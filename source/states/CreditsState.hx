package states;

import core.ClientPrefs;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;
import flixel.util.FlxColor;
import flixel.util.FlxSpriteUtil;
import core.Lang;
import core.WideLayout;

/**
 * Credits screen, ported from NovaComet's CreditsState.
 *
 * Layout: left panel = scrollable name list with a highlighted row;
 * right panel = big avatar, name, description and homepage of the current entry.
 * Background tints to the current entry's colour.
 *
 * Controls: Up/Down (or wheel) to move, Enter opens the homepage, Esc returns.
 */
class CreditsState extends MusicBeatState
{
	
	// 布局按 1280 宽设计；宽屏时整体水平居中（OX = 当前宽度 - 1280 后的一半）。
	static inline var BASE_W = 1280.0;

	/** 按当前逻辑宽度把 1280 基准布局水平居中。 */
	static function refreshLayout():Void
	{
		var ox:Float = (FlxG.width - BASE_W) * 0.5;
		if (ox < 0) ox = 0;
		L_X = 40.0 + ox;
		R_X = 740.0 + ox;
		LIST_X = 80.0 + ox;
		ICON_X = 890.0 + ox;
	}

	// panels（运行时值，create() 里按当前逻辑宽度换算）
	static var L_X:Float = 40.0;
	static inline var L_Y = 60.0;
	static inline var L_W = 680.0;
	static inline var L_H = 560.0;
	static var R_X:Float = 740.0;
	static inline var R_Y = 60.0;
	static inline var R_W = 460.0;
	static inline var R_H = 560.0;

	// list
	static var LIST_X:Float = 80.0;
	static inline var LIST_Y = 150.0;
	static inline var ROW_H = 52.0;
	static inline var ROWS_VISIBLE = 8;

	// right panel detail
	static var ICON_X:Float = 890.0;
	static inline var ICON_Y = 130.0;
	static inline var ICON_SIZE = 150.0;

	static inline var PANEL_FILL = 0xB4101020;
	static inline var PANEL_BORDER = 0x66FFFFFF;

	// [name, description, link, bgColor] ; empty array = section heading
	var data:Array<Array<String>> = [];

	var bg:FlxSprite;
	var selectorBar:FlxSprite;
	var rows:Array<FlxText> = [];

	var iconSpr:FlxSprite;
	var iconLetter:FlxText;
	var nameText:FlxText;
	var descText:FlxText;
	var linkText:FlxText;
	var hint:FlxText;

	var curSelected:Int = 0;
	var scrollIndex:Int = 0;
	var intendedColor:FlxColor;
	var colorTween:FlxTween;
	var lastWheel:Int = 0;
	var holdTime:Float = 0;
	var quitting:Bool = false;

	override function create()
	{
		refreshLayout();

		bg = new FlxSprite(-80).loadGraphic('assets/images/menuDesat.png');
		bg.setGraphicSize(Std.int(bg.width * 1.1));
		bg.updateHitbox();
		bg.antialiasing = true;
		// 宽屏：铺满逻辑画面
		WideLayout.cover(bg);
		add(bg);

		add(makePanel(L_X, L_Y, L_W, L_H, 22, PANEL_FILL, PANEL_BORDER));
		add(makePanel(R_X, R_Y, R_W, R_H, 22, PANEL_FILL, PANEL_BORDER));
		// 底部提示条：按当前宽度居中铺开（原为写死 40/1200 的 1280 基准）
		var ox:Float = (FlxG.width - BASE_W) * 0.5;
		if (ox < 0) ox = 0;
		add(makePanel(L_X, 650, FlxG.width - 2 * L_X, 46, 14, PANEL_FILL, PANEL_BORDER));

		addLabel(L_X + 40, L_Y + 26, Lang.t("credits.title"), 26, FlxColor.WHITE);
		addLabel(R_X + 30, R_Y + 26, Lang.t("credits.members"), 26, FlxColor.WHITE);

		buildData();

		for (r in 0...ROWS_VISIBLE)
		{
			var row = makeText(LIST_X, LIST_Y + r * ROW_H, "", 24, FlxColor.WHITE);
			row.borderSize = 2;
			row.visible = false;
			add(row);
			rows.push(row);
		}

		selectorBar = makePanel(L_X + 20, LIST_Y - 4, L_W - 40, ROW_H - 4, 10, 0x40FFFFFF, null);
		selectorBar.visible = false;
		add(selectorBar);

		iconSpr = new FlxSprite(ICON_X, ICON_Y);
		iconSpr.antialiasing = true;
		add(iconSpr);

		iconLetter = new FlxText(ICON_X, ICON_Y + 45, ICON_SIZE, "", 48);
		iconLetter.setFormat(Lang.font(), 48, FlxColor.WHITE, CENTER);
		iconLetter.antialiasing = true;
		iconLetter.visible = false;
		add(iconLetter);

		nameText = makeText(R_X + 24, 340, "", 30, FlxColor.WHITE);
		nameText.fieldWidth = R_W - 48;
		nameText.alignment = CENTER;
		nameText.borderSize = 2;

		descText = makeText(R_X + 24, 400, "", 20, 0xFFD7D7E0);
		descText.fieldWidth = R_W - 48;
		descText.alignment = CENTER;

		linkText = makeText(R_X + 24, 586, "", 16, 0xFF6A7585);
		linkText.fieldWidth = R_W - 48;
		linkText.alignment = CENTER;

		// these three were created but never added -> nothing rendered on the right
		add(nameText);
		add(descText);
		add(linkText);

		hint = makeText(40, 662, Lang.t("credits.hint"), 16, FlxColor.WHITE);
		hint.fieldWidth = 1200;
		hint.alignment = CENTER;
		add(hint);

		// start on the first selectable entry
		curSelected = -1;
		for (i in 0...data.length)
			if (!isHeading(i)) { curSelected = i; break; }
		if (curSelected < 0) curSelected = 0;

		changeSelection(0);
		super.create();
	}

	// ---------- helpers ----------

	function makePanel(x:Float, y:Float, w:Float, h:Float, radius:Float, fill:Int, ?border:Null<Int>):FlxSprite
	{
		var spr = new FlxSprite(x, y).makeGraphic(Std.int(w), Std.int(h), FlxColor.TRANSPARENT);
		FlxSpriteUtil.drawRoundRect(spr, 0, 0, w, h, radius, radius, fill);
		if (border != null)
			FlxSpriteUtil.drawRoundRect(spr, 1, 1, w - 2, h - 2, radius, radius, FlxColor.TRANSPARENT, {color: border, thickness: 1.5});
		spr.scrollFactor.set();
		return spr;
	}

	function makeText(x:Float, y:Float, txt:String, size:Int, color:FlxColor):FlxText
	{
		var t = new FlxText(x, y, 0, txt, size);
		t.setFormat(Lang.font(), size, color, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		t.antialiasing = true; // hinting ON -> crisp
		t.scrollFactor.set();
		return t;
	}

	function addLabel(x:Float, y:Float, txt:String, size:Int, color:FlxColor):Void
	{
		add(makeText(x, y, txt, size, color));
	}

	// [name, icon, description, link, bgColor]; [] = section heading
	function buildData():Void
	{
		data = [
			["NovaComet Rebirth Credits"],
			['Real-bonuX', 'bxk', 'Creator of NovaComet Engine', 'https://space.bilibili.com/3461572190013717', 'FCFBFC'],
			[''],
			["FNF Crew"],
			['ninjamuffin99', 'ninjamuffin99', 'FNF main programmer', 'https://twitter.com/ninja_muffin99', 'CF2D2D'],
			['PhantomArcade', 'phantomarcade', 'FNF animator', 'https://twitter.com/PhantomArcade3K', 'FADC45'],
			['evilsk8r', 'evilsk8r', 'FNF artist', 'https://twitter.com/evilsk8r', '5ABD4B'],
			['kawaisprite', 'kawaisprite', 'FNF composer', 'https://twitter.com/kawaisprite', '378FC7'],
			[''],
			["Engine & Libraries"],
			['HaxeFlixel', '', 'Game engine', 'https://haxeflixel.com', '4A90D9'],
			['OpenFL / Lime', '', 'Cross-platform runtime', 'https://www.openfl.org', '2FA4A8'],
			['Newgrounds.io', '', 'Online API', 'https://www.newgrounds.io', 'F58A1F'],
		];
	}

	function isHeading(idx:Int):Bool
	{
		return data[idx].length <= 1;
	}

	function hasLink(idx:Int):Bool
	{
		return idx >= 0 && idx < data.length && data[idx].length > 3
			&& data[idx][3] != null && data[idx][3].length > 4;
	}

	function iconOf(idx:Int):String
	{
		if (idx < 0 || idx >= data.length || data[idx].length < 2) return "";
		var s = data[idx][1];
		return (s == null) ? "" : s;
	}

	static function colorFrom(s:String):FlxColor
	{
		if (s == null || s.length < 6) return FlxColor.WHITE;
		return Std.parseInt("0x" + s);
	}

	// ---------- selection ----------

	function changeSelection(change:Int = 0):Void
	{
		if (change != 0)
			ClientPrefs.playSfx('assets/sounds/scrollMenu' + TitleState.soundExt, 0.4);

		var guard:Int = 0;
		do
		{
			curSelected += change;
			if (curSelected < 0) curSelected = data.length - 1;
			if (curSelected >= data.length) curSelected = 0;
			guard++;
		} while (isHeading(curSelected) && guard < data.length + 1);

		// keep selection inside the visible window
		if (curSelected < scrollIndex)
			scrollIndex = curSelected;
		if (curSelected >= scrollIndex + ROWS_VISIBLE)
			scrollIndex = curSelected - ROWS_VISIBLE + 1;
		if (scrollIndex < 0) scrollIndex = 0;

		// background tint
		var newColor = colorFrom(data[curSelected][4]);
		if (newColor != intendedColor)
		{
			if (colorTween != null) colorTween.cancel();
			intendedColor = newColor;
			colorTween = FlxTween.color(bg, 0.8, bg.color, intendedColor, {
				onComplete: function(_) colorTween = null
			});
		}

		refreshRows();
		refreshDetail();
	}

	function refreshRows():Void
	{
		for (r in 0...ROWS_VISIBLE)
		{
			var idx:Int = scrollIndex + r;
			var row = rows[r];
			if (idx >= data.length)
			{
				row.visible = false;
				continue;
			}
			row.visible = true;
			row.text = data[idx][0];
			row.updateHitbox();

			var isSel = (idx == curSelected);
			var isTitle = isHeading(idx);

			if (isTitle)
			{
				row.x = L_X + 20;
				row.fieldWidth = L_W - 40;
				row.alignment = CENTER;
				row.color = 0xFFFFD86B;
				row.alpha = 0.95;
				row.y = LIST_Y + r * ROW_H + (ROW_H - row.height) * 0.5;
			}
			else
			{
				row.x = LIST_X;
				row.fieldWidth = 0;
				row.alignment = LEFT;
				row.color = isSel ? FlxColor.WHITE : 0xFFB8B8C8;
				row.alpha = isSel ? 1 : 0.6;
				row.y = LIST_Y + r * ROW_H + (ROW_H - row.height) * 0.5;
			}
		}

		var slot:Int = curSelected - scrollIndex;
		if (slot >= 0 && slot < ROWS_VISIBLE)
		{
			selectorBar.visible = true;
			var targetBarY:Float = LIST_Y + slot * ROW_H - 4;
			if (selectorBar.y != targetBarY)
			{
				FlxTween.cancelTweensOf(selectorBar);
				FlxTween.tween(selectorBar, {y: targetBarY}, 0.18, {ease: FlxEase.quartOut});
			}
		}
		else
			selectorBar.visible = false;
	}

	function refreshDetail():Void
	{
		var info = data[curSelected];
		var name = (info[0] != null && info[0].length > 0) ? info[0] : "?";

		nameText.text = name;
		nameText.updateHitbox();

		descText.text = (info.length > 2) ? info[2] : "";
		descText.updateHitbox();

		linkText.text = hasLink(curSelected) ? info[3] : Lang.t("credits.noHomepage");
		linkText.color = hasLink(curSelected) ? 0xFF7FD4FF : 0xFF6A7585;
		linkText.updateHitbox();

		// Big avatar: use the real portrait when present (transparent icon art,
		// scaled to fit), otherwise fall back to a frosted circle + initial.
		var icon:String = iconOf(curSelected);
		var path:String = (icon.length > 0) ? 'assets/images/credits/' + icon + '.png' : "";
		var hasPortrait:Bool = icon.length > 0 && openfl.Assets.exists(path);

		if (hasPortrait)
		{
			iconSpr.loadGraphic(path);
			if (iconSpr.graphic == null)
				hasPortrait = false;
		}

		if (hasPortrait)
		{
			var g = iconSpr.graphic;
			var k:Float = ICON_SIZE / Math.min(g.width, g.height);
			iconSpr.setGraphicSize(Std.int(g.width * k), Std.int(g.height * k));
			iconSpr.updateHitbox();
			iconSpr.x = ICON_X + (ICON_SIZE - iconSpr.width) * 0.5;
			iconSpr.y = ICON_Y + (ICON_SIZE - iconSpr.height) * 0.5;
			iconLetter.visible = false;
		}
		else
		{
			var letter = name.substring(0, 1).toUpperCase();
			iconSpr.makeGraphic(Std.int(ICON_SIZE), Std.int(ICON_SIZE), FlxColor.TRANSPARENT);
			FlxSpriteUtil.drawCircle(iconSpr, ICON_SIZE * 0.5, ICON_SIZE * 0.5, ICON_SIZE * 0.5 - 2,
				0x33FFFFFF, {color: 0x99FFFFFF, thickness: 2});
			iconSpr.updateHitbox();
			iconSpr.x = ICON_X;
			iconSpr.y = ICON_Y;

			iconLetter.text = letter;
			iconLetter.x = ICON_X;
			iconLetter.y = ICON_Y + 48;
			iconLetter.fieldWidth = ICON_SIZE;
			iconLetter.visible = true;
		}
	}

	// ---------- input ----------

	override function update(elapsed:Float):Void
	{
		if (FlxG.sound.music != null && FlxG.sound.music.volume < 0.7)
			FlxG.sound.music.volume += 0.5 * FlxG.elapsed;

		if (!quitting)
		{
			if (controls.UP_P) changeSelection(-1);
			if (controls.DOWN_P) changeSelection(1);

			var w = FlxG.mouse.wheel;
			if (w != lastWheel)
			{
				lastWheel = w;
				changeSelection(1);
			}

			if (controls.ACCEPT && hasLink(curSelected))
			{
				FlxG.openURL(data[curSelected][3]);
			}
			else if (controls.BACK)
			{
				quitting = true;
				if (colorTween != null) colorTween.cancel();
				ClientPrefs.playSfx('assets/sounds/cancelMenu' + TitleState.soundExt);
				FlxG.switchState(new MainMenuState());
				return;
			}
		}

		super.update(elapsed);
	}
}
