package states;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import core.Highscore;

/**
 * Options menu: master volume, default difficulty, reset scores.
 *
 * Left/Right adjusts values, Enter activates actions, Back returns.
 * Settings persist through FlxG.save. Text uses the project's crisp setup
 * (vcr.ttf + black outline + hinting on).
 */
class OptionsMenu extends MusicBeatState
{
	static inline var FONT = "assets/fonts/vcr.ttf";
	static inline var ROW_H = 64;

	static inline var ROW_VOLUME = 0;
	static inline var ROW_DIFF = 1;
	static inline var ROW_RESET = 2;
	static inline var ROW_BACK = 3;

	var rows:Array<String> = ["Master Volume", "Default Difficulty", "Reset Scores", "Back"];
	var values:Array<String> = [];

	var grpRows:FlxTypedGroup<FlxText>;
	var title:FlxText;
	var hint:FlxText;
	var curSelected:Int = 0;

	var volume:Float = 1.0;
	var diff:Int = 1;

	var resetArmed:Bool = false;

	override function create()
	{
		var bg = new FlxSprite(-80).loadGraphic('assets/images/menuDesat.png');
		bg.scrollFactor.set();
		bg.setGraphicSize(Std.int(bg.width * 1.1));
		bg.updateHitbox();
		bg.screenCenter();
		bg.color = 0xFFea71fd;
		add(bg);

		loadSettings();

		title = makeText(0, 40, "OPTIONS", 48, FlxColor.WHITE);
		title.screenCenter(X);
		add(title);

		grpRows = new FlxTypedGroup<FlxText>();
		add(grpRows);

		for (i in 0...rows.length)
		{
			var t = makeText(FlxG.width * 0.5 - 260, 160 + i * ROW_H, "", 28, FlxColor.WHITE);
			t.ID = i;
			grpRows.add(t);
		}

		hint = makeText(0, FlxG.height - 60, "", 16, 0xFFAAAAAA);
		hint.screenCenter(X);
		add(hint);

		refreshValues();
		changeSelection(0);

		super.create();
	}

	function makeText(x:Float, y:Float, txt:String, size:Int, color:FlxColor):FlxText
	{
		var t = new FlxText(x, y, 0, txt, size);
		t.setFormat(FONT, size, color, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		t.antialiasing = true; // hinting ON -> crisp
		t.scrollFactor.set();
		return t;
	}

	function loadSettings()
	{
		if (FlxG.save.data.volume != null)
			volume = FlxG.save.data.volume;
		if (FlxG.save.data.defaultDiff != null)
			diff = FlxG.save.data.defaultDiff;

		FlxG.sound.volume = volume;
	}

	function saveSettings()
	{
		FlxG.save.data.volume = volume;
		FlxG.save.data.defaultDiff = diff;
		FlxG.save.flush();
	}

	function refreshValues()
	{
		values = [
			Std.int(volume * 100) + "%",
			diffName(diff),
			resetArmed ? "PRESS ENTER AGAIN" : "ENTER to reset",
			""
		];

		for (item in grpRows.members)
		{
			var i = item.ID;
			var selected = (i == curSelected);
			var left = selected ? "> " : "  ";
			var text = left + rows[i];
			if (values[i] != "")
				text += "  :  " + values[i];
			item.text = text;
			item.color = selected ? FlxColor.YELLOW : FlxColor.WHITE;
			if (i == ROW_RESET && resetArmed)
				item.color = 0xFFFF5555;
		}

		hint.text = switch (curSelected)
		{
			case ROW_VOLUME: "< LEFT / RIGHT to change volume >";
			case ROW_DIFF: "< LEFT / RIGHT to pick default difficulty >";
			case ROW_RESET: "This clears all saved high scores";
			default: "Return to the main menu";
		};
		hint.screenCenter(X);
	}

	static function diffName(d:Int):String
	{
		return switch (d)
		{
			case 0: "EASY";
			case 2: "HARD";
			default: "NORMAL";
		};
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (controls.BACK)
		{
			if (resetArmed)
			{
				resetArmed = false;
				refreshValues();
			}
			else
			{
				FlxG.switchState(new MainMenuState());
				return;
			}
		}

		if (controls.UP_P)
			changeSelection(-1);
		if (controls.DOWN_P)
			changeSelection(1);

		if (controls.LEFT_P)
			adjust(-1);
		if (controls.RIGHT_P)
			adjust(1);

		if (controls.ACCEPT)
			activate();
	}

	function changeSelection(delta:Int)
	{
		FlxG.sound.play('assets/sounds/scrollMenu' + TitleState.soundExt, 0.4);
		curSelected += delta;
		if (curSelected < 0) curSelected = rows.length - 1;
		if (curSelected >= rows.length) curSelected = 0;
		refreshValues();
	}

	function adjust(dir:Int)
	{
		switch (curSelected)
		{
			case ROW_VOLUME:
				volume = Math.max(0, Math.min(1, volume + dir * 0.05));
				FlxG.sound.volume = volume;
				FlxG.sound.play('assets/sounds/scrollMenu' + TitleState.soundExt, 0.4);
				saveSettings();
			case ROW_DIFF:
				diff += dir;
				if (diff < 0) diff = 2;
				if (diff > 2) diff = 0;
				FlxG.sound.play('assets/sounds/scrollMenu' + TitleState.soundExt, 0.4);
				saveSettings();
			default:
		}
		refreshValues();
	}

	function activate()
	{
		switch (curSelected)
		{
			case ROW_RESET:
				if (!resetArmed)
				{
					resetArmed = true;
					FlxG.sound.play('assets/sounds/confirmMenu' + TitleState.soundExt, 0.7);
				}
				else
				{
					Highscore.songScores = new Map();
					FlxG.save.data.songScores = null;
					FlxG.save.flush();
					resetArmed = false;
					FlxG.sound.play('assets/sounds/confirmMenu' + TitleState.soundExt, 0.7);
				}
			case ROW_BACK:
				FlxG.sound.play('assets/sounds/confirmMenu' + TitleState.soundExt, 0.7);
				FlxG.switchState(new MainMenuState());
			default:
				FlxG.sound.play('assets/sounds/confirmMenu' + TitleState.soundExt, 0.7);
		}
		refreshValues();
	}
}
