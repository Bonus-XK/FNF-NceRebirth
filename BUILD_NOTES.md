# NCE Rebirth - build / performance notes

## Requirements

- Haxe 4.2.5, Neko 2.3, and a local **dev** checkout of Lime (the one that
  provides `ndll/Mac64/lime.ndll` and `ndll/MacArm64/lime.ndll`).
- Installed haxelib versions: flixel 6.2.0, flixel-addons 4.0.1, flixel-ui 2.6.5,
  openfl 9.4.1. The exact versions are pinned in `Project.xml`.

## Reproducible build (macOS)

```bash
bash tools/setup-haxelib.sh   # one-time: isolated project-local haxelib repo
bash tools/build-mac.sh       # release build -> export/release/macos/bin/Funkin.app
```

`tools/setup-haxelib.sh` creates `.haxelib/` with the four pinned libraries in
real directories (each with its own `.current` pointer) and symlinks everything
else from the machine-wide repo. The build therefore never changes the global
`haxelib set` pointers used by other projects (e.g. FNF-MeteoricEngine).

## Microsecond game clock

`NCE_MICRO_TIME` in `Project.xml` enables `source/core/MicroTime.hx`, which:

1. Reads hxcpp `__time_stamp()` (gettimeofday, µs resolution) — note that
   `haxe.Timer.stamp()` is **not** µs-precision here: the dev Lime checkout
   overrides it with `System.getTimer()/1000` (whole milliseconds).
2. Overwrites `FlxG.elapsed` on flixel's `preUpdate` signal, after flixel computes
   its ms-quantised value but before sound/state/camera/tween updates consume it.
3. Uses `Reflect.setField` to write `FlxG.elapsed` (it is `default,null`), so no
   global flixel patch is needed.

The FPS badge (`source/FpsCounter.hx`) also refreshes on a 20 ms (20000 µs)
interval using the same clock, instead of the old 100 ms counter.

## Performance changes in this engine

- Character/Boyfriend: per-frame `startsWith`/`endsWith` string work is cached
  and refreshed only when the animation/character name actually changes.
- PlayState: caches `SONG.song.toLowerCase()`, reuses one scratch `FlxPoint`
  for camera-follow midpoints, and iterates `notes.members` with a plain for-in
  instead of allocating a closure via `forEachAlive` every frame.

## Known platform note

The produced binary is **x86_64** (runs under Rosetta on Apple Silicon): the
project's released `lime.ndll` is x86_64-only. An arm64 native build requires
rebuilding `lime.ndll` for `MacArm64`, which is out of scope here.

## Crash fix (2026-11-27): segfault on re-entering a song and hitting a note

**Symptom**: EXC_BAD_ACCESS at address 0xc after restarting a song and hitting
a note. The crash report only had raw addresses; symbolising it against the
matching binary UUID showed the faulting instruction was in flixel 6.2.0
`FlxSprite.set_frames()`, specifically `frames->frames->__get(0)` reading a
null/dangling frame-array pointer.

**Trigger chain**: `goodNoteHit` -> `spawnNoteSplash` -> `new NoteSplash` ->
`set_frames(NoteSkin.splashFrames())`. `NoteSkin` cached its `FlxAtlasFrames`
in static fields, but flixel calls `FlxG.bitmap.clearCache()` on every
`switchState()`, destroying cached `FlxGraphic` objects whose `useCount` hit 0.
After a song restart, the static cache still held a freed atlas, so the first
note hit created a splash from a dangling collection and crashed.

**Fix**: `NoteSkin.invalidateAll()` is called once in `PlayState.create()`
before `Note.skin` is chosen, so the atlases are re-parsed against the current
bitmap cache on every song entry. Also added null guards around
`animation.curAnim` reads in `Character`/`Boyfriend` (flixel sets it to null
when a skin is missing an animation, e.g. a mod without a `miss` frame).

## Widescreen support (ported from FNF-MeteoricEngine)

Ported `MeteoricScaleMode` from FNF-MeteoricEngine as
`source/flixel/system/scaleModes/RebirthScaleMode.hx`. It adapts the logical
resolution to the window aspect ratio so wide and narrow windows both fill
the screen without black bars or distortion:

- window >= 16:9: height locked at 720, width = 720 x aspect, clamped
  [1280, 1600] (16:9 ~ 20:9);
- window < 16:9: width locked at 1280, height = 1280 / aspect, clamped
  [720, 1440];
- outside those ranges: falls back to proportional scale + centred bars.

Wiring (mirrors the Meteoric commits):
- `ClientPrefs.wideScreen` (default **off** = original 1:1 `StageSizeScaleMode`,
  zero behaviour change), persisted in the save file;
- `TitleState` applies the mode after prefs load, with a one-shot anti-loop
  `FlxG.resetState()` when the logical width changes;
- Options menu "Widescreen" toggle applies the mode immediately (new screens
  pick up the new layout; already-open screens are not reflowed);
- en/zh strings added to `core/Lang.hx`.

Debug: `NC_WIDE=1` / `NC_WIDE=0` on the command line forces the mode on/off
for one launch without editing the save.

Verified: clean build; `NC_WIDE=1` gives logical 1280x755 on a narrow window,
`NC_WIDE=0` leaves the raw 1440x808 default. No crashes.

## Stage scaling + HD display (ported from FNF-MeteoricEngine)

