#!/usr/bin/env python3
"""Standalone read-only GDScript architecture indexer (Stage 2).

Scans *.gd sources (plus project.godot for autoloads) and writes an
independent static index to godot-graph/graph.json + godot-graph/REPORT.md.

Stdlib only. Never writes to project sources. This is a conservative
line/indentation-aware scanner, NOT a full GDScript AST parser: anything
that cannot be resolved reliably is reported as AMBIGUOUS/INFERRED with
file+line evidence instead of being promoted to a confirmed dependency.
"""
from __future__ import annotations

import argparse
import bisect
import hashlib
import json
import re
import subprocess
import sys
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path

ANALYZER_VERSION = "0.1.0-stage2"
SKIP_DIRS = {".git", ".godot", "graphify-out", "godot-graph", "__pycache__"}
GRAPHIFY_FILES = [
    "graphify-out/graph.json",
    "graphify-out/manifest.json",
    "graphify-out/GRAPH_REPORT.md",
    "graphify-out/graph.html",
]
REPRESENTATIVE_FILES = [
    "scripts/autoload/game_state.gd",
    "scripts/autoload/save_system.gd",
    "scripts/autoload/scene_router.gd",
    "scripts/gameplay/progression_service.gd",
    "scripts/ui/word_trail_session.gd",
    "scripts/ui/safe_road_simulate.gd",
    "scripts/gameplay/activity_overlay.gd",
]
RES_PATH_RE = re.compile(r"^res://[^\s%{}'\"]+$")
IDENT = r"[A-Za-z_]\w*"


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest().upper()


def snippet(line: str, limit: int = 200) -> str:
    s = " ".join(line.split())
    return s[:limit]


class Literal:
    __slots__ = ("value", "start", "end", "line")

    def __init__(self, value: str, start: int, end: int, line: int) -> None:
        self.value = value
        self.start = start
        self.end = end
        self.line = line


def mask_and_collect(text: str):
    """Return (masked_text, literals) with identical offsets.

    Comments and string contents are blanked (newlines preserved) so
    declaration regexes cannot be fooled by strings/comments. String
    delimiters are kept. Handles escapes and triple-quoted strings.
    """
    masked = list(text)
    literals: list[Literal] = []
    line_starts = [0]
    for i, ch in enumerate(text):
        if ch == "\n":
            line_starts.append(i + 1)

    def line_of(off: int) -> int:
        return bisect.bisect_right(line_starts, off)

    i, n = 0, len(text)
    while i < n:
        ch = text[i]
        if ch == "#":
            while i < n and text[i] != "\n":
                masked[i] = " "
                i += 1
            continue
        if ch in ("\"", "'"):
            triple = text.startswith(ch * 3, i)
            start = i
            if triple:
                i += 3  # keep delimiters in masked view; blank contents only
            else:
                i += 1  # openingquote kept; contents blanked below
            buf: list[str] = []
            closed = False
            while i < n:
                c = text[i]
                if triple and text.startswith(ch * 3, i):
                    i += 3  # closing delimiters kept in masked view
                    closed = True
                    break
                if not triple and c == ch:
                    i += 1  # closing quote kept in masked view
                    closed = True
                    break
                if c == "\\" and i + 1 < n:
                    nxt = text[i + 1]
                    buf.append({"n": "\n", "t": "\t", "r": "\r"}.get(nxt, nxt))
                    masked[i] = " "
                    if nxt != "\n":
                        masked[i + 1] = " "
                    i += 2
                    continue
                if c != "\n":
                    masked[i] = " "
                    buf.append(c)
                else:
                    if not triple:
                        break  # unterminated string: bail, stay conservative
                    buf.append(c)
                i += 1
            literals.append(Literal("".join(buf), start, i, line_of(start)))
            if not closed and not triple:
                continue
            continue
        i += 1

    by_start = {lit.start: lit for lit in literals}
    return "".join(masked), literals, by_start, line_of, line_starts


def gather_parens(masked_lines: list[str], orig_lines: list[str], idx: int):
    """Join lines from idx until parentheses balance (masked view)."""
    depth = 0
    started = False
    out_m, out_o = [], []
    j = idx
    while j < len(masked_lines):
        mline = masked_lines[j]
        out_m.append(mline)
        out_o.append(orig_lines[j] if j < len(orig_lines) else "")
        for c in mline:
            if c == "(":
                depth += 1
                started = True
            elif c == ")":
                depth -= 1
        j += 1
        if started and depth <= 0:
            break
        if j - idx >= 12:  # sane cap; anything longer stays unresolved
            break
    return " ".join(out_m), "  ".join(out_o)


