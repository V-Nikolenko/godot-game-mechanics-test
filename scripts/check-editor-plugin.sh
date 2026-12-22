#!/usr/bin/env bash
# Manual smoke of the Assault layout editor plugin (Phase 15 t9, docs/plans/cmug256uq0059m52wv34kmb52/3-plan.md §2.10).
#
# Opens tests/fixtures/layout/editor_smoke_layout.tscn (a real fighter.tscn spawn with a cue marker, a formation spawn) in a
# headless editor with the plugin enabled and ASSAULT_LAYOUT_SMOKE=1, under which the dock runs the model (add_spawn() from the
# fixture template, one lint pass), every dock action through the scene's undo history, then undo / redo / undo of all of them.
# Fails on any SCRIPT ERROR, ERROR: or "placeholder" line, on a missing "ASSAULT_LAYOUT_SMOKE OK" line, or if a fixture file
# changed (nothing may be saved). Not part of the gate (/agent/verify.sh); run it after touching the plugin, the model or the
# layout node scripts.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCENE="res://tests/fixtures/layout/editor_smoke_layout.tscn"
LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT

sum() { find "$ROOT/tests/fixtures/layout" -type f -not -name '*.import' -print0 | sort -z | xargs -0 sha1sum | sha1sum; }
BEFORE="$(sum)"

ASSAULT_LAYOUT_SMOKE=1 timeout 300 godot --headless --editor --path "$ROOT" "$SCENE" --quit-after 300 >"$LOG" 2>&1
STATUS=$?
cat "$LOG"
echo "--- godot exit status: $STATUS"

FAIL=0
if grep -Eq 'SCRIPT ERROR|ERROR:' "$LOG"; then
  echo "CHECK FAIL: error lines:"; grep -E 'SCRIPT ERROR|ERROR:' "$LOG" | head -20; FAIL=1
fi
if grep -iq 'placeholder' "$LOG"; then
  echo "CHECK FAIL: placeholder lines:"; grep -i 'placeholder' "$LOG" | head -20; FAIL=1
fi
if ! grep -q 'ASSAULT_LAYOUT_SMOKE OK' "$LOG"; then
  echo "CHECK FAIL: no 'ASSAULT_LAYOUT_SMOKE OK' line (the smoke did not run, or failed)"; FAIL=1
fi
if [ "$BEFORE" != "$(sum)" ]; then
  echo "CHECK FAIL: a file under tests/fixtures/layout changed"; FAIL=1
fi
[ "$FAIL" -eq 0 ] && echo "EDITOR PLUGIN CHECK PASS" || echo "EDITOR PLUGIN CHECK FAIL"
exit "$FAIL"
