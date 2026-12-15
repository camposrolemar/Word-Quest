#!/usr/bin/env python3
"""Standalone Godot scene architecture analyzer (Stage 3).

This is a standalone, static text parser for ``.tscn`` sources. It is NOT
a runtime graph: scenes are not loaded by Godot, no node tree is built at
runtime, and no signal wiring is executed or verified. Binary ``.scn``
files are inventoried, not parsed (never decoded-as-text pretend-parse).

Stdlib only. Never writes to project sources; the only outputs are
``<out>/scene_graph.json`` and ``<out>/REPORT.md`` produced by ``main()``.
Stage 2 (``godot-graph/graph.json``) is read once, read-only, for the
``script:<rel>`` cross-link; it is never merged into or mutated by this
analyzer. Written outputs are an initial static index, not a runtime graph.
"""
from __future__ import annotations

import argparse
import bisect
import hashlib
import json
import posixpath
import re
import subprocess
import sys
from collections import Counter
from datetime import datetime, timezone
from pathlib import Path

ANALYZER_VERSION = "0.1.0-stage3"
SKIP_DIRS = {".git", ".godot", "graphify-out", "godot-graph", "__pycache__", "godot-graph-stage3"}
KNOWN_SECTIONS = {"gd_scene", "ext_resource", "sub_resource", "node", "connection"}
PROTECTED_FILES = [
    "scripts/tools/godot_architecture_graph.py",
    "godot-graph/graph.json",
    "godot-graph/REPORT.md",
    "graphify-out/graph.json",
    "graphify-out/manifest.json",
    "graphify-out/GRAPH_REPORT.md",
    "graphify-out/graph.html",
]
DIRECTORY_KEYS = [
    "scenes/ui", "scenes/tools", "scenes/tests", "scenes/preview",
    "scenes/gameplay", "addons", "build", "other",
]
REPRESENTATIVE_FILES = [
    "scenes/gameplay/VillageWorld.tscn",
    "scenes/ui/SafeRoadExplore.tscn",
    "addons/beckett/templates/platformer-2d/main.tscn",
    "scenes/ui/test_safe_road_explore_harness.tscn",
    "scenes/tools/capture_safe_road_explore.tscn",
    "scenes/gameplay/player/GirlHair.tscn",
    "build/uniform_review/CaptureUniform.tscn",
]
TOKEN_KINDS = ("ExtResource", "SubResource", "NodePath")


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest().upper()


def snippet(line: str, limit: int = 200) -> str:
    s = " ".join(line.split())
    return s[:limit]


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


def normalize_res_path(raw: str) -> str:
    rest = raw[len("res://"):] if raw.startswith("res://") else raw
    norm = posixpath.normpath(rest)
    return norm


def directory_key(rel: str) -> str:
    for key in DIRECTORY_KEYS[:-1]:
        if rel == key or rel.startswith(key + "/"):
            return key
    return "other"


def parse_quoted(text: str, pos: int):
    """Parse a double-quoted string at pos. Return (value, endpos, closed)."""
    if pos >= len(text) or text[pos] != '"':
        return None, pos, False
    i = pos + 1
    buf: list[str] = []
    while i < len(text):
        c = text[i]
        if c == '"':
            return "".join(buf), i + 1, True
        if c == "\\" and i + 1 < len(text):
            nxt = text[i + 1]
            buf.append({"n": "\n", "t": "\t", "r": "\r"}.get(nxt, nxt))
            i += 2
            continue
        buf.append(c)
        i += 1
    return "".join(buf), i, False


def parse_section_header(line: str):
    """Quote-aware section header parser.

    Returns dict {name, attrs, duplicates} or None if malformed.
    Attr values are dicts: kind string|bare|call, value, raw, inner(call only).
    """
    s = line.lstrip()
    if not s.startswith("["):
        return None
    i = 1
    m = re.match(r"[A-Za-z_][\w]*", s[i:])
    if not m:
        return None
    name = m.group(0)
    i += len(name)
    attrs: dict[str, dict] = {}
    duplicates: list[str] = []
    n = len(s)
    while True:
        while i < n and s[i] in " \t":
            i += 1
        if i >= n:
            return None  # unterminated '['
        if s[i] == "]":
            return {"name": name, "attrs": attrs, "duplicates": duplicates}
        m = re.match(r"[A-Za-z_][\w]*", s[i:])
        if not m:
            return None
        key = m.group(0)
        i += len(key)
        while i < n and s[i] in " \t":
            i += 1
        if i >= n or s[i] != "=":
            return None
        i += 1
        while i < n and s[i] in " \t":
            i += 1
        if i >= n:
            return None
        if s[i] == '"':
            val, end, closed = parse_quoted(s, i)
            if not closed:
                return None
            parsed = {"kind": "string", "value": val, "raw": s[i:end], "inner": None}
            i = end
        else:
            cm = re.match(r"(ExtResource|SubResource|NodePath)\s*\(", s[i:])
            if cm:
                start = i
                fname = cm.group(1)
                i += cm.end()
                while i < n and s[i] in " \t":
                    i += 1
                inner = None
                if i < n and s[i] == '"':
                    inner, end, closed = parse_quoted(s, i)
                    if not closed:
                        return None
                    i = end
                else:
                    # bare call arg until ')'
                    astart = i
                    while i < n and s[i] != ")":
                        i += 1
                    inner = s[astart:i].strip()
                while i < n and s[i] in " \t":
                    i += 1
                if i >= n or s[i] != ")":
                    return None
                i += 1
                parsed = {"kind": "call", "value": s[start:i], "raw": s[start:i], "inner": inner}
                _ = fname
            else:
                start = i
                while i < n and s[i] not in " \t]":
                    i += 1
                raw = s[start:i]
                if not raw:
                    return None
                parsed = {"kind": "bare", "value": raw, "raw": raw, "inner": None}
        if key in attrs:
            duplicates.append(key)
        else:
            attrs[key] = parsed


def attr_str(attrs: dict, key: str):
    a = attrs.get(key)
    if a is None:
        return None
    if a["kind"] == "string":
        return a["value"]
    if a["kind"] == "call":
        return a["inner"]
    return a["value"]


def attr_call_inner(attrs: dict, key: str):
    a = attrs.get(key)
    if a is not None and a["kind"] == "call":
        return a["inner"]
    return None


def attr_int(attrs: dict, key: str):
    a = attrs.get(key)
    if a is None:
        return None
    raw = a["value"] if a["kind"] in ("string", "bare") else None
    if raw is None:
        return None
    try:
        return int(str(raw).strip())
    except ValueError:
        return None


def scan_value_tokens(value: str):
    """String-aware scan. Return (tokens, string_literals).

    Tokens are ExtResource/SubResource/NodePath occurring outside strings,
    as dicts {kind, arg}. String literals are the unescaped contents.
    """
    tokens: list[dict] = []
    literals: list[str] = []
    i, n = 0, len(value)
    while i < n:
        c = value[i]
        if c == '"':
            val, end, closed = parse_quoted(value, i)
            if val is not None:
                literals.append(val)
            i = end if end > i else i + 1
            _ = closed
            continue
        if c.isalpha() or c == "_":
            m = re.match(r"(ExtResource|SubResource|NodePath)\s*\(", value[i:])
            if m:
                prev_ok = i == 0 or not (value[i - 1].isalnum() or value[i - 1] in "_./")
                if prev_ok:
                    kind = m.group(1)
                    j = i + m.end()
                    while j < n and value[j] in " \t\n":
                        j += 1
                    arg = None
                    if j < n and value[j] == '"':
                        arg, end, closed = parse_quoted(value, j)
                        j = end
                        _ = closed
                    else:
                        astart = j
                        while j < n and value[j] != ")":
                            j += 1
                        arg = value[astart:j].strip()
                    while j < n and value[j] in " \t\n":
                        j += 1
                    if j < n and value[j] == ")":
                        j += 1
                    tokens.append({"kind": kind, "arg": arg})
                    i = j
                    continue
            # plain identifier: skip it
            while i < n and (value[i].isalnum() or value[i] == "_"):
                i += 1
            continue
        i += 1
    return tokens, literals


def value_unbalanced(value: str) -> bool:
    depth = 0
    in_str = False
    i, n = 0, len(value)
    while i < n:
        c = value[i]
        if in_str:
            if c == "\\" and i + 1 < n:
                i += 2
                continue
            if c == '"':
                in_str = False
            i += 1
            continue
        if c == '"':
            in_str = True
        elif c in "([":
            depth += 1
        elif c in ")]":
            depth -= 1
        i += 1
    return depth > 0 or in_str


class SceneIndexer:
    def __init__(self, root: Path, stage2_ids: set, stage2_per_source: dict) -> None:
        self.root = root
        self.nodes: dict[str, dict] = {}
        self.edges: list[dict] = []
        self.unresolved: list[dict] = []
        self.stage2_ids = stage2_ids
        self.stage2_per_source = stage2_per_source
        self.texts: dict[str, str] = {}
        self.lines: dict[str, list[str]] = {}
        self.script_sha_cache: dict[str, object] = {}
        self.ext_declared_count = 0
        self.ext_classified_count = 0
        self.sub_declared_count = 0
        self.instance_headers_searched = 0
        self.packedscene_ext_resources = 0
        self.connections_found = 0
        self.node_path_properties = 0
        self.property_string_res_mentions = 0
        self.duplicate_counts = Counter()
        self.malformed_counts = Counter()

    # --- helpers mirroring Stage 2 shapes -----------------------------------
    def ev(self, rel: str, line_no) -> str:
        if line_no is None:
            return ""
        ls = self.lines.get(rel) or []
        if 1 <= line_no <= len(ls):
            return snippet(ls[line_no - 1])
        return ""

    def add_node(self, nid, label, kind, file_type, source_file, line, metadata=None):
        if nid in self.nodes:
            return self.nodes[nid]
        node = {
            "id": nid,
            "label": label,
            "kind": kind,
            "file_type": file_type,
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
            "source_location": f"L{line}" if line else None,
            "evidence": evidence,
        }
        if reason:
            edge["reason"] = reason
        self.edges.append(edge)
        return edge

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
        return item

    # --- materialized target nodes ------------------------------------------
    def _touch_reference(self, nid: str, rel: str, line) -> None:
        node = self.nodes.get(nid)
        if node is None:
            return
        meta = node["metadata"]
        scenes = meta.setdefault("referencing_scenes", [])
        if rel not in scenes:
            bisect.insort(scenes, rel)
        locs = meta.setdefault("referencing_locations", [])
        loc = f"{rel}:L{line}" if line else rel
        if loc not in locs:
            bisect.insort(locs, loc)

    def script_target_node(self, rel_target: str) -> str:
        nid = f"script:{rel_target}"
        if nid in self.nodes:
            return nid
        p = self.root / rel_target
        exists = p.is_file()
        if rel_target not in self.script_sha_cache:
            sha = None
            if exists:
                try:
                    sha = sha256_bytes(p.read_bytes())
                except OSError:
                    sha = None
            self.script_sha_cache[rel_target] = sha
        current_sha = self.script_sha_cache[rel_target]
        stage2_present = nid in self.stage2_ids
        stage2_sha = self.stage2_per_source.get(rel_target) if stage2_present else None
        mismatch = bool(current_sha and stage2_sha and current_sha != stage2_sha)
        self.add_node(
            nid, Path(rel_target).name, "script", "code", rel_target, None,
            {
                "stage2_node_id": nid if stage2_present else None,
                "stage2_present": bool(stage2_present),
                "exists": bool(exists),
                "current_sha256": current_sha,
                "stage2_sha256": stage2_sha,
                "sha256_mismatch_vs_stage2": mismatch,
                "materialized_reference": True,
                "referencing_scenes": [],
                "referencing_locations": [],
            },
        )
        return nid

    def resource_target_node(self, rel_target: str) -> str:
        nid = f"resource:{rel_target}"
        if nid in self.nodes:
            return nid
        exists = (self.root / rel_target).is_file()
        self.add_node(
            nid, Path(rel_target).name, "resource", "code", rel_target, None,
            {
                "exists": bool(exists),
                "resource_path": f"res://{rel_target}",
                "materialized_reference": True,
                "referencing_scenes": [],
                "referencing_locations": [],
            },
        )
        return nid

    def scene_target_node(self, rel_target: str) -> str:
        nid = f"scene:{rel_target}"
        if nid in self.nodes:
            return nid
        exists = (self.root / rel_target).is_file()
        self.add_node(
            nid, Path(rel_target).name, "scene", "scene", rel_target, None,
            {
                "exists": bool(exists),
                "stub_for_missing_target": True,
                "materialized_reference": True,
                "parse_status": "stub_missing_target" if not exists else "stub_not_analyzed",
                "referencing_scenes": [],
                "referencing_locations": [],
            },
        )
        return nid

    def semantic_target_node(self, rel_target: str) -> str:
        low = rel_target.lower()
        if low.endswith(".gd"):
            return self.script_target_node(rel_target)
        if low.endswith(".tscn"):
            return self.scene_target_node(rel_target)
        if low.endswith(".scn"):
            return self.scene_target_node(rel_target)
        return self.resource_target_node(rel_target)


