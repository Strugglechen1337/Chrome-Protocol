#!/bin/bash
set -u
root=$(cygpath -m "$(cd "$(dirname "$0")/.." && pwd)")
godot=${GODOT:-/d/DevCache/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}
timeout 60 "$godot" --headless --path "$root" -- --test=host_modes & h=$!
timeout 60 "$godot" --headless --path "$root" -- --test=client_modes & c=$!
wait $h; a=$?; wait $c; b=$?
exit $((a + b))
