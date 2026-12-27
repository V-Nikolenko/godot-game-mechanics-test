#!/usr/bin/env bash
# Give a dark sprite a readable edge, in place: recolour only the outline pixels that cannot be told from space.
#
# The fix when tests/integration/test_sprite_readability.gd says a hull or a piece of ordnance cannot be seen.
# It never adds, removes or changes the alpha of a pixel, so canvas size, silhouette and hurtbox fit are unchanged,
# and a second run changes nothing.
#
#   ./scripts/rim-sprite.sh assault/assets/sprites/enemies/foo.png                   # steel rim, red accents kept
#   ./scripts/rim-sprite.sh assault/assets/sprites/projectiles/foo.png --ordnance    # warm rim, for rockets
#   ./scripts/rim-sprite.sh foo.png --keep 15,25,2,2                                 # leave these pixels alone (repeatable)
#   ./scripts/rim-sprite.sh foo.png --dry-run                                        # numbers only
#
# Rim hulls, base sprites and ordnance only - never wreck art, module parts, overlays, glows or plumes.
# The work is done by scripts/lib/rim_sprite.gd; it refuses an image with an opaque corner.
# Open the result and look at it, on a dark and on a bright background.
#
# AFTER a successful run you must re-import, or every non-editor Godot run keeps reading the stale
# .godot/imported/*.ctex:
#
#   godot --headless --path . --import
set -euo pipefail

REPO="${REPO:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

die() { printf 'rim-sprite.sh: %s\n' "$*" >&2; exit 1; }

usage="usage: rim-sprite.sh <png> [--ordnance] [--keep x,y,w,h]... [--dry-run]"
[ $# -ge 1 ] || die "$usage"

dry_run=""
in_path=""
opts=()
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run)  dry_run="1"; opts+=("$1") ;;
    --ordnance) opts+=("$1") ;;
    --keep)     [ $# -ge 2 ] || die "--keep needs x,y,w,h"; opts+=("$1" "$2"); shift ;;
    --*)        die "unknown option: $1" ;;
    *)          [ -z "$in_path" ] || die "expected one <png>"; in_path="$1" ;;
  esac
  shift
done

[ -n "$in_path" ] || die "$usage"
[ -f "$in_path" ] || die "no such file: $in_path"

# Absolute, because the Godot run below is `--path "$REPO"` and would otherwise resolve a
# relative path against the repo root rather than the caller's cwd.
case "$in_path" in /*) ;; *) in_path="$PWD/$in_path" ;; esac

godot --headless --path "$REPO" -s res://scripts/lib/rim_sprite.gd -- \
  "$in_path" ${opts[@]+"${opts[@]}"} \
  || die "rim failed - see the error above; nothing was written"

if [ -z "$dry_run" ]; then
  "$REPO/scripts/pixellab.sh" verify "$in_path"
  printf '\nNow re-import so the engine stops reading the stale .ctex:\n'
  printf '  godot --headless --path %s --import\n' "$REPO"
fi