def build_uid_map(root: Path) -> dict:
    uid_map: dict[str, str] = {}
    uid_files = sorted(root.rglob("*.uid"), key=lambda p: p.relative_to(root).as_posix())
    for uid_file in uid_files:
        try:
            parts = uid_file.relative_to(root).parts
        except ValueError:
            continue
        if set(parts[:-1]) & SKIP_DIRS:
            continue
        try:
            content = uid_file.read_text(encoding="utf-8", errors="replace").strip()
        except OSError:
            continue
        if content.startswith("uid://"):
            # content may contain trailing tokens; Stage 2 test is startswith on stripped text.
            uid_token = content.split()[0] if content.split() else content
            rel = uid_file.with_suffix("").relative_to(root).as_posix()
            uid_map.setdefault(uid_token, rel)
            # also register the full stripped content if distinct (mirrors Stage 2 key)
            if content != uid_token:
                uid_map.setdefault(content, rel)
    return uid_map


def classify_ext(idx: SceneIndexer, rel: str, line: int, path_raw, uid_raw):
    """Return (classification, normalized_rel, exists, resolved_by)."""
    exists = False
    resolved_by = None
    normalized = None
    if path_raw is not None:
        if path_raw.startswith("res://"):
            normalized = normalize_res_path(path_raw)
            escapes = normalized == ".." or normalized.startswith("../")
            exists = bool(normalized and not escapes and (idx.root / normalized).is_file())
            resolved_by = "path"
            if uid_raw is not None:
                uid_map = idx.uid_map  # type: ignore[attr-defined]
                mapped = uid_map.get(uid_raw)
                if mapped != normalized:
                    idx.add_unresolved(
                        "uid_mismatch", rel, line, idx.ev(rel, line),
                        f"ext_resource uid {uid_raw!r} does not map to path {path_raw!r} (mapped={mapped!r})",
                        referenced_path=path_raw, referenced_uid=uid_raw,
                    )
                    return "unresolved", normalized, exists, resolved_by
            return ("exists" if exists else "missing"), normalized, exists, resolved_by
        # non-res scheme / absolute / other
        return "external", None, False, None
    if uid_raw is not None:
        uid_map = idx.uid_map  # type: ignore[attr-defined]
        mapped = uid_map.get(uid_raw)
        if mapped is None:
            idx.add_unresolved(
                "ambiguous_reference", rel, line, idx.ev(rel, line),
                f"ext_resource uid {uid_raw!r} has no .uid sidecar resolution",
                referenced_uid=uid_raw,
            )
            return "unresolved", None, False, "uid"
        normalized = mapped
        exists = (idx.root / normalized).is_file()
        resolved_by = "uid"
        return ("exists" if exists else "missing"), normalized, exists, resolved_by
    idx.add_unresolved(
        "ambiguous_reference", rel, line, idx.ev(rel, line),
        "ext_resource declares neither path nor uid",
    )
    return "unresolved", None, False, None


def parse_scene_file(idx: SceneIndexer, rel: str, text: str) -> dict:
    """Phase A for one file: sections, declarations, plain nodes. Returns record."""
    lines = text.splitlines()
    idx.lines[rel] = lines
    sections: list[dict] = []
    current = None
    for ln, raw in enumerate(lines, start=1):
        stripped = raw.strip()
        if not stripped:
            continue
        if stripped.startswith(";"):
            continue
        if raw.lstrip().startswith("["):
            parsed = parse_section_header(raw)
            if current is not None:
                sections.append(current)
                current = None
            if parsed is None:
                idx.add_unresolved(
                    "malformed_header", rel, ln, snippet(raw),
                    "unparseable section header; body skipped until next header",
                )
                idx.malformed_counts["malformed_header"] += 1
                current = {"name": "__malformed__", "attrs": {}, "duplicates": [],
                           "line": ln, "body": [], "owner_id": None, "owner_kind": None}
            else:
                for dup in parsed["duplicates"]:
                    idx.add_unresolved(
                        "malformed_section", rel, ln, snippet(raw),
                        f"duplicate attribute {dup!r} in section header; first value wins",
                        referenced_name=dup,
                    )
                    idx.malformed_counts["malformed_section"] += 1
                current = {"name": parsed["name"], "attrs": parsed["attrs"],
                           "duplicates": parsed["duplicates"], "line": ln,
                           "body": [], "owner_id": None, "owner_kind": None}
            continue
        if current is None:
            idx.add_unresolved(
                "malformed_section", rel, ln, snippet(raw),
                "content before first section header; skipped",
            )
            idx.malformed_counts["malformed_section"] += 1
            continue
        current["body"].append((ln, raw))
    if current is not None:
        sections.append(current)

    record = {
        "rel": rel,
        "sections": sections,
        "ext_map": {},
        "sub_map": {},
        "node_records": [],
        "node_by_full_first": {},
        "node_full_counts": Counter(),
        "root_name": None,
        "root_node_id": None,
        "first_node_id": None,
        "has_gd_scene": False,
        "analyzed": False,
    }

    # [gd_scene]
    gd_sections = [s for s in sections if s["name"] == "gd_scene"]
    load_steps = None
    fmt = None
    gd_uid = None
    gd_line = None
    parse_status = "ok"
    if not gd_sections:
        parse_status = "malformed_header"
        idx.add_unresolved(
            "malformed_header", rel, 1 if lines else None,
            snippet(lines[0]) if lines else "",
            "missing [gd_scene] header; file excluded from analyzed count",
        )
        idx.malformed_counts["malformed_header"] += 1
    else:
        record["has_gd_scene"] = True
        record["analyzed"] = True
        g0 = gd_sections[0]
        gd_line = g0["line"]
        load_steps = attr_int(g0["attrs"], "load_steps")
        fmt = attr_int(g0["attrs"], "format")
        gd_uid = attr_str(g0["attrs"], "uid")
        if len(gd_sections) > 1:
            parse_status = "malformed_header"
            for extra in gd_sections[1:]:
                idx.add_unresolved(
                    "malformed_header", rel, extra["line"], idx.ev(rel, extra["line"]),
                    "duplicate [gd_scene] section; first wins",
                )
                idx.malformed_counts["malformed_header"] += 1
        if fmt != 3:
            parse_status = "malformed_header"
            idx.add_unresolved(
                "malformed_header", rel, gd_line, idx.ev(rel, gd_line),
                f"[gd_scene] format is {fmt!r}, expected 3",
            )
            idx.malformed_counts["malformed_header"] += 1
        if "load_steps" in g0["attrs"] and load_steps is None:
            idx.add_unresolved(
                "malformed_header", rel, gd_line, idx.ev(rel, gd_line),
                "[gd_scene] load_steps is not an integer",
            )
            idx.malformed_counts["malformed_header"] += 1

    # Unsupported sections (one unresolved per section)
    for s in sections:
        if s["name"] == "__malformed__":
            continue
        if s["name"] not in KNOWN_SECTIONS:
            idx.add_unresolved(
                "unsupported_section", rel, s["line"], idx.ev(rel, s["line"]),
                f"unsupported section [{s['name']}]; body skipped, no edges",
                referenced_name=s["name"],
            )

    # [ext_resource] declarations
    ext_decls = [s for s in sections if s["name"] == "ext_resource"]
    for s in ext_decls:
        idx.ext_declared_count += 1
        line = s["line"]
        ext_id = attr_str(s["attrs"], "id")
        if ext_id is None:
            ext_id = f"@unnamed_ext_L{line}"
            idx.add_unresolved(
                "malformed_section", rel, line, idx.ev(rel, line),
                "ext_resource without id attribute; synthesized id",
            )
        typ = attr_str(s["attrs"], "type")
        if typ == "PackedScene":
            idx.packedscene_ext_resources += 1
        path_raw = attr_str(s["attrs"], "path")
        uid_raw = attr_str(s["attrs"], "uid")
        classification, normalized, exists_flag, resolved_by = classify_ext(
            idx, rel, line, path_raw, uid_raw)
        idx.ext_classified_count += 1
        prior = record["ext_map"].get(ext_id, [])
        is_dup = len(prior) >= 1
        node_id = f"ext_resource:{rel}#{ext_id}" + (f"#L{line}" if is_dup else "")
        if is_dup:
            idx.duplicate_counts["ext_resource_id"] += 1
            idx.add_unresolved(
                "duplicate_ext_resource_id", rel, line, idx.ev(rel, line),
                f"duplicate ext_resource id {ext_id!r}; first declaration kept as plain node id",
                referenced_name=ext_id,
            )
        metadata = {
            "ext_id": ext_id,
            "type": typ,
            "resource_path": path_raw,
            "uid": uid_raw,
            "normalized_rel_path": normalized,
            "exists": bool(exists_flag),
            "classification": classification,
            "resolved_by": resolved_by,
            "duplicate": bool(is_dup),
        }
        idx.add_node(node_id, ext_id, "ext_resource", "scene", rel, line, metadata)
        decl = {
            "ext_id": ext_id, "type": typ, "path_raw": path_raw, "uid": uid_raw,
            "normalized": normalized, "exists": bool(exists_flag),
            "classification": classification, "resolved_by": resolved_by,
            "line": line, "node_id": node_id, "section": s,
            "uid_only": path_raw is None and uid_raw is not None,
        }
        record["ext_map"].setdefault(ext_id, []).append(decl)
        s["owner_id"] = node_id
        s["owner_kind"] = "ext_resource"
        if classification == "missing" and path_raw is not None and path_raw.startswith("res://"):
            idx.add_unresolved(
                "missing_target", rel, line, idx.ev(rel, line),
                f"ext_resource target does not exist: {path_raw}",
                referenced_path=path_raw,
            )
        elif classification == "missing" and resolved_by == "uid":
            idx.add_unresolved(
                "missing_target", rel, line, idx.ev(rel, line),
                f"uid-resolved ext_resource target does not exist: {normalized}",
                referenced_path=f"res://{normalized}" if normalized else None,
                referenced_uid=uid_raw,
            )

    # Scene node itself (after ext counts known for load_steps_expected pre-check;
    # load_steps_expected finalized below once sub count known, metadata mutated then)
    load_steps_expected = 1 + len(ext_decls) + len([s for s in sections if s["name"] == "sub_resource"])
    scene_metadata = {
        "load_steps_declared": load_steps,
        "load_steps_expected": load_steps_expected,
        "format": fmt,
        "uid": gd_uid,
        "parse_status": parse_status,
        "load_steps_mismatch": bool(
            record["has_gd_scene"] and load_steps is not None and load_steps != load_steps_expected),
    }
    scene_line = gd_line if gd_line else (1 if lines else None)
    idx.add_node(f"scene:{rel}", Path(rel).name, "scene", "scene", rel,
                 scene_line, scene_metadata)
    if scene_metadata["load_steps_mismatch"]:
        idx.add_unresolved(
            "malformed_header", rel, gd_line, idx.ev(rel, gd_line),
            f"load_steps declared {load_steps} != expected {load_steps_expected} (1 + ext + sub)",
        )
        idx.malformed_counts["malformed_header"] += 1

    # [sub_resource] declarations
    sub_decls = [s for s in sections if s["name"] == "sub_resource"]
    for s in sub_decls:
        idx.sub_declared_count += 1
        line = s["line"]
        sub_id = attr_str(s["attrs"], "id")
        if sub_id is None:
            sub_id = f"@unnamed_sub_L{line}"
            idx.add_unresolved(
                "malformed_section", rel, line, idx.ev(rel, line),
                "sub_resource without id attribute; synthesized id",
            )
        typ = attr_str(s["attrs"], "type")
        prior = record["sub_map"].get(sub_id, [])
        is_dup = len(prior) >= 1
        node_id = f"sub_resource:{rel}#{sub_id}" + (f"#L{line}" if is_dup else "")
        if is_dup:
            idx.duplicate_counts["subresource_id"] += 1
            idx.add_unresolved(
                "duplicate_subresource_id", rel, line, idx.ev(rel, line),
                f"duplicate sub_resource id {sub_id!r}; first declaration kept as plain node id",
                referenced_name=sub_id,
            )
        idx.add_node(node_id, sub_id, "sub_resource", "scene", rel, line,
                     {"sub_id": sub_id, "type": typ, "duplicate": bool(is_dup)})
        decl = {"sub_id": sub_id, "type": typ, "line": line, "node_id": node_id, "section": s}
        record["sub_map"].setdefault(sub_id, []).append(decl)
        s["owner_id"] = node_id
        s["owner_kind"] = "sub_resource"

    # [node] declarations
    node_sections = [s for s in sections if s["name"] == "node"]
    for nidx, s in enumerate(node_sections):
        line = s["line"]
        name = attr_str(s["attrs"], "name")
        if name is None:
            name = f"@unnamed_L{line}"
            idx.add_unresolved(
                "malformed_section", rel, line, idx.ev(rel, line),
                "node without name attribute; synthesized name",
            )
        node_type = attr_str(s["attrs"], "type")
        parent_raw = attr_str(s["attrs"], "parent") if "parent" in s["attrs"] else None
        has_parent = "parent" in s["attrs"]
        instance_ext_id = attr_call_inner(s["attrs"], "instance") if "instance" in s["attrs"] else None
        has_instance = "instance" in s["attrs"]
        if has_instance:
            idx.instance_headers_searched += 1
        extra_attrs = {}
        for k, v in s["attrs"].items():
            if k in ("name", "type", "parent", "instance"):
                continue
            extra_attrs[k] = v["raw"]
        is_first_node = nidx == 0
        is_root_candidate = not has_parent
        is_root = bool(is_root_candidate and record["root_name"] is None)
        if is_root_candidate and record["root_name"] is not None:
            idx.duplicate_counts["root"] += 1
            idx.add_unresolved(
                "duplicate_root", rel, line, idx.ev(rel, line),
                "second root node (no parent attr); only first root gets has_root_node edge",
            )
        if is_root:
            record["root_name"] = name
        root_name = record["root_name"]
        if not has_parent:
            full_path = name
        elif parent_raw == ".":
            full_path = f"{root_name}/{name}" if root_name else name
        elif parent_raw is not None and parent_raw.startswith("/"):
            stripped = parent_raw.lstrip("/")
            full_path = f"{stripped}/{name}" if stripped else name
        elif parent_raw:
            full_path = f"{root_name}/{parent_raw}/{name}" if root_name else f"{parent_raw}/{name}"
        else:
            full_path = name
        count_full = record["node_full_counts"].get(full_path, 0)
        is_dup_path = count_full >= 1
        record["node_full_counts"][full_path] += 1
        node_id = f"scene_node:{rel}:{full_path}" + (f"#L{line}" if is_dup_path else "")
        if is_dup_path:
            idx.duplicate_counts["node_path"] += 1
            idx.add_unresolved(
                "duplicate_node_path", rel, line, idx.ev(rel, line),
                f"duplicate node full path {full_path!r}; first keeps plain node id",
                referenced_name=full_path,
            )
        metadata = {
            "node_name": name,
            "node_path": full_path,
            "parent_path": parent_raw,
            "node_type": node_type,
            "instance_ext_id": instance_ext_id,
            "is_root": bool(is_root),
            "node_path_refs": [],
            "header_attrs": extra_attrs,
        }
        if is_dup_path:
            metadata["duplicate"] = True
        idx.add_node(node_id, name, "scene_node", "scene", rel, line, metadata)
        rec = {
            "name": name, "full_path": full_path, "parent_raw": parent_raw,
            "has_parent": has_parent, "node_type": node_type,
            "instance_ext_id": instance_ext_id, "has_instance": has_instance,
            "line": line, "node_id": node_id, "is_root": bool(is_root),
            "is_first_node": bool(is_first_node), "section": s,
            "is_root_candidate": bool(is_root_candidate),
        }
        record["node_records"].append(rec)
        if full_path not in record["node_by_full_first"]:
            record["node_by_full_first"][full_path] = rec
        if is_first_node:
            record["first_node_id"] = node_id
        if is_root:
            record["root_node_id"] = node_id
        s["owner_id"] = node_id
        s["owner_kind"] = "scene_node"
        s["node_record"] = rec
    return record


