#!/usr/bin/env python3
"""Claude Code hooks that put the code graph in front of agents (wired in .claude/settings.json).

  session  SessionStart: tell the agent the graph exists and how to ask it; refresh it in the
           background so the first query does not wait for a rebuild.
  pre      PreToolUse (Bash|Grep|Read): a one-line nudge toward the graph when the agent greps for a
           symbol or opens a long architecture doc or the test guide whole (at most twice per kind per session), and
           a hard stop on `graphify update|extract|watch`, which would replace the graph with one
           that has no GDScript in it.

Never fails a tool call by accident: any error exits 0 with no output. Stdlib only.
"""
from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
Q = "tools/codegraph/q"
NUDGES_PER_KIND = 2

SESSION_CONTEXT = f"""\
This Godot project has a code graph: every class, method, signal and scene, and who calls / emits /
connects / instances what (cross-file EventBus wiring included). Before grepping or opening files to
find where something is defined, who calls it, who emits or listens to a signal, or what a change can
break, ask the graph - one call, a few hundred tokens, file:line for everything:
  {Q} explain <Class|signal|file>   {Q} callers <Class.method>   {Q} callees <Class.method>
  {Q} def <Class.method>   {Q} outline <file.gd>   {Q} affected <Class>
  {Q} query "<question>" --budget 1500   {Q} path <A> <B>
It rebuilds itself whenever code changed. INFERRED edges are matched by a unique method name - check
the line before relying on one. graphify-out/GRAPH_REPORT.md lists the hub classes and clusters.
Never run `graphify update/extract/watch` (no GDScript support; it would wipe the graph)."""

GREP_NUDGE = (f"Code graph tip: for a symbol, `{Q} explain NAME` / `{Q} callers Class.method` / `{Q} def NAME` "
              "give definitions, callers, emitters and connected handlers with file:line in one call. "
              "Grep stays right for strings, comments and text.")
DOC_NUDGE = ("This document is {kb} KB (~{tokens}k tokens). Read only the section you need: Grep its "
             f"heading for a line number, then Read with offset/limit. For structure (what calls/emits/"
             f"connects X) use `{Q} explain X` instead.")
BLOCK_REASON = (f"graphify has no GDScript support: `graphify update/extract/watch` would replace the project "
                f"graph with one that has no game code in it. The graph rebuilds itself on every `{Q}` call; "
                f"to force it use `{Q} build`.")

RE_GRAPHIFY_WRITE = re.compile(
    r"(?:^|[\s;&|(])(?:python3?\s+-m\s+)?graphify\s+(?:update|extract|watch|label|hook\s+install|claude\s+install)\b")
RE_SHELL_SEARCH = re.compile(r"(?:^|[\s;&|(])(?:grep|rg|git\s+grep|ag)\s")
ARCH_DOCS = ("docs/architecture/", "tests/README.md")


def emit(event: str, **fields) -> None:
    print(json.dumps({"hookSpecificOutput": {"hookEventName": event, **fields}}))


def graph_tools_available() -> bool:
    return bool(shutil.which("bash")) and bool(shutil.which("graphify") or shutil.which("uvx"))


def take_nudge(session_id: str, kind: str) -> bool:
    """True if this session may still get a nudge of this kind (and counts it)."""
    safe = re.sub(r"[^A-Za-z0-9_-]", "", session_id or "nosession")[:64]
    path = Path(tempfile.gettempdir()) / f"codegraph-nudges-{safe}.json"
    try:
        counts = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
    except (OSError, ValueError):
        counts = {}
    if counts.get(kind, 0) >= NUDGES_PER_KIND:
        return False
    counts[kind] = counts.get(kind, 0) + 1
    try:
        path.write_text(json.dumps(counts), encoding="utf-8")
    except OSError:
        pass
    return True


def looks_like_symbol_search(pattern: str) -> bool:
    """A grep for code identifiers (not prose, not a path)."""
    pattern = pattern.strip()
    if not pattern or "/" in pattern:
        return False
    if " " in pattern and not re.search(r"[\\.(|]", pattern):  # plain words: a prose search
        return False
    return bool(re.search(r"[A-Za-z_][A-Za-z0-9_]{3,}", pattern))


def targets_gdscript(tool_input: dict) -> bool:
    glob = str(tool_input.get("glob") or "")
    ftype = str(tool_input.get("type") or "")
    path = str(tool_input.get("path") or "")
    if glob or ftype:
        return "gd" in glob or ftype in ("gd", "gdscript")
    return not path.endswith((".md", ".json", ".txt", ".cfg"))


def on_session(payload: dict) -> None:
    if not graph_tools_available():
        return
    emit("SessionStart", additionalContext=SESSION_CONTEXT)
    try:
        log = open(ROOT / "graphify-out" / ".ensure.log", "w", encoding="utf-8") if (ROOT / "graphify-out").is_dir() else subprocess.DEVNULL
        kwargs = {"start_new_session": True} if os.name != "nt" else {"creationflags": 0x00000008}  # DETACHED_PROCESS
        subprocess.Popen(["bash", str(HERE / "q"), "ensure"], cwd=ROOT, stdin=subprocess.DEVNULL,
                         stdout=log, stderr=log, **kwargs)
    except OSError:
        pass


def on_pre(payload: dict) -> None:
    tool = payload.get("tool_name", "")
    tool_input = payload.get("tool_input") or {}
    session = str(payload.get("session_id", ""))

    if tool == "Bash":
        command = str(tool_input.get("command", ""))
        if RE_GRAPHIFY_WRITE.search(command) and "tools/codegraph/q" not in command:
            emit("PreToolUse", permissionDecision="deny", permissionDecisionReason=BLOCK_REASON)
            return
        searches_code = RE_SHELL_SEARCH.search(command) and not re.search(r"\.(?:md|json|txt|log|cfg)\b", command)
        if searches_code:
            if graph_tools_available() and take_nudge(session, "grep"):
                emit("PreToolUse", additionalContext=GREP_NUDGE)
        return

    if tool == "Grep":
        if looks_like_symbol_search(str(tool_input.get("pattern", ""))) and targets_gdscript(tool_input):
            if graph_tools_available() and take_nudge(session, "grep"):
                emit("PreToolUse", additionalContext=GREP_NUDGE)
        return

    if tool == "Read":
        if tool_input.get("limit") or tool_input.get("offset"):
            return
        path = Path(str(tool_input.get("file_path", "")))
        try:
            rel = path.resolve().relative_to(ROOT).as_posix()
        except (ValueError, OSError):
            return
        if rel.startswith(ARCH_DOCS) and rel.endswith(".md"):
            size = path.stat().st_size if path.exists() else 0
            if size > 40_000 and take_nudge(session, "doc"):
                emit("PreToolUse", additionalContext=DOC_NUDGE.format(kb=size // 1024, tokens=size // 4000))


def main() -> int:
    try:
        payload = json.loads(sys.stdin.read() or "{}")
        mode = sys.argv[1] if len(sys.argv) > 1 else ""
        if mode == "session":
            on_session(payload)
        elif mode == "pre":
            on_pre(payload)
    except Exception:  # a hook must never break the agent's tool call
        pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
