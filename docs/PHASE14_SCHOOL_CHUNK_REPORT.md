# PHASE 14 — SCHOOL CHUNK: FINE-GRAINED TIME CHECKS (S1)

Controlled implementation of Phase 13 recommendation S1 only. Result: **S1 ACCEPTED.**

## 1. Baseline hashes and worktree state

Before editing (Phase 13 accepted state, verified): `village_world.gd 52BB61A4…`,
`static_mesh_batcher.gd 0103195E…`, `player_3d.gd 0718546E…`,
`philippine_farm.gd AA1B3E60…`, `phase12e_pipeline_probe.gd 72FC48B7…`.
Worktree: 529 dirty/untracked entries (pre-existing user work, all preserved).
Only the editor process (PID 133016) was running; no concurrent probes.

## 2. Exact S1 source location

- `scripts/gameplay/static_mesh_batcher.gd:145` — new `append_check_every` parameter.
- `scripts/gameplay/static_mesh_batcher.gd:263` — the append-loop cadence check.
- `scripts/gameplay/village_world.gd:707` — hub deferred call site passes `8`.

## 3. Exact implementation details

```gdscript
static func batch_incremental(
	scene: Node3D,
	root_names: Array[String] = [],
	frame_budget_ms: float = 6.0,
	progress: Callable = Callable(),
	append_check_every: int = 256   # new, default preserves old behavior
) -> Dictionary:
    ...
			if since_slice >= append_check_every:   # was: >= 256
				since_slice = 0
				if not await _slice_wait(scene, frame_budget_ms, slice_start):
```

Hub call (`_batch_static_geometry_deferred`, `village_world.gd:702-707`):

```gdscript
await StaticMeshBatcher.batch_incremental(
	self, STATIC_BATCH_ROOTS, LOAD_BATCH_FRAME_BUDGET_MS, Callable(), 8)
```

The clock is now consulted every 8 appends on the hub path instead of every 256;
`_slice_wait` still yields only when the 48 ms budget is spent, mid-group, between
appends. Entry order, grouping, commits, cache store, and progress reporting are
untouched. No entries can be skipped or duplicated: yields occur between appends
of the same entry sequence, exactly as the pre-existing mid-group yield already did.

## 4. Fixed 48 ms confirmation

`LOAD_BATCH_FRAME_BUDGET_MS = 48.0` unchanged; both call sites pass it unchanged.
S1 changes check *cadence*, not the budget value.

## 5. Adaptive batching absence confirmation

No `adaptive` identifier exists in `village_world.gd` or `static_mesh_batcher.gd`.
No feedback, trimming, or dynamic budgets. (The rejected Phase 12G design stays removed.)

## 6. Live-world batching unchanged confirmation

Live call site (`village_world.gd:632`) is textually unchanged and does not pass the
new parameter, so it runs with the default cadence of 256 — identical behavior and
identical grouping/order/output as before. The batcher file hash changed only because
of the new defaulted parameter and the cadence condition; the live path's effective
code path is demonstrably unchanged.

## 7. Baseline vs S1 measurements

Pipeline probe, 6 s hub visit, sequential. Baseline = fresh pre-edit run (B0) plus
Phase 13 pipeline run; S1 = five post-edit runs.

| Metric | Baseline (256) | S1 (8-entry checks) |
|---|---|---|
| Worst chunk CPU | 140.9 ms production (12G); 88.8–136.6 ms replica | worst 8-entry segment 20.7 ms replica → slice ≤ ~69 ms CPU |
| Max single append | 6.3–8.5 ms | 8.0 ms (unchanged class) |
| Frames >33.3 ms | 50–54 | 67–75 |
| Frames >50 ms | 46–52 | 63–72 |
| Frames >100 ms | 18–21 | **4–9** |
| Max frame | 204–229 ms (first-frame class) | 190–224 ms (same class, untouched) |
| Avg frame (hub window) | 39–52 ms | 45–66 ms |
| Merge completion | 4 688–5 747 ms | 5 509–6 555 ms |
| Map entry | 1 555–1 805 ms | 1 569–1 704 ms |

>100 ms frames — the Phase 13 spike signature — fall by roughly two-thirds to three
quarters. Work spreads into more 50–90 ms frames (counts >33/>50 rise), as in 12G.
Worst-case frame does not regress (the maximum remains the first-frame event, which
S1 does not touch by design).

## 8. All sequential S1 run results

| Run | Complete? | Done (ms) | Margin* | >33 | >50 | >100 | Max | Map entry |
|---|---|---|---|---|---|---|---|---|
| S1-1 | yes | 5 664 | ~1.4 s | 67 | 64 | 6 | 201.5 | 1 620 ms |
| S1-2 | yes | 5 795 | ~1.3 s | 70 | 63 | 6 | 224.1 | 1 704 ms |
| S1-3 | yes | 6 055 | ~1.0 s | 72 | 68 | 4 | 194.2 | 1 636 ms |
| S1-4 | yes | 5 509 | ~1.6 s | 67 | 63 | 7 | 197.7 | 1 569 ms |
| S1-5 | yes | 6 555 | ~0.5 s | 75 | 72 | 9 | 190.4 | 1 604 ms |