def placeholder_scene_node(idx: SceneIndexer, rel: str, full_path: str, line: int) -> str:
    nid = f"scene_node:{rel}:{full_path}"
    if nid in idx.nodes:
        return nid
    name = full_path.split("/")[-1] if full_path else full_path
    idx.add_node(
        nid, name, "scene_node", "scene", rel, line,
        {
            "node_name": name,
            "node_path": full_path,
            "parent_path": None,
            "node_type": None,
            "instance_ext_id": None,
            "is_root": False,
            "node_path_refs": [],
            "placeholder": True,
            "missing": True,
        },
    )
    return nid


def placeholder_ext_node(idx: SceneIndexer, rel: str, ext_id: str) -> str:
    nid = f"ext_resource:{rel}#{ext_id}"
    if nid in idx.nodes:
        return nid
    idx.add_node(
        nid, ext_id, "ext_resource", "scene", rel, None,
        {
            "ext_id": ext_id, "type": None, "resource_path": None, "uid": None,
            "normalized_rel_path": None, "exists": False,
            "classification": "unresolved", "resolved_by": None,
            "missing": True, "placeholder": True,
        },
    )
    return nid


def placeholder_sub_node(idx: SceneIndexer, rel: str, sub_id: str, line) -> str:
    nid = f"sub_resource:{rel}#{sub_id}"
    if nid in idx.nodes:
        return nid
    idx.add_node(
        nid, sub_id, "sub_resource", "scene", rel, line,
        {"sub_id": sub_id, "type": None, "missing": True, "placeholder": True},
    )
    return nid


def resolve_endpoint_path(record: dict, raw):
    """Return full path for a connection from/to attr."""
    root_name = record["root_name"]
    if raw is None:
        return None
    if raw == "." or raw == "":
        return root_name
    if raw.startswith("/"):
        stripped = raw.lstrip("/")
        return stripped if stripped else root_name
    return f"{root_name}/{raw}" if root_name else raw


