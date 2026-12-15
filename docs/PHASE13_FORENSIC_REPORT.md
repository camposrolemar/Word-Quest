# PHASE 13 — FORENSIC REPORT: HUB FIRST FRAME & SCHOOL CHUNK SPIKES

Read-only investigation. No production code, assets, configuration, or saves were changed.
Evidence comes from: static call-path reading, existing pipeline-probe logs, four runs of a
new isolated probe (`scripts/tools/phase13_forensic_probe.gd`, replicates batcher steps
without touching production scripts), and one fresh pipeline-probe reproduction.

Desktop only (Windows, Godot 4.7.2, GL Compatibility). **ANDROID VALIDATION: NOT RUN — NO DEVICE ATTACHED** (`adb devices` empty).

---

## 1. Investigation summary

Both spikes are **sequences of individually-eager synchronous operations landing in one
engine iteration**, not single indivisible engine operations:

- **Hub first frame (204–229 ms):** the SceneRouter scene swap frees the whole
  CharacterSelect scene (including its own built VillageWorld, ≈110 ms to free),
  instantiates PlayerHub and runs its `_ready` (≈27–41 ms), resumes both deferred
  avatar builds on the same `process_frame` (≈50 ms combined), and renders the first
  hub frames — all between two probe `_process` samples. The deferred village merge
  does not start until ~1.0 s later. Batching is not involved.
- **School chunk (89–141 ms):** the 48 ms budget is only consulted every 256
  `append_from()` calls. One such chunk of generated-primitive furniture meshes
  (Gymnasium / SchoolCampus groups) sums to 100–141 ms of pure append CPU:
  no single entry exceeds ~8.5 ms and commits are ≤ ~10 ms. It is many cheap calls
  accumulating inside one unchecked interval.

## 2. Accepted baseline hashes and configuration

Verified before profiling; identical after. Fixed 48 ms hub + live, adaptive absent.

| File | SHA-256 (16) |
|---|---|
| `scripts/gameplay/village_world.gd` | `52BB61A4…` |
| `scripts/gameplay/static_mesh_batcher.gd` | `0103195E…` |
| `scripts/gameplay/player/player_3d.gd` | `0718546E…` |
| `scripts/gameplay/philippine_farm.gd` | `AA1B3E60…` (protected) |
| `scripts/tools/phase12e_pipeline_probe.gd` | `72FC48B7…` |

Hub deferred call: `village_world.gd:704` (48 ms). Live call: `village_world.gd:632`
(48 ms behind loading card). No `adaptive` code exists in either file.

## 3. Exact Hub first-frame call path

Pipeline (Title → CharacterSelect → PlayerHub), from code + logs:

1. `SceneRouter` async transition finishes; `change_scene_to_packed` executes
   (`scene_router.gd:735`) at the end of an engine iteration: CharacterSelect is freed
   and PlayerHub instantiated/added.
2. CharacterSelect's subtree includes its own backward-built VillageWorld
   (`CharacterSelect.gd:140-147`, hub_mode in a SubViewport, 39 steps) and two preview
   Player3Ds. Freeing it is synchronous recursive node destruction. Measured equivalent
   (freeing one built village in the forensic probe): **110.1 ms**.
3. PlayerHub `_ready` (`player_hub.gd:115`) runs synchronously during `add_child`:
   backdrop host + fallback art, margin/header, wide/compact body (profile panel,
   showcase containers and both SubViewports are *created* here, empty), rewards and
   loading overlays (built hidden), `_refresh_profile()`, `_animate_in()`, avatar build
   calls (they await), prewarm timer, `_start_village_backdrop()` (defers world build).
   Measured synchronous `_ready`: **27–41 ms**. `instantiate()` itself: **0.11–0.14 ms**.
4. On the next `process_frame`, `_build_portrait_avatar` (`player_hub.gd:613`) and
   `_build_showcase_avatar` (`player_hub.gd:1294`) resume and synchronously build both
   Player3D avatars (model instance, skeleton/mesh construction, animation install —
   library cache hit in the pipeline because CharacterSelect already built the boy).
   Measured: both avatars present **51–61 ms** after `_ready`; a single cold avatar
   build (first in process, includes walk synthesis) is 49–53 ms.
5. First main-viewport renders and SubViewport first draws, router finishing prints
   (`activated` since_loaded 252 ms, `ready` total 283 ms in the reproduction run).
6. Only then: `_build_backdrop_deferred` (`player_hub.gd:255`, after 2 frames + prewarm)
   builds the hub's VillageWorld (~0.9–1.0 s, sliced), and one frame after that build
   the deferred merge starts (`village_world.gd:624-625, 702-705`).

