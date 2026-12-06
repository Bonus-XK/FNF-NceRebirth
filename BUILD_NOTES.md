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

## Reproducible build (Windows)

```powershell
pwsh -File tools/build-windows.ps1            # debug build -> export/debug/windows/bin/Funkin.exe
pwsh -File tools/build-windows.ps1 -Release    # release build
pwsh -File tools/build-windows.ps1 -SetupOnly  # deps only
pwsh -File tools/build-windows.ps1 -Clean      # wipe the target before building
```

Unlike the macOS path, the Windows script does not rely on a dev Lime checkout:
stock lime 8.3.2 ships `ndll/Windows64/lime.ndll`, so no `setup-lime-sdl3.sh`
equivalent is needed. `allow-high-dpi` in `Project.xml` is therefore inert here
(it needs the patched SDLWindow); HD rendering must be validated on Windows
before claiming the mode works.

Toolchain used for the verified build (2026-12-05):

- Haxe 4.2.5, Neko 2.3.0 (`NEKOPATH` set by the script; override with
  `NC_NEKO_DIR`), MSVC from `D:\VSBuildTools` (VS 2022 Build Tools, x64).
- haxelib repo is project-local: `.haxelib/` under the repo root. The script
  never touches the machine-wide `haxelib set` pointers (the same isolation
  rule as `tools/setup-haxelib.sh`). `NC_HAXELIB_SRC` names the fallback source
  used when a download fails and a machine-wide copy of the exact version
  already exists.
- Pinned versions now match the latest published haxelib releases:
  flixel 6.2.1, flixel-addons 4.0.2, flixel-ui 2.6.5, openfl 9.5.2,
  lime 8.3.2, hxcpp 4.3.2, newgrounds 2.0.3, format 3.8.0, hxp 1.3.1,
  plus `hscript-meteoric` from git (`Bonus-XK/hscript-meteoric`).

### Dependency bump 2026-12-05 (macOS pins -> latest)

The previous pins were flixel 6.2.0 / flixel-addons 4.0.1 / openfl 9.4.1.
Two in-repo flixel overrides were checked against the newer upstream before
bumping:

- `source/flixel/input/actions/FlxAction.hx` — its whole reason for existing is
  that upstream `check()` dedups on `FlxG.game.ticks`. flixel 6.2.1 still does
  exactly that (`FlxAction.hx:439`), so the override is still required and still
  correct.
- `source/flixel/text/FlxText.hx` — the DPI supersampling patch. Not diffed
  against 6.2.1's upstream copy; treat the HD-text path as needing a visual
  re-verification after any further flixel bump.

`hscript-meteoric` compiles unchanged against Haxe 4.2.5.

### Verified on Windows (2026-12-05)

Only what was actually observed is listed:

- `lime build windows -debug` links and exits 0 (1751 objects).
- `export/debug/windows/bin/Funkin.exe` launches, creates its window, and the
  title screen (logo, gf animation, HaxeFlixel 6.2.1 debug overlay) renders at
  ~344 fps with ~158 MB in the debugger readout.
- Incremental rebuild after the full build succeeds.

NOT verified on Windows yet: menus, Freeplay, story mode, gameplay/judgement,
widescreen (`NC_WIDE`) and HD modes, streaming audio, the `tools/test_scripts.sh`
47-case gate, and a release (non-debug) build. Do not describe these as working
on Windows until they are run.

## CI (GitHub Actions): macOS x86_64

`.github/workflows/build-macos.yml` (adapted from FNF-MeteoricEngine's
`build-macos.yml`; runs on push to main + manual dispatch, macos-26 runner):

1. `ci/setup-haxe-ci.sh` — Haxe 4.2.5 + Neko 2.3.0 into `$HOME` (x86_64 under
   Rosetta, same as the local Intel Homebrew toolchain).
2. `ci/install-deps.sh` — NCE's pinned haxelib set: flixel 6.2.0 / openfl 9.4.1 /
   flixel-addons 4.0.1 / flixel-ui 2.6.5 / hxcpp 4.3.2 / newgrounds 2.0.3 /
   format 3.8.0 / hxp 1.3.1 + `haxelib git hscript-meteoric`.
3. hxcpp patches — mac-toolchain.xml switches from `xcrun --sdk macosx${VER}`
   aliasing to absolute clang++ + MacOSX.sdk symlink (macos-26 image cannot
   resolve the alias); zutil.h overwrite for the TARGET_OS_MAC/fdopen clash.