*Margin = completion offset vs map input at ~7.1 s after hub activation
(trailing 6 s linger after ~1.1 s backdrop wait). All five completed before the tap.
Required gate was 3/3; observed 5/5. Completion runs ~0.4–0.8 s later than baseline
(more, shorter slices) — the known cost of finer cadence, without the 12G feedback
failure mode: the budget itself never shrinks, so throughput degradation is bounded
by yield overhead only.

## 9. Cache completion and Adventure Map entry results

Every S1 run: merge completes before `_open_village`, map entry is a cache hit
(apply 47.8–51.0 ms, entry 1 569–1 704 ms vs baseline 1 555–1 805 ms), warm repeat
entry normal (1 256–1 428 ms, cache 48.6–53.1 ms). No rebuilds, no duplicate worlds
(probe RESULT PASS; single village, steps_done=39).

## 10. Mesh output and ordering equivalence

By construction: same groups, same entry order, same commits, same cache store —
only the yield-check cadence changed. Verified by counts from the forensic replica
(same static helpers): 13 795 instances, **13 848 entries, 3 050 unique meshes,
276 groups** — identical before and after. Zero skipped/duplicated entries.
Cache validity proven functionally: every map entry cache-hits and repeat entries
work (probe). Visuals/collisions: merged geometry is built from the identical entry
sequence; transition and journey tests pass (below).

## 11. Regression test results (sequential, save-isolated)

| Test | Result |
|---|---|
| Journey #4 `test_character_journey_start` | PASS |
| Touch #9 `test_3d_touch_controls` | PASS |
| Transition #21 `test_3d_transition_loading` (29 checks) | PASS |
| Walk #59 `test_character_walk` | PASS |
| Walk #60 `test_character_walk_states` | PASS |
| Camera Toggle harness (56 checks) | PASS |
| Title input #2 `test_title_input` | PASS |
| Character selection #3 `test_character_selection` | PASS |
| `test_save_isolation` | PASS |
| `test_save_write_protection` | PASS |

Known baselines, re-run and unchanged (not relabelled): `test_title_navigation` FAIL
(2 engine errors, documented race), `test_3d_camera` FAIL (6/119, identical to
12F/12G baseline). Full suite not run (not justified; headless tests use the
synchronous batch path, which S1 does not touch).

## 12. Production save integrity

Before: 8 237 bytes, SHA-256 `27F4D166E5CE8ED0B9207464E01B9ABE44AA00EBF7D6615754CF0FDD6B9D36BB`,
mtime 2026-12-14 14:50:52. After all runs: **identical size, hash, and mtime**.
All probes/tests used isolated dirs under `user://__test_saves__/phase14_*/`.

## 13. Files changed and explicitly untouched

Changed:
- `scripts/gameplay/static_mesh_batcher.gd` → `D531B04F…` (S1 parameter + cadence)
- `scripts/gameplay/village_world.gd` → `5C052E34…` (hub call passes `8`, comment)
- `scripts/tools/phase13_forensic_probe.gd` → `C5230B41…` (dev replica cadence 256→8)
- `docs/PHASE14_SCHOOL_CHUNK_REPORT.md` (new)

Untouched (hash-verified): `scripts/gameplay/player/player_3d.gd` (`0718546E…`),
`scripts/gameplay/philippine_farm.gd` (`AA1B3E60…`),
`scripts/tools/phase12e_pipeline_probe.gd` (`72FC48B7…`), all assets, `project.godot`.
Worktree otherwise preserved (529 entries pre-existing; no resets/deletes).
Graph refreshed (`graphify update .`).

## 14. Android validation status

**ANDROID VALIDATION: NOT RUN — NO DEVICE ATTACHED** (`adb devices` empty).
Desktop numbers above are not Android claims. Hypothesis only: on low-end hardware
the 20.7 ms worst segment and the ~0.5–1.6 s completion margins will both scale with
CPU speed; the margin is the quantity to watch on device, since S1 trades a bounded
amount of completion time for spike removal.

## 15. Final decision: S1 ACCEPTED

All gate criteria met: 5/5 completions before the map tap (≥3 required), >100 ms hub
frames reduced 18–28 → 4–9, worst chunk CPU 140.9 ms → ≤ ~69 ms slice bound,
max frame unchanged in class, map entry comparable, zero dup/skip (identical counts),
cache/repeat behavior correct, live batching behavior unchanged, regressions pass,
production save untouched. H1/H2 not attempted, per scope.

STOP — awaiting explicit approval before any further phase.
