"""Standalone read-only query tool for Word Quest architecture graphs (Stage 4).

Reads the Stage 2 graph (``godot-graph/graph.json``) and the Stage 3 scene
graph (``godot-graph-stage3/scene_graph.json``) in memory, merges them into
one unified model, and answers inspect / impact / path / search queries.
This tool never writes files, never caches, never uses the network, and
never invokes Godot or Graphify. It has no subprocess use at all.

Static reachability only -- does not prove runtime impact.

Definitions:
- source_file_unresolved_entries: entries from graph unresolved lists
  whose source_file == this entity's file.
- unresolved_nodes: reached nodes flagged unresolved
  (missing-target/metadata), distinct from source-file unresolved entries.
"""

import argparse
import collections
import json
import posixpath
import sys
from pathlib import Path

DISCLAIMER = "Static reachability only \u2014 does not prove runtime impact."
SCRIPT_IMPACT_RELATIONS = frozenset({"attaches_script", "preloads", "loads", "references"})
RESOURCE_IMPACT_RELATIONS = frozenset(
    {
        "preloads",
        "loads",
        "references",
        "references_resource",
        "references_ext_resource",
        "depends_on_autoload",
    }
)
SCENE_STRUCTURAL_RELATIONS = frozenset({"has_root_node", "parent_child"})
SCENE_USE_RELATIONS = frozenset(
    {
        "attaches_script",
        "references_resource",
        "references_subresource",
        "connects_signal",
        "references_ext_resource",
    }
)


class GraphQueryError(ValueError):
    """Base class for query resolution errors."""


class AmbiguousMatch(GraphQueryError):
    """Raised when an entity resolves to more than one canonical node."""

    def __init__(self, text, matches):
        self.text = text
        self.matches = sorted(matches)
        super().__init__(
            "ambiguous entity %r matches %d canonical nodes: %s"
            % (text, len(self.matches), ", ".join(self.matches))
        )


class NotFoundHint(GraphQueryError):
    """Raised when an entity matches no canonical node."""

    def __init__(self, text, suggestions):
        self.text = text
        self.suggestions = list(suggestions)
        super().__init__("entity not found: %r" % (text,))


def _s(value):
    return "" if value is None else str(value)


def _kind_hint(node_id):
    text = _s(node_id)
    if ":" in text:
        return text.split(":", 1)[0]
    return "unknown"


def _normalize_path(text):
    path = _s(text).strip()
    if path.startswith("res://"):
        path = path[len("res://"):]
    path = path.replace("\\", "/")
    normalized = posixpath.normpath(path)
    if normalized.startswith("./"):
        normalized = normalized[2:]
    return normalized


def _node_list(graph, key):
    if not isinstance(graph, dict):
        raise ValueError("graph must be a dict, got %s" % type(graph).__name__)
    value = graph.get(key, [])
    if value is None:
        raise ValueError("graph key %r is null, expected a list" % key)
    if not isinstance(value, list):
        raise ValueError("graph key %r must be a list, got %s" % (key, type(value).__name__))
    return value


def load_graph(path):
    """Read and validate one architecture graph JSON file.

    Raises ValueError mentioning the filename on any read, decode, parse,
    or schema problem. The CLI turns that into a clean stderr message.
    """
    file_path = Path(path)
    try:
        raw_bytes = file_path.read_bytes()
    except OSError as exc:
        raise ValueError("%s: cannot read file: %s" % (file_path, exc)) from exc
    try:
        text = raw_bytes.decode("utf-8")
    except UnicodeDecodeError as exc:
        raise ValueError("%s: file is not valid UTF-8: %s" % (file_path, exc)) from exc
    try:
        data = json.loads(text)
    except json.JSONDecodeError as exc:
        raise ValueError("%s: invalid JSON: %s" % (file_path, exc)) from exc
    if not isinstance(data, dict):
        raise ValueError("%s: top level must be a JSON object" % file_path)
    required = ("metadata", "nodes", "edges", "unresolved", "statistics")
    missing = [key for key in required if key not in data]
    if missing:
        raise ValueError(
            "%s: missing top-level keys: %s" % (file_path, ", ".join(missing))
        )
    for key in ("nodes", "edges", "unresolved"):
        if not isinstance(data.get(key), list):
            raise ValueError("%s: top-level key %r must be a list" % (file_path, key))
    for key in ("metadata", "statistics"):
        if not isinstance(data.get(key), dict):
            raise ValueError("%s: top-level key %r must be an object" % (file_path, key))
    return data


def _index_raw_nodes(graph):
    indexed = {}
    for raw in _node_list(graph, "nodes"):
        if not isinstance(raw, dict):
            continue
        node_id = raw.get("id")
        if not isinstance(node_id, str) or not node_id:
            continue
        if node_id not in indexed:
            indexed[node_id] = raw
    return indexed


def _copy_raw(raw):
    return dict(raw) if isinstance(raw, dict) else raw


