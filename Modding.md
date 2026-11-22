# RIGHT NOW THE MODS FOLDER DOES NOT WORK ENTIRELY JUST YET!!!
## THIS IS WORK IN PROGRESS!!!

# QUICK AND DIRTY MOD GUIDE

With the 0.2.6 update, I added a bit of a slightly nicer mod support backend.

It's POLYMOD, which is made by Lars Doucet: https://github.com/larsiusprime/polymod

You may have noticed that there's a new folder in the assets. MODS. Within it you will see 2 files. modList.txt, and a folder called introMod.
modList.txt will load any folder into the game. Put the folder you want to load into a new line in modList.txt, and reboot the game.

Now you may be wondering, what do I put in the folder? Well later down it'll get a bit more complicated, especially as I'll make the IN-GAME mod loader nicer.

---

# 脚本系统（NovaComet Rebirth）

> polymod 已被移除：它的 hscript 集成与 hscript-meteoric 的 AST 冲突，且原版只
> 用它加载 introMod。歌曲脚本现在跑在我们自己的脚本层上。

每首歌都可以带自己的脚本。把脚本放在谱面文件夹里即可（可选，两者都支持）：

```
assets/data/<song>/script.lua    ← Lua 方言（推荐）
assets/data/<song>/script.hx     ← Haxe 脚本（hscript-meteoric）
```

游戏在进入 PlayState 时加载并执行它们，之后按事件回调。

## 事件回调（全部可选）

| 回调 | 触发时机 |
|---|---|
| `onSongStart()` | 歌曲正式开始 |
| `onBeat(beat)` | 每拍 |
| `onStep(step)` | 每 step（1/4 拍） |
| `onEvent(name, v1, v2)` | 谱面事件 |
| `onNoteHit(lane, rating)` | 玩家命中音符（rating = sick/good/bad/shit） |
| `onNoteMiss(lane)` | 玩家 miss |
| `onEnd()` | 歌曲结束 |

## 绑定的全局变量

`game`（PlayState 实例）、`boyfriend`、`dad`、`gf`、`hud`（camHUD）、
`songName`、`difficulty`、`bpm`、`crochet`、`stepCrochet`、`strums`（玩家判定线组，`StrumNote`，例如 `strums.members[0].confirm()` 让箭头发光，`press()` / `release()` 切换按下态）。

脚本是动态语言，直接读写对象字段即可：

```lua
game.defaultCamZoom = 1.3          -- 改游戏镜头缩放
dad.playAnim('singUP', true)       -- 让对手做动作
hud.zoom = hud.zoom + 0.03         -- HUD 弹跳（记得自己做衰减）
```

## 内置函数

`log(...)` / `print(...)`（日志）、`tostring(v)`、`tonumber(s)`、
`pairs(t)` / `ipairs(t)`、`math.*`（floor/ceil/abs/sqrt/sin/cos/random/max/min/pow…）、
`string.*`（sub/replace/trim/upper/lower/len/charAt/split/startsWith/endsWith/contains）、
`json.parse` / `json.stringify`。

## Lua 方言说明（与真 Lua 的差异）

- **数组下标从 0 开始**（与 Haxe 一致），`ipairs`/`pairs` 也从 0 开始
- `and` / `or` / `not` 保留 Lua 真值语义（false/nil 为假，其余为真，含短路），
  所以 `cond and a or b` 三元写法可用
- 函数只返回单值（无多重返回）
- `{1, 2, 3}` 是数组，`{a = 1}` 是对象，`{[expr] = v}` 是映射表；三种不能混用
- 匿名对象不支持 `t[动态变量]` 下标（`t["字面量"]` 会被编译成字段访问，可以用）
- 两种运行时通用的扩展：`+=` 复合赋值、`f "str"` / `f{...}` 单参调用糖

## Haxe 脚本（script.hx）

跑在 hscript-meteoric 上，除标准 hscript 外还支持字符串插值 `'Hello ${x}'`、
正则字面量、解构、映射字面量 `['a' => 1]`、空值安全 `a?.b` / `a ?? b` 等。
顶层可以直接 `import` 引擎类。

## 测试

```bash
bash tools/test_scripts.sh    # 47 项 Lua / HScript 语义测试
```