4. `ci/setup-lime-sdl3.sh` + `ci/lime-sdl3-patch/` — assembles the same custom
   lime 8.2.2 tree as the local `~/lime-full` checkout (the patch files are
   byte-identical to it), then `neko run.n rebuild lime mac` rebuilds the ndll.
5. `tools/build-mac.sh` builds the game; `tools/test_scripts.sh` runs the
   47-case script gate; ad-hoc codesign; artifact upload `funkin-macos-x64`.

CI-mode adjustments in the tools (all local-behaviour preserving):

- `tools/setup-haxelib.sh` falls back to `$HOME/haxelib` as the dependency
  source when `/usr/local/lib/haxe/lib` is absent; **lime is written as a
  `.dev` pointer** (local: `~/lime-full`, CI: `/tmp/lime-full`) instead of
  symlinked, and picks it up from `$SRC/lime/.dev` or `/tmp/lime-full`.
- `tools/build-mac.sh` / `tools/test_scripts.sh` NEKOPATH fallback order:
  env > `$HOME/neko` (CI) > `/usr/local/lib/neko` (local Intel Homebrew).
- `tools/test_scripts.sh` prefers the project-local `.haxelib` for
  HAXELIB_PATH so the hscript-meteoric git dependency resolves in CI.

The local `~/lime-full` checkout is the single source of truth for the lime
patch set: when it changes, re-copy the touched files into `ci/lime-sdl3-patch/`
and commit (the CI cache key hashes the patch dir, so caches rotate then).
The historical `superlinter.yml` (permanently failing dead file) was removed.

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

## Menu input edge fix (in-repo FlxAction override)

`source/flixel/input/actions/FlxAction.hx` shadows flixel 6.2.0's
`FlxAction` (the project's `source/` classpath precedes the haxelib, same
pattern as `source/flixel/text/FlxText.hx` and `RebirthScaleMode.hx`).
The only behavioural change: the per-action `check()` dedup key moves from
`FlxG.game.ticks` (an **Int millisecond** counter) to a counter that advances
once per `FlxGame.update()` via `FlxG.signals.postUpdate`.

Why: `ClientPrefs.applyFramerate()` runs the desktop build uncapped
(`drawFramerate = updateFramerate = 1000`, `vsync=false`). Several game updates
therefore land in the same millisecond, so flixel's `check()` would return a
stale cached `triggered` edge without advancing the underlying `FlxInput`
`JUST_PRESSED` / `JUST_RELEASED` states. A single arrow-key press in the main
menu could then move the selection 2–3 slots or none at all (all menus use
`Controls.UP_P`/`DOWN_P`). The per-frame counter keeps the "evaluate once per
frame" guard intact while giving each real frame a distinct identity.

The hook is registered lazily and idempotently on the first `check()`, so it
survives `FlxG.reset()`/state switches and never registers twice. No haxelib is
patched; the override lives entirely in this repo and is reproducible from a
clean checkout. Global input semantics (gameplay keys under `NCE_MICRO_TIME`,
gamepad, accept/back) are unchanged apart from consuming each edge exactly
once per frame.

### Song time readout (HUD)

`objects/SongTimer.hx` draws `elapsed / total` (mm:ss) plus a thin progress bar
in the top-left of the HUD (the top centre holds the BOTPLAY badge and the
top-right holds the score, so the left edge is the only free corner).

- **Clock**: `Conductor.songPosition` is in **milliseconds** and is clamped at 0
  because the countdown drives it negative; the readout must never show a
  negative time.
- **Total length**: `FlxG.sound.music.length` (also ms) is latched the first
  time it reads positive — a streamed track answers 0 for the first few frames,
  so reading it per frame would flicker `--:--`. Verified: Bopeebo reports
  76800 ms → `01:16`.
- **Cost**: the label is only rebuilt when the displayed *second* flips, and the
  bar only re-scales when the ratio moves by >0.0005, so a static frame does no
  string allocation. Same caching discipline as `ScoreDisplay`.

### Character/arrow animation display (ported from Meteoric)

Meteoric's approach is **not** to slow the animation frames; it holds the
*pose* longer and lets each hit restart the clip cleanly:

- `Character.singDuration` (default **6** here, Meteoric uses 4, overridable
  per character) drives a shared `singThreshold = stepCrochet * 0.0011 *
  singDuration`. Both player (`isBf`) and opponent now use this one formula —
  the old code had separate magic numbers (`stepCrochet*4*0.001` player,
  `*6.1*0.001` for dad), which made holds inconsistent.
