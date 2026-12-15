# Phase 3.1 — Complete Performance Stabilization Report

Follow-up to `docs/PHASE3_PERFORMANCE_REPORT.md`. All measurements from
`scripts/tools/perf_probe_village.gd` unless noted. **Desktop-only; no physical
Android device was available — Android performance is unverified** (see K).

Machine-load caveat: during this session the dev desktop carried a heavy real-time
AV load (360 Total Security) plus unrelated processes; a CPU sanity loop measured
~2× slower than at Phase 3.0 baseline time. Absolute cold-load numbers below are
therefore pessimistic; same-session relative comparisons (direct vs atomic write,
scissor on/off) are called out where used.

## A. Cold and warm loading

Instrumented `_ready()` sub-step timings (headless, cold): non-batch build ≈ 475 ms —
SchoolCampus 143 ms, Farm 120 ms, Gymnasium 45 ms, ColdSpring 36 ms, ground 25 ms
(first build only, cached after), road-block 17 ms, Cottage 12 ms, meadow grass
20 ms (first build only), Store 8 ms, Church 6 ms, markers+overlay+HUD ≈ 14 ms,
player 5 ms (gait library built during scene instantiation, outside the `_ready`
window), shadow-disable traversal 28 ms. Headless synchronous batch: ~950 ms
(gather ≈ 490 ms, merge ≈ 300 ms, cache store ≈ 150–250 ms).

Applied: shared flat/stone/timber/pane materials and shared `BoxMesh` resources in
`WorldBuildingKit` (hundreds of duplicate resources per build eliminated; the three
callers that mutate a returned material now duplicate first — school cull variant,
gym sheet cull variant, village wall-band `uv1_scale`); iterative shadow-disable
walk; cold-gather slicing in `batch_incremental` (collect per root, then fold meshes
in under the 6 ms frame budget — previously one whole root's gather, ~200 ms for
Farm/School, landed as a single frame).

Builder staging (deferring Farm/School/etc. past first frame) was **evaluated and not
applied**: tests, layout verifiers and capture tools all rely on the synchronous
complete-build contract (they assert buildings/farm/batches within a frame or two of
instantiation), and staged pop-in of whole buildings contradicts the acceptance rule
against objects appearing unexpectedly. The loading card + warm batch cache already
cover the real flow: the hub backdrop build absorbs cold costs once per session.

| Entry | Phase 3.0 | Phase 3.1 |
|---|---|---|
| Cold `_ready` (headless, incl. sync batch) | 1,312–1,424 ms | 1,267 ms (lighter-load run); 2.67 s under later heavy load |
| Cold batch (headless) | 808–901 ms | ~788 ms + scissor surfaces now included |
| Warm `_ready` (headless) | 436 ms | 426 ms |
| Warm batch (headless) | 41 ms | 41–63 ms |
| Cold settle, windowed (probe, direct-to-village) | 114 frames / 11.5 s wall | ~200 frames / ~20 s wall under heavy load (rendering the unbatched scene starves slices); worst single batch frame bounded by slicing |
| Warm settle, windowed | 5–6 frames | 9–10 frames under load |

## B. Time to first frame / playable / full / background

Probe metrics (windowed, Phase 3.1 final runs): `ready_block_ms` = instantiation +
`_ready` (all builders + colliders + player + camera). `first_frame_ms` = first
rendered frame after that. `playable_ms` = player physics processing live — identical
to first frame here because the build is synchronous and complete: **the player never
spawns into an incomplete world**. `add_to_settled_ms` = deferred batch installed
(background initialization complete).

- Warm (the normal hub → Adventure Map entry): ready block 1.56–1.61 s under load
  (0.75–0.79 s in Phase 3.0 at lighter load), first frame/playable ≈ +0.1 s, settled
  ≈ 2.0 s. The batch tail after playable is background-only (originals visible until
  install, identical geometry).
- Cold direct entry: ready block ~1.7 s under load, settled ~20 s wall in the probe
  because slicing shares frames with rendering 15.5k unbatched instances at ~10 fps.
  In the real flow this cold path is the hub backdrop (menu idle), not gameplay.

## C. Remaining frame-time spike investigation

Repeated settled-village probe legs (×3 windowed runs, Phase 3.1 final code):

| Leg | p50 | p95 (range) | p99 (range) | Max (range) | >33 ms frames |
|---|---|---|---|---|---|
| Idle | 16.9 | 18.4–18.7 | 19.0–20.5 | 20.6–25.1 | 0/150 |
| Walk | 16.8–17.1 | 18.2–18.5 | 19.8–22.2 | 23.3–29.3 | 0/240 |
| Jog | 16.7–17.1 | 18.2–18.3 | 19.0–19.4 | 19.4–20.6 | 0/240 |
| Sprint | 16.6 | 17.6–17.8 | 18.5–20.5 | 19.3–21.1 | 0/180 |
| Farm | 16.6 | 17.2–17.7 | 18.3–19.8 | 31.5–36.1 | 1/240 in 2 of 3 runs |
| School | 16.7 | 17.1–17.2 | 17.5–17.6 | 17.5–24.9 | 0/240 |

