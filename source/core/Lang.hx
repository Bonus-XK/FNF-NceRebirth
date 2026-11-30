package core;

import flixel.FlxG;

/**
 * Tiny i18n layer.
 *
 * Strings live in two inline tables (en / zh) so there is no asset IO and no
 * JSON parsing to fail. The selected language persists in FlxG.save.data.lang.
 *
 * Fonts: vcr.ttf has no CJK glyphs, so Chinese uses NotoSansSC-Regular.ttf.
 * Use a COMPLETE font file for CJK text and just point setFormat() at it,
 * the same way Meteoric does. Never cut the font down to a character subset:
 * new UI strings (and mod translations) would silently render as tofu.
 */
class Lang
{
	public static var current(default, set):String = "en";

	static inline var EN = "en";
	static inline var ZH = "zh";

	/** 中文字体：完整的 Noto Sans SC。禁止做字符子集裁剪。 */
	public static inline var ZH_FONT:String = "assets/fonts/NotoSansSC-Regular.ttf";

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
			"opt.musicvol" => "Music Volume",
			"opt.sfxvol" => "SFX Volume",
			"opt.diff" => "Default Difficulty",
			"opt.ghost" => "Ghost Tapping",
			"opt.splashes" => "Note Splashes",
			"opt.flash" => "Flashing Lights",
			"opt.hitsound" => "Hit Sounds",
			"opt.hitsoundvol" => "Hit Sound Volume",
			"opt.downscroll" => "Downscroll",
			"opt.middlescroll" => "Middlescroll",
			"opt.offset" => "Input Offset",
			"opt.preferences" => "PREFERENCES",
			"opt.lag" => "LAG ADJUSTMENT",
			"opt.reset" => "RESET SCORES",
			"opt.exit" => "EXIT",
			"opt.on" => "ON",
			"opt.off" => "OFF",
			"opt.lang" => "Language",
			"opt.back" => "Back",
			"opt.enterReset" => "ENTER to reset",
			"opt.enterAgain" => "PRESS ENTER AGAIN",
			"hint.volume" => "< LEFT / RIGHT to change volume >",
			"hint.diff" => "< LEFT / RIGHT to pick default difficulty >",
			"hint.ghost" => "< LEFT / RIGHT: empty presses don't break combo >",
			"hint.offset" => "< LEFT / RIGHT adjust -1/+1ms (hold SHIFT for x10) - ENTER to calibrate >",
			"hint.lang" => "< LEFT / RIGHT to change language >",
			"hint.reset" => "This clears all saved high scores",
			"hint.back" => "Return to the main menu",
			"hint.main" => "UP / DOWN  select      ENTER  confirm      ESC  back",
			"hint.prefs" => "UP / DOWN  select      LEFT / RIGHT  change      ENTER  toggle      ESC  back",
			// descriptions
			"desc.preferences" => "Gameplay, audio and appearance settings.",
			"desc.lag" => "Fixes the offset between what you hear and what you see.",
			"desc.reset" => "Clears every saved high score and personal best.",
			"desc.resetArmed" => "Press ENTER again to confirm. This cannot be undone.",
			"desc.resetDone" => "All saved scores have been cleared.",
			"desc.exit" => "Back to the main menu.",
			"desc.downscroll" => "Notes fall from the top toward a strumline at the bottom of the screen.",
			"desc.middlescroll" => "Puts the strumline in the middle of the screen.",
			"desc.ghost" => "When enabled, pressing a direction with nothing to hit does not break your combo.",
			"desc.splashes" => "Shows a burst on the receptor whenever you hit a note.",
			"desc.flash" => "Turn off to dampen strobe effects. Useful for photosensitive players.",
			"desc.hitsound" => "Plays a short click on every note you hit.",
			"desc.hitsoundvol" => "How loud the note hit click is.",
			"desc.volume" => "Overall output volume.",
			"desc.musicvol" => "Instrumental and vocal tracks.",
			"desc.sfxvol" => "Menu sounds, miss sounds and hit sounds.",
			"desc.offset" => "Shifts the judging window. Positive values judge presses as earlier.",
			"desc.diff" => "Difficulty used when you open a song.",
			"opt.unlockfps" => "Unlock Framerate",
			"opt.targetfps" => "Framerate Cap",
			"desc.unlockfps" => "Removes the frame cap entirely (desktop only). Leave off to use the cap below.",
			"desc.targetfps" => "Maximum framerate when the cap is enabled.",
			"opt.showfps" => "FPS Display",
			"desc.showfps" => "Shows the badge with FPS, memory and CPU usage in the corner.",
			"opt.widescreen" => "Widescreen",
			"desc.widescreen" => "Adapts the logical resolution to the window aspect ratio (no black bars on wide/narrow screens). Stage/scenery scale with it. Takes effect on the next screen.",
			"opt.highdpi" => "HD Rendering",
			"desc.highdpi" => "Renders at physical pixel density (sharper text on Retina/scaled displays). Restarts the game to take effect.",
			"opt.gfxmem" => "GPU Texture Memory",
			"desc.gfxmem" => "Upload large art to GPU up front and drop its CPU copy. Cuts memory use roughly in half and removes texture-upload hitches. Turn off if you see missing art.",
			"opt.botplay" => "Botplay",
			"desc.botplay" => "Automatic play: the game hits your notes for you. Highscores are disabled.",
			"desc.lang" => "Language of the menus.",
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
			"freeplay.hint" => "UP / DOWN select   -   LEFT / RIGHT difficulty   -   SPACE preview   -   ENTER play   -   ESC back",
			"freeplay.week" => "WEEK",
		];

		tables[ZH] = [
			"opt.title" => "设置",
			"opt.volume" => "主音量",
			"opt.musicvol" => "音乐音量",
			"opt.sfxvol" => "音效音量",
			"opt.diff" => "默认难度",
			"opt.ghost" => "幽灵敲击",
			"opt.splashes" => "音符溅射",
			"opt.flash" => "闪光效果",
			"opt.hitsound" => "打击音效",
			"opt.hitsoundvol" => "打击音效音量",
			"opt.downscroll" => "下滚模式",
			"opt.middlescroll" => "中置判定线",
			"opt.offset" => "输入偏移",
			"opt.preferences" => "偏好设置",
			"opt.lag" => "延迟校准",
			"opt.reset" => "重置分数",
			"opt.exit" => "退出",
			"opt.on" => "开",
			"opt.off" => "关",
			"opt.lang" => "语言",
			"opt.back" => "返回",
			"opt.enterReset" => "回车重置",
			"opt.enterAgain" => "再按一次回车",
			"hint.volume" => "< 左右键调节音量 >",
			"hint.diff" => "< 左右键选择默认难度 >",
			"hint.ghost" => "< 左右键开关：空按不会断连击 >",
			"hint.offset" => "< 左右键 ±1ms（按住 SHIFT 为 ±10） - 回车进入敲击校准 >",
			"hint.lang" => "< 左右键切换语言 >",
			"hint.reset" => "这会把所有最高分清空",
			"hint.back" => "回到主菜单",
			"hint.main" => "上下键  选择      回车  确认      ESC  返回",
			"hint.prefs" => "上下键  选择      左右键  调节      回车  切换      ESC  返回",
			// 描述
			"desc.preferences" => "玩法、音频与显示相关的设置都在这里。",
			"desc.lag" => "修正你听到的音乐和看到的箭头之间的偏移。",
			"desc.reset" => "清空所有已保存的最高分与最佳成绩。",
			"desc.resetArmed" => "再按一次回车确认，此操作不可撤销。",
			"desc.resetDone" => "所有分数已清空。",
			"desc.exit" => "回到主菜单。",
			"desc.downscroll" => "音符从上往下落，判定线在屏幕下方。",
			"desc.middlescroll" => "把判定线放到屏幕中间。",
			"desc.ghost" => "开启后，在没有音符的轨道上乱按不会断连击。",
			"desc.splashes" => "命中音符时在判定线上溅出光效。",
			"desc.flash" => "关闭可减弱闪烁效果，适合光敏性癫痫玩家。",
			"desc.hitsound" => "每次命中音符播放一声短促的打击音。",
			"desc.hitsoundvol" => "打击音效的音量大小。",
			"desc.volume" => "整体输出音量。",
			"desc.musicvol" => "伴奏与人声音轨的音量。",
			"desc.sfxvol" => "菜单音效、失误音与打击音的音量。",
			"desc.offset" => "整体移动判定窗口。正值 = 判定更偏向「提前」。",
			"desc.diff" => "打开歌曲时默认使用的难度。",
			"opt.unlockfps" => "解锁帧率",
			"opt.targetfps" => "帧率上限",
			"desc.unlockfps" => "完全取消帧率上限（仅桌面端）。关闭后使用下方的上限值。",
			"desc.targetfps" => "开启帧率上限时的最大帧率。",
			"opt.showfps" => "FPS 显示",
			"desc.showfps" => "在角落显示 FPS、内存占用与 CPU 占用的徽章。",
			"opt.widescreen" => "宽屏适配",
			"desc.widescreen" => "按窗口宽高比自适应逻辑分辨率（宽屏/窄屏都铺满、无黑边），舞台/背景一起缩放。重新进入界面后生效。",
			"opt.highdpi" => "高清显示",
			"desc.highdpi" => "按物理像素密度渲染（Retina/系统缩放屏上文字与画面更锐利）。需重启游戏生效。",
			"opt.gfxmem" => "GPU 纹理显存",
			"desc.gfxmem" => "提前把大图集上传到显存并释放 CPU 副本，内存约减半且消除加载卡顿。若出现贴图丢失请关闭。",
			"opt.botplay" => "自动游玩",
			"desc.botplay" => "游戏自动替你击打音符，无法获得高分记录。",
			"desc.lang" => "菜单界面使用的语言。",
			"diff.easy" => "简单",
			"diff.normal" => "普通",
			"diff.hard" => "困难",
			"credits.title" => "制作人员",
			"credits.members" => "成员信息",
			"credits.hint" => "上下键选择   -   回车打开主页   -   ESC 返回",
			"credits.noHomepage" => "暂无主页链接",
			"freeplay.best" => "个人最佳:",
			"freeplay.hint" => "上下键选歌   -   左右键换难度   -   空格试听   -   回车开始   -   ESC 返回",
			"freeplay.week" => "周目",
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
		return (current == ZH) ? ZH_FONT : "assets/fonts/vcr.ttf";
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