- `_lastSing` fallback: when a sing clip finishes and flixel clears `curAnim`,
  the character still returns to dance/idle instead of freezing on the last
  frame (Meteoric's visual-fix commit 58dddb9 has the same guard).
- `Boyfriend.update()` no longer duplicates `holdTimer` bookkeeping; it stays
  in `Character.update()` so player/opponent share one code path.
- `StrumNote.confirm()` throttles replay: if the confirm clip is still playing,
  a same-lane hit does not `playAnim(CONFIRM, true)` again — otherwise rapid
  same-arrow hits reset the clip to frame 0 and look like multiple flashes.
  (Meteoric does the equivalent per-frame per-lane with `botBatchStrumDone` /
  `_settleAnimDone`.)

Not ported: the `-loop` animation suffix (`singXXX-loop`) — NCE's bundled
character atlases have no such frames; it only applies to mod characters.

**Root cause of "the sing pose is over almost instantly"**: `PlayState.beatHit()`
unconditionally called `dad.dance()` on every `mustHitSection` beat, without
checking whether dad was mid-sing. That truncated the pose to at most one beat
(500ms at 120BPM) regardless of `singDuration`. The call (and the GF equivalent)
now skips while the character's current animation is a `sing*` clip, so the
`singDuration` hold is what actually governs the pose length.

**Root cause of "the camera drifts slightly after hitting a note"**:
`PlayState.charCenter()` built the camera-follow target from
`spr.frameWidth`/`frameHeight`, which change per frame. A sing frame is bigger
than the idle frame, so every note hit nudged the follow target and the camera
followed it. Sizes are now captured once per sprite (the idle framing) and only
`spr.x`/`spr.y` move the target, so animation-driven frame size no longer moves
the camera.

**Root cause of "dad repeats the up pose several times"**: flixel's
`addByPrefix(name, prefix, frameRate, looped=true, ...)` defaults `looped` to
**true**. Dad's four `sing*` clips (and Pico's two `sing*miss`) were the only
sing animations in the repo that omitted the `false` argument, so one key
press looped the pose forever instead of playing once and holding. All sing
clips now pass `looped=false`; the pose holds until `singDuration` expires,
then returns to dance. `idle`/`dance` clips keep their intentional looping.

### Smooth menu selection at uncapped framerates

The same high-framerate issue affected menu *motion*: several helper lerps used
a fixed per-update factor (`Alphabet`/`MenuItem` y/x at 0.16/0.17,
`OptionsMenu` highlight fade at 0.35), which snapped almost instantly at 1000
fps but glided at 60 fps. These now use framerate-independent exponential
damping `1 - pow(1 - k, elapsed * 60)`, matching flixel's own camera-lean
pattern. Focus alpha (Story week / Freeplay song / Pause items) is driven
through a smoothed `targetAlpha` instead of an instant `alpha` assignment, and
Credits' selector bar plus MainMenu's frame-size swap are eased with
`FlxTween` (`quartOut`). Rapid presses cancel stale tweens so nothing stacks.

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

## Font: Chinese UI font

- assets/fonts/NotoSansSC-Regular.ttf is the COMPLETE Noto Sans SC (16.4 MB,
  ~44810 glyphs) and source/core/Lang.hx ZH_FONT points at it. Chinese text is
  rendered by simply naming that font in setFormat() — the same way Meteoric
  handles fonts, with no special CJK code.
- IMPORTANT: do NOT cut the CJK font into a character subset. New UI strings
  and mod translations would silently render as tofu. Always use the complete
  font file.

Verified by screenshot + OCR (zh language): 偏好设置 / 延迟校准 / 重置分数 /
退出 / 玩法、音频与显示相关的设置都在这里 / 上下键 选择回车 确认 ESC 返回
all render correctly.

## 图集重打包：本次内存工作的主体 (2026-12-06, Windows release)

### 问题

资产 PNG 在磁盘上只有 ~60 MB，但解码成 RGBA 后合计 ~2.9 GB。原因是官方图集
用 8192x8192 这类超大画布，而内容占用普遍不到 70%，且大量动画帧**共用同一块像素**
（Adobe Animate 每帧都写一条 SubTexture，即使连续帧完全相同）。一张 8192x8192
图集解码即 256 MB，CPU 与 GPU 各一份。

### 做法

`tools/repack-atlas.py` 重打包 Sparrow 图集：

- 以 **唯一矩形**为单位重排（像素完全相同的帧继续共享一块，不去重画）；
- 帧名、`width`/`height`、`frameX`/`frameY`/`frameWidth`/`frameHeight` **原样保留**，
  只有 `x`/`y` 改变 —— 因此不可能产生视觉差异；
