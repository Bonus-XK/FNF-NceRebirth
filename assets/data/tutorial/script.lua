-- Tutorial 演示脚本 —— NovaComet Rebirth 的 Lua 层。
-- 完整文档见 Modding.md。

function onSongStart()
    log("tutorial script: song started, bpm =", bpm, "difficulty =", difficulty)
end

-- 可用的其它回调（全部可选，不存在就不调用）：
--   onBeat(beat)   onStep(step)   onEvent(name, v1, v2)
--   onNoteHit(lane, rating)   onNoteMiss(lane)   onEnd()
--
-- 绑定的全局对象：game(PlayState) / boyfriend / dad / gf / hud(camHUD)
--                songName / difficulty / bpm / crochet / stepCrochet
-- 例子：game.defaultCamZoom = 1.3   或   dad.playAnim('singUP', true)
