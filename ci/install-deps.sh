#!/bin/bash
# ============================================================
# NCE Rebirth — 安装 CI 构建所需的 haxelib 依赖
# 版本与 Project.xml 钉死清单对齐（flixel 6.2.0 / openfl 9.4.1 /
# flixel-addons 4.0.1 / flixel-ui 2.6.5），lime 由 setup-lime-sdl3.sh
# 组装成 dev checkout（与本地 ~/lime-full 同源）。
# 用法: bash ci/install-deps.sh
# ============================================================
set -e

# haxelib 首次运行需要 setup（指定仓库目录）
if [ ! -d "$HOME/haxelib" ]; then
  echo "==> haxelib setup $HOME/haxelib"
  haxelib setup "$HOME/haxelib"
fi

install() { # $1=库名 $2=版本（可空=最新）
  if [ -n "$2" ]; then
    haxelib install "$1" "$2" --quiet 2>/dev/null || haxelib install "$1" "$2"
  else
    haxelib install "$1" --quiet 2>/dev/null || haxelib install "$1"
  fi
}

echo "==> 安装 haxelib 依赖"
# lime 8.2.2 仅用于给 setup-lime-sdl3.sh 提供 tools.n 与 host ndll；
# 实际编译用 dev 指向的 /tmp/lime-full（SDL3 定制版）
install lime 8.2.2
install openfl 9.4.1
install flixel 6.2.0
install flixel-addons 4.0.1
install flixel-ui 2.6.5
install hxcpp 4.3.2
# newgrounds：TitleState 的 NG.io 登录（io.newgrounds.NG）
install newgrounds 2.0.3
# lime tools 编译所需（CI 需从源码编译 tools.n）
install format 3.8.0
install hxp 1.3.1

echo "==> 安装 git 依赖"
# hscript-meteoric：脚本解释器（script.hx / script.lua 编译目标）
haxelib git hscript-meteoric https://github.com/Bonus-XK/hscript-meteoric.git 2>/dev/null || \
  haxelib git hscript-meteoric https://github.com/Bonus-XK/hscript-meteoric.git

echo "==> 依赖安装完成"
haxelib list | grep -E "^(flixel|openfl|lime|hxcpp|hscript-meteoric|newgrounds)" | head -10