def process_file_phase_b(idx: SceneIndexer, record: dict) -> None:
    rel = record["rel"]
    scene_id = f"scene:{rel}"
    ext_map = record["ext_map"]
    sub_map = record["sub_map"]

    # declares edges
    for ext_id in sorted(ext_map.keys()):
        for decl in ext_map[ext_id]:
            idx.add_edge(scene_id, decl["node_id"], "declares_ext_resource", "EXTRACTED",
                         rel, decl["line"], idx.ev(rel, decl["line"]))
    for sub_id in sorted(sub_map.keys()):
        for decl in sub_map[sub_id]:
            idx.add_edge(scene_id, decl["node_id"], "declares_sub_resource", "EXTRACTED",
                         rel, decl["line"], idx.ev(rel, decl["line"]))
    if record["root_node_id"]:
        root_rec = next(r for r in record["node_records"] if r["node_id"] == record["root_node_id"])
        idx.add_edge(scene_id, root_rec["node_id"], "has_root_node", "EXTRACTED",
                     rel, root_rec["line"], idx.ev(rel, root_rec["line"]))

    # parent_child edges
    root_name = record["root_name"]
    for rec in record["node_records"]:
        if not rec["has_parent"]:
            continue
        parent_raw = rec["parent_raw"]
        if parent_raw == ".":
            parent_full = root_name
        elif parent_raw is not None and parent_raw.startswith("/"):
            parent_full = parent_raw.lstrip("/") or root_name
        elif parent_raw:
            parent_full = f"{root_name}/{parent_raw}" if root_name else parent_raw
        else:
            parent_full = root_name
        if parent_full is None:
            continue
        parent_count = record["node_full_counts"].get(parent_full, 0)
        if parent_count == 1 and parent_full in record["node_by_full_first"]:
            prec = record["node_by_full_first"][parent_full]
            idx.add_edge(prec["node_id"], rec["node_id"], "parent_child", "EXTRACTED",
                         rel, rec["line"], idx.ev(rel, rec["line"]))
        elif parent_count > 1:
            prec = record["node_by_full_first"][parent_full]
            idx.add_edge(prec["node_id"], rec["node_id"], "parent_child", "AMBIGUOUS",
                         rel, rec["line"], idx.ev(rel, rec["line"]),
                         reason=f"parent path {parent_full!r} is duplicated ({parent_count} declarations)")
            idx.add_unresolved(
                "ambiguous_reference", rel, rec["line"], idx.ev(rel, rec["line"]),
                f"parent path {parent_full!r} is duplicated; parent_child is AMBIGUOUS",
                referenced_name=parent_full,
            )
        else:
            pid = placeholder_scene_node(idx, rel, parent_full, rec["line"])
            idx.add_edge(pid, rec["node_id"], "parent_child", "AMBIGUOUS",
                         rel, rec["line"], idx.ev(rel, rec["line"]),
                         reason=f"parent path {parent_full!r} not declared in scene")
            idx.add_unresolved(
                "missing_target", rel, rec["line"], idx.ev(rel, rec["line"]),
                f"parent node path not declared: {parent_full!r}",
                referenced_name=parent_full,
            )

    # instance= headers (audit + semantic)
    for rec in record["node_records"]:
        if not rec["has_instance"]:
            continue
        ext_id = rec["instance_ext_id"]
        line = rec["line"]
        evidence = idx.ev(rel, line)
        if ext_id is None:
            idx.add_unresolved(
                "malformed_section", rel, line, evidence,
                "node instance= is not an ExtResource call",
            )
            continue
        decls = ext_map.get(ext_id, [])
        audit_conf = "EXTRACTED" if len(decls) == 1 else "AMBIGUOUS"
        if len(decls) == 1:
            audit_target = decls[0]["node_id"]
        elif len(decls) > 1:
            audit_target = decls[0]["node_id"]
        else:
            audit_target = placeholder_ext_node(idx, rel, ext_id)
            idx.add_unresolved(
                "missing_target", rel, line, evidence,
                f"instance= ExtResource {ext_id!r} is not declared in this scene",
                referenced_name=ext_id,
            )
        idx.add_edge(rec["node_id"], audit_target, "references_ext_resource", audit_conf,
                     rel, line, evidence,
                     reason="node instance= header" if audit_conf == "AMBIGUOUS" else None)
        if len(decls) != 1:
            if len(decls) > 1:
                idx.add_unresolved(
                    "ambiguous_reference", rel, line, evidence,
                    f"instance= ExtResource {ext_id!r} is duplicated; no semantic scene edge",
                    referenced_name=ext_id,
                )
            continue
        decl = decls[0]
        normalized = decl["normalized"]
        is_scene_like = decl["type"] == "PackedScene" or (
            normalized is not None and normalized.lower().endswith((".tscn", ".scn")))
        if not is_scene_like or normalized is None or decl["classification"] in ("unresolved", "external"):
            idx.add_unresolved(
                "malformed_section", rel, line, evidence,
                f"instance= target is not a PackedScene/.tscn reference (type={decl['type']!r}, normalized={normalized!r}); no semantic edge",
                referenced_name=ext_id,
            )
            continue
        target_id = idx.scene_target_node(normalized)
        idx._touch_reference(target_id, rel, line)
        conf = "INFERRED" if decl["uid_only"] else "EXTRACTED"
        reason = "uid-only resolution" if decl["uid_only"] else None
        if rec["is_first_node"] and not rec["has_parent"]:
            idx.add_edge(scene_id, target_id, "inherits", conf, rel, line, evidence, reason=reason)
        else:
            idx.add_edge(rec["node_id"], target_id, "instance_of", conf, rel, line, evidence, reason=reason)

    # body properties for node/sub/ext sections
    for s in record["sections"]:
        if s["name"] not in ("node", "sub_resource", "ext_resource"):
            continue
        owner_id = s.get("owner_id")
        if owner_id is None:
            continue
        owner_node = idx.nodes.get(owner_id)
        body = s["body"]
        i = 0
        while i < len(body):
            first_line, raw_line = body[i]
            m = re.match(r"\s*([\w/]+)\s*=\s*(.*)$", raw_line)
            if not m:
                # stray body line (not key = value): record conservatively
                if idx.ev(rel, first_line):
                    idx.add_unresolved(
                        "malformed_section", rel, first_line, idx.ev(rel, first_line),
                        "body line is not a key = value property; skipped",
                    )
                    idx.malformed_counts["malformed_section"] += 1
                i += 1
                continue
            prop_key = m.group(1)
            value = m.group(2)
            consumed = 1
            while value_unbalanced(value) and i + consumed < len(body) and consumed < 12:
                value += "\n" + body[i + consumed][1]
                consumed += 1
            i += consumed
            tokens, literals = scan_value_tokens(value)
            for lit in literals:
                if "res://" in lit:
                    idx.property_string_res_mentions += 1
            evidence = idx.ev(rel, first_line)
            for tok in tokens:
                kind = tok["kind"]
                arg = tok["arg"]
                if kind == "NodePath":
                    idx.node_path_properties += 1
                    if owner_node is not None and owner_node["metadata"].get("node_path_refs") is not None:
                        owner_node["metadata"]["node_path_refs"].append(
                            {"property": prop_key, "value": arg, "line": first_line})
                    continue
                if kind == "ExtResource":
                    if arg is None:
                        idx.add_unresolved(
                            "malformed_section", rel, first_line, evidence,
                            "ExtResource token without a string argument",
                        )
                        continue
                    decls = ext_map.get(arg, [])
                    if len(decls) == 1:
                        audit_target = decls[0]["node_id"]
                        audit_conf = "EXTRACTED"
                    elif len(decls) > 1:
                        audit_target = decls[0]["node_id"]
                        audit_conf = "AMBIGUOUS"
                        idx.add_unresolved(
                            "ambiguous_reference", rel, first_line, evidence,
                            f"ExtResource {arg!r} is duplicated; references are AMBIGUOUS",
                            referenced_name=arg,
                        )
                    else:
                        audit_target = placeholder_ext_node(idx, rel, arg)
                        audit_conf = "AMBIGUOUS"
                        idx.add_unresolved(
                            "missing_target", rel, first_line, evidence,
                            f"ExtResource {arg!r} is not declared in this scene",
                            referenced_name=arg,
                        )
                    idx.add_edge(owner_id, audit_target, "references_ext_resource", audit_conf,
                                 rel, first_line, evidence)
                    if len(decls) != 1:
                        continue
                    decl = decls[0]
                    normalized = decl["normalized"]
                    if normalized is None or decl["classification"] in ("unresolved", "external"):
                        continue
                    target_rel = normalized
                    target_id = idx.semantic_target_node(target_rel)
                    idx._touch_reference(target_id, rel, first_line)
                    conf = "INFERRED" if decl["uid_only"] else "EXTRACTED"
                    base_reason = "uid-only resolution" if decl["uid_only"] else None
                    if prop_key == "script" and target_rel.lower().endswith(".gd"):
                        idx.add_edge(owner_id, target_id, "attaches_script", conf,
                                     rel, first_line, evidence, reason=base_reason)
                    elif prop_key == "script":
                        r = "script property points to a non-.gd resource; emitted as references_resource"
                        if base_reason:
                            r = base_reason + "; " + r
                        idx.add_edge(owner_id, target_id, "references_resource", conf,
                                     rel, first_line, evidence, reason=r)
                    else:
                        idx.add_edge(owner_id, target_id, "references_resource", conf,
                                     rel, first_line, evidence, reason=base_reason)
                elif kind == "SubResource":
                    if arg is None:
                        idx.add_unresolved(
                            "malformed_section", rel, first_line, evidence,
                            "SubResource token without a string argument",
                        )
                        continue
                    decls = sub_map.get(arg, [])
                    if len(decls) == 1:
                        idx.add_edge(owner_id, decls[0]["node_id"], "references_subresource",
                                     "EXTRACTED", rel, first_line, evidence)
                    elif len(decls) > 1:
                        idx.add_edge(owner_id, decls[0]["node_id"], "references_subresource",
                                     "AMBIGUOUS", rel, first_line, evidence,
                                     reason=f"SubResource {arg!r} is duplicated; first declaration used")
                        idx.add_unresolved(
                            "ambiguous_reference", rel, first_line, evidence,
                            f"SubResource {arg!r} is duplicated; reference is AMBIGUOUS",
                            referenced_name=arg,
                        )
                    else:
                        pid = placeholder_sub_node(idx, rel, arg, first_line)
                        idx.add_edge(owner_id, pid, "references_subresource", "AMBIGUOUS",
                                     rel, first_line, evidence,
                                     reason=f"SubResource {arg!r} is not declared in this scene")
                        idx.add_unresolved(
                            "missing_target", rel, first_line, evidence,
                            f"SubResource {arg!r} is not declared in this scene",
                            referenced_name=arg,
                        )

    # [connection] sections
    for s in record["sections"]:
        if s["name"] != "connection":
            continue
        idx.connections_found += 1
        line = s["line"]
        evidence = idx.ev(rel, line)
        signal = attr_str(s["attrs"], "signal")
        from_raw = attr_str(s["attrs"], "from")
        to_raw = attr_str(s["attrs"], "to")
        method = attr_str(s["attrs"], "method")
        flags = attr_int(s["attrs"], "flags")
        binds_raw = s["attrs"].get("binds", {}).get("raw") if "binds" in s["attrs"] else None
        if signal is None or from_raw is None or to_raw is None or method is None:
            idx.add_unresolved(
                "malformed_section", rel, line, evidence,
                "connection section missing signal/from/to/method attribute; no edge emitted",
            )
            continue
        endpoints = []
        ambiguous = False
        for raw_ep in (from_raw, to_raw):
            full = resolve_endpoint_path(record, raw_ep)
            count_full = record["node_full_counts"].get(full, 0) if full else 0
            if full is not None and count_full == 1:
                endpoints.append(record["node_by_full_first"][full]["node_id"])
            elif full is not None and count_full > 1:
                ambiguous = True
                endpoints.append(record["node_by_full_first"][full]["node_id"])
                idx.add_unresolved(
                    "ambiguous_reference", rel, line, evidence,
                    f"connection endpoint path {full!r} is duplicated; connects_signal is AMBIGUOUS",
                    referenced_name=raw_ep,
                )
            else:
                ambiguous = True
                pid = placeholder_scene_node(idx, rel, full or raw_ep, line)
                endpoints.append(pid)
                idx.add_unresolved(
                    "missing_target", rel, line, evidence,
                    f"connection endpoint path {raw_ep!r} resolves to undeclared node path {full!r}",
                    referenced_name=raw_ep,
                )
        conf = "AMBIGUOUS" if ambiguous else "EXTRACTED"
        reason = f"signal={signal} method={method} flags={flags} binds={binds_raw} method_unverified"
        idx.add_edge(endpoints[0], endpoints[1], "connects_signal", conf,
                     rel, line, evidence, reason=reason)


