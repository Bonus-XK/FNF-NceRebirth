# AGENTS.md — NCE Rebirth（NovaComet Rebirth）

## 项目

NCE Rebirth —— 基于**原版 FNF 0.2.7.1**（ninjamuffin99/Funkin）深度重写的 FNF 引擎
（Haxe / OpenFL / Lime / hxcpp），并移植 FNF-MeteoricEngine 的宽屏、HD 显示、
性能与行为逻辑。对外名称 **NovaComet Rebirth**，仓库目录名与产物名沿用 FNF 的
`Funkin` / `Funkin.app`，环境变量前缀沿用 Meteoric（如 `meteoric_dpi_mode.txt`、`NC_WIDE`），
**下方命令与文件名是真实值，勿顺手改名**。

仓库根：`/Users/raidbounce/Documents/RebirthEngine/FNF-NceRebirth`，分支 `main`，
remote `git@github.com:Bonus-XK/FNF-NceRebirth.git`。
⚠ `/Users/raidbounce/Documents/Forever-Engine` 是 2026-11-29 拉取的 Forever Engine 原版，
**不是** NCE 的基座（两者只是版本号同为 0.2.7.1），仅作对比参考；
`/Users/raidbounce/Documents/FNF-MeteoricEngine` 是移植来源仓库，只读。
上游基线是原版 FNF 0.2.7.1，不要按 Forever / 老版 Psych / Meteoric 的写法想当然。

## 权威文档（改动前必读，按主题）

- `BUILD_NOTES.md`：**工程第一权威**。构建可复现方式、微秒时钟、宽屏/HD 移植、
  中文字体、内存优化、崩溃修复史、性能实测数据与「故意不移植」清单。
  改构建/性能/宽屏/HD/字体/内存前必读对应章节。
- `Modding.md`：**脚本系统权威**——`script.lua` / `script.hx` 的回调、全局变量、
  内置函数、Lua 方言差异。改 `source/script/` 前必读。
- `CHANGELOG.md`：判定、音符、脚本、判定窗等重写记录与历史版本。
- `Project.xml`：haxelib 钉死版本、haxedef、平台目标、资源路径的唯一事实来源。
- `.workbuddy/skills/ncerebirth/SKILL.md`：本仓库维护技能（本地私有，git 忽略）——
  指定会话最高依据、信息门禁、补丁与回滚规范。
- 下方「硬约束」小节与技能规则同时生效；冲突时以用户最新指令为准并指出。

## 硬约束（违反会静默出错或崩，务必遵守）

### 字体与 UI

- **中文字体禁止裁剪为子集**：`assets/fonts/NotoSansSC-Regular.ttf` 是完整 Noto Sans SC
  （16.4 MB，~44810 字形），`source/core/Lang.hx` 的 `ZH_FONT` 指向它。
  裁剪后新字符串与 mod 翻译会静默变成豆腐块。中文用 `setFormat()` 直接指定字体即可。
- **FlxText 是项目本地修改版**：`source/flixel/text/FlxText.hx` 带 DPI 超采样补丁；
  `get_width/get_height` **不能**再除 dpi（flixel 6.2 的 regenGraphic 已给逻辑宽度，
  再除会让 HUD 各段文字堆叠）。
- 宽屏/HD/字体等 UI 改动必须截图 + OCR 验证（按 BUILD_NOTES.md 的验证方式），
  并检查 logical 分辨率与 `NC_WIDE` 开关两个取值。

### 构建与工具链

- 构建走项目本地隔离 haxelib：`bash tools/setup-haxelib.sh`（一次性）→
  `bash tools/build-mac.sh`（release，产物 `export/release/macos/bin/Funkin.app`）。
  **禁止改全局 `haxelib set` 指针**（会破坏 Meteoric 等其它项目）。
- 版本钉死：Haxe 4.2.5 / Neko 2.3 / flixel 6.2.0 / flixel-addons 4.0.1 /
  flixel-ui 2.6.5 / openfl 9.4.1。本地 dev Lime checkout 提供 ndll。
- **改 haxedef 后必须 clean rebuild**：增量构建残留的生成代码会导致诡异崩溃。
- 产物是 x86_64（Apple Silicon 走 Rosetta）；arm64 原生需重建 `lime.ndll`，超出当前范围。
- 工具链在 `/usr/local`（Intel Homebrew，Rosetta），长构建（尤其 codesign）预留超时；
  守护 `while` 先证明会终止。