The single >33 ms farm frame per run occurs right after the probe teleports into
the farm (first frames in a newly entered area: physics broadphase sync + first-use
resource uploads). It does not recur within the leg. No periodic spikes remain:
the 2 s moving-save hitch is gone (async dispatch measured 0.65 ms idle-cadence,
same-session, under AV load; see E). Frames >16.67 ms are ~50–65% — the probe
samples between physics ticks under a 60 Hz vsync, so p50 sits at the vsync
quantization step; this is **not** a locked-60 claim. p95 ≈ 18 ms ≈ 55 fps
effective worst-decile on this loaded desktop.

## D. Before → after movement (settled, windowed)

| Leg | Phase 3.0 p95 | Phase 3.1 p95 | Phase 3.0 max | Phase 3.1 max |
|---|---|---|---|---|
| Walk | 23.1 ms | **18.4 ms** | 34.2 | 29.3 |
| Jog | 22.4 ms | **18.2 ms** | 29.4 | 20.6 |
| Sprint | 22.3 ms | **17.7 ms** | 36.8 | 21.1 |
| Farm | 21.5 ms | **17.4 ms** | 41.5 | 36.1 (one frame) |
| School | 20.8 ms | **17.1 ms** | 35.1 | 24.9 |

Speeds/clips re-verified by probe legs (Walk 2.0 / WalkJog 3.5 / Run 10.0 m/s).

## E. Async save architecture and correctness

**Design** (`scripts/autoload/save_system.gd`, additive API in `game_state.gd`):
`write_save_async(payload)` serializes on the main thread (consistent snapshot,
`JSON.stringify` ≈ 0.04 ms), captures `(text, path, generation)`, and queues a
worker-thread write. A mutex serializes all writers; generations are monotonic
across sync and async dispatches, and a worker whose generation is older than the
durable write skips — an older flush can never overwrite a newer save. Writes are
crash-safe: the previous save is copied to `<path>.bak` before the new text
overwrites `<path>`; `read_save` falls back to `.bak` when the main file is missing
or unparseable. (A temp-file + rename design was measured at ~13 ms/write on this
AV-heavy machine — rename over a just-scanned destination is refused repeatedly —
vs ~3 ms for copy-aside + direct write; the rename dance was replaced on that
evidence.)

**Semantics preserved:** `write_save()` remains synchronous and durable on return
for every existing caller. Only the village's *moving* position checkpoint uses the
background path (`save_player_position(..., defer_disk_write = true)`, dispatched
every ≥2 s while moving); stop, exit, pause, focus-loss, activity and progression
saves all stay synchronous. `write_save_async` returning true means *queued*, not
durable — durability is `flush_pending_writes()` (also invoked by every read, by
`delete_save`, by test-directory switches, and from `SaveSystem._exit_tree` so a
pending save completes before shutdown) and `last_write_error()`. A refused or
unqueueable async write fires `save_written(false)` immediately; nothing reports
success before completion.

**Costs (same-session, AV-loaded machine):** dispatch (idle cadence) 0.65 ms mean vs
sync write 5.6 ms; direct-write-only baseline 1.8 ms (the crash-safety copy is the
difference). `to_dictionary()` measured at 0.02 ms. `_ensure_directory` gained an
existence check first (its mkdir-every-segment chain cost several ms under AV
scanning in test mode; production short-circuits it entirely).

**Correctness tests** — new `scripts/tests/test_async_save.gd` (registered in the
suite, all passing): sync path unchanged; async durable on read and on flush;
20 rapid dispatches land in generation order (newest wins); queued async never
overwrites a newer sync write; async after sync wins; delete-after-dispatch stays
deleted with no `.tmp`/`.bak` resurrection; GameState deferred position round-trips
through `load_progress()`; locked async refused; blocked-path background failure
reports via flush + `last_write_error()` with the previous save intact; corrupt
main save falls back to `.bak`. Existing `test_player_position` (incl. separate
restart-process probe) and the save-isolation/migration suites pass unchanged.

## F. Draw-call and rendering breakdown