def build_unified(g2, g3):
    """Merge Stage 2 and Stage 3 graph dicts into one pure in-memory model.

    Pure function: no I/O and the inputs are not mutated. Defensive about
    missing optional lists so minimal synthetic graphs are testable;
    load_graph is the strict file-level validator.
    """
    if not isinstance(g2, dict) or not isinstance(g3, dict):
        raise ValueError("build_unified expects two graph dicts")
    s2_by_id = _index_raw_nodes(g2)
    s3_by_id = _index_raw_nodes(g3)
    union_ids = set(s2_by_id) | set(s3_by_id)

    # Alias layer: scene:<p>.tscn (Stage 3) is the same logical file as
    # resource:<p>.tscn (Stage 2); script:<p>.gd is the same as
    # resource:<p>.gd. Only .tscn and .gd pairs alias; never .tres/.json.
    tscn_paths = set()
    gd_paths = set()
    for node_id in union_ids:
        if node_id.startswith("scene:"):
            rel = node_id[len("scene:"):]
            if rel.endswith(".tscn") and ("resource:" + rel) in union_ids:
                tscn_paths.add(rel)
        elif node_id.startswith("script:"):
            rel = node_id[len("script:"):]
            if rel.endswith(".gd") and ("resource:" + rel) in union_ids:
                gd_paths.add(rel)

    alias_map = {}
    for rel in sorted(tscn_paths):
        alias_map["resource:" + rel] = "scene:" + rel
        alias_map["scene:" + rel] = "scene:" + rel
    for rel in sorted(gd_paths):
        alias_map["resource:" + rel] = "script:" + rel
        alias_map["script:" + rel] = "script:" + rel

    original_to_canonical = {}
    for node_id in union_ids:
        original_to_canonical[node_id] = alias_map.get(node_id, node_id)

    groups = collections.defaultdict(set)
    for node_id in union_ids:
        groups[original_to_canonical[node_id]].add(node_id)

    shared_ids = sorted(set(s2_by_id) & set(s3_by_id))
    shared_script_ids = [i for i in shared_ids if i.startswith("script:")]

    nodes = {}
    for canonical_id in sorted(groups):
        original_ids = sorted(groups[canonical_id])
        stage2_raws = {
            oid: s2_by_id[oid] for oid in original_ids if oid in s2_by_id
        }
        stage3_raws = {
            oid: s3_by_id[oid] for oid in original_ids if oid in s3_by_id
        }
        s2_canonical = s2_by_id.get(canonical_id)
        s3_canonical = s3_by_id.get(canonical_id)

        # Ordered raw candidates: Stage 2 canonical, Stage 3 canonical,
        # then alias raws by sorted id. Base fields prefer Stage 2 for
        # identical ids and the canonical-id record for aliases (so a
        # scene canonical keeps kind "scene", a script canonical "script").
        ordered = []
        if s2_canonical is not None:
            ordered.append(s2_canonical)
        if s3_canonical is not None:
            ordered.append(s3_canonical)
        for oid in sorted(stage2_raws):
            if stage2_raws[oid] is not s2_canonical:
                ordered.append(stage2_raws[oid])
        for oid in sorted(stage3_raws):
            if stage3_raws[oid] is not s3_canonical:
                ordered.append(stage3_raws[oid])

        def field(name, ordered=ordered):
            for raw in ordered:
                if isinstance(raw, dict) and raw.get(name) is not None:
                    return raw.get(name)
            return None

        label = field("label")
        if label is None:
            label = canonical_id.split(":")[-1].rsplit("/", 1)[-1] or canonical_id
        kind = field("kind") or _kind_hint(canonical_id)

        metadata = {}
        metadata_sources = []
        if s2_canonical is not None:
            metadata_sources.append(s2_canonical)
        if s3_canonical is not None:
            metadata_sources.append(s3_canonical)
        for oid in sorted(stage2_raws):
            if stage2_raws[oid] is not s2_canonical:
                metadata_sources.append(stage2_raws[oid])
        for oid in sorted(stage3_raws):
            if stage3_raws[oid] is not s3_canonical:
                metadata_sources.append(stage3_raws[oid])
        for raw in metadata_sources:
            raw_meta = raw.get("metadata") if isinstance(raw, dict) else None
            if isinstance(raw_meta, dict):
                for key, value in raw_meta.items():
                    if key not in metadata:
                        metadata[key] = value
        if s2_canonical is not None and s3_canonical is not None:
            stub_meta = s3_canonical.get("metadata")
            metadata["stage3_stub"] = dict(stub_meta) if isinstance(stub_meta, dict) else {}

        provenance = []
        if stage2_raws:
            provenance.append("stage2")
        if stage3_raws:
            provenance.append("stage3")
        provenance = sorted(provenance)

        def pick_stage(raws, canonical_raw):
            if canonical_raw is not None:
                return _copy_raw(canonical_raw)
            if raws:
                return _copy_raw(raws[sorted(raws)[0]])
            return None

        raw_by_id = {}
        for oid in original_ids:
            entry = {}
            if oid in stage2_raws:
                entry["stage2"] = _copy_raw(stage2_raws[oid])
            if oid in stage3_raws:
                entry["stage3"] = _copy_raw(stage3_raws[oid])
            raw_by_id[oid] = entry

        nodes[canonical_id] = {
            "id": canonical_id,
            "label": label,
            "kind": kind,
            "file_type": field("file_type"),
            "source_file": field("source_file"),
            "source_location": field("source_location"),
            "metadata": metadata,
            "provenance": provenance,
            "original_ids": original_ids,
            "aliases": sorted(o for o in original_ids if o != canonical_id),
            "stage2": pick_stage(stage2_raws, s2_canonical),
            "stage3": pick_stage(stage3_raws, s3_canonical),
            "stage2_by_id": {oid: _copy_raw(r) for oid, r in sorted(stage2_raws.items())},
            "stage3_by_id": {oid: _copy_raw(r) for oid, r in sorted(stage3_raws.items())},
            "raw_by_id": raw_by_id,
            "unresolved_refs": [],
        }

    def canonical_of(node_id):
        return original_to_canonical.get(node_id, node_id)

    edges = []
    edge_index = {}
    duplicate_edges_removed = 0
    for provenance, graph in (("stage2", g2), ("stage3", g3)):
        for raw_edge in _node_list(graph, "edges"):
            if not isinstance(raw_edge, dict):
                continue
            source = raw_edge.get("source")
            target = raw_edge.get("target")
            if not isinstance(source, str) or not source:
                continue
            if not isinstance(target, str) or not target:
                continue
            unified = {
                "source": source,
                "target": target,
                "canonical_source": canonical_of(source),
                "canonical_target": canonical_of(target),
                "relation": raw_edge.get("relation"),
                "confidence": raw_edge.get("confidence"),
                "provenance": provenance,
                "provenances": [provenance],
                "source_file": raw_edge.get("source_file"),
                "source_location": raw_edge.get("source_location"),
                "evidence": raw_edge.get("evidence"),
                "reason": raw_edge.get("reason"),
            }
            dedupe_key = (
                unified["canonical_source"],
                unified["canonical_target"],
                unified["relation"],
                unified["source_file"],
                unified["source_location"],
                unified["confidence"],
                source,
                target,
            )
            existing = edge_index.get(dedupe_key)
            if existing is not None:
                duplicate_edges_removed += 1
                merged_prov = sorted(set(existing["provenances"]) | {provenance})
                existing["provenances"] = merged_prov
                if len(merged_prov) > 1:
                    existing["provenance"] = merged_prov
                continue
            edge_index[dedupe_key] = unified
            edges.append(unified)

    def adjacency_sort_key(edge, other):
        return (
            _s(edge.get("relation")),
            _s(other),
            _s(edge.get("source_file")),
            _s(edge.get("source_location")),
            _s(edge.get("source")),
            _s(edge.get("target")),
            _s(edge.get("confidence")),
        )

    forward = collections.defaultdict(list)
    reverse = collections.defaultdict(list)
    for edge in edges:
        forward[edge["canonical_source"]].append(edge)
        reverse[edge["canonical_target"]].append(edge)
    forward = {
        key: sorted(value, key=lambda e: adjacency_sort_key(e, e["canonical_target"]))
        for key, value in sorted(forward.items())
    }
    reverse = {
        key: sorted(value, key=lambda e: adjacency_sort_key(e, e["canonical_source"]))
        for key, value in sorted(reverse.items())
    }
    for canonical_id in nodes:
        forward.setdefault(canonical_id, [])
        reverse.setdefault(canonical_id, [])

    unresolved = []
    for provenance, graph in (("stage2", g2), ("stage3", g3)):
        for raw_entry in _node_list(graph, "unresolved"):
            if not isinstance(raw_entry, dict):
                continue
            tagged = dict(raw_entry)
            tagged["provenance"] = provenance
            unresolved.append(tagged)

    unresolved_by_file = collections.defaultdict(list)
    for entry in unresolved:
        source_file = entry.get("source_file")
        if source_file is not None:
            unresolved_by_file[source_file].append(entry)
    for record in nodes.values():
        record["unresolved_refs"] = list(unresolved_by_file.get(record.get("source_file"), []))

    distinct_after_id_merge = len(set(s2_by_id) | set(s3_by_id))
    alias_pair_total = len(tscn_paths) + len(gd_paths)
    nodes_by_kind = collections.Counter(rec.get("kind") for rec in nodes.values())
    edges_by_relation = collections.Counter(edge.get("relation") for edge in edges)
    unresolved_by_kind = collections.Counter(entry.get("kind") for entry in unresolved)

    stats = {
        "stage2_nodes": len(s2_by_id),
        "stage3_nodes": len(s3_by_id),
        "raw_total": len(s2_by_id) + len(s3_by_id),
        "shared_script_ids": len(shared_script_ids),
        "shared_script_id_list": shared_script_ids,
        "distinct_logical_nodes": distinct_after_id_merge,
        "distinct_after_id_merge": distinct_after_id_merge,
        "logical_after_alias": distinct_after_id_merge - alias_pair_total,
        "alias_pairs": {"tscn_pairs": len(tscn_paths), "gd_pairs": len(gd_paths)},
        "alias_pairs_total": alias_pair_total,
        "edges_total": len(edges),
        "duplicate_edges_removed": duplicate_edges_removed,
        "unresolved_total": len(unresolved),
        "unresolved_by_kind": dict(sorted(unresolved_by_kind.items(), key=lambda kv: _s(kv[0]))),
        "nodes_by_kind_canonical": dict(sorted(nodes_by_kind.items(), key=lambda kv: _s(kv[0]))),
        "edges_by_relation": dict(sorted(edges_by_relation.items(), key=lambda kv: _s(kv[0]))),
    }

    return {
        "nodes": nodes,
        "edges": edges,
        "forward": forward,
        "reverse": reverse,
        "unresolved": unresolved,
        "stats": stats,
        "original_to_canonical": original_to_canonical,
        "alias_map": alias_map,
    }


def _suggestions(model, text, limit=10):
    term = _s(text).strip().lower()
    if not term:
        return []
    normalized = _normalize_path(text).lower()
    pool = {term, normalized} if normalized != term else {term}
    found = []
    for canonical_id in sorted(model.get("nodes", {})):
        record = model["nodes"][canonical_id]
        haystacks = [canonical_id, _s(record.get("label")), _s(record.get("source_file"))]
        haystacks.extend(_s(o) for o in record.get("original_ids", []))
        lowered = [h.lower() for h in haystacks]
        if any(needle in hay for needle in pool for hay in lowered):
            found.append(canonical_id)
            if len(found) >= limit:
                break
    return found


def _kind_matches(record, expected_kinds):
    if not expected_kinds:
        return True
    return record.get("kind") in expected_kinds