- 多种打包策略（solved shelves / grid / rows / columns）都试一遍，取画布面积最小的；
- 画布尺寸从**实际 PNG** 读取，不用 XML 里的旧值；
- **不做 `*.orig` 备份** —— 原件由 git 保管。备份方案会把已打包的图冻结成新的
  "原件"，二次运行时在已打包图上再打包，导致坐标漂移。

`tools/repack-all-atlases.py` 批量处理 `assets/images` 下所有配对的 xml/png。
`tools/verify-atlas-repack.py <原版提交>` 对 git 原件做**逐帧像素级**校验：
帧元数据、边界、像素字节三项全部比对。

### ⚠️ 事故与修复（务必保留此记录）

第一次重打包（提交 `d6063bf`）**有 bug**：`pack_rows` 把行游标和行最大宽度混用，
导致 `pack()` 返回的画布高度小于实际放置范围，**55 个图集的帧坐标越出 PNG 边界**。
画面虽然在主流程看起来正常，但相当多帧会取到空白或错误区域。

根因与修复：

1. `pack_rows` 改用独立的 `cursor` 字段；
2. `pack()` 不再信任打包器自报的尺寸，改为**从实际 placements 推导**画布；
3. 输入前校验每个源矩形都在真实 PNG 内，输出后自检每个帧都在新画布内；
4. 新增 `verify-atlas-repack.py` 做像素级验证；
5. 删除所有 `*.orig`，源码原件统一由 git（`1f5f584`）保管。

**当前工作区的图集是从 `1f5f584` 原件重做、并通过完整校验的版本，不是 `d6063bf`。**

### 结果（修复后）

- `repack-all` 口径：73 个图集扫描画布 2707 MB → 1744 MB。
- 像素校验口径（只统计有 SubTexture 的 74 个图集）：**677 MB → 436 MB（省 241 MB）**。
  两个口径不同是因为 `repack-all` 把无 SubTexture 的大背景图也计入了扫描。

完整性校验（对照 `1f5f584`）：**0 处元数据差异、0 处越界、0 处像素差异**。

Windows release 实测（`tools/mem-probe.ps1`，RSS，修复后版本）：

| 场景 | 改动前 | 改动后 |
|---|---|---|
| 歌曲峰值 (bopeebo) | 682.3 MB | **~470-515 MB** |
| 歌曲稳定 | 171.2 MB | **~175 MB** |
| 主菜单稳定 | 296.8 MB | **~215 MB** |

画面验证：`--song=bopeebo --botplay` 截图，角色/音符/舞台/HUD 全部正确，
BOTPLAY 判定 Score 0 / Combo Breaks 0 / Accuracy 100% / Rank S。

### GfxPolicy 阈值调优：2048 → 512（额外 ~20 MB）

`GfxPolicy.minDimension` 原为 2048，意味着**小于 2048px 的图集仍保留 CPU 副本**
（143 张图）。降低阈值让更多图走"上传 GPU 后释放 CPU 副本"的路径：

| 阈值 | 进曲稳定 RSS（3 次） | preloadWarm |
|---|---|---|
| 2048（原值） | 175.2 / 181.8 / 176.4 MB | 7 textures uploaded, 6 released |
| **512（采用）** | **162.6 / 163.2 / 151.0 MB** | 19 uploaded, 11 released |
| 256 | 164.5 / 162.0 / 168.9 MB（无额外收益） | — |

512 是收益与稳定性的平衡点，256 没有继续改善。BOTPLAY 截图确认画面正常
（Score 0 / Breaks 0 / Accuracy 100% / Rank S）。
注意 `releasedBytesLive` 这个名字有误导：它是**累计已释放**的字节数（324 MB），
不是仍占用的内存。

### 为什么进曲稳定值没有跟着下降 —— 已到平台下限

图集画布大幅缩小后，进曲 RSS 仍稳定在 ~175 MB，说明剩余部分不是纹理。
空载实测（窗口刚出现、未加载任何资产）RSS 已达 **105 MB**，其构成：

| 模块 | 内存 |
|---|---|
| `nvoglv64.dll`（NVIDIA OpenGL 驱动） | 37.9 MB |
| `nvgpucomp64.dll`（NVIDIA GPU 编译后端） | 31.9 MB |
| `Funkin.exe`（游戏本体，含 hxcpp 运行时） | 16.2 MB |
| `lime.ndll` | 8.4 MB |
| 其余系统 DLL（88 个模块合计 187.9 MB，含共享页） | — |