def parse_autoloads(root: Path):
    """Return (ordered [(name, raw_target)], uid_map) reading project.godot."""
    autoloads: list[tuple[str, str]] = []
    pg = root / "project.godot"
    if pg.is_file():
        in_section = False
        for raw in pg.read_text(encoding="utf-8", errors="replace").splitlines():
            s = raw.strip()
            if s.startswith("["):
                in_section = s == "[autoload]"
                continue
            if in_section and "=" in s:
                name, _, val = s.partition("=")
                val = val.strip().strip('"').lstrip("*")
                autoloads.append((name.strip(), val))
    uid_map: dict[str, str] = {}
    for uid_file in root.rglob("*.uid"):
        if set(uid_file.parts) & SKIP_DIRS:
            continue
        try:
            content = uid_file.read_text(encoding="utf-8", errors="replace").strip()
        except OSError:
            continue
        if content.startswith("uid://"):
            rel = uid_file.with_suffix("").relative_to(root).as_posix()
            uid_map[content] = rel
    return autoloads, uid_map


def git_value(root: Path, args: list[str]):
    try:
        r = subprocess.run(
            ["git", *args], cwd=str(root), capture_output=True, text=True, timeout=15
        )
        if r.returncode == 0:
            return r.stdout.strip() or None
    except Exception:
        return None
    return None


def raw_baseline_counts(texts: dict[str, str]) -> dict:
    """Stage-1 ground truth: documented raw-regex counts over file text."""
    c = Counter()
    c["total_gd_files"] = len(texts)
    for t in texts.values():
        c["class_name"] += len(re.findall(r"(?m)^\s*class_name\s+" + IDENT, t))
        c["extends"] += len(re.findall(r"(?m)^\s*extends\s+\S", t))
        c["func"] += len(re.findall(r"(?m)^\s*(?:static\s+)?func\s+" + IDENT + r"\s*\(", t))
        c["signal"] += len(re.findall(r"(?m)^\s*signal\s+" + IDENT, t))
        c["preload_literal"] += len(re.findall(r'(?<![\w.])preload\s*\(\s*"res://', t))
        c["load_literal"] += len(re.findall(r'(?<![\w.])load\s*\(\s*"res://', t))
        c["res_string_literals"] += len(re.findall(r'"[^"\n]*res://[^"\n]*"', t))
        c["extends_path"] += len(re.findall(r'(?m)^\s*extends\s+"res://', t))
    return dict(c)