def resolve_entity(model, text, expected_kinds=None):
    """Resolve exact id, alias, or normalized path to one canonical id.

    Never silently picks among multiple candidates: raises AmbiguousMatch
    listing them, or NotFoundHint with up to 10 substring suggestions.
    """
    nodes = model.get("nodes", {})
    mapping = model.get("original_to_canonical", {})
    original_text = _s(text)

    exact_candidates = set()
    if original_text in nodes:
        exact_candidates.add(original_text)
    if original_text in mapping:
        exact_candidates.add(mapping[original_text])
    if exact_candidates:
        filtered = {
            cid for cid in exact_candidates
            if cid in nodes and _kind_matches(nodes[cid], expected_kinds)
        }
        if len(filtered) == 1:
            return next(iter(filtered))
        if len(filtered) > 1:
            raise AmbiguousMatch(original_text, sorted(filtered))

    normalized = _normalize_path(original_text)
    candidates = set()
    for prefix in ("script:", "scene:", "resource:"):
        probe = prefix + normalized
        if probe in mapping:
            candidates.add(mapping[probe])
        elif probe in nodes:
            candidates.add(probe)
    for canonical_id, record in nodes.items():
        source_file = record.get("source_file")
        if source_file is not None and _normalize_path(source_file) == normalized:
            candidates.add(canonical_id)
    filtered = {
        cid for cid in candidates
        if cid in nodes and _kind_matches(nodes[cid], expected_kinds)
    }
    if len(filtered) == 1:
        return next(iter(filtered))
    if len(filtered) > 1:
        raise AmbiguousMatch(original_text, sorted(filtered))
    raise NotFoundHint(original_text, _suggestions(model, original_text))


def _canonical_for_query(model, entity, expected_kinds=None):
    nodes = model.get("nodes", {})
    mapping = model.get("original_to_canonical", {})
    text = _s(entity)
    if text in nodes:
        if _kind_matches(nodes[text], expected_kinds):
            return text
        raise NotFoundHint(text, _suggestions(model, text))
    if text in mapping:
        canonical_id = mapping[text]
        if canonical_id in nodes and _kind_matches(nodes[canonical_id], expected_kinds):
            return canonical_id
        raise NotFoundHint(text, _suggestions(model, text))
    return resolve_entity(model, text, expected_kinds)


def _record_or_stub(model, canonical_id):
    record = model.get("nodes", {}).get(canonical_id)
    if record is not None:
        return record
    return {
        "id": canonical_id,
        "label": canonical_id,
        "kind": _kind_hint(canonical_id),
        "file_type": None,
        "source_file": None,
        "source_location": None,
        "metadata": {},
        "provenance": [],
        "original_ids": [canonical_id],
        "aliases": [],
        "stage2": None,
        "stage3": None,
        "stage2_by_id": {},
        "stage3_by_id": {},
        "raw_by_id": {},
        "unresolved_refs": [],
    }


def _record_kind(model, canonical_id):
    record = model.get("nodes", {}).get(canonical_id)
    if record is not None and record.get("kind"):
        return record.get("kind")
    return _kind_hint(canonical_id)


def _public_edge(edge):
    public = {
        "source": edge.get("source"),
        "target": edge.get("target"),
        "canonical_source": edge.get("canonical_source"),
        "canonical_target": edge.get("canonical_target"),
        "relation": edge.get("relation"),
        "confidence": edge.get("confidence"),
        "provenance": edge.get("provenance"),
        "source_file": edge.get("source_file"),
        "source_location": edge.get("source_location"),
        "evidence": edge.get("evidence"),
    }
    if edge.get("reason") is not None:
        public["reason"] = edge.get("reason")
    provenances = edge.get("provenances")
    if isinstance(provenances, list) and len(provenances) > 1:
        public["provenances"] = list(provenances)
    return public


def _out_entry(model, edge):
    entry = _public_edge(edge)
    entry["target_canonical"] = edge.get("canonical_target")
    entry["target_kind"] = _record_kind(model, edge.get("canonical_target"))
    return entry


def _in_entry(model, edge):
    entry = _public_edge(edge)
    entry["source_canonical"] = edge.get("canonical_source")
    entry["source_kind"] = _record_kind(model, edge.get("canonical_source"))
    return entry


def _identity(record):
    return {
        "canonical_id": record.get("id"),
        "id": record.get("id"),
        "label": record.get("label"),
        "kind": record.get("kind"),
        "file_type": record.get("file_type"),
        "source_file": record.get("source_file"),
        "source_location": record.get("source_location"),
        "provenance": list(record.get("provenance", [])),
        "original_ids": list(record.get("original_ids", [])),
        "aliases": list(record.get("aliases", [])),
        "metadata": record.get("metadata", {}),
    }


def _collect_metadata_dicts(record):
    collected = []
    seen = set()

    def add(meta):
        if isinstance(meta, dict) and id(meta) not in seen:
            seen.add(id(meta))
            collected.append(meta)

    add(record.get("metadata"))
    meta = record.get("metadata")
    if isinstance(meta, dict):
        add(meta.get("stage3_stub"))
    for key in ("stage2", "stage3"):
        raw = record.get(key)
        if isinstance(raw, dict):
            add(raw.get("metadata"))
    for prov_map in (record.get("stage2_by_id", {}), record.get("stage3_by_id", {})):
        if isinstance(prov_map, dict):
            for raw in prov_map.values():
                if isinstance(raw, dict):
                    add(raw.get("metadata"))
    return collected


def _mismatch_warnings(record):
    warnings = []
    seen = set()
    for meta in _collect_metadata_dicts(record):
        for key in sorted(meta, key=_s):
            value = meta.get(key)
            if "mismatch" in _s(key).lower() and value is True:
                if key == "sha256_mismatch_vs_stage2":
                    message = (
                        "WARNING sha256_mismatch_vs_stage2=true: Stage 3 reports "
                        "current_sha256 differs from stage2_sha256 "
                        "(current_sha256=%s, stage2_sha256=%s)"
                        % (_s(meta.get("current_sha256")), _s(meta.get("stage2_sha256")))
                    )
                else:
                    message = "WARNING %s=true in metadata" % key
                if message not in seen:
                    seen.add(message)
                    warnings.append(message)
    return warnings


def owning_scene(model, scene_node_id):
    """Resolve a scene_node canonical id to its owning scene canonical id.

    Walks reverse parent_child edges to the root node, then reverse
    has_root_node to the scene. Returns None when no chain exists.
    """
    reverse = model.get("reverse", {})
    start = _s(scene_node_id)
    if start in model.get("nodes", {}) and model["nodes"][start].get("kind") == "scene":
        return start
    current = start
    visited = {current}
    while True:
        parents = [
            e for e in reverse.get(current, [])
            if e.get("relation") == "parent_child"
        ]
        if not parents:
            break
        parent = parents[0].get("canonical_source")
        if not parent or parent in visited:
            break
        visited.add(parent)
        current = parent
    roots = [
        e for e in reverse.get(current, [])
        if e.get("relation") == "has_root_node"
    ]
    if roots:
        return roots[0].get("canonical_source")
    return None


def _is_unresolved_node(model, record):
    raw_by_id = record.get("raw_by_id", {})
    if isinstance(raw_by_id, dict):
        for per_prov in raw_by_id.values():
            if isinstance(per_prov, dict):
                for raw in per_prov.values():
                    meta = raw.get("metadata") if isinstance(raw, dict) else None
                    if isinstance(meta, dict) and meta.get("exists") is False:
                        return True
    for key in ("stage2", "stage3"):
        raw = record.get(key)
        if isinstance(raw, dict):
            meta = raw.get("metadata")
            if isinstance(meta, dict) and meta.get("exists") is False:
                return True
    if record.get("unresolved_refs"):
        return True
    source_file = record.get("source_file")
    if source_file is not None:
        # unresolved_refs is precomputed by source_file in build_unified;
        # recompute defensively for hand-built models.
        if record.get("unresolved_refs"):
            return True
        for entry in model.get("unresolved", []):
            if entry.get("source_file") == source_file:
                return True
    return False


def _unresolved_for_record(model, record):
    source_file = record.get("source_file")
    if record.get("unresolved_refs"):
        return list(record.get("unresolved_refs"))
    if source_file is None:
        return []
    return [e for e in model.get("unresolved", []) if e.get("source_file") == source_file]


