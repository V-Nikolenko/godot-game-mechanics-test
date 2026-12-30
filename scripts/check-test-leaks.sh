#!/usr/bin/env bash
# Runs the GUT suite exactly as /agent/verify.sh step 3 does, the leak check included: it fails if the
# Godot process leaked objects at exit.
#
# WHY THIS EXISTS
# ---------------
# Godot reports a leak only after the main loop is gone, as
#
#   WARNING: ObjectDB instances leaked at exit (run with --verbose for details).
#   ERROR: 1 resources still in use at exit (run with --verbose for details).
#
# Neither line matches the gate's FATAL regex, and both are printed after GUT has already set the
# process exit code, so the gate's step 3 greps for them on their own and fails on a leak. The
# usual cause is a test that returns while a coroutine of the code under test is still suspended:
# freeing the object strands its GDScriptFunctionState, which holds the script Resource open.
#
# This script is the quick check on its own: the same run and the same grep, without the import
# and boot steps.
#
# Exit 0 = suite green AND nothing leaked.
set -uo pipefail

REPO="${REPO:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
LOG="$(mktemp)"
trap 'rm -f "$LOG"' EXIT

# Deliberately narrow. Godot's headless --import step emits one benign "ObjectDB instances leaked"
# of its own that predates the test suite, which is why this only ever looks at the GUT run.
LEAK='ObjectDB instances leaked|resources still in use|Resource still in use'

fail() { printf '\nLEAK CHECK FAIL: %s\n' "$1"; exit 1; }

timeout 1800 godot --headless --path "$REPO" \
  -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit 2>&1 | tee "$LOG"

[ "${PIPESTATUS[0]}" -ne 0 ] && fail "GUT suite red"
grep -Eq '^[[:space:]]*[1-9][0-9]* failing' "$LOG" && fail "GUT reported failing tests"

if grep -Eq "$LEAK" "$LOG"; then
  printf '\n--- offending lines ---\n'
  grep -E "$LEAK" "$LOG" | head -10
  printf '\nRe-run with --verbose after -headless to see which instances leaked.\n'
  fail "the test run leaked objects at exit"
fi

printf '\nLEAK CHECK PASS - suite green, nothing leaked\n'
exit 0
