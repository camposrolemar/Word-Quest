# PHASE 15D — H1-a INCREMENTAL CHARACTER SELECTION VILLAGE CLEANUP

Result: **H1-a IMPLEMENTED; mechanism PASS on desktop. Two honest qualifications:**
(1) the first windowed A/B run hit the wall-cap fallback (750 ms) — cap raised to
2000 ms and re-validated with clean leaf-up completion; (2) the production save
changed at 18:03:51 from an **external** Godot launch (PID 158872, not launched by
this phase, no isolation args) — every Phase 15D test run is log-verified isolated.

## 1. Pre-implementation inspection

- Worktree: 536 pre-existing entries (user work preserved; stray `test_write.txt`
  from Phase 15C left untouched). Baseline hashes verified identical to Phase 15C:
  `scene_router F3C2503C…`, `CharacterSelect EEB48D01…`, `village_world 5C052E34…`,
  `static_mesh_batcher D531B04F…`, `player_hub 5597F4BA…`, `philippine_farm AA1B3E60…`.
- Prod save before: 8 237 bytes, `27F4D166…`, mtime 2026-12-14 15:08:43.
- Critical actual-code finding vs the 15C sketch: a READY-prewarmed hub makes
  `goto_scene_async → _finish_async_change` synchronous, so there is **no load
  window after START** unless the router holds the swap. CS prewarms the hub
  itself (`CharacterSelect.gd:138-139`), so the common case is exactly that.
  H1-a therefore gates inside `_finish_async_change` (destination known-good by
  construction on both the prewarm-READY and threaded-loaded paths).

Specialist integration (3 read-only reviews): architect (router hook, quiescence),
performance (4 ms budget, out-of-tree detach, `free()` not `queue_free`), QA
(test seam + sequential commands). One conflict resolved by the director:
architect's in-tree router holder rejected in favour of performance's **out-of-tree
detach** (CS SubViewport shares the main World3D — an in-tree invisible holder
would keep physics stepping and risk camera/env hijack in the main viewport).

## 2. Files changed (exact)

| File | Hash after | Change |
|---|---|---|
| `scripts/autoload/scene_router.gd` | `778FC564…` | Detach-candidate registry, `_finish_async_change` gate, `run_preview_cleanup()` seam + `_detach_and_cleanup_and_perform()`, token resets in `_fail_async`/`_abandon_finishing`, budget consts (4.0 ms / 120 quiesce frames / 2000 ms wall cap) |
| `scripts/ui/CharacterSelect.gd` | `AFC8E987…` | Register candidate in `_on_start_pressed` after saves; clear on goto-failure + `scene_change_failed`; `_play_idle` validity guard |
| `scripts/gameplay/village_world.gd` | `2B34BB1AA…` | `_batch_cancelled`/`_batch_deferred_active` flags, `cancel_pending_batch()`/`is_pending_batch_active()`, wrapper wiring, build-loop cancel return |
| `scripts/gameplay/static_mesh_batcher.gd` | `14BF2105…` | `_is_cancelled(scene)` meta check in `_slice_wait` (entry+exit) and after entry/cache awaits in `batch_incremental`. No signature changes |
| `scripts/tests/run_tests.gd` | `992DE971…` | One appended SCENE_TESTS entry |
| `scripts/tests/test_h1a_preview_cleanup.gd` + `scenes/ui/test_h1a_preview_cleanup_harness.tscn` | new | Tier A synthetic + Tier B real-village seam test |
| `docs/PHASE15D_H1A_REPORT.md` | new | This report |

Explicitly untouched: `player_hub.gd` (`5597F4BA…` — S1/H2 intact), `philippine_farm.gd`
(`AA1B3E60…`), all scenes/assets/data/`project.godot`. 48 ms budget and cadence-8
hub path unchanged; live-world batching never sets the cancel meta.

## 3. Evidence per safety condition

**A — Load-success gate.** Cleanup branch sits in `_finish_async_change` after the
`packed == null` check; `_fail_async` can never reach it. Prewarm-READY and
threaded-loaded paths both converge there. Tier A gate-failure check: bogus hub
path → fake root still valid+parented, zero frees, candidate cleared, router idle.
Windowed pipeline: `[P15D]` cleanup line printed before `hub_activated`.

