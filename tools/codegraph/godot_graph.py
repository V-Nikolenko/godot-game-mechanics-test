#!/usr/bin/env python3
"""Builds the project's code graph: graphify's graph.json, from GDScript, scenes and resources.

graphify (https://github.com/Graphify-Labs/graphify) has no GDScript backend, so this writes the
graph it would have written - same node-link schema, same relations - and graphify's own commands
(`query`, `def`, `callers`, `callees`, `outline`, `explain`, `affected`, `path`, `god-nodes`,
`cluster-only`) work on it unchanged. Run it through `tools/codegraph/q`, which rebuilds the graph
only when a .gd/.tscn/.tres/project.godot changed.

Static and line-based on purpose: GDScript declarations are line-leading keywords and this project
is uniformly tab-indented, so a careful line scanner is exact for structure (classes, methods,
signals, extends, scenes) and good for references. What it records:

  file --contains--> class            script with class_name (or inner class)
  class --method--> method            also file --method--> method for scripts without class_name
  class --defines_signal--> signal
  class --inherits--> class           extends ClassName / extends "res://x.gd"
  method --calls--> method            self, super, ClassName/autoload, typed vars; unique-name
                                      fallback marked INFERRED
  method --emits--> signal            sig.emit(), X.sig.emit(), emit_signal("sig")
  method --connects--> signal         X.sig.connect(...); signal --triggers--> handler method
  method --uses--> class              ClassName.new(), is/as ClassName, typed vars and parameters
  file --imports_from--> file         preload()/load() of .gd/.tscn/.tres
  scene --attaches_script--> file     a node's script in a .tscn (or a .tres resource's script)
  scene --instances--> scene          instanced child scenes and inherited scenes
  scene --wires--> method             [connection] entries: signal from a node to a script method

Stdlib only (Python 3.10+). Usage: godot_graph.py <project_root> [--out graphify-out/graph.json]
"""
from __future__ import annotations

import argparse
import json
import os
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

GRAPH_SCHEMA_VERSION = 1
# The graphify release whose graph.json schema this mirrors (worker image pins the same one).
GRAPHIFY_VERSION = "0.9.131"

SKIP_DIRS = {".godot", ".git", "addons", "graphify-out", ".import", "node_modules", ".claude"}
SOURCE_SUFFIXES = {".gd", ".tscn", ".tres"}

# Names that are defined in many scripts or are engine callbacks: never resolved by "unique name".
ENGINE_CALLBACKS = {
    "_ready", "_process", "_physics_process", "_input", "_unhandled_input", "_unhandled_key_input",
    "_enter_tree", "_exit_tree", "_init", "_notification", "_draw", "_gui_input", "_to_string",
    "_get", "_set", "_get_property_list", "_validate_property", "_integrate_forces", "_shortcut_input",
}
BUILTIN_TYPES = {
    "int", "float", "bool", "String", "StringName", "NodePath", "Array", "Dictionary", "Variant",
    "Vector2", "Vector2i", "Vector3", "Vector3i", "Vector4", "Color", "Rect2", "Transform2D",
    "Transform3D", "Basis", "Quaternion", "Callable", "Signal", "Object", "PackedStringArray",
    "PackedFloat32Array", "PackedVector2Array", "PackedInt32Array", "PackedByteArray", "void",
}

