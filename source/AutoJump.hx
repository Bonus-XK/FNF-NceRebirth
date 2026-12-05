package;

using StringTools;

#if sys
import Sys;
#end

/**
 * AutoJump - debug launch shortcuts, inspired by NovaComet's DebugLaunch.
 *
 * Lets you skip menu navigation and land directly in a state or song.
 * Only activates when explicitly requested; normal launches are unchanged.
 *
 * Command line (native builds):
 *   --song=<name>     jump straight into a song (folder = name, e.g. tutorial)
 *   --diff=<0|1|2>    difficulty: 0=easy 1=normal 2=hard (default: 1)
 *   --state=<name>    jump to a menu: title|menu|freeplay|story|options|credits|latency
 *   --lang=<en|zh>    force UI language (overrides the saved setting)
 *   --botplay         no-op placeholder (vanilla 0.2.7.1 has no botplay)
 *
 * Environment variables (native builds, handy for headless/automation):
 *   NC_SONG, NC_DIFF, NC_STATE   same effect as the flags above
 */
class AutoJump
{
	public static var song:String = null;
	public static var state:String = null;
	public static var diff:Int = 1;
	/** Forced UI language override (null = use saved setting). */
	public static var lang:String = null;
	/** NC_BOTPLAY=1 / --botplay: force Botplay on for this launch (debug). */
	public static var botplay:Bool = false;
	/**
	 * NC_NO_AUTOPAUSE=1 / --no-autopause: keep the game running when the window
	 * loses focus (debug). A background-launched window never gets focus, and
	 * flixel's autoPause would freeze the whole update loop - traces and songs
	 * would never advance in headless/automation runs.
	 */
	public static var noAutopause:Bool = false;

	/** True when any jump was requested. */
	public static var enabled:Bool = false;

	static var parsed:Bool = false;

	public static function init():Void
	{
		if (parsed) return;
		parsed = true;

		#if sys
		// command line arguments take priority over environment variables
		for (raw in Sys.args())
		{
			var arg = raw;
			if (arg.startsWith('--song='))
				song = clean(arg.substr(7));
			else if (arg.startsWith('--state='))
				state = clean(arg.substr(8));
			else if (arg.startsWith('--lang='))
				lang = clean(arg.substr(7));
			else if (arg.startsWith('--botplay'))
				botplay = true;
			else if (arg.startsWith('--no-autopause'))
				noAutopause = true;
			else if (arg.startsWith('--diff='))
			{
				var v = Std.parseInt(arg.substr(7));
				if (v != null && v >= 0 && v <= 2) diff = v;
			}
		}
		if (lang == null) lang = clean(Sys.getEnv('NC_LANG'));
		if (song == null) song = clean(Sys.getEnv('NC_SONG'));
		if (state == null) state = clean(Sys.getEnv('NC_STATE'));
		var envDiff = Std.parseInt(Sys.getEnv('NC_DIFF'));
		if (envDiff != null && envDiff >= 0 && envDiff <= 2) diff = envDiff;
		if (Sys.getEnv('NC_BOTPLAY') == '1') botplay = true;
		if (Sys.getEnv('NC_NO_AUTOPAUSE') == '1') noAutopause = true;
		#end

		enabled = song != null || (state != null && state != 'title');
	}

	static function clean(v:String):String
	{
		if (v == null) return null;
		var t = StringTools.trim(v);
		return (t.length == 0) ? null : t;
	}

	/** Log the active jump request once, for debugging. */
	public static function describe():String
	{
		if (song != null)
			return 'song=${song} diff=${diff}';
		if (state != null)
			return 'state=${state}';
		return 'none';
	}
}