**B — Coroutine quiescence.** `cancel_pending_batch()` sets village flag + meta;
batcher polls meta at `_slice_wait` entry/exit (the single choke point for gather/
append/install/store slices) and after entry/cache awaits. Router polls
`is_pending_batch_active()` (wrapper clears it when the await chain exits) with a
120-frame timeout → `quiesce_timeout` fallback (no detach; normal swap). Two grace
frames after quiescence cover CS `_play_idle` and the village build-loop resume
(build loop also checks `_batch_cancelled`/`is_inside_tree`). Tier A fake merge
stub ticks freeze after cancellation; zero ticks after root free (asserted).

**C — Invisible + detached.** Root-only `visible=false`, `process_mode=DISABLED`,
then `remove_child` from the SubViewport — out of tree, held only by a router
reference, never re-added (main-World3D sharing makes in-tree holding unsafe).
Tier A asserts parentage change + all descendants invalid post-cleanup; Tier B
asserts CS shell still valid after seam cleanup of the real village.

**D — Leaf-up destruction.** One preorder snapshot (parent recorded per node),
consumed in reverse; per-node `is_instance_valid` + parent-match guard before
`free()`; root last. Tier A: freed == snapshot count, every ref invalid, no
`parent_mismatch`. Windowed: `nodes=16806 freed=16806 fallback=` (empty).

**E — Per-frame budget.** `DETACH_CLEANUP_BUDGET_MS = 4.0`; collect checked every
512 visited, frees every 32, monotonic `Time.get_ticks_usec()`, yields between
slices. Measured: Tier B headless slice_max 5.25–7.48 ms (budget+grace on heavy
nodes); windowed slice_max 8.23 ms under contention. **Deviation:** wall cap
750 ms → **2000 ms** after windowed run 1 proved 30 fps pacing needs ~950 ms of
yields for 28+ frames — at 750 ms the sync-remainder fallback reintroduced a
202.9 ms spike. Budget value itself unchanged.

**F — Router ownership.** Candidate registered by CS (owner-match clear, mirrors
return-host); at the gate the router takes `_detach_root`, clears candidate, holds
the detached root by reference until freed; `_is_changing` stays true throughout
(no competing nav); `_detach_and_cleanup_and_perform` releases references before
`_perform_change.call_deferred()`. Token increments in `_fail_async`/
`_abandon_finishing` make any stale continuation refuse to perform. Cleanup stats
retained in `_last_detach_cleanup` for tests.

## 4. Failure/fallback behaviour observed

- **Windowed A/B run 1 (cap 750 ms):** `fallback=wall_cap_exceeded`, total 949.3 ms,
  30 frames — remainder sync-freed pre-swap. Swap-frame hitch still fell
  283.3 → 126.8 ms. Diagnosed as pacing (perf review predicted wall-bound yields),
  cap raised, re-validated. Not hidden; this is the reason for the deviation.
- **Windowed run 2 (cap 2000 ms):** `fallback=` (clean), 75 frames, total 1555.2 ms
  wall under machine contention (see §6), detach_ms=37.6 (single largest slice —
  the `remove_child` exit broadcast; behind the card, <50 ms).