RE_CLASS_NAME = re.compile(r"^class_name\s+([A-Za-z_]\w*)")
RE_EXTENDS = re.compile(r"""^extends\s+(?:"([^"]+)"|'([^']+)'|([A-Za-z_][\w.]*))""")
RE_INNER_CLASS = re.compile(r"""^class\s+([A-Za-z_]\w*)\s*(?:extends\s+(?:"([^"]+)"|([A-Za-z_][\w.]*)))?\s*:""")
RE_FUNC = re.compile(r"^(?:@\w+(?:\([^)]*\))?\s+)*(static\s+)?func\s+([A-Za-z_]\w*)\s*\((.*)")
RE_SIGNAL = re.compile(r"^signal\s+([A-Za-z_]\w*)")
RE_VAR = re.compile(r"^(?:@\w+(?:\([^)]*\))?\s+)*(?:static\s+)?(var|const)\s+([A-Za-z_]\w*)\s*(?::\s*([A-Za-z_][\w.]*))?\s*(:?=)?\s*(.*)")
RE_NEW = re.compile(r"\b([A-Z][A-Za-z0-9_]*(?:\.[A-Z][A-Za-z0-9_]*)?)\.new\s*\(")
RE_LOAD = re.compile(r"""\b(?:pre)?load\(\s*["'](res://[^"']+)["']\s*\)""")
RE_PARAM = re.compile(r"([A-Za-z_]\w*)\s*:\s*([A-Za-z_][\w.]*)")
RE_TYPE_REF = re.compile(r"(?:\bis\s+|\bas\s+|->\s*|:\s*)([A-Z][A-Za-z0-9_]*)\b")
# a call or signal use:  [qualifier.]name(   |  [qualifier.]sig.emit(  |  [qualifier.]sig.connect(
RE_CALL = re.compile(r"(?<![\w.])((?:[A-Za-z_]\w*|\$[\w/\"%]+)(?:\.[A-Za-z_]\w*)*)\s*\(")
RE_EMIT_SIGNAL = re.compile(r"""\bemit_signal\(\s*(?:&)?["']([A-Za-z_]\w*)["']""")
RE_CONNECT_ARG = re.compile(r"\.connect\(\s*([A-Za-z_][\w.]*)")

RE_SECTION = re.compile(r"^\[(\w+)(.*)\]\s*$")
RE_ATTR = re.compile(r"""(\w+)=("(?:[^"\\]|\\.)*"|[^\s\]]+)""")
RE_EXTRES_REF = re.compile(r"""ExtResource\(\s*"?([^")]+?)"?\s*\)""")