## 4. Hub first-frame timing breakdown

| Component | Measured | Source |
|---|---|---|
| PlayerHub.tscn load | 889–921 ms | dedicated probe — **not** in the spike: router loads it threaded before activation |
| `instantiate()` | 0.11–0.14 ms | dedicated probe |
| `_ready()` synchronous (UI build) | 27–41 ms | dedicated probe (ticks around `add_child`) |
| Both avatar builds (first frame) | ~50 ms combined (51–61 ms offsets) | dedicated probe; cold single avatar 49–53 ms |
| Freeing previous scene (incl. its VillageWorld) | ~110 ms | dedicated probe `world.free()` |
| First renders / uploads / router finish | remainder ~20–40 ms | by difference |
| **Pipeline interval** | **203.9–229.4 ms** (206.4, 206.7 in 12G; 229.4 in Phase 13) | pipeline probe frame delta |

Sum of components (110 + 27–41 + ~50 + ~20–40 ≈ 207–241 ms) brackets the measured
interval. Verdict: a sequence of avoidable synchronous operations in one iteration,
~half of it CharacterSelect teardown. Not a single indivisible engine operation, and
not caused by batching (merge starts ~1.0 s later; dedicated-probe-only hub shows no
such first-frame spike — max early frame 52 ms after `_ready`).

## 5. Exact school chunk call path

`village_world.gd:705` → `StaticMeshBatcher.batch_incremental` →
`_collect_meshes_sliced` (per root) → `_gather_mesh` per instance (groups by
root+material key) → append loop: per group, `SurfaceTool.begin`,
`append_from(mesh, surface, transform)` per entry with a clock check only every
256 entries (`static_mesh_batcher.gd:262`, via `_slice_wait` at :300), then
`commit(merged)`. Roots include `Gymnasium` and `SchoolCampus`
(`village_world.gd:203-213`). Worst groups hold generated PrimitiveMesh furniture
(BoxMesh/CylinderMesh desks, poles, fixtures) sharing one material.

## 6. School chunk CPU timing breakdown (forensic replica, 4 runs)

Replica runs the batcher's own static helpers with per-operation timing; totals match
production counts exactly (13 795 instances, 13 848 entries, 3 050 unique meshes,
276 groups).

| Operation | Total CPU | Longest single call |
|---|---|---|
| Collect (tree walks) | 19–22 ms | — |
| Fold (`_gather_mesh`) | 311–346 ms | 1.25–1.42 ms (CoconutPalm) |
| `append_from()` cumulative | 1 788–1 985 ms | 6.3–8.5 ms (e.g. CommonTree 5 618 verts / 4 345 tris = 6.4 ms) |
| `commit()` | ~75 ms (12G) | 8.5–10.3 ms (3 041-entry group) |
| **256-entry chunk** | — | **88.8–136.6 ms replica; 140.9 ms in production (12G)** |

Why: worst chunks average 0.39–0.55 ms/entry vs 0.13–0.14 ms global average.
`append_from` on PrimitiveMesh regenerates vertex arrays, transforms them, and feeds
SurfaceTool's indexing per call — hundreds of individually cheap calls accumulate past
every check. The replica (append calls only, nothing else between checks) reproduces
the spike, proving there is no hidden operation inside the chunk boundary. Worst
groups observed: SchoolCampus tan material (0.7075, 0.5763, 0.4693), 804 entries —
256-chunk 121–141 ms; Gymnasium off-white (0.94, 0.94, 0.86), 207 entries appended in
one unchecked partial chunk — 89–100 ms. (Triangle counts for PrimitiveMesh entries
report 0 via `_surface_triangles`; vertex counts via `get_mesh_arrays` are partial —
noted as a probe limitation; entry counts and times are exact.)

## 7. Sequential reproduction results

Fixed 48 ms throughout. Pipeline run (authoritative user path) + forensic runs 1–4.

| Metric | Pipeline (Phase 13) | Forensic runs 1–4 |
|---|---|---|
| Hub first-frame duration | 229.4 ms hitch (range 204–229 across 12G+13) | no spike under direct instantiation (early max ≈52 ms after `_ready`) |
| Time until merge starts | backdrop built +1 012 ms after activation | backdrop built 1 032–1 118 ms after `_ready`; node added at 92–107 ms |
| School chunk CPU | 140.9 ms (12G in-situ) | 88.8 / 100.1 / 121.3 / 136.6 ms (worst chunk per run) |
| School chunk entries | 256 | 256 (partial 207 for the smaller Gymnasium group) |
| Frames >33.3 / >50 / >100 ms (hub window) | 53 / 46 / 18 | 54–56 / 47–52 / 16–18 (runs 2–3) |
| Merge completion | 4 688 ms after activation (wall 3 630 ms) | 5 052–5 589 ms; wall 3 913–4 454 ms |
| Completion before Adventure Map | yes (6 s visit) | yes (runs 2–3; run 4 display-truncated after school section, hub tail not captured) |
| Adventure Map entry | 1 665 ms (cache 52 ms) | — |
| Avg / max frame (hub window) | 39.3 / 229.4 ms | 75–88 / 198–218 ms (includes merge-phase chunks; different instantiation path) |