- Headless: gate skipped by design (`fallback` path = today's behaviour); seam
  exercised directly by Tier A/B. `quiesce_timeout`/`wall_cap_exceeded` branches
  not reachable headless — analytically guarded, windowed-observed for wall-cap.

## 5. Targeted + regression results (sequential, save-isolated)

| Test | Result | Evidence |
|---|---|---|
| New `h1a_preview_cleanup` (Tier A+B) | **PASS** | 23 checks; `[P15D] nodes=341 freed=341` + real village `nodes=17463–18319 freed=<same> slice_max_ms=5.25–7.48 fallback=` |
| #3 Character selection | PASS | 119 checks, 0 failures |
| #4 Journey (BOY/GIRL, dup tap, bogus recovery) | PASS | RESULT: PASS |
| #21 Transition (29 checks) | PASS | incl. bogus-path `_fail_async` behaviour |
| #9 Touch | PASS | 226 checks, 0 failures |
| #59 Walk | PASS | gait contact-clean |
| #60 Walk states | PASS | |
| #63 Camera toggle | PASS | 56 checks |
| #2 Title input | PASS | PLAY real mouse input |
| `test_save_isolation` | PASS | child probes PASS |
| `test_save_write_protection` | PASS | |
| Baseline `test_title_navigation` | **UNCHANGED** | RESULT PASS line with the same 2 documented SCRIPT ERRORs (freed-instance assign + `get_loading_progress` on Control) — not relabelled |
| Baseline `test_3d_camera` | **UNCHANGED FAIL** | 119 checks, 6 failures — identical to 12F/14/15A baseline |

Commands: each harness `--headless --path C:\Maglambing-Word-Quest --quit-after
<registry frames> res://scenes/ui/<harness>.tscn -- --test-save-dir=user://__test_saves__/phase15d/<label>`;
save tests via `--script` without `--quit-after`. Full-suite run NOT RUN (targeted
set per prior-phase precedent; headless cannot exercise the windowed gate).

**Process incident (resolved):** the first regression launch used a PowerShell
helper with parameter named `$args` (automatic variable) — Godot launched bare
(project manager) and idled 66 min. Ownership proven (parent = my shell PID
145668), terminated exactly those two PIDs on user approval; editor 133016 and
unrelated 158872 untouched. All results above are from the corrected rerun.

## 6. Before/after performance (windowed pipeline probe, same invocation)

Baseline (pre-edit) whole-tree free: village **130.3 ms**, whole CS tree **163.9 ms**
(16,806 nodes). Pipeline baseline: first-frame hitch after `hub_activated`
**283.3 ms**, hub_transition max 283.31 ms, map cache hit 103.3 ms.

Post-H1-a run 2: cleanup `nodes=16806 freed=16806 frames=75 slice_max_ms=8.23
total_ms=1555.2 detach_ms=37.6 worklist_ms=199.6 fallback=`; first-frame hitch
**118.3 ms** (−165 ms, ≈ the removed teardown); map entry 3 129 ms (cache 101.4 ms,
merge completed before tap). RESULT: PASS.

Qualifications: run 2 ran while an **unrelated Godot process (PID 158872, CPU
543 s cumulative)** competed for cores — merge frames inflated (hub avg 83 ms vs
baseline 31 ms) and cleanup wall (1555 ms) includes ~20 ms/frame pacing under
contention. The −165 ms swap-frame improvement is consistent with the independently
measured 130.3 ms village free plus shell/render variance, but absolutes this run
are contention-inflated. Desktop evidence only.

## 7. Production-save integrity — CHANGED BY EXTERNAL PROCESS

Before: 8 237 bytes, `27F4D166…`, mtime 2026-12-14 15:08:43 (verified pre-edit).
After: **8 237 bytes, `EAC33F47…`, mtime 2026-12-14 18:03:51.**
Attribution evidence: write at 18:03:51, **18 s after external PID 158872**
(`Godot.exe --path …`, no isolation args, parent `cmd.exe`←Explorer) launched at
18:03:33 — a normal game launch not started by this phase. Every Phase 15D run
carried `--test-save-dir=user://__test_saves__/phase15d/…` and logs state
"writing only to 'user://__test_saves__/…' (the player's save is untouched)".
No restore attempted (would destroy the external session's data). **User should
confirm PID 158872 was their own launch.** Literal criterion "save byte-identical"
is therefore FAIL with external attribution; my suites' isolation is PASS by log.

## 8. Remaining risks / limitations

- Windowed gate exercised on desktop only; **Android NOT RUN — no device attached
  to this phase** (PID 158872 is a desktop process). Per-node free cost, detach
  broadcast cost, and GL RID-release behaviour on Helio-class hardware unverified.
- Detach frame (27.8–37.6 ms measured) is the new largest single slice; on slower
  hardware it may exceed 50 ms — still pre-swap, behind the card.
- Cleanup lengthens total transition wall time by roughly the teardown cost it
  removes from the swap frame (net ≈ neutral in work, positive in spike placement).
  If device data shows the card duration dominates perceived latency, revisit cap.
- Headless mode bypasses the gate entirely, so CI-style suites prove the seam
  (Tier A/B) but not the production branch; the branch is covered by the windowed
  pipeline probe + transition #21 bogus-path checks.
- `root.set("visible", false)` assumes a Node3D/CanvasItem root (true for the
  village); the seam's duck-typing makes misuse return stats rather than crash.

## 9. Final decision

H1-a meets conditions A–F by code inspection + Tier A/B + windowed evidence;
no new regression vs documented baselines; live village untouched (hub merge
completes, cache hits, exactly one village — pipeline RESULT PASS both arms).
**Accepted on desktop evidence**, with the external-save-change incident flagged
above for user confirmation and Android validation explicitly NOT RUN.

Skipped/not checked: full suite (targeted set only, per precedent); screenshot
diff (probe node/timing evidence used); Android device run (no device).
Worktree after: 543 entries (H1-a files + graph refresh); all pre-existing work preserved.
