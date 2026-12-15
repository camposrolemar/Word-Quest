# PHASE 12G — ADAPTIVE PLAYERHUB BATCHING EVALUATION

Question: can an adaptive PlayerHub batch budget keep Phase 12F's cache-completion win
while removing the concentrated >100 ms frames (19–22 per 6 s hub visit at fixed 48 ms)?

Answer: **No — the tested adaptive strategy was rejected and the fixed 48 ms
PlayerHub-only budget was restored byte-identically.** Adaptive runs cut >100 ms hub
frames to 1–6, but cache completion before Adventure Map fell to 2/4 (fixed: 6/6 at the
same 6 s visit). The feedback trims the budget exactly on slower runs, which is when the
completion margin matters most.

Environment: Windows desktop, Godot 4.7.2, GL Compatibility, windowed probe
`res://scenes/tools/phase12e_pipeline_probe.tscn --hub-wait=6000`, sequential runs,
all save-isolated under `user://__test_saves__/phase12g_*/`.

---

## 1. Baseline reproduction (Part A — fixed 48 ms, hub-only)

Phase 12F state verified before running: `village_world.gd` passes
`LOAD_BATCH_FRAME_BUDGET_MS` (48.0) to the hub's deferred `batch_incremental`;
the live-village call site and constant are unchanged; the batch cache is the static
`_batch_cache` keyed by `scene_file_path`, stored sliced after install, erased on any
resolution mismatch. No duplicate construction: one backdrop world, one deferred merge.

| Run | Merge done (after hub activation) | Merge wall | Map entry | Map batch |
|---|---|---|---|---|
| C1 | 5 234 ms | 4 128 ms | 1 612 ms | 48.8 ms cache |
| C2 | 5 696 ms | 4 444 ms | 1 721 ms | 50.0 ms cache |
| P1 (instrumented) | 5 551 ms | 4 467 ms | 1 605 ms | 50.2 ms cache |
| F1 (post-restore check) | 5 747 ms | 4 588 ms | 1 805 ms | 53.2 ms cache |

Repeat (warm) map entry in the same runs: 1 331–1 485 ms, cache apply 48–54 ms.
Phase 12F's B3/B4 (same 6 s visit) completed at 5 438 / 4 948 ms with map entries
1 675 / 1 621 ms. **Fixed-budget completion at a 6 s visit: 6/6.**

## 2. Exact causes of long PlayerHub frames (Part B)

The budget is a **target checked at chunk boundaries**, not a strict per-frame CPU cap:
append checks every 256 entries, fold every 128 instances, collect/install/store every
512 nodes, village build steps between steps (10 ms budget). A frame is
chunk CPU + rendering the still-unbatched village (~14k draws) + hub UI + the two
`UPDATE_ALWAYS` avatar SubViewports, all in one iteration — the batcher resumes on
`process_frame` and its chunk renders in that same frame.

Measured per-operation maxima (one instrumented run, instrumentation reverted after):

| Operation | Total CPU | Longest indivisible call | Verdict |
|---|---|---|---|
| `SurfaceTool.append_from()` | 2 245 ms | **6.9 ms** (single entry) | not the spike source per call |
| 256-entry append chunk | — | **140.9 ms** (SchoolCampus tan-material group) | **the spike source** |
| `SurfaceTool.commit()` | ~75 ms | 9.1 ms (3 041-entry group) | not the source |
| `_gather_mesh` fold | ~330 ms (12F) | 1.4 ms | not the source |
| collect / install / store | ~20 / 20–200 / 50–135 ms (12F) | small chunks | not the source |

So >100 ms frames during the merge are 256-entry chunks of large meshes (up to ~141 ms
CPU) stacked on unbatched-village rendering. The chunk is safely splittable: entries are
independent `append_from` calls and the loop already yields mid-group.

Two non-batching frame classes also appear in the hub window and must not be attributed
to the merge:

- **~204–214 ms every run's maximum** lands immediately after `hub_activated`, before
  `hub_backdrop_built` — the hub's first frame (UI + avatar SubViewport first renders),
  before the deferred merge even starts. Deterministic across runs (206.4 / 206.7 ms).