Run-to-run variance is ±30% on chunk identity/size; the mechanism (unchecked 256-entry
intervals of primitive furniture) is stable.

## 8. Explanation of the two spikes

- **206 ms (hub):** one engine iteration contains scene-swap teardown of a ~19k-node
  CharacterSelect subtree (≈110 ms), hub `_ready` UI construction (≈27–41 ms), both
  avatar model builds (≈50 ms), and first renders/uploads. It is deterministic
  (203.9–229.4 ms across five pipeline runs) because the same work recurs every entry.
- **140.9 ms (school):** the first 256-entry slice-check interval inside the
  SchoolCampus tan-material group. Entries are generated primitives costing
  ~0.4–0.55 ms each to append; 256 × 0.55 ≈ 141 ms with no clock check in between.
  Individual appends (≤8.5 ms) and commits (≤10.3 ms) are innocent.

## 9. Duplicate work and resource reuse findings

- **Two village builds per journey:** CharacterSelect builds a complete hub-mode
  VillageWorld for its backdrop (`CharacterSelect.gd:140-147`); PlayerHub builds
  another (`player_hub.gd:298-317`). PackedScene/mesh/material resources are shared
  via the prewarm cache, but node trees and the 39 build steps run twice
  (~1.7 s sliced in CS, ~0.9–1.0 s in hub). The CS world's deferred merge is abandoned
  when CS is freed (it needs 3.6–4.4 s; the learner taps START sooner), so its cache
  entry never exists to reuse — hub merge is always a full build on first entry.
- **Avatar construction duplicated:** CS previews build boy+girl Player3Ds; hub builds
  portrait+showcase Player3Ds again. Animation libraries are cache hits (12F), but
  nodes/skeletons/mesh instances are rebuilt (~25 ms each warm).
- **No duplicate batch construction within the hub:** one backdrop world, one deferred
  merge, cache reused by the map entry (~50 ms apply).
- Nothing here is wasted work that can simply be deleted: CS needs its backdrop for
  previews, hub needs its own for the dashboard.

## 10. Proposed optimization options (not implemented)

### Hub first frame

**H1 — Split CharacterSelect teardown from the activation frame.** In `SceneRouter`'s
scene-swap path, defer freeing the outgoing scene by one frame after the hub's first
present (or free it during the fade). Expected benefit: removes ~110 ms — about half
the spike. Execution order: changes swap ordering (one frame where both scenes exist;
fade/loading overlay covers it). Async: deferred free only. Preserves 48 ms: yes,
unrelated. Risks: one frame of double rendering/memory overlap; must confirm no
input lands on the dying scene (router already guards transitions). Duplicate-resource
risk: none. Test: pipeline probe first-frame hitch + transition tests #21/journey #4.

**H2 — Defer avatar builds one more frame.** `_build_portrait_avatar` /
`_build_showcase_avatar` already await one `process_frame`; await a second (or an idle
frame) so builds land after the first present, behind `_animate_in`. Benefit: ~50 ms
off the activation frame; avatars appear one frame later under the fade-in. Risks:
portrait/showcase readiness timing for tests that poll child counts (they already poll
per frame); `_layout_character_stage` sizing. Lowest-risk hub option. Test: pipeline
probe (hitch moves/shrinks), hub screenshot.

**H3 — Reparent CS preview avatars into the hub.** Saves ~50 ms rebuild but couples
two scenes, wrong scale (0.45) and selection pose/props; high regression risk. Not
recommended.

### School chunk

