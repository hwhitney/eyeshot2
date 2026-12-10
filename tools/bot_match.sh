#!/usr/bin/env bash
# Runs robot-only matches headless, in parallel, and records each one for
# tools/balance_report.py. Real time: the server's clocks do not speed up.
#   tools/bot_match.sh NAME [MATCHES=4] [SECONDS=300] [LEVEL=warehouse] [BOTS=4]
# Records to playtest/runs/NAME_<n>/events.jsonl
set -u
cd "$(dirname "$0")/.."
name=$1; matches=${2:-4}; secs=${3:-300}; level=${4:-warehouse}; bots=${5:-4}
tiers=(medium hard medium easy medium hard)
for i in $(seq 1 "$matches"); do
  dir="playtest/runs/${name}_$i"; rm -rf "$dir"; mkdir -p "$dir"
  timeout "$secs" .tools/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path . -- --server \
    --port=$((24700 + RANDOM % 150)) --level="$level" --bots="$bots" --bot-tier="${tiers[$((i - 1))]}" \
    --playtest="$(pwd -W)/$dir" 2>&1 | grep -E "SCRIPT ERROR" | sort | uniq -c | head -5 > "$dir/errors.txt" &
done
wait
python tools/balance_report.py playtest/runs/${name}_*