def inspect_script(model, cid):
    """Inspect one script canonical node: identity, outgoing, incoming."""
    canonical_id = _canonical_for_query(model, cid, {"script"})
    record = _record_or_stub(model, canonical_id)
    forward = model.get("forward", {}).get(canonical_id, [])
    reverse = model.get("reverse", {}).get(canonical_id, [])

    declares = {"function": [], "signal": [], "class": [], "other": []}
    outgoing = {
        "extends": [],
        "depends_on_autoload": [],
        "preloads": [],
        "loads": [],
        "references": [],
    }
    other_outgoing = collections.defaultdict(list)
    for edge in forward:
        relation = edge.get("relation")
        if relation == "declares":
            target_id = edge.get("canonical_target")
            target_record = model.get("nodes", {}).get(target_id)
            target_kind = _record_kind(model, target_id)
            entry = {
                "id": target_id,
                "target_canonical": target_id,
                "original_id": edge.get("target"),
                "kind": target_kind,
                "label": target_record.get("label") if target_record else target_id,
                "confidence": edge.get("confidence"),
                "provenance": edge.get("provenance"),
                "source_file": edge.get("source_file"),
                "source_location": edge.get("source_location"),
                "evidence": edge.get("evidence"),
            }
            bucket = target_kind if target_kind in declares else "other"
            declares[bucket].append(entry)
        elif relation in outgoing:
            outgoing[relation].append(_out_entry(model, edge))
        else:
            other_outgoing[_s(relation)].append(_out_entry(model, edge))
    for bucket in declares.values():
        bucket.sort(key=lambda e: _s(e.get("id")))
    outgoing_block = {"declares": declares}
    outgoing_block.update(outgoing)
    outgoing_block["other"] = {
        key: other_outgoing[key] for key in sorted(other_outgoing)
    }

    attaches = []
    other_incoming = collections.defaultdict(list)
    for edge in reverse:
        relation = edge.get("relation")
        if relation == "attaches_script":
            source_id = edge.get("canonical_source")
            source_record = model.get("nodes", {}).get(source_id)
            entry = _in_entry(model, edge)
            entry["scene_node"] = source_id
            entry["scene_node_label"] = (
                source_record.get("label") if source_record else source_id
            )
            entry["owning_scene"] = owning_scene(model, source_id)
            attaches.append(entry)
        else:
            other_incoming[_s(relation)].append(_in_entry(model, edge))

    return {
        "entity": canonical_id,
        "identity": _identity(record),
        "warnings": _mismatch_warnings(record),
        "outgoing": outgoing_block,
        "incoming": {
            "attaches_script": attaches,
            "other": {key: other_incoming[key] for key in sorted(other_incoming)},
        },
        "source_file_unresolved_entries": _unresolved_for_record(model, record),
    }


def _scene_header(record):
    stage3_raw = record.get("stage3")
    meta = {}
    if isinstance(stage3_raw, dict) and isinstance(stage3_raw.get("metadata"), dict):
        meta = stage3_raw.get("metadata")
    else:
        merged = record.get("metadata", {})
        if isinstance(merged, dict):
            stub = merged.get("stage3_stub")
            meta = stub if isinstance(stub, dict) else merged
    wanted = (
        "load_steps_declared",
        "load_steps_expected",
        "load_steps",
        "format",
        "uid",
        "parse_status",
        "load_steps_mismatch",
    )
    header = {}
    for key in wanted:
        if key in meta:
            header[key] = meta.get(key)
    return header


def _scene_root_and_hierarchy(model, canonical_id):
    forward = model.get("forward", {})
    root_edges = [
        e for e in forward.get(canonical_id, [])
        if e.get("relation") == "has_root_node"
    ]
    root_id = root_edges[0].get("canonical_target") if root_edges else None
    depth_by_node = {}
    if root_id is not None:
        queue = collections.deque([root_id])
        depth_by_node[root_id] = 0
        while queue:
            current = queue.popleft()
            children = [
                e.get("canonical_target")
                for e in forward.get(current, [])
                if e.get("relation") == "parent_child"
            ]
            for child in sorted(set(children), key=_s):
                if child not in depth_by_node:
                    depth_by_node[child] = depth_by_node[current] + 1
                    queue.append(child)
    hierarchy = []
    for node_id, depth in sorted(depth_by_node.items(), key=lambda kv: (kv[1], _s(kv[0]))):
        record = _record_or_stub(model, node_id)
        meta = record.get("metadata", {}) if isinstance(record.get("metadata"), dict) else {}
        grouped = collections.defaultdict(list)
        for edge in forward.get(node_id, []):
            grouped[_s(edge.get("relation"))].append(_out_entry(model, edge))
        hierarchy.append(
            {
                "depth": depth,
                "id": node_id,
                "scene_node": node_id,
                "label": record.get("label"),
                "node_type": meta.get("node_type"),
                "node_name": meta.get("node_name"),
                "source_location": record.get("source_location"),
                "outgoing": {key: grouped[key] for key in sorted(grouped)},
                "attaches_script": grouped.get("attaches_script", []),
                "references_resource": grouped.get("references_resource", []),
                "references_subresource": grouped.get("references_subresource", []),
                "connects_signal": grouped.get("connects_signal", []),
            }
        )
    return root_id, hierarchy


def inspect_scene(model, cid):
    """Inspect one scene canonical node: header, hierarchy, ext resources."""
    canonical_id = _canonical_for_query(model, cid, {"scene", "resource"})
    record = _record_or_stub(model, canonical_id)
    forward = model.get("forward", {}).get(canonical_id, [])
    reverse = model.get("reverse", {}).get(canonical_id, [])
    root_id, hierarchy = _scene_root_and_hierarchy(model, canonical_id)

    ext_entries = []
    type_counter = collections.Counter()
    for edge in forward:
        if edge.get("relation") != "declares_ext_resource":
            continue
        entry = _out_entry(model, edge)
        target_record = model.get("nodes", {}).get(edge.get("canonical_target"))
        ext_type = "unknown"
        if target_record is not None:
            tmeta = target_record.get("metadata", {})
            if isinstance(tmeta, dict):
                for key in ("type", "ext_type", "resource_type"):
                    if tmeta.get(key):
                        ext_type = _s(tmeta.get(key))
                        break
        entry["ext_type"] = ext_type
        type_counter[ext_type] += 1
        ext_entries.append(entry)

    inbound_stage2 = []
    for edge in reverse:
        prov = edge.get("provenance")
        prov_list = prov if isinstance(prov, list) else [prov]
        if "stage2" in prov_list:
            inbound_stage2.append(_in_entry(model, edge))

    unresolved = _unresolved_for_record(model, record)
    warnings = _mismatch_warnings(record)
    for entry in unresolved:
        if entry.get("kind") == "malformed_header":
            message = "WARNING malformed_header: %s (%s)" % (
                _s(entry.get("reason")), _s(entry.get("evidence"))
            )
            if message not in warnings:
                warnings.append(message)

    identity = _identity(record)
    identity["header"] = _scene_header(record)
    return {
        "entity": canonical_id,
        "identity": identity,
        "warnings": warnings,
        "root_node": root_id,
        "hierarchy": hierarchy,
        "scene_node_count": len(hierarchy),
        "declares_ext_resource": {
            "count": len(ext_entries),
            "types": dict(sorted(type_counter.items())),
            "ext_resources": sorted(
                {_s(e.get("target_canonical")) for e in ext_entries}
            ),
            "entries": ext_entries,
        },
        "inbound_stage2": inbound_stage2,
        "source_file_unresolved_entries": unresolved,
    }


def _via_public(edge):
    return _public_edge(edge)


_CONFIDENCE_RANK = {"EXTRACTED": 0, "INFERRED": 1, "AMBIGUOUS": 2}


def _confidence_rank(confidence):
    return _CONFIDENCE_RANK.get(confidence, 3)


def _numeric_line(value):
    text = _s(value).strip()
    digits = ""
    in_digits = False
    for ch in text:
        if ch.isdigit():
            digits += ch
            in_digits = True
        elif in_digits:
            break
    return int(digits) if digits else 0


def _candidate_effective_rank(confidences):
    if not confidences:
        return 3
    return max(_confidence_rank(conf) for conf in confidences)


