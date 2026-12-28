#!/bin/bash
# Gastgeber fällt aus, Lobby lebt weiter: tests/net_host.sh
set -u
root=$(cygpath -m "$(cd "$(dirname "$0")/.." && pwd)")
godot=${GODOT:-/d/DevCache/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}
pids=()
for k in host erster zuschauer; do timeout 60 "$godot" --headless --path "$root" -- --test=wechsel_$k & pids+=($!); done
bad=0
for p in "${pids[@]}"; do wait "$p" || bad=1; done
exit $bad