class Indexer:
    def __init__(self, root: Path) -> None:
        self.root = root
        self.nodes: dict[str, dict] = {}
        self.edges: list[dict] = []
        self.unresolved: list[dict] = []
        self.class_name_index: dict[str, list[str]] = {}
        self.autoload_names: list[str] = []

    # --- node/edge helpers -------------------------------------------------
    def add_node(self, nid, label, kind, source_file, line, metadata=None):
        if nid in self.nodes:
            return self.nodes[nid]
        node = {
            "id": nid,
            "label": label,
            "kind": kind,
            "file_type": "code",
            "source_file": source_file,
            "source_location": f"L{line}" if line else None,
            "metadata": metadata or {},
        }
        self.nodes[nid] = node
        return node

    def add_edge(self, source, target, relation, confidence, rel, line, evidence, reason=None):
        edge = {
            "source": source,
            "target": target,
            "relation": relation,
            "confidence": confidence,
            "source_file": rel,
            "source_location": f"L{line}",
            "evidence": evidence,
        }
        if reason:
            edge["reason"] = reason
        self.edges.append(edge)

    def add_unresolved(self, kind, rel, line, evidence, reason, **extra):
        item = {
            "kind": kind,
            "source_file": rel,
            "source_location": f"L{line}" if line else None,
            "evidence": evidence,
            "reason": reason,
        }
        item.update(extra)
        self.unresolved.append(item)

    def resource_node(self, res_path: str) -> dict:
        rel = res_path[len("res://"):]
        nid = f"resource:{rel}"
        if nid not in self.nodes:
            target = self.root / rel
            exists = target.exists()
            if not exists and target.suffix == "":
                exists = any(target.with_suffix(ext).exists() for ext in (".gd", ".tscn", ".tres"))
            self.add_node(
                nid, Path(rel).name, "resource", rel, 1,
                {"resource_path": res_path, "exists": bool(exists)},
            )
        return self.nodes[nid]

    def external_class_node(self, name: str) -> dict:
        nid = f"class:__external__:{name}"
        if nid not in self.nodes:
            self.add_node(nid, name, "class", None, None, {"external": True})
        return self.nodes[nid]

    # --- per-file scan -------------------------------------------------------
    def scan_file(self, rel: str, text: str, sha: str) -> None:
        masked, literals, by_start, line_of, _starts = mask_and_collect(text)
        masked_lines = masked.split("\n")
        orig_lines = text.splitlines()
        script_id = f"script:{rel}"
        self.add_node(script_id, Path(rel).name, "script", rel, 1, {"sha256": sha})

        def ev(line_no: int) -> str:
            if 1 <= line_no <= len(orig_lines):
                return snippet(orig_lines[line_no - 1])
            return ""

        def lit_at_offset(off: int):
            return by_start.get(off)

        # Const literal paths (same-file indirect preload/load resolution).
        const_paths: dict[str, str] = {}
        class_name = None
        extends_value = None
        extends_line = 1
        func_seen: dict[str, int] = {}

        for idx, mline in enumerate(masked_lines):
            line_no = idx + 1
            stripped = mline.strip()

            m = re.match(r"\s*class_name\s+(" + IDENT + r")", mline)
            if m and line_no <= 3 or (m and class_name is None and mline[:1] not in (" ", "\t")):
                # class_name is a file-header declaration in GDScript.
                if m and not mline.startswith((" ", "\t")):
                    class_name = m.group(1)
                    cid = f"class:{rel}:{class_name}"
                    self.add_node(cid, class_name, "class", rel, line_no, {"class_name": True})
                    self.add_edge(script_id, cid, "declares", "EXTRACTED", rel, line_no, ev(line_no))
                    self.class_name_index.setdefault(class_name, []).append(rel)

            m = re.match(r"extends\s+(.+?)\s*$", mline)
            if m and not mline.startswith((" ", "\t")) and extends_value is None:
                extends_value = m.group(1)
                extends_line = line_no

            m = re.match(r"\s*class\s+(" + IDENT + r")(?:\s+extends\s+(.+?))?\s*$", mline)
            if m and mline.startswith((" ", "\t")):
                inner = m.group(1)
                cid = f"class:{rel}:{(class_name or Path(rel).stem)}.{inner}"
                self.add_node(cid, inner, "class", rel, line_no, {"inner": True})
                self.add_edge(script_id, cid, "declares", "EXTRACTED", rel, line_no, ev(line_no))

            m = re.match(r"\s*const\s+(" + IDENT + r")\b[^=\n]*=\s*\"", mline)
            if m:
                qoff = None
                # offset of the quote in the whole text:
                for lit in literals:
                    if lit.line == line_no and lit.value.startswith("res://"):
                        const_paths.setdefault(m.group(1), lit.value)
                        break

            m = re.match(r"\s*signal\s+(" + IDENT + r")\s*(\((.*)\))?\s*$", mline)
            if m and not mline.startswith((" ", "\t")):
                name = m.group(1)
                params = (m.group(3) or "").strip()
                sid = f"signal:{rel}:{name}"
                self.add_node(sid, name, "signal", rel, line_no, {"parameters": params})
                self.add_edge(script_id, sid, "declares", "EXTRACTED", rel, line_no, ev(line_no))
                continue

            m = re.match(r"\s*(static\s+)?func\s+(" + IDENT + r")\s*\(", mline)
            if m and not mline.startswith((" ", "\t")):
                joined_m, joined_o = gather_parens(masked_lines, orig_lines, idx)
                mm = re.match(
                    r"\s*(?:static\s+)?func\s+(" + IDENT + r")\s*\((.*?)\)\s*(?:->\s*[^\n:]+)?\s*:",
                    joined_m, re.S,
                )
                name = m.group(2)
                sig = ""
                if mm:
                    sig = "func %s(%s)" % (name, " ".join(mm.group(2).split()))
                if not sig:
                    sig = snippet(joined_o)[:240]
                func_seen[name] = func_seen.get(name, 0) + 1
                suffix = "" if func_seen[name] == 1 else f"#L{line_no}"
                fid = f"function:{rel}:{name}{suffix}"
                self.add_node(fid, name, "function", rel, line_no, {"signature": sig})
                self.add_edge(script_id, fid, "declares", "EXTRACTED", rel, line_no, ev(line_no))

        # extends resolution
        if extends_value is not None:
            line_no = extends_line
            if extends_value.startswith("\""):
                # find literal on that line
                lit = next((l for l in literals if l.line == line_no and l.value.startswith("res://")), None)
                if lit:
                    tgt = self.resource_node(lit.value)
                    self.add_edge(script_id, tgt["id"], "extends", "EXTRACTED", rel, line_no, ev(line_no))
                else:
                    self.add_unresolved("ambiguous_reference", rel, line_no, ev(line_no),
                                        "path extends without a resolvable literal")
            else:
                m = re.match(r"(" + IDENT + r"(?:\." + IDENT + r")*)", extends_value)
                if m:
                    base = m.group(1)
                    if "." in base:
                        self.add_unresolved("ambiguous_reference", rel, line_no, ev(line_no),
                                            f"dotted extends target '{base}' not resolved in Stage 2",
                                            referenced_name=base)
                    else:
                        self.add_edge(script_id, f"class:__external__:{base}", "extends",
                                      "EXTRACTED", rel, line_no, ev(line_no))

        # preload / load (whole masked text; literals keep real values)
        used_literals: set[int] = set()
        for m in re.finditer(r"(?<![\w.])(preload|load)\s*\(\s*(\"|')", masked):
            kind_fn, qpos = m.group(1), m.start(2)
            lit = lit_at_offset(qpos)
            line_no = line_of(qpos)
            rel_name = "preloads" if kind_fn == "preload" else "loads"
            if lit is None:
                self.add_unresolved("ambiguous_reference", rel, line_no, ev(line_no),
                                    f"{kind_fn} with unrecoverable literal")
                continue
            used_literals.add(lit.start)
            if RES_PATH_RE.match(lit.value) and ".." not in lit.value.split("/"):
                tgt = self.resource_node(lit.value)
                self.add_edge(script_id, tgt["id"], rel_name, "EXTRACTED", rel, line_no, ev(line_no))
            elif lit.value.startswith("res://"):
                self.add_unresolved("ambiguous_reference", rel, line_no, ev(line_no),
                                    f"{kind_fn} path is templated/dynamic: {lit.value!r}",
                                    referenced_path=lit.value)
            else:
                self.add_unresolved("unsupported_pattern", rel, line_no, ev(line_no),
                                    f"{kind_fn} with non-res:// scheme: {lit.value!r}",
                                    referenced_path=lit.value)

        for m in re.finditer(r"(?<![\w.])(preload|load)\s*\(\s*([A-Za-z_]\w*)", masked):
            ident = m.group(2)
            line_no = line_of(m.start())
            rel_name = "preloads" if m.group(1) == "preload" else "loads"
            if ident in const_paths:
                tgt = self.resource_node(const_paths[ident])
                self.add_edge(script_id, tgt["id"], rel_name, "INFERRED", rel, line_no,
                              ev(line_no), reason=f"via same-file const {ident}")
            else:
                self.add_unresolved("dynamic_call", rel, line_no, ev(line_no),
                                    f"{m.group(1)}({ident}) not a literal or known const",
                                    referenced_name=ident)

        # remaining literal res:// references
        for lit in literals:
            if not lit.value.startswith("res://"):
                continue
            if lit.start in used_literals:
                continue
            if lit.line == extends_line and extends_value and extends_value.startswith("\""):
                continue
            if RES_PATH_RE.match(lit.value) and ".." not in lit.value.split("/"):
                tgt = self.resource_node(lit.value)
                self.add_edge(script_id, tgt["id"], "references", "EXTRACTED", rel, lit.line, ev(lit.line))
            else:
                self.add_unresolved("ambiguous_reference", rel, lit.line, ev(lit.line),
                                    f"templated/dynamic res path: {lit.value!r}",
                                    referenced_path=lit.value)

        # autoload dependencies (conservative: name used as member/call root)
        own_autoload = None
        for name, target_rel in getattr(self, "autoload_targets", {}).items():
            if target_rel == rel:
                own_autoload = name
        for name in self.autoload_names:
            if name == own_autoload:
                continue
            pat = re.compile(r"(?<![\w.])" + re.escape(name) + r"(?=\s*(?:\.|::|\(|\[))")
            hits = [line_of(mm.start()) for mm in pat.finditer(masked)]
            if hits:
                first = hits[0]
                self.add_edge(script_id, f"autoload:{name}", "depends_on_autoload", "INFERRED",
                              rel, first, ev(first),
                              reason=f"{len(hits)} identifier mention(s); may include shadowed locals")
        # silence unused-var lint style noise
        _ = lit_at_offset

    def resolve_class_extends(self) -> None:
        """Second pass: class_name extends that targeted an external stub.

        If the extended name is a project class_name defined exactly once,
        retarget the edge EXTRACTED; if defined multiple times, mark the
        edge AMBIGUOUS and record an unresolved entry. Engine builtins stay
        external (no project definition)."""
        for e in self.edges:
            if e["relation"] != "extends" or not e["target"].startswith("class:__external__:"):
                continue
            name = e["target"].split(":")[-1]
            defs = self.class_name_index.get(name, [])
            defs = [d for d in defs if f"script:{d}" != e["source"]]
            if len(defs) == 1:
                e["target"] = f"class:{defs[0]}:{name}"
            elif len(defs) > 1:
                e["confidence"] = "AMBIGUOUS"
                e["reason"] = f"class_name '{name}' defined in {len(defs)} scripts"
                self.add_unresolved(
                    "ambiguous_reference", e["source_file"], int(e["source_location"][1:]),
                    e["evidence"], f"extends '{name}' is ambiguous ({len(defs)} definitions)",
                    referenced_name=name,
                )