即**约 70 MB 是显卡驱动 DLL，完全不在游戏代码控制范围内**。
Haxe/OpenFL/Lime/hxcpp 空载 105 MB RSS 是这套技术栈的下限；在此之上再加载一首歌的
舞台与角色，约 160 MB 已是可持续的最低水平。**100 MB 以下对这个技术栈不可达**，
除非更换渲染后端（如自行实现 SDL3/Vulkan 路径并绕开 OpenGL 驱动）或改写成原生程序。

### 同机实测 CNE：并不存在 "6 MB" (2026-12-06)

用户提出"CNE 在这台电脑上只有 6 MB"。直接用用户桌面上的
`C:\Users\Administrator\Desktop\cne\CodenameEngine.exe`（v1.1.0-rc 系列），
用与 NCE 完全相同的 `WorkingSet64` / `PrivateMemorySize64` 口径实测：

| CNE 场景 | RSS | Private |
|---|---|---|
| 启动 1s | 57.8 MB | 21.1 MB |
| 菜单稳定 (15-18s) | **184.6 MB** | 255.8 MB |
| `-song bopeebo 1` 进曲稳定 (17-20s) | **~170 MB** | ~240 MB |
| 进曲峰值 | 212.8 MB | — |

注意：启动最初 1 秒 RSS 只有 57.8 MB（此时还没加载资源），但这只是**启动瞬间**，
不是可游玩状态；稳定后与 NCE 同量级。

对比 NCE 同机数据：菜单 215 MB、进曲 151-164 MB。
**即 NCE 进曲内存已低于 CNE；菜单略高但同量级。**
CNE 官方宣称的也是 "< 500 MB"（FEATURES.md），从未声称 6 MB。

6 MB 这个数字可能来自把某个计数器（如 GC 堆、某单个模块、或
`PrivateMemorySize64` 在 1s 时的 21 MB）误读为进程总 RSS。
无论如何，用任务管理器同一列（工作集）看，两者都在 170 MB 上下。

### "爆改 lib" 路线：三条实验全部否决 (2026-12-06)

用户要求从底层库层面继续压内存。以下实验均为**可完全回退**的临时改动，
每次实测后都已恢复干净状态（工作区无残留）。

1. **hxcpp GC 调优**（`HXCPP_GC_NURSERY` + `HXCPP_GC_BLOCK_16K`，CNE 的
   `project.xml` 就开着这两项）：
   - clean rebuild 成功，且**没有崩溃**——AGENTS.md 里"会启动崩溃"的结论
     对当前代码已经过时。
   - 但进曲 RSS 为 168.2 / 168.4 / 163.3 MB，与基线 164 MB **持平，无收益**。
   - 结论：不启用。

2. **让 CPU 像素缓冲真正释放**：openfl 9.5.2 的 `BitmapData.disposeImage()`
   源码（`BitmapData.hx:823`）只有一行 `readable = false`，**并不释放**
   `image.data`（`UInt8Array`，才是真正占内存的 decoded RGBA）。
   在 `GfxPolicy.tryRelease()` 中于 GPU 上传后追加 `img.data = null`：
   - 实测 163.4 / 163.6 MB，与基线持平。
   - 说明 hxcpp GC 本来就会回收 `readable=false` 的 buffer，手动清 data 多余，
     且会引入 GL context loss 后无法从 asset 重载的风险。
   - 结论：回退。

3. **清空 Lime 底层缓存** `lime.utils.Assets.cache.clear()`（每 120 帧一次）：
   - 进程直接段错误，`exit=-1073741819`（access violation）。
   - 原因：flixel 仍持有这些 `Image` 对象引用，强清后渲染访问悬空指针。
   - 结论：不可行，已回退。

三条路径共同说明：剩余 ~160 MB 不是 API 层面的"缓存忘了清"，而是
**活跃纹理 + 技术栈固定开销**。进一步降低只能改渲染架构（绕开 OpenGL
驱动或改用压缩纹理的原生路径），不是调库参数能解决的。

### 注意

- PNG 磁盘体积与内存无关，此项不作为目标。
- **绝不要重新引入 `*.orig` 备份**；原件在 git 的 `1f5f584` 里，
  批量重做前先用 `git cat-file blob` 恢复原件。
- `Project.xml` 里 `exclude="*.orig"` 保留，防止历史遗留备份被打包。
- 规则沿用 `AGENTS.md`：改资产后必须真机验证，本次已做 BOTPLAY 截图确认。

## CNE 内存对照实测 (2026-12-06, Windows)

调查 Codename Engine 内存占用低于本引擎的原因，并在 Windows 上做了对照实测。