**S1 — Finer clock checks in the hub deferred path only (leading candidate).**
Check elapsed time every 8 appends instead of every 256 in `batch_incremental` when
called from `_batch_static_geometry_deferred`, keeping the 48 ms budget value and
yielding mid-group exactly as today. Expected benefit: worst slice CPU falls from
~141 ms to ~48 ms + ≤8-entry overshoot (~4 ms); >100 ms hub frames should fall from
16–28 to low single digits. This is *not* the rejected adaptive scheme — no budget
feedback, no trimming; 12G's D1/D3 runs already showed 8-entry checks are what removed
the spikes, while feedback caused the completion misses. Risks: merge wall grows
(12G D1/D3: completion 6.2–6.4 s vs 5.2–5.7 s fixed — still before a 6 s-visit map
tap, but margin shrinks; **completion reliability is the acceptance gate** and must be
re-proven over repeated runs). Live path untouched if gated to the hub call.
Duplicate/stale cache risk: none — same merge, same cache store. Test: pipeline probe
×3 (completion, map entry, frame buckets) + transition #21.

**S2 — Cache `get_mesh_arrays()` per unique PrimitiveMesh and append manually.**
Benefit: avoids regenerating arrays per instance (3 050 unique meshes behind
13 848 entries). But `SurfaceTool.append_from` takes a Mesh; a manual vertex/extents
append rewrites the merge core — high risk to identical output. Not recommended now.

**S3 — Reorder groups (large-entry groups last / interleaved).** Spreads spikes but
does not cap them; changes merged surface order (cache compatibility). Benefit poor
vs S1. Not recommended.

## 11. Risks and regression strategy (per proposal)

- H1: risk to transition correctness (superseded navigations, BACK during fade).
  Gate: transition #21 (29 checks), journey #4, title #2, repeated rapid START taps.
- H2: risk to hub readiness polling in tests and first-paint avatar absence.
  Gate: character selection #3, journey #4, hub screenshot review.
- S1: risk to completion-before-map under slow/variable frames (the 12G lesson).
  Gate: pipeline probe ×3 at 6 s visit (must complete 3/3 before map input),
  transition #21, warm repeat entry, cache-hit map entry timing.
- All: production-save fingerprint before/after; save-isolated test runs only.

## 12. Production save integrity

Before: SHA-256 `27F4D166E5CE8ED0…`, mtime 2026-12-14 14:50:52 (recorded at Part A;
the file had been rewritten at 14:50 between phases, outside this investigation).
After: **identical hash and mtime**. All probe runs used
`--test-save-dir=user://__test_saves__/phase13/…` with synthetic saves only.

## 13. Files changed and explicitly untouched

Changed (additions only): `scripts/tools/phase13_forensic_probe.gd`,
`scenes/tools/phase13_forensic_probe.tscn`, this report.
Untouched (hash-verified): `village_world.gd`, `static_mesh_batcher.gd`,
`player_3d.gd`, `philippine_farm.gd`, `phase12e_pipeline_probe.gd`, all assets,
`project.godot`, and every other dirty/untracked file (status 526 → 528, the delta
being the two new probe files). The pre-existing editor process (PID 133016) was
never terminated; only self-spawned probes ran. Note: forensic run 4's hub tail was
lost because the display pipeline was truncated mid-run (broken pipe ended that
self-created probe); its school-section data was captured first and runs 2–3 supply
complete hub numbers.

## 14. Android validation status

**ANDROID VALIDATION: NOT RUN — NO DEVICE ATTACHED.**

Desktop measurements above must not be extrapolated. Hypotheses for low-end
(Helio A22-class) hardware, explicitly unmeasured: single-core CPU-bound work
(`append_from` 1.8–2.0 s, fold 0.31–0.35 s, node freeing 110 ms, avatar builds)
scales with core speed and could plausibly multiply several-fold; the 256-entry chunk
at 141 ms desktop could exceed 300 ms there; sustained merge + unbatched rendering
(~14k draws for ~4 s) adds thermal pressure. GL Compatibility and the 0.85 mobile
3D scale (`village_world.gd:556`) remain the only mitigations in place.

## 15. Final recommendation

**Address the school chunk first, via S1** (hub-only 8-entry clock checks, fixed
48 ms budget unchanged):

1. It is the only bottleneck with a proven mechanism *and* a proven lever — 12G's
   runs already demonstrated 8-entry checks collapse >100 ms frames to 1–6, while
   isolating the failure to the (now excluded) budget-feedback part.
2. It recurs ~18 times during normal hub viewing (visible stutter while a child
   looks at the dashboard), whereas the hub spike happens once, behind the transition
   fade whose total ready time is already 283 ms.
3. The change is confined to the hub deferred path; live batching, visuals, collisions,
   and cache format are untouched, and acceptance is crisp: 3/3 completions before the
   map tap at a 6 s visit, or revert.

Follow with H2 (one-frame avatar defer, ~50 ms, near-zero risk), then H1 only if the
remaining activation frame still matters after H2. No implementation in this phase —
awaiting approval.