def build_graph(root: Path) -> dict:
    idx = Indexer(root)
    autoloads, uid_map = parse_autoloads(root)

    # Autoload nodes first (configured order preserved in metadata).
    autoload_targets: dict[str, str] = {}
    for order, (name, raw) in enumerate(autoloads, start=1):
        if raw.startswith("res://"):
            rel_target = raw[len("res://"):]
        elif raw.startswith("uid://"):
            rel_target = uid_map.get(raw, "")
        else:
            rel_target = raw
        exists = bool(rel_target) and (root / rel_target).exists()
        idx.add_node(
            f"autoload:{name}", name, "autoload", rel_target or None, None,
            {"order": order, "raw_target": raw, "script_path": rel_target or None,
             "exists": exists},
        )
        if rel_target:
            autoload_targets[name] = rel_target
            idx.resource_node("res://" + rel_target)
        else:
            idx.add_unresolved("ambiguous_reference", "project.godot", None, f"{name}={raw}",
                               "autoload uid target could not be resolved")
    idx.autoload_names = [n for n, _ in autoloads]
    idx.autoload_targets = autoload_targets

    files = sorted(
        p for p in root.rglob("*.gd")
        if not (set(p.relative_to(root).parts) & SKIP_DIRS)
    )
    texts: dict[str, str] = {}
    hashes: dict[str, str] = {}
    skipped: list[str] = []
    for p in files:
        rel = p.relative_to(root).as_posix()
        try:
            data = p.read_bytes()
        except OSError:
            skipped.append(rel)
            continue
        hashes[rel] = sha256_bytes(data)
        texts[rel] = data.decode("utf-8", errors="replace")

    pg = root / "project.godot"
    if pg.is_file():
        hashes["project.godot"] = sha256_bytes(pg.read_bytes())

    for rel in sorted(texts):
        idx.scan_file(rel, texts[rel], hashes[rel])
    idx.resolve_class_extends()

    # External class targets referenced by extends but never materialised.
    for e in idx.edges:
        if e["target"].startswith("class:__external__:"):
            idx.external_class_node(e["target"].split(":")[-1])

    # Missing resource targets: targets that do not exist on disk.
    for node in list(idx.nodes.values()):
        if node["kind"] == "resource" and not node["metadata"].get("exists"):
            srcs = [e for e in idx.edges if e["target"] == node["id"]]
            first = srcs[0] if srcs else None
            idx.add_unresolved(
                "missing_target",
                first["source_file"] if first else node["source_file"],
                int(first["source_location"][1:]) if first else None,
                first["evidence"] if first else "",
                f"res:// target does not exist: {node['metadata'].get('resource_path')}",
                referenced_path=node["metadata"].get("resource_path"),
            )

    nodes = sorted(idx.nodes.values(), key=lambda n: (n["kind"], n["id"]))
    edges = sorted(
        idx.edges,
        key=lambda e: (e["source"], e["target"], e["relation"], e["source_location"] or ""),
    )
    unresolved = sorted(
        idx.unresolved,
        key=lambda u: (u["kind"], u["source_file"] or "", u["source_location"] or ""),
    )

    graphify_preservation = {}
    for rel in GRAPHIFY_FILES:
        p = root / rel
        if p.is_file():
            data = p.read_bytes()
            graphify_preservation[rel] = {"size": len(data), "sha256": sha256_bytes(data)}

    statistics = {
        "nodes_by_kind": dict(Counter(n["kind"] for n in nodes)),
        "edges_by_relation": dict(Counter(e["relation"] for e in edges)),
        "confidence_counts": dict(Counter(e["confidence"] for e in edges)),
        "unresolved_by_kind": dict(Counter(u["kind"] for u in unresolved)),
        "scanned_files": len(texts),
        "skipped_files": skipped,
    }
    metadata = {
        "analyzer": "godot_architecture_graph",
        "analyzer_version": ANALYZER_VERSION,
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "project_root_identifier": root.name,
        "git_head": git_value(root, ["rev-parse", "HEAD"]),
        "git_branch": git_value(root, ["branch", "--show-current"]),
        "python_version": sys.version.split()[0],
        "source_file_count": len(texts),
        "per_source_sha256": hashes,
        "baseline_counts_raw_regex": raw_baseline_counts(texts),
        "graphify_preservation_current": graphify_preservation,
        "scope": "Stage 2: GDScript declarations and static dependencies only. "
                 "Not a complete runtime dependency graph; scenes not yet analyzed.",
    }
    return {
        "metadata": metadata,
        "nodes": nodes,
        "edges": edges,
        "unresolved": unresolved,
        "statistics": statistics,
    }


