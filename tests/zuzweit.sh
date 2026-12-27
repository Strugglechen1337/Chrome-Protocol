#!/bin/bash
# Spielt ein echtes Netzwerkmatch mit zwei Programmen auf diesem Rechner: tests/zuzweit.sh
set -u
root=$(cygpath -m "$(cd "$(dirname "$0")/.." && pwd)")
godot=${GODOT:-/d/DevCache/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}
timeout 60 "$godot" --headless --path "$root" -- --test=host & h=$!
timeout 60 "$godot" --headless --path "$root" -- --test=client & c=$!
wait $h; a=$?; wait $c; b=$?
exit $((a + b))