### 测量方法

`tools/mem-probe.ps1` 启动 `export/debug/windows/bin/Funkin.exe`，每 500 ms 采样
进程 Working Set（`GetProcessMemoryInfo`），输出时间序列与峰值。
为此给 `source/FpsCounter.hx` 的 `currentMemoryBytes()` 补了 Windows 分支
（此前只有 linux 读 `/proc/self/statm`，Windows 会回退到 GC 堆大小，测不到真实占用）。
`ncr_rss_bytes()` 用 `PROCESS_MEMORY_COUNTERS.WorkingSetSize`，与任务管理器一致。

### 结果：CNE 抄来的两个 define 无可测量收益（已否决）

`openfl_pool_events` + `lime_disable_assets_version`（CNE `project.xml` 里启用的）
在标准 openfl 9.5.2 / lime 8.3.2 上实测：

| 场景 | 未启用 | 启用 | 差异 |
|---|---|---|---|
| 主菜单稳定值 | 310.7 MB | 320.3 MB | +9.6 MB |
| 歌曲峰值 (bopeebo) | 672.5 MB | 673.3 MB | +0.8 MB（噪声） |
| 歌曲结束后稳定值 | 207.5 MB | 195.1 MB | -12.4 MB |

**重要修正**：主菜单同一构建三次重复测得 294.4 / 314.7 / 312.9 MB，单次运行内
曲线在 300–317 MB 之间持续抖动（±10 MB，与 debug 构建和 GC 行为有关）。
因此上表中的 ±10 MB 级差异**落在噪声范围内，不足以支撑任何结论**；唯一可信的
是歌曲峰值（±0.8 MB）在误差内没有变化。

判定仍为**不启用**：没有任何可测量的收益，改动只会增加不必要的风险面。
`Project.xml` 里保留为注释并注明上述实测数据。

结论修正：真正测量歌曲内存需要 release 构建，debug 构建的抖动会淹没差异。

### 歌曲内存主体不是引擎差异，是资产尺寸

进曲后稳定在 ~680 MB，逐项测算（`bopeebo` / mainStage）：

| 图集 | 像素 | 解码后 RGBA |
|---|---|---|
| `GF_assets` | 8192x8192 | **256 MB** |
| `BOYFRIEND` | 8192x4096 | **128 MB** |
| `DADDY_DEAREST` | 4096x2048 | 32 MB |
| 其余（NOTE/splash/logo 等） | — | ~33 MB |
| 合计 | — | **~449 MB** |

即剩余内存的主体是两张超大图集的解码结果，与脚本层、GC、事件池全部无关。
`GF_assets` 一张就是 256 MB——这是官方资产的尺寸问题，不是引擎问题。

### GfxPolicy 确实在工作，且本引擎已领先 CNE

进曲日志证实：

```
[GfxPolicy] preloadWarm: 8 textures uploaded, 7 CPU copies released in 248 ms
```

即 8 张大纹理已提前上传显存、7 份 CPU 副本已释放（约省 200+ MB 的常驻 CPU 副本）。
`ClientPrefs.gfxCpuRelease` 默认 **true**（注意 `source/core/GfxPolicy.hx` 文件头注释
写的「默认 false」已过时，应以 `ClientPrefs` 为准）。

CNE 没有等价的「大纹理 GPU 预上传 + CPU 副本释放」机制，这是本引擎相对 CNE 的
既有优势。继续压低歌曲内存的**唯一有效手段是把 GF_assets 从 8192² 缩到 4096²
（256 MB → 64 MB）或拆分图集**，属于资产侧工作，不需要改动引擎。

### CNE 真正的内存优势（源码结论，未移植）

CNE 的 `building/libs.xml` 显示它自建了五个分叉库：`cne-hxcpp` / `cne-openfl` /
`cne-lime` / `cne-flixel` / `cne-flixel-addons`。其内存优势主要来自：

1. **`flixel.sound.FlxSoundData`**（`cne-flixel`）：`streamMinimumLength = 8000`，
   任何 ≥8 秒音频自动流式解码；配合 `useCount` / `destroyOnNoUse` / `unused`
   做引用计数自动释放。本引擎用标准 `FlxSound.loadStreamed()` 手动版，已拿到大部分
   收益，但没有自动释放。
2. **`HXCPP_GC_NURSERY` + `HXCPP_GC_BLOCK_16K`**：CNE 启用；本引擎实测会启动崩溃
   （见「故意不移植」清单），不可用。