def _candidate_base_key(candidate):
    via = candidate["via"]
    prov = via.get("provenance")
    if isinstance(prov, list):
        prov_text = ",".join(_s(part) for part in prov)
    else:
        prov_text = _s(prov)
    declares = via.get("declares_edge")
    extends = via.get("extends_edge")
    if not isinstance(declares, dict):
        declares = {}
    if not isinstance(extends, dict):
        extends = {}
    return (
        _candidate_effective_rank(candidate["confidences"]),
        _s(via.get("relation")),
        _s(via.get("canonical_source")),
        _s(via.get("source_file")),
        _numeric_line(via.get("source_location")),
        _s(via.get("canonical_target")),
        _s(via.get("source")),
        _s(via.get("target")),
        _s(via.get("source_location")),
        prov_text,
        _s(via.get("via_class")),
        _s(declares.get("confidence")),
        _s(declares.get("source_location")),
        _s(extends.get("confidence")),
        _s(extends.get("source_location")),
        _s(candidate.get("parent_id")),
    )


def _via_edges_sort_key(candidate):
    return _candidate_base_key(candidate)


def _via_selection_key(candidate):
    return (0 if candidate["qualifying"] else 1,) + _candidate_base_key(candidate)


def _descendant_scene_node_ids(model, scene_id):
    root_id, hierarchy = _scene_root_and_hierarchy(model, scene_id)
    ids = [entry["id"] for entry in hierarchy]
    if root_id is not None and root_id not in ids:
        ids.append(root_id)
    if not ids:
        for edge in model.get("forward", {}).get(scene_id, []):
            if edge.get("relation") == "has_root_node":
                target = edge.get("canonical_target")
                if target and target not in ids:
                    ids.append(target)
    return ids


def impact(model, cid, mode, max_depth=None):
    """Static reverse-reachability impact from one canonical entity.

    Modes: "script", "scene", "resource". See module spec: script mode
    excludes reverse depends_on_autoload and adds extends-through-class;
    scene mode excludes structural has_root_node/parent_child edges from
    the reached list; resource mode uses its fixed relation set and also
    traverses scene_node -> owning scene (reverse has_root_node) and
    scene -> attached scripts of every descendant scene_node.
    """
    if mode not in ("script", "scene", "resource"):
        raise ValueError("impact mode must be script, scene, or resource, got %r" % (mode,))
    if max_depth is not None and max_depth < 0:
        raise ValueError("max_depth must be >= 0")
    expected = {"script"} if mode == "script" else ({"scene", "resource"} if mode == "scene" else None)
    start = _canonical_for_query(model, cid, expected)
    forward = model.get("forward", {})
    reverse = model.get("reverse", {})

    info = {
        start: {
            "depth": 0,
            "via": None,
            "via_edges": [],
            "potential": False,
            "all_extracted": True,
            "via_class": None,
        }
    }

    def neighbors_for(current):
        neighbors = []
        if mode == "script":
            for edge in reverse.get(current, []):
                if edge.get("relation") in SCRIPT_IMPACT_RELATIONS:
                    neighbors.append(
                        (edge.get("canonical_source"), _via_public(edge),
                         [edge.get("confidence")], None)
                    )
            current_record = model.get("nodes", {}).get(current)
            if current_record is not None and current_record.get("kind") == "script":
                for decl_edge in forward.get(current, []):
                    if decl_edge.get("relation") != "declares":
                        continue
                    class_id = decl_edge.get("canonical_target")
                    if _record_kind(model, class_id) != "class":
                        continue
                    for ext_edge in reverse.get(class_id, []):
                        if ext_edge.get("relation") != "extends":
                            continue
                        via = {
                            "relation": "extends_via_class",
                            "via_class": class_id,
                            "confidence": ext_edge.get("confidence"),
                            "provenance": ext_edge.get("provenance"),
                            "source": ext_edge.get("source"),
                            "target": ext_edge.get("target"),
                            "canonical_source": ext_edge.get("canonical_source"),
                            "canonical_target": ext_edge.get("canonical_target"),
                            "source_file": ext_edge.get("source_file"),
                            "source_location": ext_edge.get("source_location"),
                            "evidence": ext_edge.get("evidence"),
                            "declares_edge": _public_edge(decl_edge),
                            "extends_edge": _public_edge(ext_edge),
                        }
                        neighbors.append(
                            (
                                ext_edge.get("canonical_source"),
                                via,
                                [decl_edge.get("confidence"), ext_edge.get("confidence")],
                                class_id,
                            )
                        )
        elif mode == "scene":
            for edge in reverse.get(current, []):
                if edge.get("relation") in SCENE_STRUCTURAL_RELATIONS:
                    continue
                neighbors.append(
                    (edge.get("canonical_source"), _via_public(edge),
                     [edge.get("confidence")], None)
                )
        else:
            for edge in reverse.get(current, []):
                if edge.get("relation") in RESOURCE_IMPACT_RELATIONS:
                    neighbors.append(
                        (edge.get("canonical_source"), _via_public(edge),
                         [edge.get("confidence")], None)
                    )
            current_kind = _record_kind(model, current)
            if current_kind == "scene_node":
                for edge in reverse.get(current, []):
                    if edge.get("relation") == "has_root_node":
                        neighbors.append(
                            (edge.get("canonical_source"), _via_public(edge),
                             [edge.get("confidence")], None)
                        )
            elif current_kind == "scene":
                for descendant_id in _descendant_scene_node_ids(model, current):
                    for edge in forward.get(descendant_id, []):
                        if edge.get("relation") == "attaches_script":
                            neighbors.append(
                                (edge.get("canonical_target"), _via_public(edge),
                                 [edge.get("confidence")], None)
                            )
        return neighbors

    current_layer = [start]
    depth = 0
    while current_layer and (max_depth is None or depth < max_depth):
        candidates_by_next = {}
        for parent_id in current_layer:
            parent_all_extracted = bool(info[parent_id]["all_extracted"])
            for next_id, via, confidences, via_class in neighbors_for(parent_id):
                if not next_id or next_id in info:
                    continue
                qualifying = parent_all_extracted and all(
                    conf == "EXTRACTED" for conf in confidences
                )
                candidate = {
                    "next_id": next_id,
                    "via": via,
                    "confidences": list(confidences),
                    "via_class": via_class,
                    "parent_id": parent_id,
                    "qualifying": qualifying,
                }
                candidates_by_next.setdefault(next_id, []).append(candidate)
        if not candidates_by_next:
            break
        next_layer = []
        for next_id in sorted(candidates_by_next):
            candidates = candidates_by_next[next_id]
            all_extracted = any(item["qualifying"] for item in candidates)
            ordered_candidates = sorted(candidates, key=_via_edges_sort_key)
            via_edges = [item["via"] for item in ordered_candidates]
            selected = min(candidates, key=_via_selection_key)
            info[next_id] = {
                "depth": depth + 1,
                "via": selected["via"],
                "via_edges": via_edges,
                "potential": not all_extracted,
                "all_extracted": all_extracted,
                "via_class": selected["via_class"],
            }
            next_layer.append(next_id)
        current_layer = next_layer
        depth += 1

    reached = []
    for node_id, node_info in info.items():
        if node_id == start:
            continue
        record = _record_or_stub(model, node_id)
        potential = bool(node_info["potential"])
        entry = {
            "id": node_id,
            "kind": record.get("kind"),
            "label": record.get("label"),
            "source_file": record.get("source_file"),
            "provenance": list(record.get("provenance", [])),
            "depth": node_info["depth"],
            "direct": node_info["depth"] == 1,
            "indirect": node_info["depth"] >= 2,
            "potential": potential,
            "confirmed": not potential,
            "unresolved": _is_unresolved_node(model, record),
            "via": node_info["via"],
            "via_edges": list(node_info.get("via_edges", [])),
        }
        if node_info.get("via_class"):
            entry["via_class"] = node_info["via_class"]
        if record.get("kind") == "scene_node":
            entry["owning_scene"] = owning_scene(model, node_id)
        reached.append(entry)
    reached.sort(key=lambda e: (e.get("depth"), _s(e.get("id"))))

    by_depth = collections.Counter(e["depth"] for e in reached)
    summary = {
        "total_reached": len(reached),
        "direct": sum(1 for e in reached if e["direct"]),
        "indirect": sum(1 for e in reached if e["indirect"]),
        "potential": sum(1 for e in reached if e["potential"]),
        "confirmed": sum(1 for e in reached if e["confirmed"]),
        "unresolved_nodes": sum(1 for e in reached if e["unresolved"]),
        "by_depth": {_s(d): c for d, c in sorted(by_depth.items())},
        "by_kind": dict(sorted(collections.Counter(_s(e.get("kind")) for e in reached).items())),
    }
    result = {
        "entity": start,
        "mode": mode,
        "max_depth": max_depth,
        "reached": reached,
        "summary": summary,
        "disclaimer": DISCLAIMER,
    }
    if mode == "script":
        contained = []
        for edge in forward.get(start, []):
            if edge.get("relation") == "declares":
                contained.append(_out_entry(model, edge))
        result["contained"] = contained
    if mode == "scene":
        root_id, hierarchy = _scene_root_and_hierarchy(model, start)
        uses = []
        use_sources = [start] + [h["id"] for h in hierarchy]
        seen_use = set()
        for source_id in use_sources:
            for edge in forward.get(source_id, []):
                if edge.get("relation") not in SCENE_USE_RELATIONS:
                    continue
                key = (
                    edge.get("canonical_source"), edge.get("canonical_target"),
                    edge.get("relation"), edge.get("source_file"),
                    edge.get("source_location"),
                )
                if key in seen_use:
                    continue
                seen_use.add(key)
                uses.append(_out_entry(model, edge))
        result["uses"] = uses
        result["structure"] = {
            "root_node": root_id,
            "scene_node_count": len(hierarchy),
            "scene_nodes": [h["id"] for h in hierarchy],
            "hierarchy": [
                {"depth": h["depth"], "id": h["id"], "node_type": h.get("node_type")}
                for h in hierarchy
            ],
        }
    return result


