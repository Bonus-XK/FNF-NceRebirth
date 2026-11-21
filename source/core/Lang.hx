package core;

import flixel.FlxG;

/**
 * Tiny i18n layer.
 *
 * Strings live in two inline tables (en / zh) so there is no asset IO and no
 * JSON parsing to fail. The selected language persists in FlxG.save.data.lang.
 *
 * Fonts: vcr.ttf has no CJK glyphs, so Chinese uses NotoSansSC-Regular.ttf
 * (a regular Noto Sans SC, ~16 MB, shipped in assets/fonts).
 */
class Lang
{
	public static var current(default, set):String = "en";

	static inline var EN = "en";
	static inline var ZH = "zh";

	public static var languages:Array<String> = [EN, ZH];

	static var tables:Map<String, Map<String, String>> = [];

	/** Call after FlxG.save.bind(). */
	public static function init():Void
	{
		build();
		var saved = FlxG.save.data.lang;
		current = (saved != null && tables.exists(saved)) ? saved : EN;
	}

	static function build():Void
	{
		if (tables.exists(EN)) return;

		tables[EN] = [
			// options
			"opt.title" => "OPTIONS",
			"opt.volume" => "Master Volume",
			"opt.diff" => "Default Difficulty",
			"opt.lang" => "Language",
			"opt.reset" => "Reset Scores",
			"opt.back" => "Back",
			"opt.enterReset" => "ENTER to reset",
			"opt.enterAgain" => "PRESS ENTER AGAIN",
			"hint.volume" => "< LEFT / RIGHT to change volume >",
			"hint.diff" => "< LEFT / RIGHT to pick default difficulty >",
			"hint.lang" => "< LEFT / RIGHT to change language >",
			"hint.reset" => "This clears all saved high scores",
			"hint.back" => "Return to the main menu",
			// difficulty
			"diff.easy" => "EASY",
			"diff.normal" => "NORMAL",
			"diff.hard" => "HARD",
			// credits
			"credits.title" => "CREDITS",
			"credits.members" => "MEMBER INFO",
			"credits.hint" => "UP / DOWN select   -   ENTER open homepage   -   ESC back",
			"credits.noHomepage" => "no homepage",
			// freeplay / hud
			"freeplay.best" => "PERSONAL BEST:",
			"hud.score" => "Score: ",
			"hud.breaks" => " / Combo Breaks: ",
			"hud.accuracy" => " / Accuracy: ",
			"hud.rank" => " - Rank: ",
		];

		tables[ZH] = [
			"opt.title" => "设置",
			"opt.volume" => "主音量",
			"opt.diff" => "默认难度",
			"opt.lang" => "语言",
			"opt.reset" => "重置分数",
			"opt.back" => "返回",
			"opt.enterReset" => "回车重置",
			"opt.enterAgain" => "再按一次回车",
			"hint.volume" => "< 左右键调节音量 >",
			"hint.diff" => "< 左右键选择默认难度 >",
			"hint.lang" => "< 左右键切换语言 >",
			"hint.reset" => "这会把所有最高分清空",
			"hint.back" => "回到主菜单",
			"diff.easy" => "简单",
			"diff.normal" => "普通",
			"diff.hard" => "困难",
			"credits.title" => "制作人员",
			"credits.members" => "成员信息",
			"credits.hint" => "上下键选择   -   回车打开主页   -   ESC 返回",
			"credits.noHomepage" => "暂无主页链接",
			"freeplay.best" => "个人最佳:",
			"hud.score" => "分数: ",
			"hud.breaks" => " / 断连: ",
			"hud.accuracy" => " / 准确率: ",
			"hud.rank" => " - 评级: ",
		];
	}

	/** Translate a key; falls back to English, then to the key itself. */
	public static function t(key:String):String
	{
		build();
		var table = tables[current];
		if (table != null && table.exists(key)) return table.get(key);
		var en = tables[EN];
		if (en != null && en.exists(key)) return en.get(key);
		return key;
	}

	/** Font for the current language (vcr for latin, Noto Sans SC for Chinese). */
	public static function font():String
	{
		return (current == ZH) ? "assets/fonts/NotoSansSC-Regular.ttf" : "assets/fonts/vcr.ttf";
	}

	public static function displayName(code:String):String
	{
		return switch (code)
		{
			case ZH: "中文";
			case EN: "English";
			default: code;
		};
	}

	/** Cycle to the next language. */
	public static function next(dir:Int = 1):Void
	{
		var i = languages.indexOf(current);
		if (i < 0) i = 0;
		i = (i + dir) % languages.length;
		if (i < 0) i += languages.length;
		current = languages[i];
	}

	static function set_current(v:String):String
	{
		if (!tables.exists(v)) v = EN;
		current = v;
		if (FlxG.save != null && FlxG.save.data != null)
		{
			FlxG.save.data.lang = v;
			FlxG.save.flush();
		}
		return v;
	}
}