Settled village, visible surfaces by source (probe counts, Phase 3.1 final):
StaticBatches 279 surfaces across 10 root meshes (all buildings, farm, school
campus, props, meadow details, cold spring now merged); SchoolCampus leftovers 62
(alpha-blend glass/flag + 1 shader — must stay per-instance for sorting); Markers
56 (rings pulse per-frame — must stay); FarmWildlife 76 (animated — must stay);
Player+accessories 20; RoadBlock 13; School marker building 2; ground/road/
ridges/backdrop ≈ 7. **Total visible: 512 surfaces / 245 instances** (Phase 3.0:
728/402; original baseline: 836/522). Spawn-view draw-call snapshot: **612**
(Phase 3.0: 821; baseline: 921). Node/collider totals: 18,372 nodes / 1,093
colliders (node total fell vs Phase 3.0's 18,827 because the dirty-tree school
builder state changed between phases — bisected: reverting each Phase 3.1 edit in
turn does not restore the old count; its own tests pass on the current builder).

## G. MultiMesh and visibility optimizations

- **Alpha-scissor batching (applied):** classification of all unbatched leftovers
  showed 119 meshes (~220 surfaces) were alpha-scissor — opaque-pass cutout,
  depth-writing, no sorting needed. The batcher now merges `TRANSPARENCY_DISABLED`
  and `TRANSPARENCY_ALPHA_SCISSOR`; alpha-blend and alpha-hash stay excluded.
  Visual safety was proven three ways: (1) format/array fidelity of merged Vinish
  and Kenney surfaces is exact (normals/tangents ≤0.01° under rotated appends);
  (2) isolated A/B renders (raw vs merged coconut/banana/bamboo/Kenney tree in one
  frame) are pixel-identical (60 px of 921,600); (3) in-village orchard captures
  with the allowance on vs off are indistinguishable (the apparent orchard diff
  between capture runs reproduced identically with the allowance off — it is
  deferred-batch install timing during the capture sequence, a pre-existing
  batched-vs-raw shading delta in farm foliage, not a scissor effect).
- **Grass MultiMesh chunking (evaluated, not applied):** the 500-instance meadow
  MultiMesh submits all instances every frame (whole-meadow AABB). Vertex cost is
  trivial (~25k tris against ~800k primitives in view) and chunking would *add*
  draw calls (1 → N) while risking the `GrassTufts` node/meta contract. Not worth it.
- **Visibility ranges / LOD (evaluated, not applied):** the batch roots are already
  frustum-culled per root; the remaining in-view cost at spawn is legitimately
  visible village (the whole strip is the authored vista, ridges included). Hard
  distance cutoffs would pop buildings/treeline into view — rejected under the
  no-pop-in rule. Revisit only with an art-approved vista pass.
- **Materials:** duplicate flat materials and per-part `BoxMesh` resources in the
  builders are now shared (see A). Shadow casting was already globally off; the sun
  has shadows disabled; no real-time shadow cost remains to remove.

## H. Files modified (Phase 3.1)

- `scripts/autoload/save_system.gd` — async writer (generations, mutex, worker,
  `.bak` crash safety, flush hooks), atomic-write fallback hardening, cheaper
  `_ensure_directory`.
- `scripts/autoload/game_state.gd` — additive `save_progress_async()` +
  `defer_disk_write` parameter (defaults preserve every existing caller).
- `scripts/gameplay/village_world.gd` — moving checkpoint goes async (interval back
  to 2.0 s), iterative shadow-disable walk, wall-band material duplicate.
- `scripts/gameplay/static_mesh_batcher.gd` — gather slicing per mesh in the
  incremental path; alpha-scissor surfaces batchable.
- `scripts/gameplay/building/building_kit.gd` — shared flat/stone/timber/pane
  materials, shared `BoxMesh` by size.
- `scripts/gameplay/school_campus.gd`, `scripts/gameplay/gymnasium_interior.gd` —
  duplicate shared flat material before mutating cull mode.
- `scripts/tests/test_async_save.gd` — **new** async-save correctness suite.
- `scripts/tests/run_tests.gd` — register the new test.
- `scripts/tests/test_title_navigation.gd` — settle budget 240 → 1,200 frames with
  rationale comment (proven timing flake under load; behavior unchanged).
- `scripts/tools/perf_probe_village.gd` — >16.67 ms counts, ready/first-frame/
  playable/settle timings, deferred-dispatch timing. (`tmp_*` one-off diagnostic
  scripts used during the investigation were deleted, not kept.)
- `docs/PHASE3_1_PERFORMANCE_REPORT.md` — this report.

## I. Preservation checks

Movement speeds and clips re-verified by probe legs; jump/swim/camera code paths
untouched (camera query reuse is from Phase 3.0). Farm: all crop builds untouched;
scissor batching proven pixel-identical in isolation and toggle-identical in
village; `test_philippine_farm` passes. Save format byte-compatible (same JSON
wrapper; `.bak` is an additional sibling file, never read unless the main file is
missing/corrupt); production save untouched by tests (`production_save_integrity`
passed this run). No assets removed; no visual content changed by design — the
only rendering change is *which* draw calls submit identical triangles.