- **71–140 ms frames before the backdrop is built** are village build steps: the 10 ms
  build budget is also boundary-checked, and indivisible steps measured up to ~90 ms
  in Phase 12F (`_farm_traditional`, school buildings).

## 3. Fixed vs adaptive comparison (Parts C–D)

Candidate tested (single strategy, hub-only, append phase only): frame-time feedback —
clock checked every 8 appends; on each yield the measured frame interval trims the
budget (×0.65 above 110 ms, ×0.85 above 85 ms, floor) or restores it (×1.15–1.3 below
65/45 ms, cap 48 ms). Live village path untouched (adaptive off by default).

| Run | Tuning | Complete < map? | Merge done | >33.3 | >50 | >70 | >100 | avg | max | Map entry |
|---|---|---|---|---|---|---|---|---|---|---|
| C1 fixed | — | yes | 5 234 ms | 54 | 51 | 46 | 16 | 43.3 | 206.7 | 1 612 ms |
| C2 fixed | — | yes | 5 696 ms | 54 | 52 | 50 | 28 | 49.2 | 206.4 | 1 721 ms |
| P1 fixed | — | yes | 5 551 ms | 56 | 52 | 46 | 24 | 50.6 | 214.3 | 1 605 ms |
| F1 fixed | — | yes | 5 747 ms | 54 | 52 | 45 | 26 | 52.5 | 203.9 | 1 805 ms |
| D1 adapt v1 | floor 24, recover <45 | yes | 6 360 ms | 95 | 89 | 31 | **1** | 52.6 | 202.2 | 1 605 ms |
| D2 adapt v1 | floor 24, recover <45 | **no** | >7 100 ms | 101 | 98 | 48 | 3 | 72.0 | 214.1 | 4 464 ms rebuild |
| D3 adapt v2 | floor 32, recover <65 | yes | 6 239 ms | 86 | 81 | 56 | 3 | 53.9 | 206.8 | 1 721 ms |
| D4 adapt v2 | floor 32, recover <65 | **no** | >7 100 ms | 92 | 88 | 78 | 6 | 79.2 | 218.3 | 4 615 ms rebuild |

Counts are the probe's post-activation hub window. v1's recovery band (<45 ms) was
unreachable while the unbatched village renders, so the budget ratcheted to its floor;
v2 (reachable recovery, floor 32) fixed D3 but D4 — a slower run (avg frame 79 ms) —
still pinned low and missed. **Adaptive completion: 2/4. Fixed: 6/6.** Per the decision
rule the adaptive code was removed and the exact fixed baseline restored (F1 above
confirms restored behavior).

## 4. Frame buckets >33.3 / >50 / >100 ms

See table in §3. Fixed 48 ms: >100 ms = 16–28 per window. Adaptive: 1–6. The >100 ms
frames are almost entirely eliminated by finer clock checks — but work spreads into
more 50–90 ms frames (>50 count rises 51–52 → 81–101), so average frame time does not
improve and >70 ms counts are not consistently reduced.

## 5. Input responsiveness

The probe performs no synthetic taps during the hub visit, so input latency is assessed
by frame proxy: a tap waits for the current frame. Fixed budget worst-case wait during
the merge ≈ one 141 ms chunk + render; adaptive caps the slice near its budget
(≤ ~55 ms + render). Adaptive is better for isolated tap latency, but >70 ms frames —
the more common stall — are not reduced overall (fixed 45–50; adaptive 31–78).

## 6. Cache completion reliability

Fixed 48 ms at a 6 s hub visit: **6/6** (5.23–5.75 s after hub activation; map input at
~7.1 s). Adaptive: **2/4** (completions at 6.24–6.36 s left only 0.7–0.9 s margin;
slower runs missed entirely and paid a 2.8–3.4 s rebuild inside map entry).
This is the deciding failure.

## 7. Map-entry timing

Cache-hit entries are identical in both configs (1 605–1 805 ms entry, 48–54 ms apply).
Adaptive misses cost 4 464–4 615 ms — the Phase 12F pre-fix behavior returning.

## 8. Files changed and hashes

No production change is retained. Final state is byte-identical to the Phase 12F
accepted state:

| File | SHA-256 (16) | Status |
|---|---|---|
| `scripts/gameplay/village_world.gd` | `52BB61A4…` | unchanged (12F hub 48 ms) |
| `scripts/gameplay/static_mesh_batcher.gd` | `0103195E…` | unchanged (adaptive + profiling fully reverted) |
| `scripts/gameplay/player/player_3d.gd` | `0718546E…` | unchanged |
| `scripts/ui/CharacterSelect.gd` | `EEB48D01…` | unchanged |
| `scripts/gameplay/philippine_farm.gd` | `AA1B3E60…` | unchanged (protected) |
| `scripts/tools/phase12e_pipeline_probe.gd` | `72FC48B7…` | dev probe only: >50/>70 buckets, hub-window stats, merge-completion polling |

Disclosure: the first instrumented profiling run failed to compile
(`surface_get_array_len` argument count) and its probe process idled at its frame limit
for ~15 min; that self-spawned probe (PID 142560) was closed. The pre-existing editor
instance (PID 133016) was never touched and remains alive. The re-run with the fix
produced §2's numbers.

## 9. Regression results

No production code change retained, so per Part F the full set was not re-run; the code
is byte-identical to the state that passed the full required set in Phase 12F.
Spot-checks on the restored code, sequential and save-isolated:

- Transition #21 `test_3d_transition_loading` (29 checks) — **PASS**
- Journey #4 `test_character_journey_start` — **PASS**
- Probe F1 — PASS (no gray frame, no duplicate world, cache hit, repeat entry works)

Carried from Phase 12F on identical code: Touch #9, Walk #59–60, Camera Toggle (56),
Title input #2, Character selection #3, save isolation, write protection — all PASS.
Known pre-existing failures unchanged and not relabelled: `test_title_navigation`
(race baseline), `test_3d_camera` (6/119, proven pre-existing in 12F).

## 10. Production-save integrity

`user://word_quest_save.json`: SHA-256 `E7DFDA83…`, mtime 2026-12-14 14:19:26 —
identical before the first 12G run and after the last one. (It had been rewritten at
14:19, between phases and outside this task; all 12G runs wrote only 486-byte synthetic
saves under `user://__test_saves__/phase12g_*/`.)

## 11. Android validation status

`ANDROID VALIDATION: NOT RUN — DESKTOP RESULTS ONLY.`
`adb devices` shows no attached device. Audit only (no device numbers claimed):
batching is CPU-bound (`append_from` 2 245 ms CPU for ~1M triangles on desktop);
assets are 706 files / 141.5 MB on disk (PNG sources 112 MB) with ETC2/ASTC import
enabled, so device texture VRAM is far below source size; merged meshes keep
~968k primitives (Phase 12E draw stats) as session-resident cache — tens of MB
vertex data estimated, device-unmeasured; mobile exports already render 3D at 0.85
scale (`village_world.gd:556`); the merge renders the ~14k-draw unbatched village for
~4–6 s, a sustained CPU+GPU burst whose low-end thermal cost is unmeasured.

## 12. Remaining bottlenecks

1. The 256-entry append chunk (up to 141 ms CPU) — splittable by finer clock checks,
   but only safe in combination with a completion guarantee the tested feedback
   tuning did not provide under variance.
2. Rendering the unbatched village during the hub merge (~24 ms/frame floor on this
   desktop; worse on low-end Android).
3. `append_from()` throughput itself (~0.9 µs/vertex class cost) — engine floor.
4. First-hub-frame ~206 ms warm-up and indivisible village build steps (≤ ~90 ms) —
   outside batching, unchanged by this phase.

## 13. Final selected batching strategy

**Fixed 48 ms PlayerHub-only budget (Phase 12F configuration), retained.**
Adaptive frame-feedback is rejected on reliability evidence (2/4 vs 6/6 completion),
not on responsiveness — it achieved its frame-time goal and still failed acceptance.
Any future revisit needs a completion guarantee (e.g. deadline-aware floor that rises
as the visit ages), which was out of scope here.

## 14. Preservation confirmation

All pre-existing dirty/untracked work preserved (525 status entries; no reset, clean,
stash, or unrelated edits). Village assets, collisions, camera, player, animation
synthesis, live 48 ms budget, Phase 12E gate and hub prewarm ordering untouched.
Graph refreshed (`graphify update .`: 2 322 nodes, 3 058 edges).

STOP — no further optimisation performed without approval.