def find_path(model, a, b, max_depth=None, undirected=False):
    """BFS path between two entities over canonical adjacency.

    Alias pseudo-steps are inserted when an edge original endpoint differs
    from its canonical endpoint; alias steps are depth-neutral.
    """
    if max_depth is not None and max_depth < 0:
        raise ValueError("max_depth must be >= 0")
    start = _canonical_for_query(model, a, None)
    goal = _canonical_for_query(model, b, None)
    forward = model.get("forward", {})
    reverse = model.get("reverse", {})

    if start == goal:
        return {
            "found": True,
            "from": start,
            "to": goal,
            "depth": 0,
            "alias_steps": 0,
            "displayed_steps": 0,
            "max_depth": max_depth,
            "undirected": bool(undirected),
            "steps": [],
            "nodes": [start],
        }

    parent = {start: None}
    depth_by_node = {start: 0}
    all_extracted_by_node = {start: True}
    via_by_node = {}
    queue = collections.deque([start])
    goal_depth = None
    while queue:
        current = queue.popleft()
        current_depth = depth_by_node[current]
        if goal_depth is not None and current_depth >= goal_depth:
            break
        if max_depth is not None and current_depth >= max_depth:
            continue
        neighbors = []
        for edge in forward.get(current, []):
            neighbors.append((edge.get("canonical_target"), edge, "forward"))
        if undirected:
            for edge in reverse.get(current, []):
                neighbors.append((edge.get("canonical_source"), edge, "reverse"))
        neighbors.sort(
            key=lambda item: (
                _s(item[1].get("relation")),
                _s(item[0]),
                _s(item[1].get("source_file")),
                _s(item[1].get("source_location")),
                _s(item[2]),
                _s(item[1].get("source")),
                _s(item[1].get("target")),
                _s(item[1].get("confidence")),
            )
        )
        current_all_extracted = all_extracted_by_node.get(current, False)
        for next_id, edge, direction in neighbors:
            if not next_id:
                continue
            candidate_all_extracted = (
                current_all_extracted and edge.get("confidence") == "EXTRACTED"
            )
            if next_id in parent:
                if (
                    depth_by_node.get(next_id) == current_depth + 1
                    and candidate_all_extracted
                    and not all_extracted_by_node.get(next_id, False)
                ):
                    parent[next_id] = current
                    via_by_node[next_id] = (edge, direction)
                    all_extracted_by_node[next_id] = True
                continue
            parent[next_id] = current
            depth_by_node[next_id] = current_depth + 1
            all_extracted_by_node[next_id] = candidate_all_extracted
            via_by_node[next_id] = (edge, direction)
            queue.append(next_id)
            if next_id == goal:
                goal_depth = current_depth + 1

    if goal not in parent:
        return {
            "found": False,
            "from": start,
            "to": goal,
            "depth": None,
            "alias_steps": 0,
            "displayed_steps": 0,
            "max_depth": max_depth,
            "undirected": bool(undirected),
            "steps": [],
            "nodes": [],
        }

    chain_nodes = []
    cursor = goal
    chain_edges = []
    while cursor != start:
        chain_nodes.append(cursor)
        chain_edges.append(via_by_node[cursor])
        cursor = parent[cursor]
    chain_nodes.append(start)
    chain_nodes.reverse()
    chain_edges.reverse()

    steps = []
    for edge, direction in chain_edges:
        if direction == "forward":
            orig_from = edge.get("source")
            orig_to = edge.get("target")
            canon_from = edge.get("canonical_source")
            canon_to = edge.get("canonical_target")
        else:
            orig_from = edge.get("target")
            orig_to = edge.get("source")
            canon_from = edge.get("canonical_target")
            canon_to = edge.get("canonical_source")
        if orig_from != canon_from:
            steps.append(
                {
                    "from": canon_from,
                    "to": orig_from,
                    "relation": "alias",
                    "confidence": "EXTRACTED",
                    "provenance": edge.get("provenance"),
                    "source_file": edge.get("source_file"),
                    "source_location": edge.get("source_location"),
                    "evidence": "alias %s -> %s" % (_s(orig_from), _s(canon_from)),
                    "direction": direction,
                }
            )
        steps.append(
            {
                "from": orig_from,
                "to": orig_to,
                "relation": edge.get("relation"),
                "confidence": edge.get("confidence"),
                "provenance": edge.get("provenance"),
                "source_file": edge.get("source_file"),
                "source_location": edge.get("source_location"),
                "evidence": edge.get("evidence"),
                "direction": direction,
                "original_source": edge.get("source"),
                "original_target": edge.get("target"),
                "canonical_source": canon_from,
                "canonical_target": canon_to,
            }
        )
        if orig_to != canon_to:
            steps.append(
                {
                    "from": orig_to,
                    "to": canon_to,
                    "relation": "alias",
                    "confidence": "EXTRACTED",
                    "provenance": edge.get("provenance"),
                    "source_file": edge.get("source_file"),
                    "source_location": edge.get("source_location"),
                    "evidence": "alias %s -> %s" % (_s(orig_to), _s(canon_to)),
                    "direction": direction,
                }
            )
    return {
        "found": True,
        "from": start,
        "to": goal,
        "depth": len(chain_edges),
        "alias_steps": sum(1 for step in steps if step.get("relation") == "alias"),
        "displayed_steps": len(steps),
        "max_depth": max_depth,
        "undirected": bool(undirected),
        "steps": steps,
        "nodes": chain_nodes,
    }


def search(model, term, kind=None, limit=100):
    """Case-insensitive substring search over canonical model nodes."""
    needle = _s(term).lower()
    if limit is None:
        limit = 100
    if limit < 0:
        limit = 0
    matches = []
    if needle.strip():
        for canonical_id in sorted(model.get("nodes", {})):
            record = model["nodes"][canonical_id]
            if kind is not None and record.get("kind") != kind:
                continue
            haystacks = [
                canonical_id,
                _s(record.get("label")),
                _s(record.get("source_file")),
            ]
            haystacks.extend(_s(o) for o in record.get("original_ids", []))
            if any(needle in h.lower() for h in haystacks):
                matches.append(
                    {
                        "id": canonical_id,
                        "kind": record.get("kind"),
                        "label": record.get("label"),
                        "source_file": record.get("source_file"),
                        "provenance": list(record.get("provenance", [])),
                    }
                )
    total = len(matches)
    limited = matches[:limit]
    return {
        "matches": limited,
        "total": total,
        "truncated": total > len(limited),
        "limit": limit,
    }


def _fmt_edge_line(edge, other_key):
    other = edge.get(other_key)
    return "%s | %s | %s | %s:%s | %s -> %s | %s" % (
        _s(edge.get("relation")),
        _s(edge.get("confidence")),
        _s(edge.get("provenance")),
        _s(edge.get("source_file")),
        _s(edge.get("source_location")),
        _s(edge.get("canonical_source")), _s(edge.get("canonical_target")),
        _s(other) if other is not None else "",
    )