**Stage follows widescreen**: RebirthScaleMode.stageFactor() returns
max(FlxG.width/1280, FlxG.height/720) (clamped >= 1) when widescreen is on.
PlayState stores it in stageZoomFactor and applies it through gameZoom() at
every camera-zoom site (initial zoom, cutscene tween, beat zoom lerp), so the
whole world - stage scenery AND characters - scales together and the 1280x720
base composition fills the widescreen view instead of leaving empty space.
Widescreen off => factor 1, zero behaviour change.

**HD display**: ported three pieces from Meteoric:
- Project.xml: allow-high-dpi="true" on the window (native framebuffer at
  physical pixel density on Retina/scaled displays);
- ClientPrefs.highDPIRender (default on) + applyHighDPIRenderMode() writes
  meteoric_dpi_mode.txt next to the executable - the patched lime SDLWindow
  reads it at startup ('1' = 2x high-DPI, '0' = 1x performance); restart needed;
- source/flixel/text/FlxText.hx: project-local copy of flixel 6.2.0 FlxText
  patched with DPI supersampling from Meteoric - text bitmaps rasterise at
  ceil(window.scale) (1..4), draw() temporarily divides scale by the same
  factor so layout/scale semantics stay identical.

Both exposed in the Options menu ("Widescreen" / "HD Rendering") with en/zh
strings; stage scaling takes effect on entering a song, HD on restart.

Verified: clean build; widescreen + stage scaling runs with no crash; HD mode
file written as '1' on boot; Retina screenshot captured at 2880x1864.

### Fix: HUD text segments overlapped with HD + widescreen

Porting the FlxText DPI patch verbatim from Meteoric (flixel 5.2.2) to this
engine's flixel 6.2.0 caused a layout bug: ScoreDisplay positions its seven
colored FlxText segments by accumulating s.width. In 6.2, regenGraphic sets
the width field to the LOGICAL width already (unlike 5.2.2 where it is the
supersampled width), so also dividing by dpi in get_width/get_height made
each segment report half width -> all segments stacked on top of each other.
Fix: the project-local FlxText get_width/get_height no longer divide by dpi.
Verified by OCR of a Retina screenshot: the four HUD groups are spaced
correctly across the bottom (Score / Combo Breaks / Accuracy / Rank).

## Widescreen: menu relayout (not a rewrite)

Menus were laid out for a fixed 1280x720 and broke under the wider logical
resolution: fixed-size backgrounds left empty edges, and several anchors used
FlxG.width ratios that drifted left.

Added source/core/WideLayout.hx with two helpers:
- cover(spr): scale a background to COVER the logical screen (computed from
  frameWidth/frameHeight so it is safe to call after setGraphicSize), centred;
  never shrinks. Applied to MainMenuState (bg + magenta overlay), Freeplay,
  Options and Credits backgrounds.
- centerX / rightX / fromBase: small anchor helpers.

Other fixes:
- MainMenuState: menu items already used screenCenter(X); background/magenta
  now cover, so no empty bands.
- FreeplayState: score + PERSONAL BEST text switched from FlxG.width * 0.7
  to a right-anchored box (width - 320 - 12), with its black bar resized.
- StoryMenuState: tracklist "screenCenter(X) - FlxG.width*0.35" (negative on
  wide screens) replaced with a 5% left margin; the three week characters
  anchor to their 1280-base positions plus a centred offset.
- CreditsState: layout constants are now runtime statics refreshed per create()
  (1280-base + centred offset); bottom hint panel spans the real width.

Verified by screenshot pixel-scanning at three heights across all five menus:
left/mid/right samples are non-black (full coverage), and OCR shows the four
main-menu items horizontally centred and evenly spaced.

## Font: subsetted Noto Sans CJK SC (Medium)

The UI shipped a 16.4 MB full Noto Sans SC Regular even though it only ever
draws a few hundred distinct CJK characters.

- New assets/fonts/NotoSansSC-Medium.ttf is **Noto Sans CJK SC** instanced to
  weight 500 (Medium - crisper at UI sizes than Regular) and subset to the
  characters the game actually uses: 16.4 MB -> 261 KB (-98%).
- source/core/Lang.hx ZH_FONT points at it; the old file is gone.
- tools/subset-font.sh regenerates it (downloads the variable font, instances a
  weight, subsets against every CJK char found in source/). Run it after adding
  new Chinese UI strings or the new glyphs will fall back to the system font.

Verified by screenshot + OCR (zh language): 偏好设置 / 延迟校准 / 重置分数 /
退出 / 玩法、音频与显示相关的设置都在这里 / 上下键 选择回车 确认 ESC 返回
all render correctly.

## Memory: streaming audio

Music was fully decoded into RAM. A 3-minute OGG decodes to ~25-30 MB of PCM,
and the instrumental and vocals were both resident at once.

- PlayState: instrumental + vocals use FlxSound.loadStreamed() on desktop with
  .ogg (chunked reads). Non-desktop / .mp3 keeps the embedded path.
- TitleState: the menu loop (freakyMenu) streams too - it plays for as long as
  the player sits in menus.

Measured RSS (NC_WIDE=1, tools/mem-probe.sh):
  in-song before: 1119 MB   after: 701 MB   (-37%, ~418 MB saved)
  main menu:       220 MB
  freeplay:        181 MB

Note: the remaining in-song footprint is decoded textures (character/stage
atlases are large PNGs expanded to RGBA in memory), not audio.