def md_table(headers, rows):
    out = ["| " + " | ".join(headers) + " |", "|" + "---|" * len(headers)]
    for r in rows:
        out.append("| " + " | ".join(str(c).replace("|", "\\|") for c in r) + " |")
    return "\n".join(out)


def build_report(graph: dict) -> str:
    md = graph["metadata"]
    st = graph["statistics"]
    nodes, edges, unresolved = graph["nodes"], graph["edges"], graph["unresolved"]
    by_kind = Counter(n["kind"] for n in nodes)
    by_rel = Counter(e["relation"] for e in edges)
    by_conf = Counter(e["confidence"] for e in edges)
    by_unres = Counter(u["kind"] for u in unresolved)
    autoloads = sorted(
        (n for n in nodes if n["kind"] == "autoload"),
        key=lambda n: n["metadata"].get("order", 0),
    )
    missing = [n for n in nodes if n["kind"] == "resource" and not n["metadata"].get("exists")]
    missing.sort(key=lambda n: n["id"])

    lines = []
    lines.append("# Word Quest — Godot Architecture Graph (Stage 2 initial static index)")
    lines.append("")
    lines.append("> Initial static index, **not** a complete runtime dependency graph. "
                 "Scenes (`.tscn`), node trees, and runtime wiring are not yet analyzed (Stage 3+).")
    lines.append("")
    lines.append("## 1. Analyzer scope and limitations")
    lines.append("")
    lines.append(f"- Analyzer: `godot_architecture_graph` v{ANALYZER_VERSION}, Python standard library only.")
    lines.append("- Method: conservative line/indentation-aware scanner. Comments and string contents are "
                 "masked before declaration matching; string literals are recovered by offset. Multiline "
                 "signatures are joined until parentheses balance (max 12 lines).")
    lines.append("- Limitations: not a full GDScript AST. Dynamic `load()`/`preload()` with variables, "
                 "formatted `res://` paths (e.g. `%s`), dotted extends targets, computed `get_node()` paths, "
                 "and duck-typed receiver calls are reported as AMBIGUOUS/INFERRED or omitted with an "
                 "unresolved entry — never promoted to confirmed dependencies.")
    lines.append("- Autoload references are `INFERRED`: an identifier mention rooted at a known autoload "
                 "name (followed by `.`, `::`, `(`, `[`) may include shadowed locals.")
    lines.append("")
    lines.append("## 2. Source files scanned")
    lines.append("")
    lines.append(f"- `.gd` files scanned: **{st['scanned_files']}** (skipped: {st['skipped_files'] or 'none'}).")
    lines.append(f"- Git HEAD: `{md.get('git_head')}` · Branch: `{md.get('git_branch')}` · "
                 f"Python: {md.get('python_version')} · Generated: {md.get('generated_at')}")
    lines.append("")
    lines.append("## 3. GDScript declarations found")
    lines.append("")
    lines.append(md_table(["Kind", "Count"],
                          [[k, by_kind.get(k, 0)] for k in
                           ["script", "class", "function", "signal", "autoload", "resource"]]))
    lines.append("")
    lines.append("## 4. Class and inheritance inventory")
    lines.append("")
    ext = [e for e in edges if e["relation"] == "extends"]
    lines.append(f"- `extends` edges: **{len(ext)}** "
                 f"(EXTRACTED {by_conf.get('EXTRACTED', 0)} overall; see §6).")
    lines.append(f"- Project `class_name` types: **{by_kind.get('class', 0)}** class nodes "
                 "(includes inner classes and external engine stubs such as `Node`, `Control`).")
    top_ext = ext[:20]
    lines.append("")
    lines.append(md_table(["Source script", "Extends", "Evidence"],
                          [[e["source_file"], e["target"].split(":")[-1],
                            f"{e['source_file']}:{e['source_location']}"] for e in top_ext]))
    lines.append("")
    lines.append("## 5. Function and signal counts")
    lines.append("")
    lines.append(f"- Functions (top-level `func`/`static func`): **{by_kind.get('function', 0)}**")
    lines.append(f"- Signals: **{by_kind.get('signal', 0)}**")
    lines.append("")
    lines.append("## 6. Preload/load reference counts")
    lines.append("")
    lines.append(md_table(["Relation", "Count"],
                          [[r, by_rel.get(r, 0)] for r in
                           ["preloads", "loads", "references", "declares",
                            "extends", "depends_on_autoload"]]))
    lines.append("")
    lines.append(f"- Confidence: EXTRACTED **{by_conf.get('EXTRACTED', 0)}**, "
                 f"INFERRED **{by_conf.get('INFERRED', 0)}**, AMBIGUOUS **{by_conf.get('AMBIGUOUS', 0)}**.")
    lines.append("")
    lines.append("## 7. Autoload inventory (project.godot order)")
    lines.append("")
    lines.append(md_table(["Order", "Name", "Script", "Exists"],
                          [[n["metadata"].get("order"), n["label"],
                            n["metadata"].get("script_path"), n["metadata"].get("exists")]
                           for n in autoloads]))
    lines.append("")
    dep = [e for e in edges if e["relation"] == "depends_on_autoload"]
    lines.append(f"- Scripts with inferred autoload dependencies: **{len(dep)}** file-level edges.")
    lines.append("")
    lines.append("## 8. Resolved dependencies")
    lines.append("")
    lines.append(f"- Total edges: **{len(edges)}** across relations "
                 f"{dict(by_rel)}.")
    lines.append("- Every literal `res://` reference resolves to a `resource` node carrying an "
                 "`exists` flag; missing targets are listed separately in §9, not dropped.")
    lines.append("")
    lines.append("## 9. Missing resource targets")
    lines.append("")
    if missing:
        lines.append(md_table(["Resource", "First evidence"],
                              [[n["id"], next((f"{e['source_file']}:{e['source_location']}"
                                                for e in edges if e["target"] == n["id"]), "—")]
                               for n in missing[:100]]))
        if len(missing) > 100:
            lines.append(f"\n_…and {len(missing) - 100} more (see graph.json)._")
    else:
        lines.append("None — every literal `res://` target exists on disk.")
    lines.append("")
    lines.append("## 10. Ambiguous or unresolved patterns")
    lines.append("")
    lines.append(md_table(["Kind", "Count"], [[k, v] for k, v in sorted(by_unres.items())]))
    lines.append("")
    for kind in sorted(by_unres):
        sample = [u for u in unresolved if u["kind"] == kind][:5]
        lines.append(f"**{kind}** — {by_unres[kind]} item(s). Examples:")
        for u in sample:
            lines.append(f"- `{u['source_file']}:{u['source_location']}` — {u['reason']}  \n"
                         f"  evidence: `{u['evidence']}`")
        lines.append("")
    lines.append("## 11. Per-file source evidence (representative files)")
    lines.append("")
    rows = []
    for rel in REPRESENTATIVE_FILES:
        sid = f"script:{rel}"
        present = sid in {n["id"] for n in nodes}
        fns = sum(1 for n in nodes if n["kind"] == "function" and n["source_file"] == rel)
        sgs = sum(1 for n in nodes if n["kind"] == "signal" and n["source_file"] == rel)
        refs = sum(1 for e in edges if e["source_file"] == rel and
                   e["relation"] in ("preloads", "loads", "references", "extends"))
        rows.append([rel, "yes" if present else "MISSING", fns, sgs, refs])
    lines.append(md_table(["File", "Script node", "Functions", "Signals", "Resource edges"], rows))
    lines.append("")
    lines.append("Line-level evidence for every edge is in `graph.json` (`source_file`, "
                 "`source_location`, `evidence`).")
    lines.append("")
    lines.append("## 12. Baseline comparison")
    lines.append("")
    base = md.get("baseline_counts_raw_regex", {})
    lines.append("Baseline = Stage 1 raw-regex counts over file text (comments/strings included). "
                 "Analyzer counts below come from the masked scanner (strings/comments excluded), "
                 "so decreases indicate raw-baseline false positives; `loads` may exceed the raw "
                 "literal count because same-file const-indirect loads are included as INFERRED. "
                 "Analyzer `class` includes inner classes and external engine stubs, so it may "
                 "exceed the raw `class_name` count.")
    lines.append("")
    lines.append(md_table(["Metric", "Raw baseline", "Analyzer (masked)"],
                          [["total .gd files", base.get("total_gd_files"),
                            st["scanned_files"]],
                           ["class_name", base.get("class_name"), by_kind.get("class", 0)],
                           ["func", base.get("func"), by_kind.get("function", 0)],
                           ["signal", base.get("signal"), by_kind.get("signal", 0)],
                           ["preload literal", base.get("preload_literal"), by_rel.get("preloads", 0)],
                           ["load literal", base.get("load_literal"), by_rel.get("loads", 0)],
                           ["res:// literals", base.get("res_string_literals"),
                            by_kind.get("resource", 0)],
                           ["extends", base.get("extends"), by_rel.get("extends", 0)],
                           ["extends path", base.get("extends_path"),
                            sum(1 for e in edges if e["relation"] == "extends"
                                and e["target"].startswith("resource:"))]]))
    lines.append("")
    lines.append("## 13. Graphify preservation verification")
    lines.append("")
    lines.append("This analyzer never writes to `graphify-out/`. Hashes recorded at generation time:")
    lines.append("")
    lines.append(md_table(["File", "Size", "SHA-256"],
                          [[rel, v["size"], v["sha256"]]
                           for rel, v in md.get("graphify_preservation_current", {}).items()]))
    lines.append("")
    lines.append("_End of Stage 2 report._")
    lines.append("")
    return "\n".join(lines)


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--root", default=None, help="project root (default: repo root of this script)")
    ap.add_argument("--out-dir", default=None, help="output directory (default: <root>/godot-graph)")
    args = ap.parse_args(argv)

    root = Path(args.root).resolve() if args.root else Path(__file__).resolve().parents[2]
    out_dir = Path(args.out_dir).resolve() if args.out_dir else root / "godot-graph"
    if out_dir.resolve() == (root / "graphify-out").resolve():
        print("refusing to copy Graphify output directory", file=sys.stderr)
        return 2

    graph = build_graph(root)
    out_dir.mkdir(parents=True, exist_ok=True)
    (out_dir / "graph.json").write_text(
        json.dumps(graph, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (out_dir / "REPORT.md").write_text(build_report(graph), encoding="utf-8")
    print(f"scanned={graph['statistics']['scanned_files']} "
          f"nodes={len(graph['nodes'])} edges={len(graph['edges'])} "
          f"unresolved={len(graph['unresolved'])} -> {out_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
