# Phase 3.0 — Whole 3D Village Performance Report

Frame-time stability pass on the production village (`VillageWorld.tscn`).
Measurement tool: `scripts/tools/perf_probe_village.gd` (isolated test save required):
drives idle / walk / jog / sprint legs at spawn, road, farm and school, records
per-physics-frame wall times, counts nodes/meshes/colliders, and times the save write.

All numbers below are this dev desktop. **No physical Android device was available;
mobile FPS is unverified.** Headless numbers cover CPU/script/physics only — the
headless renderer is a dummy, so headless draw calls (0) are meaningless. Windowed
runs are GL Compatibility at 1280x720, vsync 60 Hz (mean frame time therefore floors
at 16.67 ms; p95/p99/max are the signal).

## A. Baseline (before)

| Scenario | Result |
|---|---|
| Village `_ready` (headless) | 1,312–1,424 ms cold; warm rebuild 1,163–1,231 ms |
| Static batch (headless) | 808–901 ms every build (gather ≈ 490 ms, merge ≈ 300 ms) |
| Arrival in windowed play (cold, direct) | Village painted **unbatched**: worst frame 16,311 draw calls / 799,626 primitives; idle leg mean 80.7 ms, p95 210 ms, **max 1,851 ms**, 98/150 frames > 33 ms while batching sliced |
| Walk (spawn→road) | p95 37.4 ms, p99 51.7 ms, max 56.2 ms, 16/240 frames > 33 ms |
| Jog | p95 29.4 ms, max 52.1 ms, 8/240 > 33 ms |
| Sprint | p95 27.3 ms, max 45.4 ms, 5/180 > 33 ms |
| Farm walk | p95 37.2 ms, p99 49.0 ms, max 55.7 ms, 21/240 > 33 ms |
| School walk | p95 19.4 ms, max 26.3 ms, 0 > 33 ms (already clean) |
| Scene graph | 18,824 nodes; 16,121 MeshInstances (Farm 6,906, SchoolCampus 7,408); 1,093 colliders (698 in SchoolCampus); 836 visible surfaces / 522 visible instances after batching |
| Position save write | 4.4–5.1 ms per write (JSON stringify only 0.02–0.04 ms; the synchronous file open/write/close is the cost), fired every 2.0 s while moving |
| Hot-path micro-costs | nameplate anchor 0.008 ms/frame, interaction scan 0.014 ms, clip lookup 0.007 ms — all negligible, left alone |

Adventure Map opening itself (threaded load + loading card) measured as a one-time
~1.3 s ready (behind the loader) plus the batch-slicing tail above; no persistent
post-load cost came from the transition code.

## B. Bottlenecks (measured, ranked)

1. **Static batch rebuilt from scratch on every village entry**, then sliced over
   frames in windowed play while the unbatched village was already being drawn.
   Cold direct arrivals spent ~114 frames at very low FPS; warm arrivals (hub → map,
   every return from an activity) re-paid ~0.8 s of gather+merge and its sliced
   frames — the "heavy right after the Adventure Map opens" window. Responsible:
   `StaticMeshBatcher.batch/batch_incremental`, called from `VillageWorld._ready`.
2. **Merge budget checked only between material groups.** One group (farm wood,
   school furniture) holds thousands of entries; a single group overran a frame by
   tens of ms (the 1,851 ms arrival frame class).
3. **Synchronous position-save flush every 2.0 s while walking** (`GameState.
   save_player_position` → `SaveSystem.write_save`): ~4.5–5 ms spike on the frame it
   lands, roughly every 120 frames of movement — the periodic micro-freeze while
   walking/running.
4. **Unbatched roots**: Props (53 instances / 67 surfaces), MeadowDetails (47/51),
   ColdSpring (96/113) rendered as individual instances.
5. Per-frame camera raycast allocated a fresh `PhysicsRayQueryParameters3D` + RID
   array 60×/s (minor GC; fixed by reuse).

Not bottlenecks (measured): player clip resolution, nameplate anchoring, marker
interaction scan, farm wildlife `_process` (13 critters), water-state cache.

## C. Optimizations applied

