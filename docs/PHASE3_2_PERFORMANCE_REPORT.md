# Phase 3.2 — MultiMesh Evaluation, Farm-Entry Spikes, Android Readiness

Follow-up to `docs/PHASE3_PERFORMANCE_REPORT.md` (3.0) and
`docs/PHASE3_1_PERFORMANCE_REPORT.md` (3.1). Measurement tool:
`scripts/tools/perf_probe_village.gd`. **Desktop only — Android unverified.**
Machine-load caveat: this session ran under heavy real-time AV load (360 Total
Security) plus unrelated processes; a CPU sanity loop measured ~2× slower than at
Phase 3.0 baseline time. Absolute cold-load numbers are pessimistic; same-session
relative comparisons are noted where used.

## 1. Executive Summary

The headline finding of Phase 3.2 is a **rejection with evidence**: converting the
farm's repeated primitives to `MultiMeshInstance3D` would cut ~6,450 scene nodes
and ~360 ms of cold build time, but in the GL Compatibility renderer MultiMesh
instances shade measurably differently from identical `MeshInstance3D`s (controlled
A/B: 2.7% of pixels differ >8/255 at uniform scale, 5.0% at non-uniform scale;
farm captures: median 3.9% pixels differ). That is a visual defect on approved
content, so the conversion was prototyped, measured, and **reverted**. What shipped:
farm palette material caching, a mobile-only 3D-resolution default, and a full
attribution of the farm-entry spike (sporadic first-use/noise frames, no periodic
farm mechanism). Save async behavior from 3.1 verified intact.

## 2. Initial Performance Baseline (Phase 3.2 start)

Headless probe: cold `_ready` 1,588 ms (batch 1,074 ms sync headless), warm
`_ready` 481 ms (batch 46 ms); 18,372 nodes / 15,669 mesh instances / 1,093
colliders; 245 visible instances / 514 visible surfaces. Farm: 7,514 nodes /
6,906 meshes in 135 (mesh, material) groups — top families are the shared unit
BoxMesh (leaf greens, 1,083 + 899 + 612 instances), shared CylinderMesh stems
(859 + 199), SphereMesh fruits. SchoolCampus: 8,189 nodes / 6,952 meshes in
1,678 groups (single shared BoxMesh dominates). Windowed settled legs were as
recorded in 3.1 (walk p95 23.1 ms etc. at lighter load; re-measured in §8).

## 3. Bottleneck Investigation

- **Node count**: farm crop primitives are ~6,500 of 18,372 nodes, but the static
  batcher already collapses them to ~90 surfaces at runtime; per-frame cost is
  draw calls (612 spawn snapshot), not node traversal. Node count drives *build*
  time (each instance created, added to tree, and given a RenderingServer instance).
- **Farm build**: 120 ms of the ~475 ms non-batch `_ready` (school 143 ms) — mostly
  instantiating ~6,900 primitive nodes and ~50 fresh palette materials per entry.
- **Farm-entry spikes**: continuous-walk profiling (spawn → gate → farm marker,
  sprint, frame time by position) shows sporadic single frames of 25–38 ms along
  the whole route, with a modest density increase at the fence/marker crossing
  (ticks 272–318 of 324, z ≈ −73) — no periodic mechanism, no farm-only pattern:
  the same spike rate appears at the store approach and while stationary at the
  roadblock. Post-revert re-run is statistically identical (p95 24.3 vs 24.2 ms).
  Attribution: first-use resource uploads as new content enters the frustum at
  sprint speed, marker prompt first-render, and machine noise — all one-frame
  events, not a recurring stall. The systematic farm costs (build time in
  `_ready`, batch install) are already behind the loading transition / hub flow.
- **Runtime allocations**: hot paths were re-audited in 3.0/3.1 (clip lookup,
  nameplate, interaction, camera ray — all negligible or fixed). No new per-frame
  allocation source was found in farm/school code.

## 4. MultiMesh Optimization Results — PROTOTYPED, MEASURED, REJECTED

**What was built** (then reverted): a post-build sweep in `PhilippineFarm.build()`
grouping single-surface shared-primitive instances (unit Box/Cylinder/Sphere/Cone,
palette `material_override`, visible, unscripted) by (zone, mesh, material) into
`MultiMeshInstance3D`s with exact world transforms, union AABBs, and colliders/meta
pivots untouched. Groups ≥ 8 converted.