def build_graph(root: Path) -> dict:
    root = Path(root).resolve()
    idx = SceneIndexer(root, set(), {})
    idx.uid_map = build_uid_map(root)  # type: ignore[attr-defined]

    # Stage 2 cross-link (read once, read-only)
    stage2_path_rel = "godot-graph/graph.json"
    stage2_ids: set = set()
    stage2_per_source: dict = {}
    stage2_sha = None
    stage2_version = None
    stage2_error = None
    sp = root / stage2_path_rel
    if sp.is_file():
        try:
            stage2_bytes = sp.read_bytes()
            stage2_sha = sha256_bytes(stage2_bytes)
            s2 = json.loads(stage2_bytes.decode("utf-8"))
            stage2_version = (s2.get("metadata") or {}).get("analyzer_version")
            stage2_per_source = (s2.get("metadata") or {}).get("per_source_sha256") or {}
            for n in s2.get("nodes", []):
                nid = n.get("id")
                if isinstance(nid, str) and nid.startswith("script:"):
                    stage2_ids.add(nid)
        except Exception as exc:  # read-only cross-link must never abort the build
            stage2_error = f"{type(exc).__name__}: {exc}"
            stage2_ids = set()
            stage2_per_source = {}
    else:
        stage2_error = "godot-graph/graph.json not found"
    idx.stage2_ids = stage2_ids
    idx.stage2_per_source = stage2_per_source

    # Discovery
    def rel_of(p: Path) -> str:
        return p.relative_to(root).as_posix()

    def skip_reason(p: Path):
        parts = p.relative_to(root).parts
        for part in parts[:-1]:
            if part in SKIP_DIRS:
                return f"skip_dir:{part}"
        return None

    tscn_files = sorted(root.rglob("*.tscn"), key=rel_of)
    scn_files = sorted(root.rglob("*.scn"), key=rel_of)
    tscn_total = len(tscn_files)
    scn_total = len(scn_files)
    excluded_files: list[dict] = []
    tscn_skip = 0
    scn_skip = 0
    scn_in_scope_excluded = 0
    tscn_in_scope_files: list[Path] = []

    for p in scn_files:
        rel = rel_of(p)
        sr = skip_reason(p)
        if sr is not None:
            scn_skip += 1
            excluded_files.append({"source_file": rel, "reason": sr})
        else:
            scn_in_scope_excluded += 1
            excluded_files.append({"source_file": rel, "reason": "unsupported_binary_scn"})
            idx.add_node(
                f"scene:{rel}", Path(rel).name, "scene", "scene", rel, None,
                {"parse_status": "unsupported_binary_scn", "reason": "unsupported_binary_scn",
                 "load_steps_declared": None, "format": None, "uid": None},
            )

    in_scope_tscn = 0
    texts: dict[str, str] = {}
    hashes: dict[str, str] = {}
    unreadable_count = 0
    binary_count = 0
    for p in tscn_files:
        rel = rel_of(p)
        sr = skip_reason(p)
        if sr is not None:
            tscn_skip += 1
            excluded_files.append({"source_file": rel, "reason": sr})
            continue
        in_scope_tscn += 1
        tscn_in_scope_files.append(p)
        try:
            data = p.read_bytes()
        except OSError:
            unreadable_count += 1
            excluded_files.append({"source_file": rel, "reason": "unreadable"})
            idx.add_unresolved(
                "unreadable_file", rel, None, "",
                "scene file could not be read as bytes",
            )
            idx.add_node(
                f"scene:{rel}", Path(rel).name, "scene", "scene", rel, None,
                {"parse_status": "unreadable_file", "reason": "unreadable_file",
                 "load_steps_declared": None, "format": None, "uid": None},
            )
            continue
        sha = sha256_bytes(data)
        try:
            text = data.decode("utf-8")
        except UnicodeDecodeError:
            binary_count += 1
            excluded_files.append({"source_file": rel, "reason": "unsupported_binary_content"})
            idx.add_unresolved(
                "unsupported_binary_scn", rel, None, "",
                "scene file is not valid UTF-8 text; treated as unsupported binary content",
            )
            idx.add_node(
                f"scene:{rel}", Path(rel).name, "scene", "scene", rel, None,
                {"parse_status": "unsupported_binary_scn", "reason": "unsupported_binary_content",
                 "load_steps_declared": None, "format": None, "uid": None},
            )
            continue
        texts[rel] = text
        hashes[rel] = sha

    # Phase A: parse every decoded in-scope .tscn
    idx.texts = texts
    records: dict[str, dict] = {}
    for rel in sorted(texts):
        records[rel] = parse_scene_file(idx, rel, texts[rel])

    analyzed_rels = sorted(r for r, rec in records.items() if rec["analyzed"])
    no_header_rels = sorted(r for r, rec in records.items() if not rec["analyzed"])
    for rel in no_header_rels:
        excluded_files.append({"source_file": rel, "reason": "malformed_header"})
    per_source = {rel: hashes[rel] for rel in analyzed_rels}

    # Phase B: relationships
    for rel in sorted(records):
        process_file_phase_b(idx, records[rel])

    # Stage 2 cross-link aggregates (distinct semantic script targets)
    script_targets = sorted({
        e["target"] for e in idx.edges
        if e["target"].startswith("script:")
        and e["relation"] in ("attaches_script", "references_resource")
    })
    script_matched = [t for t in script_targets if t in stage2_ids]
    script_not_in = [t for t in script_targets if t not in stage2_ids]
    stage2_crosslink = {
        "graph_path": stage2_path_rel,
        "stage2_sha256": stage2_sha,
        "stage2_analyzer_version": stage2_version,
        "script_nodes_found": len(stage2_ids),
        "script_nodes_reused": len(script_matched),
        "script_targets_not_in_stage2": script_not_in,
        "error": stage2_error,
    }

    # Source drift recheck (re-read analyzed bytes only)
    mismatches: list[str] = []
    for rel in analyzed_rels:
        try:
            now_sha = sha256_bytes((root / rel).read_bytes())
        except OSError:
            now_sha = None
        if now_sha != per_source.get(rel):
            mismatches.append(rel)
            idx.add_unresolved(
                "source_drift", rel, None, "",
                "source file bytes changed during analysis (hash drift)",
                referenced_path=rel,
            )

    # Protected baseline hashes (read-only)
    protected: dict[str, object] = {}
    for rel in PROTECTED_FILES:
        p = root / rel
        if p.is_file():
            try:
                protected[rel] = sha256_bytes(p.read_bytes())
            except OSError:
                protected[rel] = None
        else:
            protected[rel] = None

    # Deterministic ordering
    def loc_num(loc):
        if not loc:
            return 0
        try:
            return int(str(loc)[1:])
        except ValueError:
            return 0

    nodes = sorted(idx.nodes.values(), key=lambda n: n["id"])
    edges = sorted(
        idx.edges,
        key=lambda e: (e["source"], e["target"], e["relation"], e["source_file"] or "",
                       loc_num(e["source_location"]), e["evidence"]),
    )
    unresolved = sorted(
        idx.unresolved,
        key=lambda u: (u["source_file"] or "", loc_num(u["source_location"]),
                       u["kind"], u["evidence"]),
    )

    # Validation (computed during build; report only prints it)
    node_ids = [n["id"] for n in nodes]
    unique_ids = len(set(node_ids)) == len(node_ids)
    node_id_set = set(node_ids)
    dangling = sum(1 for e in edges if e["source"] not in node_id_set or e["target"] not in node_id_set)
    evidence_violations = 0
    for e in edges:
        ln = loc_num(e["source_location"])
        ls = idx.lines.get(e["source_file"]) if e["source_file"] else None
        if ls is None or not (1 <= ln <= len(ls)):
            evidence_violations += 1
            continue
        collapsed = " ".join(ls[ln - 1].split())
        if e["evidence"] not in collapsed:
            evidence_violations += 1
    tscn_excluded_total = tscn_total - len(analyzed_rels)
    scn_excluded_total = scn_total
    classification_counts = Counter(
        n["metadata"].get("classification")
        for n in nodes
        if n["kind"] == "ext_resource" and not n["metadata"].get("placeholder")
    )
    validation = {
        "unique_node_ids": bool(unique_ids),
        "duplicate_node_id_count": len(node_ids) - len(set(node_ids)),
        "dangling_edges": dangling,
        "evidence_violations": evidence_violations,
        "hash_drift_mismatches": len(mismatches),
        "ext_declared_count": idx.ext_declared_count,
        "ext_classified_count": idx.ext_classified_count,
        "ext_classification_closure": bool(idx.ext_declared_count == idx.ext_classified_count == sum(classification_counts.values())),
        "tscn_reconciliation_ok": bool(tscn_total == len(analyzed_rels) + tscn_excluded_total),
        "scn_reconciliation_ok": bool(scn_total == scn_in_scope_excluded + scn_skip),
    }

    # Statistics
    by_dir = Counter(directory_key(r) for r in analyzed_rels)
    scenes_by_directory = {k: int(by_dir.get(k, 0)) for k in DIRECTORY_KEYS}
    attach_edges = [e for e in edges if e["relation"] == "attaches_script"]
    attach_matched_edges = sum(1 for e in attach_edges if e["target"] in stage2_ids)
    attach_missing_edges = 0
    for e in attach_edges:
        tnode = idx.nodes.get(e["target"])
        if tnode is not None and not tnode["metadata"].get("exists"):
            attach_missing_edges += 1
    attach_distinct = sorted({e["target"] for e in attach_edges})
    attach_distinct_missing = sorted({
        e["target"] for e in attach_edges
        if (idx.nodes.get(e["target"]) or {}).get("metadata", {}).get("exists") is False
    })
    real_scene_nodes = [n for n in nodes if n["kind"] == "scene_node" and not n["metadata"].get("placeholder")]
    placeholder_scene_nodes = [n for n in nodes if n["kind"] == "scene_node" and n["metadata"].get("placeholder")]
    max_depth = 0
    depth_counter = Counter()
    for n in real_scene_nodes:
        pth = n["metadata"].get("node_path") or ""
        d = len([seg for seg in pth.split("/") if seg]) if pth else 0
        depth_counter[d] += 1
        max_depth = max(max_depth, d)
    excluded_files_sorted = sorted(excluded_files, key=lambda x: (x["source_file"], x["reason"]))
    discovered = {
        "tscn_total": tscn_total,
        "scn_total": scn_total,
        "tscn_in_scope": in_scope_tscn,
        "scn_in_scope": scn_in_scope_excluded,
        "tscn_skip_dir_excluded": tscn_skip,
        "scn_skip_dir_excluded": scn_skip,
        "scn_in_scope_binary_excluded": scn_in_scope_excluded,
        "tscn_analyzed": len(analyzed_rels),
        "tscn_excluded_total": tscn_excluded_total,
        "scn_excluded_total": scn_excluded_total,
        "tscn_unreadable_excluded": unreadable_count,
        "tscn_binary_excluded": binary_count,
        "tscn_malformed_header_no_gd_scene_excluded": len(no_header_rels),
    }
    statistics = {
        "nodes_by_kind": dict(sorted(Counter(n["kind"] for n in nodes).items())),
        "edges_by_relation": dict(sorted(Counter(e["relation"] for e in edges).items())),
        "confidence_counts": dict(sorted(Counter(e["confidence"] for e in edges).items())),
        "unresolved_by_kind": dict(sorted(Counter(u["kind"] for u in unresolved).items())),
        "discovered_files": {"tscn": tscn_total, "scn": scn_total},
        "analyzed_files": len(analyzed_rels),
        "excluded_files": excluded_files_sorted,
        "scenes_by_category": dict(scenes_by_directory),
        "scenes_by_directory": dict(scenes_by_directory),
        "connections_found": idx.connections_found,
        "node_path_properties": idx.node_path_properties,
        "ext_resource_classification_counts": dict(sorted(classification_counts.items(), key=lambda kv: str(kv[0]))),
        "instance_headers_searched": idx.instance_headers_searched,
        "packedscene_ext_resources": idx.packedscene_ext_resources,
        "inherits_edges": sum(1 for e in edges if e["relation"] == "inherits"),
        "instance_of_edges": sum(1 for e in edges if e["relation"] == "instance_of"),
        "script_attachments": {
            "matched_stage2": attach_matched_edges,
            "not_in_stage2": len(attach_edges) - attach_matched_edges,
            "missing_target": attach_missing_edges,
            "edges_total": len(attach_edges),
            "distinct_targets": len(attach_distinct),
            "distinct_matched_stage2": sum(1 for t in attach_distinct if t in stage2_ids),
            "distinct_not_in_stage2": sum(1 for t in attach_distinct if t not in stage2_ids),
            "distinct_missing_targets": len(attach_distinct_missing),
        },
        "duplicate_counts": dict(sorted(idx.duplicate_counts.items())),
        "ext_resources_total": idx.ext_declared_count,
        "sub_resources_total": idx.sub_declared_count,
        "scene_nodes_total": len(real_scene_nodes),
        "placeholder_scene_nodes": len(placeholder_scene_nodes),
        "roots": sum(1 for n in real_scene_nodes if n["metadata"].get("is_root")),
        "max_depth": max_depth,
        "depth_counts": {str(k): int(depth_counter.get(k, 0)) for k in sorted(depth_counter)},
        "property_string_res_mentions": idx.property_string_res_mentions,
        "string_res_mentions_in_properties": idx.property_string_res_mentions,
    }

    metadata = {
        "analyzer": "godot_scene_architecture_graph",
        "analyzer_version": ANALYZER_VERSION,
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "project_root_identifier": root.name,
        "git_head": git_value(root, ["rev-parse", "HEAD"]) or "unknown",
        "git_branch": git_value(root, ["branch", "--show-current"]) or "unknown",
        "python_version": sys.version.split()[0],
        "per_source_sha256": {rel: per_source[rel] for rel in analyzed_rels},
        "source_file_count": len(analyzed_rels),
        "discovered": discovered,
        "skip_dirs": sorted(SKIP_DIRS),
        "stage2_crosslink": stage2_crosslink,
        "source_drift_check": {"files_checked": len(analyzed_rels), "mismatches": mismatches},
        "protected_baseline_at_generation": protected,
        "validation": validation,
        "scope": "Stage 3: static text parsing of .tscn scene files only; scenes are not loaded "
                 "and no runtime wiring is represented. Binary .scn files are inventoried, not parsed. "
                 "NodePath properties are recorded in metadata, never edged. Plain string property "
                 "values are never resource edges. Stage 2 graph.json is cross-linked read-only and "
                 "not merged. This is an initial static index, not a runtime graph.",
    }
    return {
        "metadata": metadata,
        "nodes": nodes,
        "edges": edges,
        "unresolved": unresolved,
        "statistics": statistics,
    }


def md_table(headers, rows):
    out = ["| " + " | ".join(str(h) for h in headers) + " |", "|" + "---|" * len(headers)]
    for r in rows:
        out.append("| " + " | ".join(str(c).replace("|", "\\|").replace("\n", " ") for c in r) + " |")
    return "\n".join(out)