| File | Change | Why |
|---|---|---|
| `scripts/gameplay/static_mesh_batcher.gd` | Static cache of finished batches: per root, the merged `ArrayMesh` + hide list as child-index chains with mesh resource-path validation. Warm builds skip gather+merge entirely; any mismatch evicts and falls back to the full batch. Only identity-transform scenes are cached. | Batch was 0.8 s and re-sliced on every entry; builders are deterministic (fixed seeds). Index chains instead of name paths because auto-named nodes (`@MeshInstance3D@97`) differ per build. |
| same | Merge loop now yields mid-group every 256 entries when over budget | Bounds batch work per frame to ~6 ms regardless of group size (cold path). |
| `scripts/gameplay/village_world.gd` | `Props`, `MeadowDetails`, `ColdSpring` added to `STATIC_BATCH_ROOTS` | −231 visible surfaces individually drawn; colliders live in separate bodies, nothing toggles these roots at runtime. Animated/toggled roots (RoadBlock, FarmWildlife, Markers) deliberately excluded. |
| same | `POSITION_SAVE_INTERVAL` 2.0 s → 5.0 s while continuously moving (stop/exit/pause/focus writes unchanged and still immediate) | Removes 3 of every 5 save-write hitches during movement; stop-point resume remains exact. Only an abrupt kill mid-stride resumes ≤5 s back. |
| `scripts/gameplay/camera/follow_camera_3d.gd` | Reuse one collision ray query + exclude array | One allocation set per frame → zero after first. |
| `scripts/tests/test_3d_transition_loading.gd` | Batch-children bound 6 → 10 (one per authored root) | Reflects the expanded root list; grouping invariant unchanged. |
| `scripts/tools/perf_probe_village.gd` | New diagnostic probe (this report's measurements) | Reproducible before/after evidence. |

Preserved: all visuals (batch contents identical, validated per-node), Tonyo's
appearance/gaits/speeds/camera, farm crops and metadata, village layout, save file
format and every save trigger except the moving-checkpoint cadence, all colliders.

## D. Before → after

Windowed, settled village, per leg (frames > 33 ms per leg in brackets):

| Leg | p95 before → after | p99 before → after | Max before → after | >33 ms |
|---|---|---|---|---|
| Walk | 37.4 → **23.1 ms** | 51.7 → 28.9 | 56.2 → 34.2 | 16 → 1 |
| Jog | 29.4 → **22.4 ms** | 48.3 → 25.4 | 52.1 → 29.4 | 8 → 0 |
| Sprint | 27.3 → **22.3 ms** | 39.6 → 31.3 | 45.4 → 36.8 | 5 → 1 |
| Farm walk | 37.2 → **21.5 ms** | 49.0 → 31.0 | 55.7 → 41.5 | 21 → 1 |
| School walk | 19.4 → 20.8 ms | 24.8 → 26.2 | 26.3 → 35.1 | 0 → 1 |

Arrival: worst frame during cold batch slicing 1,851 ms → 258 ms. Warm arrival
(hub/activity return): batch 767–828 ms → **41 ms** (headless CPU), settle 5–6
frames; warm `_ready` 1,163–1,231 ms → **436 ms** (headless). Cold `_ready`
unchanged (~1.37 s headless; the one-time cache store costs ~0.1–0.25 s and is
amortized over every later entry).

Graph/render totals (settled): visible surfaces 836 → **728**, visible mesh
instances 522 → **402**, batch children 6 → 9 (StaticBatches surfaces 217 → 233).
Spawn-view draw-call snapshot 921 → 821 (single-frame monitor, varies by frame).
Node/collider counts unchanged (18,827 nodes, 1,093 colliders) — see G.

## E. Functional QA

Probe legs verified speeds and clips live in the settled village: Walk 2.0 m/s,
WalkJog 3.5 m/s, Root|Run 10.0 m/s at spawn/road/farm/school. Jump and swim code
paths were not touched; movement/camera/save tests below cover them. No visual
change is expected anywhere: batched geometry is byte-identical vertex data, and
the cache validates every reused hide target before hiding anything.

## F. Regression results

Full suite (`run_tests.gd -- --test-save-suite=full`): **57 run, 51 passed, 6 failed.**

Passing (relevant): test_3d_transition_loading, test_3d_navigation,
test_3d_fence_layout, test_3d_camera, test_3d_touch_controls,
test_3d_back_navigation, test_3d_cold_spring_water, test_philippine_farm,
test_character_walk, test_character_walk_states, test_character_jog,
test_foot_alignment, test_player_position, test_village_flow,
test_title_navigation (passed this run), test_prototype_playthrough,
test_activity_return_flow.

Failures:
- `test_3d_nature_collision` — exactly the **4 documented pre-existing** failures
  (NatureShape005/029 source links). Unchanged.
- `production_save_integrity` — documented intermittent; production file changed
  3,415 → 3,414 bytes during the suite. Pre-existing, unrelated to this phase
  (save paths untouched except cadence). Flagged, not hidden.
- `test_theme_components` (17), `test_all_sessions_playable` (24),
  `test_content_provenance` (4), `test_word_trail_content` (6) — TitleScreen
  structure and sari-sari content-string assertions in files this phase did not
  touch (pre-existing dirty-tree state from earlier phases). Not attributed here.

Also run: headless `--import` (clean after first cache), main-scene smoke
`--quit-after 5` (clean on rerun; one transient JSON-token error on the first
post-import run, not reproduced), `git diff --check` (clean), `graphify update .`.

## G. Remaining bottlenecks / next phase

1. **Cold first build** still costs ~0.8–1.4 s `_ready` plus a cold batch that
   slices over ~114 low-FPS frames if the player walks immediately (in normal flow
   this happens once, behind the hub backdrop/menu). Per-root gather is not sliced
   mid-root (SchoolCampus gather is one frame). Slicing gather is the mechanical
   next step if cold direct entry matters.
2. **Scene-graph size unchanged**: 18.8k nodes / 16.1k mesh instances (hidden
   originals stay by design for tools/tests). Farm and SchoolCampus instantiate
   per-part meshes; converting repeated crops/furniture to `MultiMeshInstance3D`
   (preserving per-instance crop metadata via transform lists, as MeadowGrass
   already does) is the structural fix — larger, needs its own design + test pass.
3. **Save flush still costs ~4.5–5 ms when it fires** (now ≥5 s apart while moving,
   immediate on stop). A threaded flush with generation ordering would remove the
   spike entirely but touches save semantics; deferred deliberately.
4. **Draw calls**: ~820 at spawn view on desktop. Alpha/foliage leftovers
   (Props 44 surfaces, etc.) stay unbatched by the batcher's conservative rules.
   Camera far plane is still the 4,000 m default with fog off; visibility ranges
   were evaluated but not applied (pop-in risk near locations) — needs an
   art-approved distance pass.
5. **Android unverified.** Gather/merge/store costs will be several× higher on
   mobile CPUs (cache makes repeats cheap regardless), and the save-write and
   draw-call costs are device-dependent. A physical-device run of the probe
   (windowed, at spawn/road/farm/school) is required before any mobile FPS claim.