3. `FunkinCache` 双层缓存：本引擎已移植为 `core/DualLayerCache.hx`。
4. 舞台 `high-memory` / `low-memory` XML 裁剪：仅影响 4 个舞台的背景装饰，收益低。

`Options.lowMemoryMode` 本身只是 `Stage.hx:108-112` 的两行节点分派，与全局内存无关；
在低质量画质下被强制打开（`Options.applyQuality()`）。官方舞台 XML **只用了
`<high-memory>`，没有一处 `<low-memory>`**。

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


## Memory round 2 (Codename Engine / Meteoric ports)

Studied CodenameCrew/CodenameEngine (and its cne-flixel fork) plus the local
FNF-MeteoricEngine. Ported what was safe and measurable:

### GPU texture memory (core/GfxPolicy.hx, from Meteoric/SeiunEngine)
Large atlases (≥2048px) are uploaded to the GPU up front at the end of
PlayState.create(), then their CPU-side RGBA copy is disposed. OpenFL uploads
lazily, so without this each new atlas hitches on first draw AND costs two
copies (CPU+GPU) of ~64 MB per 4096² atlas. Memory drops ~50% for textures;
upload hitches disappear. Records released images so the registry can be
pruned; never releases a bitmap that has not been uploaded to the GPU.
Toggle: ClientPrefs.gfxCpuRelease (default ON), exposed in Options ▸ GPU
Texture Memory. Verified working on this Mac build.

### Dual-layer asset cache (core/DualLayerCache.hx, from Codename Engine)
Replaces openfl's AssetCache with two tiers: current-scene assets and
previous-scene assets. On preStateSwitch the previous tier is cleared (also
from Lime's cache); getBitmapData/getFont/getSound promote a hit from the old
tier back to the current one. Result: cross-scene asset reuse without the
"cache only grows" behaviour of the default openfl cache.

### GC on scene switch (Main.hx)
postStateSwitch runs a full Gc.run(true)+Gc.compact() in the natural gap
between scenes, so load-time garbage does not trigger a GC during gameplay.

### Deliberately NOT ported
- HXCPP_GC_NURSERY / HXCPP_GC_BLOCK_16K: caused startup crashes with this
  project's patched flixel (and made incremental builds unreliable).
- FlxSoundData-style length-graded streaming: needs Codename's custom flixel
  fork; OpenFL already caches SFX, so marginal benefit is small.
- Built-in RSS readout in FpsCounter: external tools/mem-probe.sh covers it.

### Measured (NC_WIDE=1, --song=bopeebo, same scene)
  baseline (629b876):        686 MB RSS
  + cache + GC hooks:        715 MB (retains previous-scene assets briefly)
  + GfxPolicy:               290-582 MB RSS (usually ~320 MB; variance from
                             the 5 s background release sweep)
  main menu:                 214 MB

IMPORTANT verification note: when testing repeatedly, macOS "reopen windows"
/ crash-report dialogs can block new game processes (empty log, ~60 MB RSS,
no Haxe traces). Kill UserNotificationCenter and use a CLEAN rebuild after
changing haxedefs; incremental builds left stale generated code that crashed.


## FreeplayState: behaviour port from Meteoric (UI untouched)

Ported the *behavioural* logic of FNF-MeteoricEngine's FreeplayState into our
vanilla-UI FreeplayState (the visual redesign is deliberately NOT ported):

- Score text is rebuilt only when the displayed number changes (was every
  frame — the densest GC-feeding spot in a menu that sits still).
- Per-song difficulty memory: returning to a song keeps its last difficulty.
- Mouse wheel / click selection with throttling, HOME/END jumps, held-arrow
  acceleration, SHIFT x3, and a mouse-vs-keyboard互斥 lock so tiny jitters do
  not change selection.
- 300 ms click-swallow window after closing a substate (prevents click-through).
- SPACE previews the selected song (inst + voices), same song toggles
  play/pause, changing song restarts preview after a 180 ms debounce; preview
  is torn down when leaving the state or entering a song. ENTER (keyboard) or
  gamepad ACCEPT enters a song, so SPACE no longer accidentally starts it.
- Menu BPM is reset to 102 on create so returning from a different-BPM song
  does not speed up the menu beat.

Skipped (needs systems this engine does not have): WeekData/Difficulty class
hierarchy, BackButton, the various SubStates, Mods, LoadProbe, songColors,
accuracy/rating storage (this engine only stores scores).

### Freeplay visual port from Meteoric (2026-11-30)

The Meteoric **look** is now ported on top of our vanilla-UI Freeplay, without
importing any of Meteoric's Psych-only systems (no WeekData / LoadProbe /
BackButton class / GameplayChangers / Replay / ScriptManager substates):