def _format_identity(lines, identity):
    lines.append("ENTITY %s" % _s(identity.get("canonical_id")))
    lines.append("kind: %s" % _s(identity.get("kind")))
    lines.append("label: %s" % _s(identity.get("label")))
    lines.append("file_type: %s" % _s(identity.get("file_type")))
    lines.append("source_file: %s" % _s(identity.get("source_file")))
    lines.append("source_location: %s" % _s(identity.get("source_location")))
    lines.append("provenance: %s" % ",".join(identity.get("provenance", [])))
    lines.append("original_ids: %s" % ", ".join(identity.get("original_ids", [])))
    lines.append("aliases: %s" % ", ".join(identity.get("aliases", [])))
    metadata = identity.get("metadata", {})
    lines.append("metadata: %s" % json.dumps(metadata, ensure_ascii=False, sort_keys=True))


def _format_unresolved(lines, entries):
    lines.append(
        "UNRESOLVED ENTRIES (source-file unresolved references): %d" % len(entries)
    )
    lines.append(
        "entries from graph unresolved lists whose source_file == this entity's file"
    )
    for entry in entries:
        lines.append(
            "  %s | %s | %s:%s | %s | %s" % (
                _s(entry.get("provenance")),
                _s(entry.get("kind")),
                _s(entry.get("source_file")),
                _s(entry.get("source_location")),
                _s(entry.get("evidence")),
                _s(entry.get("reason")),
            )
        )


def format_text(result):
    """Deterministic sectioned plain-text rendering of a query result."""
    lines = []
    if "identity" in result and "outgoing" in result:
        _format_identity(lines, result.get("identity", {}))
        for warning in result.get("warnings", []):
            lines.append(warning)
        outgoing = result.get("outgoing", {})
        lines.append("OUTGOING declares:")
        declares = outgoing.get("declares", {})
        for bucket in ("function", "signal", "class", "other"):
            entries = declares.get(bucket, [])
            lines.append("  %s (%d):" % (bucket, len(entries)))
            for entry in entries:
                lines.append(
                    "    %s | %s | %s:%s" % (
                        _s(entry.get("id")), _s(entry.get("confidence")),
                        _s(entry.get("source_file")), _s(entry.get("source_location")),
                    )
                )
        for relation in ("extends", "depends_on_autoload", "preloads", "loads", "references"):
            entries = outgoing.get(relation, [])
            lines.append("OUTGOING %s (%d):" % (relation, len(entries)))
            for entry in entries:
                lines.append("  " + _fmt_edge_line(entry, "target_canonical") + " | " + _s(entry.get("evidence")))
        lines.append("OUTGOING other:")
        for relation in sorted(outgoing.get("other", {})):
            entries = outgoing["other"][relation]
            lines.append("  %s (%d):" % (relation, len(entries)))
            for entry in entries:
                lines.append("    " + _fmt_edge_line(entry, "target_canonical"))
        incoming = result.get("incoming", {})
        attaches = incoming.get("attaches_script", [])
        lines.append("INCOMING attaches_script (%d):" % len(attaches))
        for entry in attaches:
            lines.append(
                "  scene_node=%s owning_scene=%s | %s | %s | %s:%s | %s" % (
                    _s(entry.get("scene_node")), _s(entry.get("owning_scene")),
                    _s(entry.get("confidence")), _s(entry.get("provenance")),
                    _s(entry.get("source_file")), _s(entry.get("source_location")),
                    _s(entry.get("evidence")),
                )
            )
        lines.append("INCOMING other:")
        for relation in sorted(incoming.get("other", {})):
            entries = incoming["other"][relation]
            lines.append("  %s (%d):" % (relation, len(entries)))
            for entry in entries:
                lines.append("    " + _fmt_edge_line(entry, "source_canonical"))
        _format_unresolved(
            lines,
            result.get(
                "source_file_unresolved_entries", result.get("unresolved", [])
            ),
        )
        return "\n".join(lines) + "\n"

    if "identity" in result and "hierarchy" in result:
        identity = result.get("identity", {})
        _format_identity(lines, identity)
        lines.append("header: %s" % json.dumps(identity.get("header", {}), ensure_ascii=False, sort_keys=True))
        for warning in result.get("warnings", []):
            lines.append(warning)
        lines.append("ROOT %s" % _s(result.get("root_node")))
        lines.append("HIERARCHY nodes=%d" % result.get("scene_node_count", 0))
        for node in result.get("hierarchy", []):
            lines.append(
                "  depth=%s %s node_type=%s" % (
                    _s(node.get("depth")), _s(node.get("id")), _s(node.get("node_type"))
                )
            )
            for relation in sorted(node.get("outgoing", {})):
                for entry in node["outgoing"][relation]:
                    lines.append(
                        "    %s | %s | %s:%s -> %s | %s" % (
                            _s(entry.get("relation")), _s(entry.get("confidence")),
                            _s(entry.get("source_file")), _s(entry.get("source_location")),
                            _s(entry.get("canonical_target")), _s(entry.get("evidence")),
                        )
                    )
        ext = result.get("declares_ext_resource", {})
        lines.append(
            "DECLARES_EXT_RESOURCE count=%s types=%s" % (
                _s(ext.get("count")),
                json.dumps(ext.get("types", {}), ensure_ascii=False, sort_keys=True),
            )
        )
        for entry in ext.get("entries", []):
            lines.append(
                "  %s type=%s | %s:%s" % (
                    _s(entry.get("target_canonical")), _s(entry.get("ext_type")),
                    _s(entry.get("source_file")), _s(entry.get("source_location")),
                )
            )
        inbound = result.get("inbound_stage2", [])
        lines.append("INBOUND_STAGE2 (%d):" % len(inbound))
        for entry in inbound:
            lines.append("  " + _fmt_edge_line(entry, "source_canonical") + " | " + _s(entry.get("evidence")))
        _format_unresolved(
            lines,
            result.get(
                "source_file_unresolved_entries", result.get("unresolved", [])
            ),
        )
        return "\n".join(lines) + "\n"

    if "reached" in result:
        lines.append("ENTITY %s" % _s(result.get("entity")))
        lines.append("MODE %s" % _s(result.get("mode")))
        lines.append("MAX_DEPTH %s" % _s(result.get("max_depth")))
        lines.append(DISCLAIMER)
        summary = result.get("summary", {})
        lines.append(
            "REACHED total=%s direct=%s indirect=%s potential=%s confirmed=%s unresolved_nodes=%s" % (
                _s(summary.get("total_reached")), _s(summary.get("direct")),
                _s(summary.get("indirect")), _s(summary.get("potential")),
                _s(summary.get("confirmed")),
                _s(summary.get("unresolved_nodes", summary.get("unresolved"))),
            )
        )
        lines.append(
            "unresolved_nodes = reached nodes flagged unresolved "
            "(missing-target/metadata), distinct from source-file unresolved entries"
        )
        for entry in result.get("reached", []):
            via = entry.get("via") or {}
            via_text = "%s %s %s:%s" % (
                _s(via.get("relation")), _s(via.get("confidence")),
                _s(via.get("source_file")), _s(via.get("source_location")),
            )
            if entry.get("via_class"):
                via_text += " via_class=%s" % _s(entry.get("via_class"))
            extra = ""
            if entry.get("owning_scene"):
                extra = " owning_scene=%s" % _s(entry.get("owning_scene"))
            lines.append(
                "  depth=%s %s kind=%s direct=%s indirect=%s potential=%s confirmed=%s unresolved=%s via=%s%s" % (
                    _s(entry.get("depth")), _s(entry.get("id")), _s(entry.get("kind")),
                    _s(entry.get("direct")), _s(entry.get("indirect")),
                    _s(entry.get("potential")), _s(entry.get("confirmed")),
                    _s(entry.get("unresolved")), via_text, extra,
                )
            )
        if "contained" in result:
            lines.append("CONTAINED (%d):" % len(result["contained"]))
            for entry in result["contained"]:
                lines.append("  " + _fmt_edge_line(entry, "target_canonical"))
        if "uses" in result:
            lines.append("USES (%d):" % len(result["uses"]))
            for entry in result["uses"]:
                lines.append("  " + _fmt_edge_line(entry, "target_canonical") + " | " + _s(entry.get("evidence")))
        if "structure" in result:
            structure = result["structure"]
            lines.append(
                "STRUCTURE root=%s scene_nodes=%s" % (
                    _s(structure.get("root_node")), _s(structure.get("scene_node_count"))
                )
            )
            for node in structure.get("hierarchy", []):
                lines.append(
                    "  depth=%s %s node_type=%s" % (
                        _s(node.get("depth")), _s(node.get("id")), _s(node.get("node_type"))
                    )
                )
        return "\n".join(lines) + "\n"

    if "steps" in result and "found" in result:
        lines.append(
            "FOUND %s FROM %s TO %s DEPTH %s UNDIRECTED %s" % (
                _s(result.get("found")), _s(result.get("from")),
                _s(result.get("to")), _s(result.get("depth")),
                _s(result.get("undirected")),
            )
        )
        steps_for_counts = result.get("steps", [])
        alias_steps_value = result.get("alias_steps")
        if alias_steps_value is None:
            alias_steps_value = sum(
                1 for step in steps_for_counts if step.get("relation") == "alias"
            )
        displayed_steps_value = result.get("displayed_steps")
        if displayed_steps_value is None:
            displayed_steps_value = len(steps_for_counts)
        lines.append(
            "DEPTH (graph edges)=%s alias_steps=%s displayed_steps=%s" % (
                _s(result.get("depth")),
                _s(alias_steps_value),
                _s(displayed_steps_value),
            )
        )
        for index, step in enumerate(result.get("steps", []), start=1):
            lines.append(
                "STEP %d %s -> %s | %s | %s | %s | %s:%s | %s" % (
                    index, _s(step.get("from")), _s(step.get("to")),
                    _s(step.get("relation")), _s(step.get("confidence")),
                    _s(step.get("provenance")), _s(step.get("source_file")),
                    _s(step.get("source_location")), _s(step.get("evidence")),
                )
            )
        return "\n".join(lines) + "\n"

    if "matches" in result:
        lines.append(
            "MATCHES total=%s truncated=%s limit=%s" % (
                _s(result.get("total")), _s(result.get("truncated")),
                _s(result.get("limit")),
            )
        )
        for entry in result.get("matches", []):
            lines.append(
                "  %s kind=%s label=%s source_file=%s provenance=%s" % (
                    _s(entry.get("id")), _s(entry.get("kind")),
                    _s(entry.get("label")), _s(entry.get("source_file")),
                    ",".join(entry.get("provenance", [])),
                )
            )
        return "\n".join(lines) + "\n"

    return json.dumps(result, indent=2, ensure_ascii=False, sort_keys=True) + "\n"


