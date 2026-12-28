# Code graph

A graph of the game's code — classes, methods, signals, scenes, resources and how they connect — so
an agent can ask "who calls this / who listens to that signal / what breaks if I change this" in one
call of a few hundred tokens instead of grepping and reading files.

```bash
tools/codegraph/q explain <Class|signal|file>     # the node and every edge, with file:line
tools/codegraph/q callers <Class.method>          # also: callees, def, chain, importers, tests
tools/codegraph/q affected <Class>                # reverse dependencies, tests included
tools/codegraph/q outline <file.gd>
tools/codegraph/q query "<question>" --budget 1500
tools/codegraph/q path <A> <B>
tools/codegraph/q god-nodes                       # most connected classes
tools/codegraph/q status | build                  # is it fresh / force a rebuild
```

Every `q` call first checks whether any `.gd`, `.tscn`, `.tres` or `project.godot` changed (or was
added, removed or renamed) since the last build, and rebuilds if so (~10 s for the whole project).
The graph is never stale and never committed (`graphify-out/` is in `.gitignore`).

## How it is built

- `godot_graph.py` (stdlib Python) reads the project and writes `graphify-out/graph.json`. It
  records:

  | Edge | Meaning |
  |---|---|
  | `contains`, `method`, `defines_signal` | file → class → method / signal (inner classes too) |
  | `inherits` | `extends ClassName` / `extends "res://x.gd"` |
  | `calls` | self, `super`, `ClassName.f()`, autoload, typed vars and parameters. `INFERRED` = matched only by a method name that is unique in the project |
  | `emits`, `connects` | `sig.emit()`, `X.sig.emit()`, `emit_signal("sig")`, `X.sig.connect(...)` |
  | `triggers` | signal → the handler method a `connect` wires to it |
  | `uses` | `ClassName.new()`, `is`/`as`, typed vars, parameters and return types |
  | `imports_from` | `preload()`/`load()`, and resources a scene or `.tres` references |
  | `attaches_script`, `instances`, `wires` | a scene's node scripts, instanced/inherited scenes, `[connection]` entries |

  Not seen: anything resolved only at runtime (`call("name")`, `get_node()` on untyped nodes,
  string-built paths, lambdas passed to `connect`).
- [graphify](https://github.com/Graphify-Labs/graphify) (`graphifyy`, pinned to the version in `q`)
  then clusters it into communities, writes `GRAPH_REPORT.md`, and serves every query.
  graphify has no GDScript support itself, so **never run `graphify update/extract/watch`** here: it
  would replace this graph with one that has no game code in it. `q` and the hooks refuse it.

## Claude Code integration

`.claude/settings.json` wires `hook.sh` → `claude_hook.py`:

- **SessionStart**: tells the agent the graph exists and how to ask it, and refreshes it in the
  background.
- **PreToolUse**: a one-line nudge toward `q` when the agent greps for a symbol, a hint to read in
  part when it opens a long document whole (over 40 KB, under `docs/architecture/`, or `tests/README.md`),
  each at most twice per session, and a hard stop on `graphify update/extract/watch`.

The hooks do nothing on a machine without Python 3.10+ and graphify (or `uvx`).

## Requirements

Python 3.10+ and `pip install graphifyy==0.9.131` (or `uv`, which `q` uses through `uvx`). The
AI-Kanban worker image ships both.