- Right-hand info panel: song title, `opponent · week · index/total` meta line,
  a rank badge (derived from the stored score, **no new save fields**), the
  personal-best score, difficulty and a score progress bar.
- Bottom frosted hint strip and a circular back button with hover glow.
- Per-song `HealthIcon` that follows its list row (reads `opponent` straight
  from the chart JSON, cached; falls back to `dad`).
- Background tinted per week with a `FlxTween.color` crossfade.

Panels/circles are drawn pixel-by-pixel into `BitmapData` instead of going
through `FlxSpriteUtil`'s Graphics API, so edges stay crisp under the HD
supersampling patch. Layout uses `FlxG.width` so it follows the widescreen
logical resolution (observed 1221×720 with `NC_WIDE`), not a hard-coded 1280.

`StoryMenuState.weekDataStatic` is now exposed so Freeplay can label which week
a song belongs to.


## Chart format: our own flat, per-difficulty format (official note data)

Replaced the old section-heavy FNF 0.2.7 charts with a compact format of our
own design, carrying the note data from FunkinCrew's official FNF v0.8.x
charts (so note counts and placement now match the new game, e.g. Bopeebo has
88/102/124 notes on easy/normal/hard instead of the old identical 117).

### Format (one file per difficulty, at assets/data/<song>/<song>[-diff].json)
- version: 1, song: name, bpm, speed, notes: flat array
- each note: [time_ms, dir, sustain_steps?]
- dir 0-3 = boyfriend (left/down/up/right), 4-7 = opponent.
- sustain is in steps (engine multiplies by stepCrochet).
- normal uses bare filename, easy/hard use -easy/-hard (matches Highscore.formatSong).
- flat array = one Json.parse call, no section wrappers / trailing garbage.

### Source data
Official builds do not publish chart JSON on GitHub (assets submodule empty).
Extracted from the official v0.8.6 Linux build (itch.io) — only the 28 chart
and metadata JSON files were kept, no audio/art.
tools/convert-charts.py converts them to our format, mapping official ids to
our folders (philly-nice -> philly) and only the 19 songs whose audio we ship.
Old section-based charts are still accepted by Song.loadFromJson() for legacy
mods (ridge/smash stay in the old format).

### Runtime
source/chart/Song.hx fromFlat() converts flat notes back into the existing
section layout (grouped per 16 steps), so PlayState / judgement / rendering
need no changes. mustHitSection stays true; dir>=4 notes are flipped to the
opponent by PlayState's existing modulo logic.
Verified: bopeebo normal loads 102 notes, gameplay + botplay works, story mode
and Freeplay both load charts correctly.


## Stages: data-driven, ported from FunkinCrew v0.8.x (batches 1-6)

Replaced the nine hardcoded buildStageXxx() backgrounds with a data-driven
loader that reads FunkinCrew-style stage JSON, so stage layout matches the new
game while this engine keeps its own runtime.

### Layout
- source/stage/StageData.hx   typedefs (props / characters / cameraZoom)
- source/stage/StageLoader.hx reads assets/stages/<id>.json and builds props:
  plain images, solid colour props (#RRGGBB), sparrow + spritesheet-packer
  atlases, per-prop animations (frameIndices or prefix), scroll factors,
  scale, isPixel, and a skip list for props owned by bespoke engine classes.
- assets/stages/*.json        official stage data
- assets/images/stages/       official stage art (~5 MB)

### Ported stages
mainStage (bopeebo/fresh/dadbattle/tutorial), schoolEvil (thorns),
spookyMansion (spookeez/south/monster), school (senpai/roses),
mallXmas (cocoa/eggnog), mallEvil (winter-horrorland),
phillyTrain (pico/philly/blammed). limoRide keeps the engine's
BackgroundDancer implementation.

### Notes
- Props backed by bespoke classes keep their own code and are skipped by the
  loader: weeb/bgFreaks (BackgroundGirls), christmas boppers + santa
  (beat-driven members), philly city lights + passing train.
- spookyMansion ships an Adobe-Animate atlas in the official build; StageLoader
  aliases it to this engine's equivalent sparrow export and remaps the
  frame prefixes, so no flxanimate dependency is needed.
- Every builder falls back to its previous hardcoded layout if the JSON or art
  is missing.

Verified: each stage loads, renders and runs in botplay with no crashes
(mainStage, schoolEvil, spookyMansion, school, mallXmas, mallEvil, phillyTrain).