def slug(text: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", text.lower()).strip("_")


def strip_code(line: str) -> str:
    """The line without its comment and with string contents blanked (quotes kept)."""
    out: list[str] = []
    quote = ""
    i = 0
    while i < len(line):
        ch = line[i]
        if quote:
            if ch == "\\":
                i += 2
                continue
            if ch == quote:
                quote = ""
                out.append(ch)
            i += 1
            continue
        if ch in "\"'":
            quote = ch
            out.append(ch)
        elif ch == "#":
            break
        else:
            out.append(ch)
        i += 1
    return "".join(out)


def indent_of(line: str) -> int:
    n = 0
    for ch in line:
        if ch == "\t":
            n += 4
        elif ch == " ":
            n += 1
        else:
            break
    return n


@dataclass
class Func:
    name: str
    line: int
    owner: "ClassInfo"
    is_static: bool
    params: dict[str, str] = field(default_factory=dict)
    body: list[tuple[int, str, str]] = field(default_factory=list)  # (line_no, raw, stripped)

    @property
    def node_id(self) -> str:
        return f"{self.owner.node_id}__{slug(self.name)}"


@dataclass
class ClassInfo:
    script: "Script"
    name: str | None  # class_name / inner class name; None for an unnamed script
    line: int
    extends_raw: str | None = None
    node_id: str = ""
    funcs: dict[str, Func] = field(default_factory=dict)
    signals: dict[str, int] = field(default_factory=dict)
    member_types: dict[str, str] = field(default_factory=dict)
    consts_res: dict[str, str] = field(default_factory=dict)  # const X = preload("res://...")
    inner: dict[str, "ClassInfo"] = field(default_factory=dict)
    parent: "ClassInfo | None" = None
    base: "ClassInfo | None" = None
    body: list[tuple[int, str, str]] = field(default_factory=list)  # class-level code outside funcs


@dataclass
class Script:
    path: str  # project-relative, forward slashes
    file_id: str
    top: ClassInfo | None = None


class Graph:
    def __init__(self) -> None:
        self.nodes: dict[str, dict] = {}
        self.links: dict[tuple[str, str, str], dict] = {}

    def node(self, node_id: str, label: str, source_file: str, line: int, **extra) -> str:
        if node_id not in self.nodes:
            node = {
                "id": node_id,
                "label": label,
                "norm_label": label.lower(),
                "file_type": "code",
                "source_file": source_file,
                "source_location": f"L{line}",
                "_origin": "ast",
            }
            node.update(extra)
            self.nodes[node_id] = node
        return node_id

    def link(self, source: str, target: str, relation: str, source_file: str, line: int,
             inferred: bool = False, context: str | None = None) -> None:
        if source == target or source not in self.nodes or target not in self.nodes:
            return
        key = (source, target, relation)
        if key in self.links:
            return
        link = {
            "source": source,
            "target": target,
            "relation": relation,
            "_origin": "ast",
            "confidence": "INFERRED" if inferred else "EXTRACTED",
            "confidence_score": 0.6 if inferred else 1.0,
            "source_file": source_file,
            "source_location": f"L{line}",
            "weight": 1.0,
        }
        if context:
            link["context"] = context
        self.links[key] = link

    def to_json(self) -> dict:
        return {
            "directed": True,
            "multigraph": False,
            "graph": {"schema_version": GRAPH_SCHEMA_VERSION, "graphify_version": GRAPHIFY_VERSION,
                      "extractor": "tools/codegraph/godot_graph.py"},
            "nodes": sorted(self.nodes.values(), key=lambda n: n["id"]),
            "links": sorted(self.links.values(), key=lambda l: (l["source"], l["relation"], l["target"])),
            "hyperedges": [],
        }


# ---------------------------------------------------------------------------------------------
# Parsing

def logical_lines(text: str) -> list[tuple[int, str]]:
    """(first line number, line) with bracketed / backslash continuations joined into one line."""
    out: list[tuple[int, str]] = []
    buf = ""
    start = 0
    depth = 0
    for no, raw in enumerate(text.splitlines(), 1):
        stripped = strip_code(raw)
        if not buf:
            start = no
            buf = raw
        else:
            buf += " " + raw.strip()
        for ch in stripped:
            if ch in "([{":
                depth += 1
            elif ch in ")]}":
                depth = max(0, depth - 1)
        if depth > 0 or stripped.rstrip().endswith("\\"):
            continue
        out.append((start, buf))
        buf = ""
        depth = 0
    if buf:
        out.append((start, buf))
    return out


def parse_params(text: str) -> dict[str, str]:
    inside = text.split(")", 1)[0] if ")" in text else text
    return {name: typ for name, typ in RE_PARAM.findall(inside)}


def parse_script(script: Script, text: str) -> None:
    top = ClassInfo(script=script, name=None, line=1)
    script.top = top
    # stack of (indent, ClassInfo); funcs belong to the innermost class whose body they are in
    stack: list[tuple[int, ClassInfo]] = [(-1, top)]
    current_func: Func | None = None
    func_indent = -1

    for no, raw in logical_lines(text):
        code = strip_code(raw)
        if not code.strip():
            continue
        ind = indent_of(raw)
        stmt = code.strip()

        if current_func is not None and ind > func_indent:
            current_func.body.append((no, raw, code))
            continue
        current_func = None
        while len(stack) > 1 and ind <= stack[-1][0]:
            stack.pop()
        cls = stack[-1][1]

        if cls is top and ind == 0:
            m = RE_CLASS_NAME.match(stmt)
            if m:
                top.name, top.line = m.group(1), no
                rest = stmt[m.end():]
                m2 = re.search(r"\bextends\s+(?:\"([^\"]+)\"|([A-Za-z_][\w.]*))", rest)
                if m2:
                    top.extends_raw = m2.group(1) or m2.group(2)
                continue
            m = RE_EXTENDS.match(stmt)
            if m:
                top.extends_raw = m.group(1) or m.group(2) or m.group(3)
                continue

        m = RE_INNER_CLASS.match(stmt)
        if m:
            inner = ClassInfo(script=script, name=m.group(1), line=no, extends_raw=m.group(2) or m.group(3), parent=cls)
            cls.inner[inner.name] = inner
            stack.append((ind, inner))
            continue

        m = RE_FUNC.match(stmt)
        if m:
            func = Func(name=m.group(2), line=no, owner=cls, is_static=bool(m.group(1)), params=parse_params(m.group(3)))
            cls.funcs.setdefault(func.name, func)
            current_func, func_indent = func, ind
            # a one-line body: func f(): return x
            after = m.group(3)
            tail = after.split(":", 1)[1] if ")" in after and ":" in after.split(")", 1)[1] else ""
            if tail.strip():
                func.body.append((no, raw, code))
            continue

        m = RE_SIGNAL.match(stmt)
        if m:
            cls.signals.setdefault(m.group(1), no)
            continue

        m = RE_VAR.match(stmt)
        if m:
            kind, name, typ, _assign, value = m.groups()
            if typ and typ not in BUILTIN_TYPES:
                cls.member_types[name] = typ
            else:
                mnew = re.match(r"([A-Z][\w]*)\.new\s*\(", value or "")
                if mnew:
                    cls.member_types[name] = mnew.group(1)
            mload = RE_LOAD.search(value or "")
            if mload and kind == "const":
                cls.consts_res[name] = mload.group(1)
        cls.body.append((no, raw, code))


def parse_resource_file(text: str) -> tuple[list[tuple[int, str, dict]], dict]:
    """[(line, section, attrs)] for a .tscn/.tres plus the header attrs; property lines are attached
    to their section as attrs['_props'] = {key: (line, value)}."""
    sections: list[tuple[int, str, dict]] = []
    for no, raw in enumerate(text.splitlines(), 1):
        m = RE_SECTION.match(raw.strip())
        if m:
            attrs = {k: v.strip('"') for k, v in RE_ATTR.findall(m.group(2))}
            attrs["_props"] = {}
            sections.append((no, m.group(1), attrs))
        elif sections and "=" in raw and not raw.startswith((" ", "\t")):
            key, _, value = raw.partition("=")
            sections[-1][2]["_props"][key.strip()] = (no, value.strip())
    header = sections[0][2] if sections else {}
    return sections, header


# ---------------------------------------------------------------------------------------------
# Building

class Builder:
    def __init__(self, root: Path) -> None:
        self.root = root
        self.g = Graph()
        self.scripts: dict[str, Script] = {}  # path -> Script
        self.global_classes: dict[str, ClassInfo] = {}  # class_name -> ClassInfo
        self.autoloads: dict[str, str] = {}  # autoload name -> res path of its script or scene
        self.autoload_class: dict[str, ClassInfo] = {}
        self.methods_by_name: dict[str, list[Func]] = {}
        self.scene_root_script: dict[str, str] = {}  # scene path -> script path of its root node

    # -- discovery ----------------------------------------------------------------------------
    def files(self) -> list[Path]:
        found: list[Path] = []
        for dirpath, dirnames, filenames in os.walk(self.root):
            dirnames[:] = sorted(d for d in dirnames if d not in SKIP_DIRS and not d.startswith("."))
            for name in sorted(filenames):
                if Path(name).suffix in SOURCE_SUFFIXES:
                    found.append(Path(dirpath) / name)
        return found

    def rel(self, path: Path) -> str:
        return path.relative_to(self.root).as_posix()

    @staticmethod
    def res_to_rel(res: str) -> str:
        return res[len("res://"):] if res.startswith("res://") else res

    def read_autoloads(self) -> None:
        project = self.root / "project.godot"
        if not project.exists():
            return
        in_section = False
        for line in project.read_text(encoding="utf-8", errors="replace").splitlines():
            line = line.strip()
            if line.startswith("["):
                in_section = line == "[autoload]"
                continue
            if in_section and "=" in line:
                name, _, value = line.partition("=")
                self.autoloads[name.strip()] = self.res_to_rel(value.strip().strip('"').lstrip("*"))

    # -- pass 1: declarations -----------------------------------------------------------------
    def declare_script(self, script: Script) -> None:
        g, path = self.g, script.path
        file_label = Path(path).name
        g.node(script.file_id, file_label, path, 1)
        top = script.top
        assert top is not None
        if top.name:
            top.node_id = g.node(f"{script.file_id}__{slug(top.name)}", top.name, path, top.line,
                                 _callable=True, _callable_class=True, metadata={"type_path": top.name})
            g.link(script.file_id, top.node_id, "contains", path, top.line)
            self.global_classes[top.name] = top
        else:
            top.node_id = script.file_id
        self.declare_members(top)

    def declare_members(self, cls: ClassInfo) -> None:
        g, path = self.g, cls.script.path
        for inner in cls.inner.values():
            type_path = f"{cls.name}.{inner.name}" if cls.name else inner.name
            inner.node_id = g.node(f"{cls.node_id}__{slug(inner.name)}", inner.name, path, inner.line,
                                   _callable=True, _callable_class=True, metadata={"type_path": type_path})
            g.link(cls.node_id, inner.node_id, "contains", path, inner.line)
            self.declare_members(inner)
        for func in cls.funcs.values():
            g.node(func.node_id, f".{func.name}()", path, func.line, _callable=True)
            g.link(cls.node_id, func.node_id, "method", path, func.line)
            self.methods_by_name.setdefault(func.name, []).append(func)
        for sig, line in cls.signals.items():
            sid = g.node(f"{cls.node_id}__signal_{slug(sig)}", sig, path, line, metadata={"kind": "signal"})
            g.link(cls.node_id, sid, "defines_signal", path, line)

    # -- type resolution ----------------------------------------------------------------------
    def class_by_ref(self, ref: str | None, context: ClassInfo | None = None) -> ClassInfo | None:
        """A class named in code: ClassName, Outer.Inner, Inner (from inside its script), an autoload
        name, a const alias of a preloaded script, or a "res://x.gd" path."""
        if not ref:
            return None
        if ref.endswith(".gd") or ref.startswith("res://"):
            script = self.scripts.get(self.res_to_rel(ref))
            return script.top if script else None
        head, _, rest = ref.partition(".")
        cls: ClassInfo | None = None
        scope = context
        while scope is not None and cls is None:
            if head in scope.inner:
                cls = scope.inner[head]
            elif head in scope.consts_res:
                cls = self.class_by_ref(scope.consts_res[head])
            scope = scope.parent
        if cls is None:
            cls = self.global_classes.get(head) or self.autoload_class.get(head)
        for part in rest.split(".") if rest else []:
            cls = cls.inner.get(part) if cls else None
        return cls

    def resolve_bases(self) -> None:
        for script in self.scripts.values():
            stack = [script.top]
            while stack:
                cls = stack.pop()
                if cls is None:
                    continue
                cls.base = self.class_by_ref(cls.extends_raw, cls.parent or cls)
                stack.extend(cls.inner.values())
        for name, rel in self.autoloads.items():
            path = self.scene_root_script.get(rel, rel)
            script = self.scripts.get(path)
            if script and script.top:
                self.autoload_class[name] = script.top

    def lineage(self, cls: ClassInfo | None):
        seen = set()
        while cls is not None and id(cls) not in seen:
            seen.add(id(cls))
            yield cls
            cls = cls.base

    def find_method(self, cls: ClassInfo | None, name: str) -> Func | None:
        for c in self.lineage(cls):
            if name in c.funcs:
                return c.funcs[name]
        return None

    def find_signal(self, cls: ClassInfo | None, name: str) -> str | None:
        for c in self.lineage(cls):
            if name in c.signals:
                return f"{c.node_id}__signal_{slug(name)}"
        return None

    def type_of(self, name: str, func: Func | None, cls: ClassInfo, locals_: dict[str, str]) -> ClassInfo | None:
        if name in ("self",):
            return cls
        typ = locals_.get(name) or (func.params.get(name) if func else None)
        if typ is None:
            for c in self.lineage(cls):
                if name in c.member_types:
                    typ = c.member_types[name]
                    break
        if typ is not None:
            return self.class_by_ref(typ, cls)
        return self.class_by_ref(name, cls)

    # -- pass 2: references -------------------------------------------------------------------
    def link_script(self, script: Script) -> None:
        g, path = self.g, script.path
        top = script.top
        assert top is not None
        stack = [top]
        while stack:
            cls = stack.pop()
            stack.extend(cls.inner.values())
            if cls.base is not None:
                g.link(cls.node_id, cls.base.node_id, "inherits", path, cls.line)
            for no, _raw, code in cls.body:
                self.link_loads(script, code, no)
                self.link_type_refs(cls.node_id, cls, code, no)
            for func in cls.funcs.values():
                self.link_func(func)

    def link_loads(self, script: Script, code_raw: str, no: int) -> None:
        for res in RE_LOAD.findall(code_raw):
            target = self.file_id_of(self.res_to_rel(res))
            if target:
                self.g.link(script.file_id, target, "imports_from", script.path, no, context="import")

    def link_type_refs(self, source: str, cls: ClassInfo, code: str, no: int) -> None:
        for name in RE_TYPE_REF.findall(code) + RE_NEW.findall(code):
            if name in BUILTIN_TYPES:
                continue
            target = self.class_by_ref(name, cls)
            if target is not None and target.node_id != cls.node_id:
                self.g.link(source, target.node_id, "uses", cls.script.path, no)

    def link_func(self, func: Func) -> None:
        g, cls, path = self.g, func.owner, func.owner.script.path
        locals_: dict[str, str] = {}
        for name, typ in func.params.items():
            if typ not in BUILTIN_TYPES:
                target = self.class_by_ref(typ, cls)
                if target is not None:
                    g.link(func.node_id, target.node_id, "uses", path, func.line)
        for no, raw, code in func.body:
            for m in re.finditer(r"\bvar\s+([A-Za-z_]\w*)\s*(?::\s*([A-Za-z_][\w.]*))?\s*:?=?\s*([A-Z][\w.]*\.new)?", code):
                typ = m.group(2) or (m.group(3)[:-4] if m.group(3) else None)
                if typ and typ not in BUILTIN_TYPES:
                    locals_[m.group(1)] = typ
            # loads inside function bodies count for the file
            self.link_loads(cls.script, raw, no)
            self.link_type_refs(func.node_id, cls, code, no)
            for m in RE_EMIT_SIGNAL.finditer(raw):
                sig = self.find_signal(cls, m.group(1))
                if sig:
                    g.link(func.node_id, sig, "emits", path, no)
            for m in RE_CALL.finditer(code):
                chain = m.group(1)
                parts = chain.split(".")
                callee = parts[-1]
                quals = parts[:-1]
                if callee in ("emit", "connect", "disconnect", "is_connected") and quals:
                    self.link_signal_use(func, quals, callee, code[m.end():], locals_, no)
                    continue
                if callee in ("super",):
                    continue
                if not quals:
                    target = self.find_method(cls, callee)
                    if target is None and cls.parent is not None:
                        target = self.find_method(cls.parent, callee) if func.is_static else None
                    if target is not None:
                        g.link(func.node_id, target.node_id, "calls", path, no, context="call")
                        continue
                    self.link_unique(func, callee, no)
                    continue
                if quals == ["super"]:
                    target = self.find_method(cls.base, callee)
                    if target is not None:
                        g.link(func.node_id, target.node_id, "calls", path, no, context="call")
                    continue
                owner = self.resolve_chain(quals, func, cls, locals_)
                if owner is not None:
                    target = self.find_method(owner, callee)
                    if target is not None:
                        g.link(func.node_id, target.node_id, "calls", path, no, context="call")
                        continue
                    if callee == "new":
                        continue
                if not quals[0].startswith("$"):
                    self.link_unique(func, callee, no)

    def resolve_chain(self, quals: list[str], func: Func, cls: ClassInfo, locals_: dict[str, str]) -> ClassInfo | None:
        if not quals or quals[0].startswith("$"):
            return None
        owner = self.type_of(quals[0], func, cls, locals_)
        for part in quals[1:]:
            if owner is None:
                return None
            nested = owner.inner.get(part)
            if nested is not None:
                owner = nested
                continue
            typ = None
            for c in self.lineage(owner):
                if part in c.member_types:
                    typ = c.member_types[part]
                    break
            owner = self.class_by_ref(typ, owner) if typ else None
        return owner

    def link_signal_use(self, func: Func, quals: list[str], verb: str, after: str,
                        locals_: dict[str, str], no: int) -> None:
        g, cls, path = self.g, func.owner, func.owner.script.path
        sig_name = quals[-1]
        owner = cls if len(quals) == 1 else self.resolve_chain(quals[:-1], func, cls, locals_)
        sig = self.find_signal(owner, sig_name) if owner is not None else None
        if sig is None and len(quals) == 1:
            sig = self.find_signal(cls, sig_name)
        if sig is None:
            return
        if verb == "emit":
            g.link(func.node_id, sig, "emits", path, no)
            return
        if verb != "connect":
            return
        g.link(func.node_id, sig, "connects", path, no)
        m = re.match(r"\s*([A-Za-z_][\w.]*)", after)
        if not m:
            return
        cb = m.group(1).split(".")
        if cb[-1] == "bind" and len(cb) > 1:
            cb = cb[:-1]
        if cb[0] == "func":
            return
        handler_owner = cls if len(cb) == 1 else self.resolve_chain(cb[:-1], func, cls, locals_)
        handler = self.find_method(handler_owner, cb[-1]) if handler_owner is not None else None
        if handler is not None:
            g.link(sig, handler.node_id, "triggers", path, no)

    def link_unique(self, func: Func, callee: str, no: int) -> None:
        if callee in ENGINE_CALLBACKS or len(callee) < 4:
            return
        candidates = self.methods_by_name.get(callee, [])
        if len(candidates) == 1 and candidates[0] is not func:
            self.g.link(func.node_id, candidates[0].node_id, "calls", func.owner.script.path, no,
                        inferred=True, context="call")

    # -- scenes and resources -----------------------------------------------------------------
    def file_id_of(self, rel: str) -> str | None:
        node_id = slug(rel)
        return node_id if node_id in self.g.nodes else None

    def declare_resource(self, rel: str) -> None:
        self.g.node(slug(rel), Path(rel).name, rel, 1)

    def scan_scene_root(self, rel: str, text: str) -> None:
        sections, _ = parse_resource_file(text)
        ext = {a.get("id"): self.res_to_rel(a.get("path", "")) for _, kind, a in sections if kind == "ext_resource"}
        for _, kind, attrs in sections:
            if kind == "node" and "parent" not in attrs:
                script_ref = attrs["_props"].get("script")
                if script_ref:
                    m = RE_EXTRES_REF.search(script_ref[1])
                    if m and ext.get(m.group(1), "").endswith(".gd"):
                        self.scene_root_script[rel] = ext[m.group(1)]
                break

    def link_resource(self, rel: str, text: str) -> None:
        g, file_id = self.g, slug(rel)
        sections, _ = parse_resource_file(text)
        ext: dict[str, tuple[str, int]] = {}
        for no, kind, attrs in sections:
            if kind == "ext_resource" and "id" in attrs:
                ext[attrs["id"]] = (self.res_to_rel(attrs.get("path", "")), no)
        node_scripts: dict[str, str] = {}  # node path in scene -> script rel path

        def resolve(ref: str) -> tuple[str, int] | None:
            m = RE_EXTRES_REF.search(ref)
            return ext.get(m.group(1)) if m else None

        for no, kind, attrs in sections:
            props = attrs["_props"]
            if kind in ("node", "resource"):
                if "script" in props:
                    target = resolve(props["script"][1])
                    if target and target[0].endswith(".gd"):
                        tid = self.file_id_of(target[0])
                        if tid:
                            g.link(file_id, tid, "attaches_script", rel, props["script"][0])
                        if kind == "node":
                            parent = attrs.get("parent")
                            name = attrs.get("name", "")
                            # [connection] to="..." uses these paths: "." is the root node
                            if parent is None:
                                node_path = "."
                            elif parent == ".":
                                node_path = name
                            else:
                                node_path = f"{parent}/{name}"
                            node_scripts[node_path] = target[0]
                if "instance" in attrs:
                    target = resolve(attrs["instance"])
                    if target:
                        tid = self.file_id_of(target[0])
                        if tid:
                            g.link(file_id, tid, "instances", rel, no)
                for key, (pno, value) in props.items():
                    if key == "script":
                        continue
                    for m in RE_EXTRES_REF.finditer(value):
                        target = ext.get(m.group(1))
                        if target and Path(target[0]).suffix in (".tres", ".tscn", ".gd"):
                            tid = self.file_id_of(target[0])
                            if tid:
                                g.link(file_id, tid, "imports_from", rel, pno, context="import")
            elif kind == "connection":
                handler_script = node_scripts.get(attrs.get("to", "."))
                method = attrs.get("method")
                script = self.scripts.get(handler_script or "")
                handler = self.find_method(script.top, method) if script and method else None
                if handler is not None:
                    g.link(file_id, handler.node_id, "wires", rel, no,
                           context=f"signal {attrs.get('signal')} from {attrs.get('from')}")

    # -- run ----------------------------------------------------------------------------------
    def build(self) -> Graph:
        self.read_autoloads()
        texts: dict[str, str] = {}
        for path in self.files():
            rel = self.rel(path)
            texts[rel] = path.read_text(encoding="utf-8", errors="replace")
        for rel, text in texts.items():
            if rel.endswith(".gd"):
                script = Script(path=rel, file_id=slug(rel))
                parse_script(script, text)
                self.scripts[rel] = script
            else:
                self.declare_resource(rel)
                if rel.endswith(".tscn"):
                    self.scan_scene_root(rel, text)
        for script in self.scripts.values():
            self.declare_script(script)
        self.resolve_bases()
        for script in self.scripts.values():
            self.link_script(script)
        for rel, text in texts.items():
            if not rel.endswith(".gd"):
                self.link_resource(rel, text)
        # autoloads: mark them, so `query EventBus` finds the global
        for name, cls in self.autoload_class.items():
            node = self.g.nodes.get(cls.node_id)
            if node is not None:
                node.setdefault("metadata", {})["autoload"] = name
                if not cls.name:
                    node["label"] = name
                    node["norm_label"] = name.lower()
        return self.g


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("root", nargs="?", default=".")
    parser.add_argument("--out", default=None, help="default: <root>/graphify-out/graph.json")
    args = parser.parse_args(argv)
    root = Path(args.root).resolve()
    if not (root / "project.godot").exists():
        print(f"error: {root} has no project.godot", file=sys.stderr)
        return 2
    graph = Builder(root).build()
    out = Path(args.out) if args.out else root / "graphify-out" / "graph.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    tmp = out.with_suffix(".tmp")
    tmp.write_text(json.dumps(graph.to_json(), indent=1), encoding="utf-8")
    tmp.replace(out)
    print(f"godot_graph: {len(graph.nodes)} nodes, {len(graph.links)} edges -> {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