def _summary_line(model):
    stats = model.get("stats", {})
    alias_pairs = stats.get("alias_pairs", {})
    return (
        "Unified: %d nodes, %d edges, %d unresolved (stage2+stage3), "
        "alias pairs: tscn=%s, gd=%s"
        % (
            len(model.get("nodes", {})),
            len(model.get("edges", [])),
            stats.get("unresolved_total", len(model.get("unresolved", []))),
            _s(alias_pairs.get("tscn_pairs")),
            _s(alias_pairs.get("gd_pairs")),
        )
    )


def _add_global_options(parser, suppress_defaults=False):
    if suppress_defaults:
        parser.add_argument("--stage2", default=argparse.SUPPRESS, help="Stage 2 graph path")
        parser.add_argument("--stage3", default=argparse.SUPPRESS, help="Stage 3 graph path")
        parser.add_argument("--json", action="store_true", default=argparse.SUPPRESS, help="emit JSON only")
    else:
        parser.add_argument(
            "--stage2", default="godot-graph/graph.json", help="Stage 2 graph path"
        )
        parser.add_argument(
            "--stage3", default="godot-graph-stage3/scene_graph.json", help="Stage 3 graph path"
        )
        parser.add_argument("--json", action="store_true", help="emit JSON only")


def _build_parser():
    parser = argparse.ArgumentParser(
        description=(
            "Read-only unified query over the Stage 2 and Stage 3 Word Quest "
            "architecture graphs. Never writes files and never invokes Godot/Graphify."
        ),
        epilog=(
            "source_file_unresolved_entries: entries from graph unresolved lists "
            "whose source_file == this entity's file. "
            "unresolved_nodes: reached nodes flagged unresolved "
            "(missing-target/metadata), distinct from source-file unresolved entries."
        ),
    )
    _add_global_options(parser)
    subparsers = parser.add_subparsers(dest="command", required=True)

    def add_sub(name, help_text):
        sub = subparsers.add_parser(name, help=help_text)
        _add_global_options(sub, suppress_defaults=True)
        return sub

    inspect_script_parser = add_sub("inspect-script", "inspect one script node")
    inspect_script_parser.add_argument("entity")

    inspect_scene_parser = add_sub("inspect-scene", "inspect one scene node")
    inspect_scene_parser.add_argument("entity")

    for name, help_text in (
        ("impact-script", "static reverse-reachability impact of a script"),
        ("impact-scene", "static reverse-reachability impact of a scene"),
        ("impact-resource", "static reverse-reachability impact of a resource"),
    ):
        sub = add_sub(name, help_text)
        sub.add_argument("entity")
        sub.add_argument("--max-depth", type=int, default=None)

    path_parser = add_sub("path", "find a static path between two entities")
    path_parser.add_argument("a")
    path_parser.add_argument("b")
    path_parser.add_argument("--max-depth", type=int, default=None)
    path_parser.add_argument("--undirected", action="store_true")

    search_parser = add_sub("search", "substring search over canonical nodes")
    search_parser.add_argument("term")
    search_parser.add_argument("--kind", default=None)
    search_parser.add_argument("--limit", type=int, default=100)
    return parser


def _ensure_utf8_stdout():
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(encoding="utf-8")
        except Exception:
            pass


def main(argv=None):
    _ensure_utf8_stdout()
    parser = _build_parser()
    args = parser.parse_args(argv)

    max_depth = getattr(args, "max_depth", None)
    if max_depth is not None and max_depth < 0:
        print("error: --max-depth must be >= 0", file=sys.stderr)
        return 2
    limit = getattr(args, "limit", None)
    if limit is not None and limit < 0:
        print("error: --limit must be >= 0", file=sys.stderr)
        return 2

    stage2_path = getattr(args, "stage2", "godot-graph/graph.json")
    stage3_path = getattr(args, "stage3", "godot-graph-stage3/scene_graph.json")
    as_json = bool(getattr(args, "json", False))

    try:
        graph2 = load_graph(Path(stage2_path))
        graph3 = load_graph(Path(stage3_path))
        model = build_unified(graph2, graph3)
    except (ValueError, OSError) as exc:
        print("error: %s" % exc, file=sys.stderr)
        return 2

    try:
        command = args.command
        if command == "inspect-script":
            result = inspect_script(model, args.entity)
        elif command == "inspect-scene":
            result = inspect_scene(model, args.entity)
        elif command == "impact-script":
            result = impact(model, args.entity, "script", max_depth=max_depth)
        elif command == "impact-scene":
            result = impact(model, args.entity, "scene", max_depth=max_depth)
        elif command == "impact-resource":
            result = impact(model, args.entity, "resource", max_depth=max_depth)
        elif command == "path":
            result = find_path(
                model, args.a, args.b,
                max_depth=max_depth, undirected=bool(args.undirected),
            )
        elif command == "search":
            result = search(model, args.term, kind=args.kind, limit=args.limit)
        else:
            print("error: unknown command %r" % _s(command), file=sys.stderr)
            return 2
    except AmbiguousMatch as exc:
        print("error: %s" % exc, file=sys.stderr)
        for match in exc.matches:
            print("  ambiguous match: %s" % match, file=sys.stderr)
        return 2
    except NotFoundHint as exc:
        print("error: %s" % exc, file=sys.stderr)
        for suggestion in exc.suggestions:
            print("  suggestion: %s" % suggestion, file=sys.stderr)
        return 2
    except (ValueError, OSError) as exc:
        print("error: %s" % exc, file=sys.stderr)
        return 2

    if as_json:
        sys.stdout.write(json.dumps(result, indent=2, ensure_ascii=False, sort_keys=True) + "\n")
    else:
        sys.stdout.write(format_text(result))
        sys.stdout.write(_summary_line(model) + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