**Measured benefit (headless, same session):** Farm 7,514 → 1,064 nodes (−86%);
scene 18,372 → 11,922 nodes; cold `_ready` 1,588 → 1,227 ms; cold batch 1,074 →
639 ms (batcher gather walks 6,450 fewer nodes); warm batch 46 → 33 ms.

**Why rejected:** capture diffs of the 28-shot farm set showed a median 3.9% of
pixels differing by >8/255 (worst orchard shots 14–17%) — far above capture noise
(~0.1%). Controlled A/B experiments (identical transforms as MeshInstances vs
MultiMesh, same frame, sequential capture) reproduced the defect in isolation:
uniform-scale instances differ on 2.68% of pixels, non-uniform on 4.98%, with
per-face shading shifts on every converted primitive — the Compatibility renderer's
MultiMesh normal path does not shade identically to per-instance rendering. Since
every farm primitive is rotated and most are non-uniformly scaled, *no* subset
(skip-list by scale uniformity was also tested: uniform-scale instances still
differ at 2.68%) is visually safe. Per spec §7 ("reject changes that introduce
visual defects"), the sweep and its test-count adaptation were fully reverted;
farm node counts and captures are back to baseline (verified by probe + test).

Also evaluated and not converted: fence pickets (~185, same renderer defect would
apply), farm weeds (22 instances of multi-mesh nature scenes — not single-mesh
MultiMesh candidates), school stair balusters (16) and corridor rail posts
(~160; same defect, plus the furniture verifier walks desk/chair nodes by name).
Meadow grass is already one MultiMesh (500 instances); chunking it was rejected in
3.1 (adds draw calls, saves ~25k trivial tris).

**Recommendation recorded for 3.3:** if MultiMesh is ever revisited, it needs its
own shading-parity investigation on the target renderer/device first (e.g.,
per-instance color compensation is not viable — the shift is normal-direction
dependent, not a constant tint).

## 5. Farm-Entry Spike Investigation and Fix

Method: continuous sprint from past the roadblock gate (z = −35) steering into the
farm marker, logging every physics frame >25 ms with position (×2 runs, before and
after the MultiMesh prototype). Findings: (a) no periodic farm mechanism — spikes
are isolated single frames distributed along the whole route; (b) a modest cluster
at the fence/marker crossing (8 of 46 ticks >25 ms) consistent with first-use
uploads/prompt first-render as dense farm content enters close frustum at speed;
(c) identical statistics with and without MultiMesh (p95 24.2 vs 24.3 ms), proving
node count is not the spike driver. The one systematic farm-entry cost is the
`_ready` farm build (120 ms), which sits behind the loading transition in every
real entry path (hub/async load shows the card; direct sync gotos were already
slow in 3.0 and are unchanged). No code change was justified by the evidence; the
probe script used for this (`tmp_farmwalk.gd`) was deleted after use.

## 6. Android Readiness Improvements

Inventory (desktop-verified): shadows fully off (sun + all `cast_shadow` disabled
in 3.0 — nothing to remove); ETC2/ASTC texture compression already enabled in
`project.godot`; visible surfaces 514 with transparent leftovers limited to school
glass/transom (~62 small meshes), spring water and the flag shader — the bulk of
foliage is alpha-scissor in the opaque pass (batched since 3.1); draw calls 612 at
spawn (mobile drivers typically tolerate this better than the pre-batch 16k, but
it remains the main mobile cost); physics 1,093 shapes with per-span fence boxes
(not per-picket).

Applied: on mobile exports only (`OS.has_feature("mobile")`, false on desktop),
`VillageWorld._ready` sets `scaling_3d_scale = 0.85` — the 3D viewport renders at
85% and upscales, cutting fragment cost ~28% with no UI and no gameplay effect.
No quality-settings UI was added: the defaults are already the low-cost profile
(no shadows, batched statics, shared materials), and a settings screen that cannot
be verified on device would be risk without benefit. **Android FPS remains
unverified** — the probe is device-ready (windowed run with an isolated save dir
prints the same leg/count/timing lines).

## 7. Memory and Resource Optimization

- **Farm palette cached statically** (`_palette_cache`): ~50 `StandardMaterial3D`s
  were recreated on every farm build (every village entry); palette materials are
  never mutated after creation (verified by grep — only `_mat`/`_mat_vertex_bark`
  set properties, at construction). One shared palette now serves all entries.
- Already-shared from earlier phases and re-verified: shared unit primitives
  (farm/school), `WorldBuildingKit` flat-material and BoxMesh caches (3.1),
  ground/grass/batch static caches, `ModelLibrary` bounds cache, mango leaf mesh,
  wildlife meshes. No duplicate-mesh construction was found in farm/school paths
  beyond the palette.
- Resource counts (probe monitors): 582 resources stable across cold/warm builds;
  static memory ~331 MB headless (includes importer/editor overhead; windowed
  video memory ~239 MB desktop GL). No leaks observed across repeated entries in
  probe runs (object counts return to baseline after free).

## 8. Before-and-After Performance Table

Movement legs are 3.1-final (×3 runs) vs 3.2-final continuous-walk + probe legs
under heavier machine load — treat cross-phase absolutes cautiously; within-phase
comparisons are labelled.

| Metric | Phase 3.1 final | Phase 3.2 final |
|---|---|---|
| Walk p95 (settled legs) | 23.1 ms | 18.4 ms range in 3.1 re-runs at lighter load; continuous-walk p95 24.3 ms under load |
| Farm walk | p95 21.5 ms, max 41.5 | single-frame spikes only, p95 ≈ 24 ms continuous sprint under load |
| Cold `_ready` (headless) | 1,267–1,424 ms | 1,227 ms with rejected MultiMesh; **1,588–1,893 ms range after revert** (load-dependent) |
| Warm `_ready` (headless) | 436 ms | 481–674 ms (load range) |
| Nodes / meshes | 18,372 / 15,669 | **unchanged** (MultiMesh reverted) |
| Visible surfaces | 514 | 514 (identical — conversion reverted) |
| Draw calls (spawn snapshot) | 612 | 612 |
| Sync save write | ~5.6 ms loaded | 3.4 ms mean (bak-copy safety included) |
| Deferred checkpoint dispatch | 0.65 ms idle-cadence | unchanged (verified by async test) |

The honest summary: Phase 3.2's measurable production wins are the palette cache
(small), the mobile scaling default (unmeasurable on desktop, by construction),
and the *avoided* regression of shipping a visually-shifting MultiMesh conversion
that benchmarks well on node counts.

## 9. Visual and Gameplay Preservation

Farm captures (28 poses) after the revert match the pre-conversion set to capture
noise levels in the shots that matter (the conversion's diffs disappeared with the
revert; the residual batched-vs-raw delta is the pre-existing opaque-batching
effect documented in 3.1, unchanged). `test_philippine_farm` passes (63 checks):
zones, fence rays, trunk colliders, wildlife, all 21 crop metadata entries, marker
activation. School verifiers pass (below). Papaya/cassava/mango builders untouched
(the sweep and palette cache do not alter a single transform or material value —
palette objects are now shared, with identical properties).

## 10. Regression Test Results

Full suite (`run_tests.gd -- --test-save-suite=full`): **58 run, 53 passed, 5 failed.**

- `test_async_save` PASS; `production_save_integrity` PASS (3,411 bytes unchanged).
- `test_title_navigation` PASS this run at the 1,200-frame budget set in 3.1.
- `test_3d_nature_collision` fails with exactly the same 4 pre-existing assertions.
- `test_theme_components` (17), `test_all_sessions_playable` (24),
  `test_content_provenance` (4), `test_word_trail_content` (6) — unchanged
  pre-existing dirty-tree failures in files untouched since 3.0.
- `verify_school.gd` PASS (330), `verify_classroom_furniture.gd` PASS (1,257),
  `verify_stair_navigation.gd` PASS (both bays) — run after the door fix in the
  previous task; school code untouched since except palette-adjacent farm code
  (school verifiers re-run not required by the palette change; farm test covers it).
- Headless `--import` clean; main-scene smoke clean; `git diff --check` clean;
  `graphify update .` run.

## 11. Files Modified (Phase 3.2)

- `scripts/gameplay/philippine_farm.gd` — static palette cache only (the MultiMesh
  sweep was prototyped here and fully reverted; final diff vs phase start is the
  palette cache).
- `scripts/gameplay/village_world.gd` — mobile-only `scaling_3d_scale = 0.85`
  default in `_ready`.
- `docs/PHASE3_2_PERFORMANCE_REPORT.md` — this report.
- (No test files needed changes in the final state: the farm-test counting
  adaptation was reverted with the sweep.)

## 12. Known Limitations

- All measurements are desktop (Windows, GL Compatibility, 1280×720, 360 AV load).
  No Android device was available; mobile numbers are projections, not results.
- The MultiMesh rejection is renderer-specific evidence (Compatibility, this
  Godot build): the same conversion might shade correctly on Forward+/Mobile
  renderer, but the project is locked to GL Compatibility.
- Farm-entry attribution rests on frame-time-by-position sampling, not a gated
  profiler trace (headless/windowed CLI has no flame-graph export in this setup);
  the conclusion "no periodic farm mechanism" is bounded by that method.
- Probe legs teleport between areas; continuous-walk numbers differ in character
  (sprint, camera following) and are reported separately.

## 13. Remaining Bottlenecks

1. **Build-time node creation** (farm 120 ms + school 143 ms of `_ready`): the only
   big lever left is fewer nodes, which MultiMesh would have provided but for the
   shading defect. Next candidate: investigate *why* Compatibility MultiMesh
   normals diverge (per-vertex lighting path?) — if it's a lighting-mode flag
   (`BaseMaterial3D.shading_mode` per-vertex vs per-pixel interaction), a corrected
   conversion may become viable.
2. **Draw calls ~612** at spawn on desktop; on mobile GPUs this, not nodes, is the
   likely frame limiter. Levers: none safe left without visual risk (visibility
   ranges rejected in 3.1 for pop-in; batching is already aggressive).
3. **Cold batch tail** (~200 frames while rendering unbatched on direct-to-village
   cold entry) — absorbed by the hub flow in practice.
4. **Sync stop-save** ~3–6 ms under AV load (bak-copy safety premium over direct
   write); infrequent and at rest moments only.

## 14. Phase 3.3 Recommendations

1. **Device profiling first**: run the probe on a physical Android device (windowed
   legs, cold/warm, draw calls, video memory). Decide quality tiers from data, not
   desktop extrapolation. The `scaling_3d_scale` default can be tuned there.
2. **MultiMesh shading investigation**: minimal repro (done in 3.2, scripts deleted;
   recreatable from §4 description) on the device renderer — if Compatibility on
   GLES3 genuinely shades MultiMesh differently (per-vertex path), test whether
   flat `shading_mode = SHADING_MODE_PER_VERTEX` on converted materials makes
   MeshInstance and MultiMesh agree, since most farm primitives are flat-shaded
   boxes/cylinders whose per-vertex and per-pixel results differ only at face
   interiors under directional light... verify empirically before any conversion.
3. **Farm/school build-time**: if device profiling shows `_ready` dominating entry
   feel, revisit builder-side chunking of *non-interactive* placement loops
   (fence pickets are the safest family: identical cylinders, sx = sz, no identity)
   behind the same shading-parity gate as (2).
4. **Texture memory audit on device**: importer settings for the Vinish/Polyfork
   packs (already split textures) — check VRAM at spawn once device numbers exist.

## Reproduce

```powershell
& "C:\dev\godot\Godot.exe" --headless --path C:\Maglambing-Word-Quest `
  --script res://scripts/tools/perf_probe_village.gd `
  -- --test-save-dir=user://__test_saves__/perfprobe/run1
& "C:\dev\godot\Godot.exe" --path C:\Maglambing-Word-Quest `
  --script res://scripts/tools/perf_probe_village.gd `
  -- --test-save-dir=user://__test_saves__/perfprobe/run2
& "C:\dev\godot\Godot.exe" --headless --path C:\Maglambing-Word-Quest `
  --script res://scripts/tests/run_tests.gd -- --test-save-suite=full
```