def build_report(graph: dict) -> str:
    md = graph["metadata"]
    st = graph["statistics"]
    nodes, edges, unresolved = graph["nodes"], graph["edges"], graph["unresolved"]
    by_kind = Counter(n["kind"] for n in nodes)
    by_rel = Counter(e["relation"] for e in edges)
    by_conf = Counter(e["confidence"] for e in edges)
    by_unres = Counter(u["kind"] for u in unresolved)
    node_by_id = {n["id"]: n for n in nodes}
    discovered = md.get("discovered", {})
    validation = md.get("validation", {})
    s2x = md.get("stage2_crosslink", {})
    drift = md.get("source_drift_check", {})
    analyzed_count = st.get("analyzed_files", md.get("source_file_count", 0))
    tscn_total = discovered.get("tscn_total", st.get("discovered_files", {}).get("tscn", 0))
    scn_total = discovered.get("scn_total", st.get("discovered_files", {}).get("scn", 0))
    tscn_excl = discovered.get("tscn_excluded_total", tscn_total - analyzed_count)
    scn_excl = discovered.get("scn_excluded_total", scn_total)
    excluded_files = st.get("excluded_files", [])

    def loc_num(loc):
        if not loc:
            return 0
        try:
            return int(str(loc)[1:])
        except ValueError:
            return 0

    L: list[str] = []
    L.append("# Word Quest — Godot Scene Architecture Graph (Stage 3 initial static index)")
    L.append("")
    L.append("> Initial static index, **not** a runtime graph. Scenes are parsed as text only; "
             "they are not loaded by Godot and no runtime wiring is represented.")
    L.append("")
    L.append(f"Generated: {md.get('generated_at')} · Analyzer: `godot_scene_architecture_graph` "
             f"v{md.get('analyzer_version')} · Git HEAD: `{md.get('git_head')}` · "
             f"Branch: `{md.get('git_branch')}` · Python: {md.get('python_version')}")
    L.append("")

    # 1
    L.append("## 1. Executive summary")
    L.append("")
    L.append(f"- Analyzed `.tscn` scenes: **{analyzed_count}** of {tscn_total} discovered `.tscn` "
             f"({tscn_excl} excluded); {scn_total} `.scn` files discovered and **{scn_excl} excluded** "
             "(binary `.scn` inventoried, not parsed).")
    L.append(f"- Nodes: **{len(nodes)}** · Edges: **{len(edges)}** · Unresolved: **{len(unresolved)}**.")
    L.append(f"- Confidence: EXTRACTED **{by_conf.get('EXTRACTED', 0)}**, "
             f"INFERRED **{by_conf.get('INFERRED', 0)}**, AMBIGUOUS **{by_conf.get('AMBIGUOUS', 0)}**.")
    L.append(f"- Scene nodes (declared): **{st.get('scene_nodes_total', 0)}**; roots: "
             f"**{st.get('roots', 0)}**; `attaches_script` edges: **{by_rel.get('attaches_script', 0)}**; "
             f"`connects_signal` edges: **{by_rel.get('connects_signal', 0)}** "
             f"(connections found: **{st.get('connections_found', 0)}**).")
    L.append(f"- Inheritance/instancing searched: `instance=` headers **{st.get('instance_headers_searched', 0)}**, "
             f"PackedScene ext_resources **{st.get('packedscene_ext_resources', 0)}**, "
             f"`inherits` edges **{by_rel.get('inherits', 0)}**, `instance_of` edges "
             f"**{by_rel.get('instance_of', 0)}**.")
    L.append("- Stage 2 (`godot-graph/graph.json`) is **cross-linked read-only, not merged**: semantic "
             "`script:<rel>` target nodes reuse the Stage 2 id space and record `stage2_present`, but "
             "no Stage 2 node or edge is copied into this graph.")
    L.append("- This is an initial static index, not a runtime graph: runtime script-loaded scenes, "
             "`load()`/`preload()` instancing, and computed `get_node()` wiring are out of scope (§11, §16).")
    L.append("")

    # 2
    L.append("## 2. Analyzer design")
    L.append("")
    L.append("- Standalone stdlib-only static text parser (`scripts/tools/godot_scene_architecture_graph.py`); "
             "it does not import the Stage 2 analyzer and never launches Godot.")
    L.append("- Discovery uses `Path.rglob` for `*.tscn`/`*.scn` plus in-scope `*.uid` sidecars, so directories "
             "such as `build/` (ignored by some glob tools via `.gdignore`) are still found. A file is "
             "skip-excluded when any directory path part is in `skip_dirs` "
             f"({', '.join(md.get('skip_dirs', []))}); basenames such as `tools`/`tests`/`build` are never matched.")
    L.append("- Parser: section-structured and quote-aware. Header attrs are order-insensitive; duplicate attrs "
             "keep the first value and raise a `malformed_section` unresolved. Whole-line `;` comments and blank "
             "lines are skipped (inline `;` inside quotes is never stripped). Body `key = value` properties "
             "support values spanning lines while brackets/parens are unbalanced outside strings (cap 12 lines), "
             "and the evidence cites the first line. Unknown sections raise one `unsupported_section` unresolved "
             "each and are skipped. A malformed header raises `malformed_header` and parsing recovers at the next header.")
    L.append("- Confidence ladder: EXTRACTED = literal `res://` structure with exactly one declaration; "
             "INFERRED = uid-only resolution via a `.uid` sidecar; AMBIGUOUS = undefined, duplicated, or "
             "otherwise unresolvable reference (audit edge only, no semantic promotion). A literal reference "
             "to a missing file keeps its EXTRACTED semantic edge (the reference is literal; absence is a "
             "filesystem fact) with `exists=false` on the target plus a `missing_target` unresolved.")
    L.append("- Two edge layers: audit edges (`references_ext_resource`, one per `ExtResource(...)` usage "
             "including `instance=` headers) record every usage; semantic edges (`attaches_script`, "
             "`references_resource`, `inherits`, `instance_of`, `references_subresource`, `connects_signal`, "
             "`parent_child`) promote only uniquely resolved references. Sub-resource usages emit exactly one "
             "`references_subresource` edge (audit and semantic in one) to avoid double counting.")
    L.append("- Plain string property values are never resource edges, even if their text looks like `res://...`; "
             "only structural `ExtResource(...)`/`SubResource(...)`/`instance=`/header forms create edges. "
             "`NodePath(...)` properties are recorded in owner metadata (`node_path_refs`) and counted, never edged.")
    L.append("- Determinism: sorted file walk (posix rel paths), nodes sorted by id, edges sorted by "
             "(source, target, relation, source_file, line, evidence), unresolved sorted by "
             "(source_file, line, kind, evidence); one serialization (`json.dumps(..., indent=2, "
             "ensure_ascii=False) + trailing newline`). The only volatile fields are `metadata.generated_at` "
             "and this report's `Generated:` line.")
    L.append("- Output guard: `main()` refuses (exit 2, before any write) an out-dir that resolves to the "
             "project root or inside `godot-graph/` or `graphify-out/`. It writes only `scene_graph.json` and `REPORT.md`.")
    L.append("- Limitations preview: binary `.scn` not parsed; signal methods not verified; runtime/dynamic "
             "scene loading out of scope; uid-only ext_resources have no population cases (§11, §16).")
    L.append("")

    # 3
    L.append("## 3. Files analyzed and excluded")
    L.append("")
    L.append(f"- `.tscn` reconciliation: **{tscn_total} = {analyzed_count} + {tscn_excl}** "
             f"(discovered = analyzed + excluded).")
    L.append(f"- `.scn` reconciliation: **{scn_total} = {discovered.get('scn_in_scope_binary_excluded', 0)} + "
             f"{discovered.get('scn_skip_dir_excluded', 0)}** (discovered = in-scope binary-excluded + skip-dir-excluded).")
    L.append(f"- In-scope `.tscn`: **{discovered.get('tscn_in_scope', 0)}**; skip-dir `.tscn`: "
             f"**{discovered.get('tscn_skip_dir_excluded', 0)}**; in-scope `.scn` binary-excluded: "
             f"**{discovered.get('scn_in_scope_binary_excluded', 0)}**; skip-dir `.scn`: "
             f"**{discovered.get('scn_skip_dir_excluded', 0)}**.")
    L.append(f"- In-scope `.tscn` exclusions by cause: unreadable **{discovered.get('tscn_unreadable_excluded', 0)}**, "
             f"binary-content **{discovered.get('tscn_binary_excluded', 0)}**, "
             f"missing-`[gd_scene]` (excluded from the analyzed count only when no header exists at all; "
             f"a wrong `format` alone keeps the file analyzed with `parse_status=malformed_header`) "
             f"**{discovered.get('tscn_malformed_header_no_gd_scene_excluded', 0)}**.")
    L.append("")
    L.append(md_table(["Directory (analyzed scenes)", "Count"],
                      [[k, st.get("scenes_by_directory", {}).get(k, 0)] for k in DIRECTORY_KEYS]))
    L.append("")
    L.append(f"- Excluded files are itemized in full in `scene_graph.json` `statistics.excluded_files` "
             f"(**{len(excluded_files)}** entries, including every skip-dir `.scn`). Exclusions by reason:")
    L.append("")
    L.append(md_table(["Exclusion reason", "Count"],
                      [[k, v] for k, v in sorted(Counter(e["reason"] for e in excluded_files).items())] or [["(none)", 0]]))
    L.append("")

    # 4
    L.append("## 4. Scene inventory")
    L.append("")
    L.append(md_table(["Scenes by directory/category", "Count"],
                      [[k, st.get("scenes_by_directory", {}).get(k, 0)] for k in DIRECTORY_KEYS]))
    L.append("")
    gameplay_total = st.get("scenes_by_directory", {}).get("scenes/gameplay", 0)
    gameplay_player = sum(1 for n in nodes if n["kind"] == "scene" and n["source_file"] and n["source_file"].startswith("scenes/gameplay/player/"))
    gameplay_proto = sum(1 for n in nodes if n["kind"] == "scene" and n["source_file"] and n["source_file"].startswith("scenes/gameplay/prototype/"))
    L.append(f"- `scenes/gameplay` (**{gameplay_total}**) breakdown: `player/` **{gameplay_player}**, "
             f"`prototype/` **{gameplay_proto}**, other gameplay **{gameplay_total - gameplay_player - gameplay_proto}**.")
    L.append("")
    scene_nodes_all = [n for n in nodes if n["kind"] == "scene"]
    fmt_counter = Counter(str(n["metadata"].get("format")) for n in scene_nodes_all if n["source_location"] is not None)
    # formats over analyzed (L-located) scene nodes only
    L.append(md_table(["[gd_scene] format (analyzed scenes)", "Count"],
                      [[k, v] for k, v in sorted(fmt_counter.items())] or [["(none)", 0]]))
    L.append("")
    uid_scenes = sorted(n["source_file"] for n in scene_nodes_all if n["metadata"].get("uid"))
    L.append(f"- `uid=`-bearing `[gd_scene]` headers (analyzed scenes): **{len(uid_scenes)}**"
             + (": " + ", ".join(f"`{r}`" for r in uid_scenes) if uid_scenes else "."))
    mism = sorted(
        (n for n in scene_nodes_all if n["metadata"].get("load_steps_mismatch")),
        key=lambda n: n["source_file"] or "")
    L.append(f"- `load_steps` mismatches (declared != 1 + ext + sub): **{len(mism)}**")
    L.append("")
    if mism:
        L.append(md_table(["Scene", "Declared", "Expected"],
                          [[n["source_file"], n["metadata"].get("load_steps_declared"),
                            n["metadata"].get("load_steps_expected")] for n in mism]))
        L.append("")
    parse_counter = Counter(str(n["metadata"].get("parse_status")) for n in scene_nodes_all if n["source_location"] is not None)
    L.append(f"- Scene parse_status (analyzed scenes): "
             + ", ".join(f"`{k}`={v}" for k, v in sorted(parse_counter.items())) + ".")
    L.append("")
    # Representative examples
    L.append("### Representative examples (computed from this graph)")
    L.append("")
    rep_rows = []
    for rel in REPRESENTATIVE_FILES:
        present = any(n["kind"] == "scene" and n["source_file"] == rel for n in nodes)
        scn_nodes = sum(1 for n in nodes if n["kind"] == "scene_node" and n["source_file"] == rel)
        exts = sum(1 for n in nodes if n["kind"] == "ext_resource" and n["source_file"] == rel and not n["metadata"].get("placeholder"))
        subs = sum(1 for n in nodes if n["kind"] == "sub_resource" and n["source_file"] == rel and not n["metadata"].get("placeholder"))
        att = [e for e in edges if e["source_file"] == rel and e["relation"] == "attaches_script"]
        subrefs = [e for e in edges if e["source_file"] == rel and e["relation"] == "references_subresource"]
        conns = [e for e in edges if e["source_file"] == rel and e["relation"] == "connects_signal"]
        miss = [u for u in unresolved if u["source_file"] == rel and u["kind"] == "missing_target"]
        ev_first = f"{rel}:{att[0]['source_location']}" if att else "—"
        rep_rows.append([rel if present else rel + " (not in graph)", scn_nodes, exts, subs,
                         len(att), len(subrefs), len(conns), len(miss), ev_first])
    L.append(md_table(["Scene", "scene_nodes", "ext", "sub", "attaches_script",
                       "references_subresource", "connects_signal", "missing_target", "First attach evidence"],
                      rep_rows))
    L.append("")

    # 5
    L.append("## 5. Node hierarchy statistics")
    L.append("")
    real_nodes = [n for n in nodes if n["kind"] == "scene_node" and not n["metadata"].get("placeholder")]
    ph_nodes = [n for n in nodes if n["kind"] == "scene_node" and n["metadata"].get("placeholder")]
    nodepath_recorded = sum(len(n["metadata"].get("node_path_refs") or []) for n in nodes if n["kind"] in ("scene_node", "sub_resource", "ext_resource"))
    L.append(f"- Declared `scene_node` nodes: **{len(real_nodes)}**; placeholder `scene_node` nodes "
             f"(undeclared parents/endpoints): **{len(ph_nodes)}**.")
    L.append(f"- Root nodes (`is_root`): **{st.get('roots', 0)}**; `has_root_node` edges: "
             f"**{by_rel.get('has_root_node', 0)}** (first root per scene only).")
    L.append(f"- Maximum node depth (full-path segments, root = 1): **{st.get('max_depth', 0)}**.")
    L.append(f"- Depth distribution (segments: declared nodes): "
             + ", ".join(f"{k}: {v}" for k, v in sorted((st.get("depth_counts") or {}).items(), key=lambda kv: int(kv[0])) if k.lstrip("-").isdigit()) + ".")
    L.append(f"- `parent_child` edges: **{by_rel.get('parent_child', 0)}** "
             f"(EXTRACTED {sum(1 for e in edges if e['relation']=='parent_child' and e['confidence']=='EXTRACTED')}, "
             f"AMBIGUOUS {sum(1 for e in edges if e['relation']=='parent_child' and e['confidence']=='AMBIGUOUS')}).")
    L.append(f"- Duplicate node full paths: unresolved `duplicate_node_path` = "
             f"**{by_unres.get('duplicate_node_path', 0)}**; `duplicate_root` = "
             f"**{by_unres.get('duplicate_root', 0)}**.")
    L.append(f"- `NodePath(...)` properties recorded (never edged): **{st.get('node_path_properties', 0)}** "
             f"(cross-check from node metadata: **{nodepath_recorded}**).")
    L.append("")

    # 6
    L.append("## 6. Scene inheritance and instancing")
    L.append("")
    L.append(f"- `instance=` headers searched: **{st.get('instance_headers_searched', 0)}**; "
             f"PackedScene ext_resources declared: **{st.get('packedscene_ext_resources', 0)}**.")
    L.append(f"- `inherits` edges (root-node `instance=` only): **{by_rel.get('inherits', 0)}** — "
             "searched, none in population." if by_rel.get("inherits", 0) == 0 else
             f"- `inherits` edges (root-node `instance=` only): **{by_rel.get('inherits', 0)}**.")
    L.append(f"- `instance_of` edges (non-root `instance=`): **{by_rel.get('instance_of', 0)}** — "
             "searched, none in population." if by_rel.get("instance_of", 0) == 0 else
             f"- `instance_of` edges (non-root `instance=`): **{by_rel.get('instance_of', 0)}**.")
    L.append("- A root (or any) node attaching a script (`script = ExtResource(...)`, §7) is **not** "
             "inheritance: `inherits`/`instance_of` require a PackedScene `instance=`, and a `script=` "
             "property never produces either relation.")
    if by_rel.get("inherits", 0) or by_rel.get("instance_of", 0):
        for e in edges:
            if e["relation"] in ("inherits", "instance_of"):
                L.append(f"- `{e['relation']}` {e['source']} -> {e['target']} "
                         f"({e['source_file']}:{e['source_location']}, {e['confidence']}).")
    L.append("")

    # 7
    L.append("## 7. Script attachment relationships")
    L.append("")
    attach = [e for e in edges if e["relation"] == "attaches_script"]
    sa = st.get("script_attachments", {})
    L.append(f"- `attaches_script` edges (`script = ExtResource(...)` resolving to a single `.gd` declaration): "
             f"**{len(attach)}** (EXTRACTED {sum(1 for e in attach if e['confidence']=='EXTRACTED')}, "
             f"INFERRED {sum(1 for e in attach if e['confidence']=='INFERRED')}, "
             f"AMBIGUOUS {sum(1 for e in attach if e['confidence']=='AMBIGUOUS')} — AMBIGUOUS attachments "
             "emit no semantic edge).")
    L.append(f"- Edge counts: matched Stage 2 **{sa.get('matched_stage2', 0)}**, not in Stage 2 "
             f"**{sa.get('not_in_stage2', 0)}**, missing-target **{sa.get('missing_target', 0)}**. "
             f"Distinct targets: **{sa.get('distinct_targets', 0)}** "
             f"(matched {sa.get('distinct_matched_stage2', 0)}, not-in-Stage-2 {sa.get('distinct_not_in_stage2', 0)}, "
             f"missing {sa.get('distinct_missing_targets', 0)}).")
    L.append("- `script=` properties whose ext target is not a `.gd` are emitted as `references_resource` "
             "instead (see §9); undefined/duplicated script ids produce an AMBIGUOUS audit edge only.")
    attach_distinct_targets = sorted({e["target"] for e in attach})
    not_in_attach = [t for t in attach_distinct_targets if not node_by_id.get(t, {}).get("metadata", {}).get("stage2_present")]
    missing_attach = sorted({e["target"] for e in attach
                             if node_by_id.get(e["target"], {}).get("metadata", {}).get("exists") is False})
    L.append(f"- Distinct attached targets not in Stage 2 ({len(not_in_attach)}): "
             + (", ".join(f"`{t}`" for t in not_in_attach) if not_in_attach else "none") + ".")
    L.append(f"- Distinct attached targets missing on disk ({len(missing_attach)}): "
             + (", ".join(f"`{t}` (evidence: "
                          + ", ".join(f"{e['source_file']}:{e['source_location']}" for e in attach if e["target"] == t)
                          + ")" for t in missing_attach) if missing_attach else "none") + ".")
    L.append("")
    sha_mismatch = sorted(
        (n for n in nodes if n["kind"] == "script" and n["metadata"].get("sha256_mismatch_vs_stage2")),
        key=lambda n: n["id"])
    L.append(f"- Materialized `script:` targets whose current SHA-256 differs from the Stage 2 "
             f"`per_source_sha256` (**{len(sha_mismatch)}**; a mismatch means the Stage 2 hash is stale "
             "relative to the bytes hashed here — e.g. `script:scripts/ui/safe_road_simulate.gd` appears "
             "here only if it is a referenced target and its hashes actually differ):")
    L.append("")
    if sha_mismatch:
        L.append(md_table(["Script target", "Stage 2 SHA-256", "Current SHA-256"],
                          [[n["id"], n["metadata"].get("stage2_sha256"), n["metadata"].get("current_sha256")]
                           for n in sha_mismatch]))
    else:
        L.append("None — every materialized script target with a Stage 2 hash matches the current bytes.")
    L.append("")

    # 8
    L.append("## 8. Signal connection relationships")
    L.append("")
    conns = [e for e in edges if e["relation"] == "connects_signal"]
    L.append(f"- Connections found: **{st.get('connections_found', 0)}**; `connects_signal` edges: **{len(conns)}** "
             f"(EXTRACTED {sum(1 for e in conns if e['confidence']=='EXTRACTED')}, "
             f"AMBIGUOUS {sum(1 for e in conns if e['confidence']=='AMBIGUOUS')}). "
             "Method existence is **not verified** against Stage 2 functions (every reason carries `method_unverified`).")
    L.append("")
    if conns:
        rows = []
        for e in conns:
            reason = e.get("reason", "")
            m_sig = re.search(r"signal=(\S+)", reason)
            m_met = re.search(r"method=(\S+)", reason)
            def full_of(nid, sf):
                prefix = f"scene_node:{sf}:"
                return nid[len(prefix):] if nid.startswith(prefix) else nid
            rows.append([f"{e['source_file']}:{e['source_location']}",
                         m_sig.group(1) if m_sig else "?",
                         full_of(e["source"], e["source_file"]),
                         full_of(e["target"], e["source_file"]),
                         m_met.group(1) if m_met else "?",
                         e["confidence"], e["evidence"]])
        L.append(md_table(["Evidence", "Signal", "From (node path)", "To (node path)", "Method", "Confidence", "Header (verbatim, collapsed)"],
                          rows))
    else:
        L.append("None found in the population.")
    L.append("")

    # 9
    L.append("## 9. Resource dependency relationships")
    L.append("")
    ext_decl_nodes = [n for n in nodes if n["kind"] == "ext_resource" and not n["metadata"].get("placeholder")]
    type_class = Counter((str(n["metadata"].get("type")), str(n["metadata"].get("classification"))) for n in ext_decl_nodes)
    types_sorted = sorted({t for t, _ in type_class})
    class_sorted = ["exists", "missing", "external", "unresolved", "unsupported"]
    present_classes = [c for c in class_sorted if any(cc == c for _, cc in type_class)] + \
                      sorted({c for _, c in type_class} - set(class_sorted))
    L.append(md_table(["ext_resource type"] + present_classes + ["Total"],
                      [[t] + [type_class.get((t, c), 0) for c in present_classes] +
                       [sum(type_class.get((t, c), 0) for c in present_classes)] for t in types_sorted]))
    L.append("")
    L.append(f"- ext_resource declarations classified: **{st.get('ext_resources_total', 0)}** "
             f"(classification counts: "
             + ", ".join(f"`{k}`={v}" for k, v in sorted(st.get("ext_resource_classification_counts", {}).items())) + ").")
    L.append(f"- Audit `references_ext_resource` edges (every `ExtResource(...)` usage incl. `instance=`): "
             f"**{by_rel.get('references_ext_resource', 0)}**. Semantic `references_resource` edges: "
             f"**{by_rel.get('references_resource', 0)}** "
             f"(targets by kind: script **{sum(1 for e in edges if e['relation']=='references_resource' and e['target'].startswith('script:'))}**, "
             f"scene **{sum(1 for e in edges if e['relation']=='references_resource' and e['target'].startswith('scene:'))}**, "
             f"resource **{sum(1 for e in edges if e['relation']=='references_resource' and e['target'].startswith('resource:'))}**).")
    L.append(f"- `references_subresource` edges: **{by_rel.get('references_subresource', 0)}** "
             f"(sub_resource declarations: **{st.get('sub_resources_total', 0)}**).")
    vw = [e for e in edges if e["source_file"] == "scenes/gameplay/VillageWorld.tscn" and e["relation"] == "references_subresource"]
    L.append(f"- VillageWorld sub-resource usages ({len(vw)}):")
    L.append("")
    if vw:
        L.append(md_table(["Evidence", "Owner scene_node", "Sub-resource", "Header/property evidence"],
                          [[f"{e['source_file']}:{e['source_location']}", e["source"], e["target"], e["evidence"]] for e in vw]))
        L.append("")
    L.append("")

    # 10
    L.append("## 10. Missing and unresolved references")
    L.append("")
    L.append(md_table(["Unresolved kind", "Count"], [[k, by_unres.get(k, 0)] for k in sorted(by_unres)] or [["(none)", 0]]))
    L.append("")
    L.append("Full entries (kind, source_file, source_location, evidence, reason, referenced_* fields) are in "
             "`scene_graph.json` `unresolved`. Samples per kind (shown + more == total):")
    L.append("")
    for kind in sorted(by_unres):
        sample = [u for u in unresolved if u["kind"] == kind][:5]
        for u in sample:
            L.append(f"- `{kind}` `{u['source_file']}:{u['source_location']}` — {u['reason']}  \n"
                     f"  evidence: `{u['evidence']}`")
        more = by_unres[kind] - len(sample)
        if more > 0:
            L.append(f"- …and {more} more `{kind}` (shown {len(sample)} + more {more} == total {by_unres[kind]}; see JSON).")
    L.append("")
    missing_ext_paths = sorted({
        str(n["metadata"].get("resource_path"))
        for n in ext_decl_nodes
        if n["metadata"].get("classification") == "missing" and n["metadata"].get("resource_path")
    })
    L.append(f"- Missing ext_resource targets (declared literally, absent at project root; **{len(missing_ext_paths)}** distinct): "
             + (", ".join(f"`{p}`" for p in missing_ext_paths) if missing_ext_paths else "none") + ". "
             "Template-root-relative paths (e.g. an addon template scene referencing `res://main.gd`) are "
             "resolved strictly against the project root here, so they report as missing when no such file "
             "exists at the root; the atomic reference itself is still EXTRACTED (§2 ladder).")
    scene_targets = [e["target"] for e in edges if e["target"].startswith("scene:")]
    village_map_targets = sorted({t for t in scene_targets if "VillageMap" in t})
    L.append(f"- Semantic edges targeting a `VillageMap` scene: **{len(village_map_targets)}**"
             + (": " + ", ".join(village_map_targets) if village_map_targets else
                " — no `.tscn` in the population references the legacy 2D village as a scene target (searched, none found)."))
    L.append("")

    # 11
    L.append("## 11. Unsupported formats and parser limitations")
    L.append("")
    uid_only_ext = sum(1 for n in ext_decl_nodes
                       if n["metadata"].get("resource_path") is None and n["metadata"].get("uid") is not None)
    uid_ext = sum(1 for n in ext_decl_nodes if n["metadata"].get("uid") is not None)
    L.append(f"- Binary `.scn`: **{scn_total}** discovered, **{discovered.get('scn_in_scope_binary_excluded', 0)}** in-scope "
             f"(each gets an `unsupported_binary_scn` scene node with null location) and "
             f"**{discovered.get('scn_skip_dir_excluded', 0)}** skip-dir (inventoried in `excluded_files` only). "
             "None are parsed or decoded-as-text.")
    L.append(f"- uid-bearing ext_resources: **{uid_ext}**; uid-only ext_resources (no literal path): **{uid_only_ext}** — "
             "the uid-only resolution path (INFERRED) therefore has no population cases and is synthetic/NOT RUN by population (§16).")
    L.append(f"- `NodePath(...)` properties: **{st.get('node_path_properties', 0)}** recorded in owner metadata, "
             "never edged (a future INFERRED layer could resolve them; §16).")
    L.append(f"- Plain string property values containing `res://`: **{st.get('property_string_res_mentions', 0)}** counted; "
             "none create edges (only structural forms do).")
    L.append(f"- Malformed/unsupported: `malformed_header` unresolved **{by_unres.get('malformed_header', 0)}**, "
             f"`malformed_section` **{by_unres.get('malformed_section', 0)}**, `unsupported_section` "
             f"**{by_unres.get('unsupported_section', 0)}**, `unreadable_file` **{by_unres.get('unreadable_file', 0)}**, "
             f"`unsupported_binary_scn` **{by_unres.get('unsupported_binary_scn', 0)}** — parsing recovers at the next "
             "section header and never aborts a file for one bad header.")
    L.append("- Runtime script-loaded scenes (`load(...)`/`preload(...)`/instantiate-by-code) are out of scope: "
             "this analyzer reads `.tscn` text only and never executes or searches GDScript for scene loading "
             "(that layer belongs with the Stage 2 script graph's load edges, cross-referenced only via `script:` ids).")
    L.append("- Materialized target nodes (`script:`/`resource:` and missing-scene stubs) carry "
             "`source_location: null` — this is the only evidence exception class; every other node and every "
             "edge cites a real `file:L<line>` with collapsed-line evidence (§13).")
    L.append("")

    # 12
    L.append("## 12. Stage 2 cross-reference methodology")
    L.append("")
    mat_scripts = [n for n in nodes if n["kind"] == "script"]
    L.append(f"- Stage 2 graph read (read-only, once): `{s2x.get('graph_path')}` "
             f"SHA-256 `{s2x.get('stage2_sha256')}` · analyzer version `{s2x.get('stage2_analyzer_version')}` · "
             f"`script:` nodes found **{s2x.get('script_nodes_found', 0)}**"
             + (f" · error: {s2x.get('error')}" if s2x.get("error") else "") + ".")
    L.append("- Normalization: literal `res://` paths have the scheme stripped and are posix-normalized; "
             "uid-only refs resolve through in-scope `*.uid` sidecars (file content `uid://...` -> sidecar path "
             "minus `.uid`). `stage2_present` is true exactly when `script:<rel>` exists among Stage 2 node ids; "
             "the Stage 2 SHA-256 comes from Stage 2 `metadata.per_source_sha256`.")
    L.append(f"- Distinct semantic `script:` targets materialized here: **{len(mat_scripts)}**; "
             f"of those, Stage-2-present (reused ids): **{s2x.get('script_nodes_reused', 0)}**; "
             f"not in Stage 2: **{len(s2x.get('script_targets_not_in_stage2') or [])}** "
             f"({', '.join('`'+t+'`' for t in (s2x.get('script_targets_not_in_stage2') or [])) if s2x.get('script_targets_not_in_stage2') else 'none'}).")
    L.append(f"- Materialized script nodes with `stage2_present=true`: "
             f"**{sum(1 for n in mat_scripts if n['metadata'].get('stage2_present'))}**; with `false`: "
             f"**{sum(1 for n in mat_scripts if not n['metadata'].get('stage2_present'))}**.")
    L.append("- This graph is independently usable: node/edge/unresolved/statistics are complete without "
             "Stage 2, and the cross-link is additive metadata only (no Stage 2 node/edge is merged or copied).")
    new_relations = sorted({e["relation"] for e in edges} - {"extends", "declares", "preloads", "loads", "references", "depends_on_autoload"})
    new_kinds = sorted(set(by_kind) - {"script", "class", "function", "signal", "autoload", "resource"})
    L.append("- Schema deviations from Stage 2 (deliberate):")
    L.append(f"  - `file_type` is `\"scene\"` for `scene`/`scene_node`/`ext_resource`/`sub_resource` nodes "
             f"and `\"code\"` only for materialized `script:`/`resource:` stub nodes (Stage 2 used `\"code\"` throughout).")
    L.append(f"  - New node kinds used: {', '.join('`'+k+'`' for k in new_kinds) if new_kinds else '(none beyond Stage 2)'}"
             " (`resource:` stubs reuse the Stage 2 `resource` kind).")
    L.append(f"  - New relations used: {', '.join('`'+r+'`' for r in new_relations) if new_relations else '(none beyond Stage 2)'}.")
    L.append(f"  - Unresolved kinds used: {', '.join('`'+k+'`' for k in sorted(by_unres)) if by_unres else '(none)'} "
             "(`missing_target`/`ambiguous_reference` keep their Stage 2 meanings; the rest are Stage 3 additions).")
    missing_script_nodes = [n for n in mat_scripts if not n["metadata"].get("exists")]
    L.append(f"  - Materialized `script:` nodes carry `source_location: null` plus a `referencing_scenes`/"
             f"`referencing_locations` audit trail instead of Stage 2's `L1` convention; missing script "
             f"targets materialized: **{len(missing_script_nodes)}**.")
    L.append("")

    # 13
    L.append("## 13. Validation results")
    L.append("")
    L.append("Recorded during build (build-time checks over the in-memory graph and parsed bytes; "
             "the director/QA independently recompute after generation — this report itself re-reads no files):")
    L.append("")
    L.append(md_table(
        ["Check", "Result"],
        [
            ["Node ids unique", f"{validation.get('unique_node_ids')} (duplicates: {validation.get('duplicate_node_id_count')})"],
            ["Dangling edges (source/target not a node)", validation.get("dangling_edges")],
            ["Edge evidence violations (cited line missing or evidence not a substring of the collapsed line)", validation.get("evidence_violations")],
            ["Source hash drift mismatches", validation.get("hash_drift_mismatches")],
            ["ext_resource classification closure (declared == classified == counted)",
             f"{validation.get('ext_classification_closure')} (declared {validation.get('ext_declared_count')}, classified {validation.get('ext_classified_count')})"],
            [".tscn reconciliation (discovered == analyzed + excluded)", validation.get("tscn_reconciliation_ok")],
            [".scn reconciliation (discovered == in-scope binary + skip-dir)", validation.get("scn_reconciliation_ok")],
        ]))
    L.append("")
    nodes_sorted_ok = [n["id"] for n in nodes] == sorted(n["id"] for n in nodes)
    def edge_key(e):
        return (e["source"], e["target"], e["relation"], e["source_file"] or "", loc_num(e["source_location"]), e["evidence"])
    edges_sorted_ok = [edge_key(e) for e in edges] == sorted(edge_key(e) for e in edges)
    def unres_key(u):
        return (u["source_file"] or "", loc_num(u["source_location"]), u["kind"], u["evidence"])
    unres_sorted_ok = [unres_key(u) for u in unresolved] == sorted(unres_key(u) for u in unresolved)
    top_keys_ok = list(graph.keys()) == ["metadata", "nodes", "edges", "unresolved", "statistics"]
    L.append(f"- Structural recomputation from this JSON (in-report): top keys exactly "
             f"`metadata/nodes/edges/unresolved/statistics`: **{top_keys_ok}**; nodes sorted by id: "
             f"**{nodes_sorted_ok}**; edges sorted: **{edges_sorted_ok}**; unresolved sorted: **{unres_sorted_ok}**.")
    conf_bad = [e for e in edges if e["confidence"] not in ("EXTRACTED", "INFERRED", "AMBIGUOUS")]
    ev_bad = [e for e in edges if not e["source_file"] or not e["source_location"] or not e["evidence"]]
    L.append(f"- Edges with a confidence outside {{EXTRACTED, INFERRED, AMBIGUOUS}}: **{len(conf_bad)}**; "
             f"edges missing source_file/source_location/evidence: **{len(ev_bad)}**.")
    exc_nodes = [n for n in nodes if n["source_location"] is None]
    L.append(f"- Nodes with null `source_location` (materialized/stub exception class only): "
             f"**{len(exc_nodes)}** by kind "
             + ", ".join(f"`{k}`={v}" for k, v in sorted(Counter(n['kind'] for n in exc_nodes).items())) + ".")
    L.append("")

    # 14
    L.append("## 14. Source hash verification")
    L.append("")
    per_source = md.get("per_source_sha256", {})
    L.append(f"- `metadata.per_source_sha256` entries (one per analyzed scene, SHA-256 of the exact bytes "
             f"that were parsed — each file is read once and that single byte object is hashed and parsed): "
             f"**{len(per_source)}** (source_file_count **{md.get('source_file_count')}**).")
    L.append(f"- End-of-analysis drift recheck: files checked **{drift.get('files_checked')}**, "
             f"mismatches **{len(drift.get('mismatches') or [])}**"
             + (": " + ", ".join(drift.get("mismatches") or []) if drift.get("mismatches") else " (none)") + ". "
             "Any mismatch would also appear as a `source_drift` unresolved entry.")
    L.append("")

    # 15
    L.append("## 15. Protected baseline preservation verification")
    L.append("")
    L.append("SHA-256 of the protected Stage 2 / Graphify files **as read at generation time by this analyzer** "
             "(read-only; the analyzer never writes to `godot-graph/` or `graphify-out/`). Director/QA verify "
             "before/after equality independently:")
    L.append("")
    prot = md.get("protected_baseline_at_generation", {})
    L.append(md_table(["Protected file", "SHA-256 at generation"],
                      [[k, v if v else "(missing)"] for k, v in prot.items()] or [["(none recorded)", "—"]]))
    L.append("")

    # 16
    L.append("## 16. Known limitations and recommended future work")
    L.append("")
    L.append(f"- `NodePath(...)` properties ({st.get('node_path_properties', 0)}) are recorded, not edged. "
             "Future: an INFERRED NodePath-resolution layer against `scene_node` full paths (needs care with "
             "`../` relatives, unique-name `%` lookups, and duplicated paths).")
    L.append("- Runtime instancing/loading (GDScript `load`/`preload` of `.tscn`, `PackedScene.instantiate()`, "
             "autoload-driven scene changes) is not represented. Future: join Stage 2 `loads`/`preloads` edges "
             "whose targets are `scene:<rel>` nodes, keeping the two graphs cross-linked, not merged.")
    L.append("- Signal methods are `method_unverified`: existence/signature against the attached script's "
             "Stage 2 functions is a future join (requires resolving the `to` node's script first).")
    L.append(f"- uid-only ext_resources: **{uid_only_ext}** population cases; uid-scene resolution is implemented "
             "but unexercised by the population — synthetic uid tests are NOT RUN (no synthetic files were created). "
             "Future: add a tiny synthetic fixture project in an isolated test area if uid support must be proven.")
    L.append(f"- Binary `.scn` ({scn_total} discovered) is inventoried only. Future: a separate, explicitly "
             "approved binary-format stage; never decode-as-text pretend-parse.")
    L.append("- Duplicate/undefined ids, malformed headers, and unsupported sections degrade to AMBIGUOUS "
             "audit edges + unresolved entries by design; future hardening could add a strict mode that fails "
             "generation on non-zero `malformed_*` counts once the population is known-clean.")
    L.append("- Template-relative `res://` paths inside addon templates resolve against the project root and "
             "therefore report missing; a future template-aware mode could re-root such scenes, but that would "
             "be a semantic change requiring its own approval.")
    L.append("")
    L.append("_End of Stage 3 report._")
    L.append("")
    return "\n".join(L)


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--root", default=None, help="project root (default: repo root of this script)")
    ap.add_argument("--out-dir", default=None, help="output directory (default: <root>/godot-graph-stage3)")
    args = ap.parse_args(argv)

    root = Path(args.root).resolve() if args.root else Path(__file__).resolve().parents[2]
    out_dir = Path(args.out_dir).resolve() if args.out_dir else root / "godot-graph-stage3"
    protected_roots = [(root / "godot-graph").resolve(), (root / "graphify-out").resolve()]
    refused = False
    if out_dir == root.resolve():
        refused = True
    for pr in protected_roots:
        if out_dir == pr or pr in out_dir.parents:
            refused = True
    if refused:
        print("refusing to write scene graph into the project root or a protected "
              "godot-graph/graphify-out directory", file=sys.stderr)
        return 2

    graph = build_graph(root)
    out_dir.mkdir(parents=True, exist_ok=True)
    (out_dir / "scene_graph.json").write_text(
        json.dumps(graph, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    (out_dir / "REPORT.md").write_text(build_report(graph), encoding="utf-8")
    st = graph["statistics"]
    print(f"analyzed_tscn={st['analyzed_files']} discovered_tscn={st['discovered_files']['tscn']} "
          f"discovered_scn={st['discovered_files']['scn']} nodes={len(graph['nodes'])} "
          f"edges={len(graph['edges'])} unresolved={len(graph['unresolved'])} -> {out_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
