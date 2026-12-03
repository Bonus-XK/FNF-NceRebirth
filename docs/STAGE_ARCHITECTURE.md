# NCE Rebirth 舞台架构（重构蓝图）

> 状态：设计定稿 → 实施中。目标：把 PlayState 里的硬编码舞台代码彻底抽离，
> 建立一个简洁、数据驱动、生命周期完整、自带事件系统的舞台层。
> 不抄 Meteoric：NCE 的 PlayState 没有 `instance` 单例、成员是 private、
> 谱面是扁平格式、没有 `Paths` 抽象、没有 `EventNote` 类体系。

## 1. 为什么重构

现状（2627 行 PlayState）里舞台相关代码散落在 10+ 处：

- 4 个 `switch (curStage)` + 6 处 `if (curStage.startsWith('school'))` + 2 处单点判断
- 12 个舞台专属成员变量（`halloweenBG`/`phillyTrain`/`limo`/`upperBoppers`/`bgGirls`…）
- 6 个舞台行为函数（`lightningStrikeShit`/`fastCarDrive`/`trainStart`/`updateTrainPos`/`resetFastCar`/`schoolIntro`）
- 8 个 `buildStage*()`，每个都是「JSON 加载 + 失败回退硬编码」两套逻辑并存
- HUD 判定图也靠 `startsWith('school')` 判断像素风格

问题：加一个舞台要改 PlayState 的 5~6 处；舞台状态污染 PlayState；无法做事件驱动行为。

## 2. 新架构三层

```
StageManager  ──调度──>  BaseStage 子类（week1…/weekend1…）
     │                        │
     │                        ├─ 数据层 StageLoader（JSON props + 兜底）
     │                        └─ 事件层 StageEventBus（按名索引 + 游标推进）
     │
     └─ 每帧内联 update / beatHit / stepHit / sectionHit
```

### 2.1 BaseStage（基类）

- 构造签名 `new(StageContext ctx)`，**显式注入**，不用全局单例。
- `StageContext` 是 PlayState 实现的接口，只暴露舞台需要的 public 成员
  （角色、相机、zoom、`add/remove/insert`、播放音效等）。
- 生命周期（空实现，子类按需 override）：
  `create()` → `createPost()` → `start()` → `update(dt)` /
  `beat()` / `step()` / `section()` → `dispose()`。
- 事件：`onEvent(name, payload)`；`wantsEvent(name)` 返回是否需要（总线据此跳过派发）。
- z 序：`addBehindGF/BF/Dad(obj)`。
- 画质：`ctx.lowQuality`（读 ClientPrefs 一次，缓存）。

### 2.2 StageManager（调度器）

- `current:BaseStage`；`build(id, ctx)` 按注册表创建舞台。
- **每帧 `update` 内联展开**（不建闭包，避免 GC 喂食；这是从 Meteoric 借鉴的思想，
  但实现更简：直接一个 `for` 循环 + null 守卫）。
- `beat/step/section` 派发前把节拍数写进 stage 的 `curBeat/curStep/curSection`。
- 事件总线归它管：`preload(events)` 在开局扫描一次，`tick(songPosition)` 游标推进。

### 2.3 事件系统 StageEventBus（自建，优于 Meteoric）

Meteoric 是「每个事件一个 `EventNote` 对象 + 逐帧遍历 + 名为键的字符串 switch」。
NCE 的新系统：

- **扁平数据**：谱面 JSON 里 `"events": [[ms, "name", v1, v2], ...]`（与现有 `notes`/`camera` 同风格）。
- **一次编译**：`compile(raw)` 按时间排序，建 `Map<name, Array<Event>>` 索引 + 全局有序数组。
- **游标推进**：`tick(pos)` 用 `while (events[cursor].time <= pos)` 派发，O(触发数)，空闲零开销。
- **订阅制**：stage 声明 `wantsEvent(name)`；总线只向订阅者派发，避免全量调用。
- **类型化 payload**：`Event` 带 `f1/f2:Float` 与 `s1/s2:String`，取值按需，不再全用 String 再 parse。
- **确定性**：同时间事件保持谱面顺序；重开时 `rewind()` 重置游标到 0。

## 3. PlayState 的改动（清理后）

删除：所有舞台成员/6 个行为函数/8 个 `buildStage*()`/4 个 switch/6 处 startsWith。
新增（约 5 行）：

```haxe
ctx = new PlayStageContext(this);      // create() 里
stageMgr = new StageManager(ctx);
stageMgr.build(resolveStageId(SONG));  // 唯一一次舞台决策
// update/beatHit/stepHit 各一行：
stageMgr.update(elapsed); stageMgr.tickEvent(Conductor.songPosition);
stageMgr.beat(curBeat); stageMgr.step(curStep);
```

HUD 像素风格改为读 `stageMgr.current.isPixelStage`（布尔属性）而非字符串前缀。

## 4. 迁移清单（清理之后）

1. week1 stage（Dadbattle Spotlight 事件）
2. week2 spooky（闪电，beat 驱动）
3. week3 philly（火车 + Glow 事件）
4. week4 limo（舞者 + 飞车 + Kill Henchmen 事件）
5. week5 mall / mallEvil（Hey 事件 + 过场）
6. week6 school / schoolEvil（像素 + 对话 + BG Freaks 事件）
7. week7 tank（镜头过场，素材需导入）
8. weekend1 phillyStreets / phillyBlazin（素材需导入）
9. 每步都过构建门禁。

## 5. 验收

- `bash tools/build-mac.sh` exit 0（改 haxedef 后 clean rebuild）
- `bash tools/test_scripts.sh` 47 项 exit 0
- 真机跑一次 + 截图（宽屏/HD 开关两个取值）
- 编译通过 ≠ 能用；未实测项如实标注。
