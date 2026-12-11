#!/usr/bin/env bash
# Takes one look-dev screenshot without stealing keyboard focus, so it never
# minimises a fullscreen program the user is in. A temporary override.cfg makes
# the game window unfocusable for this run only.
# Usage: tools/shot.sh NAME [game args...]   ->  docs/progress/NAME.png
set -u
cd "$(dirname "$0")/.."
name=$1; shift
# The window opens far off the screen and never takes focus: nothing appears over what Henry is doing.
printf '[display]\nwindow/size/no_focus=true\nwindow/size/always_on_top=false\nwindow/size/initial_position_type=0\nwindow/size/initial_position=Vector2i(-6000, -6000)\n' > override.cfg
trap 'rm -f override.cfg' EXIT
.tools/godot/Godot_v4.7.2-stable_win64_console.exe --path . -- --solo --port=$((24960 + RANDOM % 30)) \
    --shot="docs/progress/$name.png" --shot-delay=1.4 "$@" 2>&1 | grep -iE "error|SCRIPT" | head -5
