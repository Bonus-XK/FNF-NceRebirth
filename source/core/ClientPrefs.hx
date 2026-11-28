package core;

import flixel.FlxG;
import flixel.sound.FlxSound;

/**
 * Gameplay and presentation preferences, persisted through FlxG.save.data.
 *
 * Everything the options menu can change lives here, so the game can read a
 * value without knowing which screen set it, and so there is exactly one place
 * that decides how a stored value is applied (volumes, hit sounds, layout).
 */
class ClientPrefs
{
	// --- gameplay ----------------------------------------------------------
	/** Empty presses (no note in that lane) do not break combo / drain health. */
	public static var ghostTapping:Bool = true;
	/** Notes come from the top and are hit at the bottom of the screen. */
	public static var downscroll:Bool = false;
	/** Strumline sits at the vertical centre instead of the top. */
	public static var middlescroll:Bool = false;
	/** Spawn a burst on the receptor when a note is hit. */
	public static var noteSplashes:Bool = true;
	/** When off, strobe / flash effects are dampened (photosensitivity). */
	public static var flashingLights:Bool = true;
	/** Play a short click on every successful note hit. */
	public static var hitsounds:Bool = false;
	/** NovaComet-style FPS badge in the top-left corner. */
	public static var showFPS:Bool = true;
	/** Widescreen adaptation: logical resolution follows the window aspect ratio. */
	public static var wideScreen:Bool = false;
	/** HD rendering: high-DPI framebuffer + text supersampling (restart required). */
	public static var highDPIRender:Bool = true;
	/** Offload large texture CPU copies to GPU after upload (saves ~half of texture RAM). */
	public static var gfxCpuRelease:Bool = true;
	/** Automatic play: notes hit themselves, misses are impossible. */
	public static var botplay:Bool = false;

	// --- audio (0..1) ------------------------------------------------------
	public static var masterVolume:Float = 1.0;
	public static var musicVolume:Float = 1.0;
	public static var sfxVolume:Float = 1.0;
	public static var hitsoundVolume:Float = 0.6;

	// --- framerate ---------------------------------------------------------
	/** No frame cap at all (desktop only). */
	public static var unlockedFramerate:Bool = true;
	/** Cap used when unlockedFramerate is off. */
	public static var targetFramerate:Int = 240;

	/**
	 * Pushes the framerate prefs into Flixel. Must run after FlxG exists.
	 *
	 * NOTE: flixel 6 feeds FlxG.drawFramerate straight into stage.frameRate, so a
	 * value of 0 really does mean "one frame per second" (unlike the official
	 * engine, whose fork treats 0 as uncapped). "Unlimited" is 1000 here, which
	 * renders as fast as the hardware allows.
	 */
	public static function applyFramerate():Void
	{
		#if desktop
		var rate:Int = unlockedFramerate ? 1000 : targetFramerate;
		FlxG.drawFramerate = rate;
		FlxG.updateFramerate = rate;
		#end
	}

	/** Reads stored values into the statics. Safe to call repeatedly and safe
	 * when there is no save file yet. Must run after FlxG.save is bound. */
	public static function load():Void
	{
		if (FlxG.save == null || FlxG.save.data == null)
			return;

		var d:Dynamic = FlxG.save.data;

		if (d.ghostTapping != null) ghostTapping = d.ghostTapping;
		if (d.downscroll != null) downscroll = d.downscroll;
		if (d.middlescroll != null) middlescroll = d.middlescroll;
		if (d.noteSplashes != null) noteSplashes = d.noteSplashes;
		if (d.flashingLights != null) flashingLights = d.flashingLights;
		if (d.hitsounds != null) hitsounds = d.hitsounds;
		if (d.hitsoundVolume != null) hitsoundVolume = d.hitsoundVolume;
		if (d.showFPS != null) showFPS = d.showFPS;
		if (d.wideScreen != null) wideScreen = d.wideScreen;
		if (d.highDPIRender != null) highDPIRender = d.highDPIRender;
		if (d.gfxCpuRelease != null) gfxCpuRelease = d.gfxCpuRelease;
		if (d.botplay != null) botplay = d.botplay;

		// `volume` is the vanilla key, kept so existing saves carry over
		if (d.masterVolume != null) masterVolume = d.masterVolume;
		else if (d.volume != null) masterVolume = d.volume;
		if (d.musicVolume != null) musicVolume = d.musicVolume;
		if (d.sfxVolume != null) sfxVolume = d.sfxVolume;

		if (d.unlockedFramerate != null) unlockedFramerate = d.unlockedFramerate;
		if (d.targetFramerate != null && d.targetFramerate >= 30) targetFramerate = d.targetFramerate;

		if (d.inputOffset != null) Conductor.offset = d.inputOffset;

		applyVolumes();
		applyFramerate();
	}

	/** Writes the current values out. */
	public static function save():Void
	{
		if (FlxG.save == null || FlxG.save.data == null)
			return;

		var d:Dynamic = FlxG.save.data;

		d.ghostTapping = ghostTapping;
		d.downscroll = downscroll;
		d.middlescroll = middlescroll;
		d.noteSplashes = noteSplashes;
		d.flashingLights = flashingLights;
		d.hitsounds = hitsounds;
		d.hitsoundVolume = hitsoundVolume;
		d.showFPS = showFPS;
		d.wideScreen = wideScreen;
		d.highDPIRender = highDPIRender;
		d.gfxCpuRelease = gfxCpuRelease;
		d.botplay = botplay;
		d.masterVolume = masterVolume;
		d.musicVolume = musicVolume;
		d.sfxVolume = sfxVolume;
		d.unlockedFramerate = unlockedFramerate;
		d.targetFramerate = targetFramerate;
		d.inputOffset = Conductor.offset;
		d.volume = masterVolume; // legacy key

		FlxG.save.flush();
	}

	/**
	 * 高清渲染模式 → 可执行文件旁 meteoric_dpi_mode.txt（'1'=2x 高清 / '0'=1x 高性能）。
	 * 补丁版 lime 的 SDLWindow.cpp 在创建窗口前读取；修改需重启游戏生效。
	 */
	public static function applyHighDPIRenderMode():Void
	{
		#if sys
		try
		{
			var modeFile:String = haxe.io.Path.directory(Sys.programPath()) + '/meteoric_dpi_mode.txt';
			sys.io.File.saveContent(modeFile, highDPIRender ? '1' : '0');
		}
		catch (e:Dynamic) {}
		#end
	}

	/** Pushes the volume prefs into the audio engine. */
	public static function applyVolumes():Void
	{
		FlxG.sound.volume = masterVolume;

		if (FlxG.sound.music != null)
			FlxG.sound.music.volume = musicVolume;
	}

	/** Volume the instrumental / vocals tracks should sit at. */
	public static function musicLevel():Float
	{
		return musicVolume;
	}

	/** Play a UI / game sound respecting the sfx slider. */
	public static function playSfx(path:String, volume:Float = 1.0):Void
	{
		FlxG.sound.play(path, volume * sfxVolume);
	}

	public static function playHitSound():Void
	{
		if (!hitsounds || hitsoundVolume <= 0)
			return;

		FlxG.sound.play('assets/sounds/hitsound' + states.TitleState.soundExt, hitsoundVolume * sfxVolume * 0.9);
	}
}