## J. Regression results

Full suite (`run_tests.gd -- --test-save-suite=full`): **58 run, 52 passed, 6 failed.**

Passing (relevant): test_async_save (new), test_player_position (+ restart probe),
test_save_isolation, test_save_migration, test_progression_persistence/chains,
test_3d_transition_loading, test_3d_navigation, test_3d_fence_layout,
test_3d_camera, test_3d_touch_controls, test_3d_back_navigation,
test_3d_cold_spring_water, test_philippine_farm, test_character_walk,
test_character_walk_states, test_character_jog, test_character_run_speed,
test_foot_alignment, test_village_flow, test_prototype_playthrough,
test_activity_return_flow. `production_save_integrity` **passed** this run.

Failed — all pre-existing, unchanged counts vs Phase 3.0:
- `test_3d_nature_collision` — the same 4 documented assertions (NatureShape005/029).
- `test_theme_components` (17), `test_all_sessions_playable` (24),
  `test_content_provenance` (4), `test_word_trail_content` (6) — dirty-tree
  UI/content state from earlier phases; files untouched by Phase 3.1.
- `test_title_navigation` — the documented timing/settle flake: fails at the stock
  240-frame budget under current machine load, passes at 1,200 (now set, with
  comment) and passed standalone twice at 1,200. Behavior verified correct.

Also run: headless `--import` (clean), main-scene smoke `--quit-after 5` (clean),
`git diff --check` (clean), `graphify update .`.

## K. Desktop vs Android validation status

Desktop only. **No Android measurements exist; do not quote these numbers as mobile
performance.** The probe (`scripts/tools/perf_probe_village.gd`) is device-ready:
run it windowed on the target device with an isolated save dir
(`-- --test-save-dir=user://__test_saves__/perfprobe/device1`) and it prints the
same leg stats, counts and save timings. Expected device differences to measure:
cold `_ready` and gather costs scale with CPU (likely several× desktop), the warm
batch cache (41 ms desktop) correspondingly more valuable; draw calls (~612) weigh
more on mobile GL drivers; save-write cost is device-flash/AV dependent (no 360-style
scanner on Android, but flash flush latency differs). The async checkpoint removes
the save hitch regardless of device storage speed, which is the main mobile win.

## L. Remaining bottlenecks

1. **Synchronous complete build** (~0.5 s headless / ~0.8–1.7 s loaded windowed):
   Farm + SchoolCampus builders instantiate ~14k nodes. The structural fix is
   MultiMesh conversion inside those builders (furniture, crops' repeated parts)
   with per-instance metadata preserved via transform lists — a dedicated phase,
   not a safe drive-by. Until then, staging was rejected (see A).
2. **Cold batch tail**: first-ever build slices over ~200 frames while rendering
   unbatched geometry (hub backdrop absorbs this in the real flow; direct-to-village
   cold entry still shows a heavy first seconds, now without >250 ms single frames).
3. **Stop/exit sync writes** still cost a few ms on the spot frame (bak copy +
   direct write; ≈5.6 ms measured under AV load, ~2 ms healthy). Deliberate:
   durability over micro-hitch at rest.
4. **Draw calls** ~612 at spawn; the remaining unbatched sets are animated
   (wildlife), pulsing (markers), or genuinely transparent (school glass/flag) —
   correctly excluded. Mobile draw-call pressure remains the main reason to test
   on device next.
5. **One farm-entry frame** of 31–36 ms right after teleporting into the farm
   (first-use uploads/broadphase sync); does not recur within a leg.
6. School builder node-count drift noted in F (external dirty-tree change between
   phases; builder tests pass on current state).

## Reproduce

```powershell
# Legs, counts, timings (headless CPU + windowed GPU):
& "C:\dev\godot\Godot.exe" --headless --path C:\Maglambing-Word-Quest `
  --script res://scripts/tools/perf_probe_village.gd `
  -- --test-save-dir=user://__test_saves__/perfprobe/run1
& "C:\dev\godot\Godot.exe" --path C:\Maglambing-Word-Quest `
  --script res://scripts/tools/perf_probe_village.gd `
  -- --test-save-dir=user://__test_saves__/perfprobe/run2

# Async save correctness:
& "C:\dev\godot\Godot.exe" --headless --path C:\Maglambing-Word-Quest `
  --script res://scripts/tests/test_async_save.gd `
  -- --test-save-dir=user://__test_saves__/async_save/local

# Full suite:
& "C:\dev\godot\Godot.exe" --headless --path C:\Maglambing-Word-Quest `
  --script res://scripts/tests/run_tests.gd -- --test-save-suite=full
```
