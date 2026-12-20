#!/usr/bin/env bash
# Claude Code hook entry point (.claude/settings.json). Finds a Python 3.10+ and runs claude_hook.py;
# with no Python it does nothing, so the hooks never get in the way on a machine without it.
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for c in python3 python; do
  if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys; sys.exit(sys.version_info < (3, 10))' >/dev/null 2>&1; then
    exec "$c" -I "$here/claude_hook.py" "$@"
  fi
done
cat >/dev/null
exit 0