- 门禁：`bash tools/build-mac.sh`（exit 0）与 `bash tools/test_scripts.sh`（47 项脚本语义测试）。
  **编译通过 ≠ 能用**，必须真机跑一次；提交信息如实标注「未验证」项。
- 游戏必须从终端启动才能看到 trace：
  `cd "export/release/macos/bin/Funkin.app/Contents/MacOS" && ./Funkin > /tmp/nce_debug.log 2>&1 &`

### 时钟 / 判定 / 音符（本引擎的重写区，最易误改）

- `NCE_MICRO_TIME`（Project.xml 已开启）用 hxcpp `__time_stamp()` + flixel `preUpdate`
  信号覆写 `FlxG.elapsed`；`haxe.Timer.stamp()` 在本项目**不是**微秒精度（dev Lime 覆盖为毫秒）。
- 歌曲时钟走 `Conductor.advance()`：平滑推进 + 音频硬件时钟纠偏，`Conductor.offset`
  真正作用于判定；`safeZoneOffset` 是 `Judgement.hitWindow` 的代理（兼容旧 mod）。
- 判定窗在 `core/Judgement.hx` 单点定义：对称 ±160ms，sick/good/bad = ±45/±90/±135。
  任何判定改动只改这里，勿在多处复制数字。
- 音符系统三对象：`NoteSkin`（皮肤映射，静态缓存）、`StrumNote`（判定线）、
  `Note`（滚动/长条）。**进曲前必须 `NoteSkin.invalidateAll()`**——flixel 在 `switchState`
  时 `clearCache()`，静态缓存会持有已释放的 atlas，重进曲击打会 EXC_BAD_ACCESS。
- `Character`/`Boyfriend` 读 `animation.curAnim` 必须有 null 保护（mod 皮肤缺动画时 flixel 置 null）。

### 脚本层

- `script.lua`（自研方言，编译到 hscript AST，无 luajit）与 `script.hx`（hscript-meteoric）
  放在 `assets/data/<song>/`；回调与全局变量见 `Modding.md`。
- `ScriptManager` 用 `has()` 跳过不存在的回调，空闲脚本每帧零开销；不要退化成逐帧全调用。
- polymod **已移除**（与 hscript-meteoric 的 AST 冲突），不要重新引入。

### 内存 / 性能（移植来的优化，别回退）

- 音乐与 vocal 用 `FlxSound.loadStreamed()` 流式播放（桌面 .ogg），不要改回全量解码。
- `core/GfxPolicy.hx`：大图集（≥2048px）预上传 GPU 后释放 CPU 副本；
  `core/DualLayerCache.hx`：双层资源缓存；`Main.hx` 的 `postStateSwitch` 做 GC。
  这三项是实测有效的内存优化（in-song RSS 686MB → ~320MB），勿轻易删除。
- **禁止使用 HXCPP_GC_NURSERY / HXCPP_GC_BLOCK_16K**：本项目实测会启动崩溃且增量构建不可靠。
- Freeplay / PlayState 里的字符串缓存、scratch FlxPoint、for-in 遍历等微优化是有意为之，
  不要「顺手简化」回每帧分配。

### 谱面 / 舞台（数据驱动）

- 谱面用自研扁平格式（`assets/data/<song>/<song>[-diff].json`，`version:1` + 扁平 notes 数组），
  源数据来自官方 v0.8.6 的 28 个 JSON，`tools/convert-charts.py` 转换；
  旧 section 格式仍兼容（ridge/smash）。`source/chart/Song.hx` 的 `fromFlat()` 转回 section 布局。
  **新增谱面字段要同时维护 `ChartParser` / `Song` / `convert-charts.py`**。
- 舞台数据驱动：`source/stage/StageData.hx` + `StageLoader.hx` 读 `assets/stages/<id>.json`；
  专属类的 prop（BackgroundGirls、boppers、philly 火车/灯光等）走 skip list 保留原代码；
  每个 builder 在 JSON 或美术缺失时必须回退到原硬编码布局。

### 产品约束

- 新功能默认关闭、零行为变化（`ClientPrefs.wideScreen` 默认关等）。
- 优化必须通用，不硬编码官方曲目。
- 只在本仓库动刀，除非用户明确指名其它仓库。

## 提交

Conventional Commits，一个改动一个 commit；未验证项在提交信息中如实注明。
