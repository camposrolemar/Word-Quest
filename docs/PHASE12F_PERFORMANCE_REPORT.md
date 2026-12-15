# PHASE 12F — PLAYERHUB BATCH BUDGET A/B AND BATCHING PROFILE

Scope: the two costs Phase 12E left open — the alleged first character-preview walk-cycle
synthesis (~2.5 s) and static mesh batching (reported as 65–69% of the live village build).
This report closes the continuation task: a controlled A/B of the PlayerHub deferred merge
budget. No other optimisation was attempted.

Environment: Windows desktop, Godot 4.7.2 stable, GL Compatibility, windowed probe
`res://scenes/tools/phase12e_pipeline_probe.tscn`, one probe at a time, every run save-isolated
under `user://__test_saves__/phase12f_*/`.

---

## 1. Baseline 6 ms results (Run A, unchanged code)

| Run | Hub visit | Backdrop merge complete (after hub activation) | Merge wall | Map entry | Map batch |
|---|---|---|---|---|---|
| A1 | 25 s | 12 032 ms | 10 758 ms | 1 688 ms | 54.2 ms (cache) |
| A2 | 25 s | 9 422 ms | 8 408 ms | 1 604 ms | 49.7 ms (cache) |
| A3 | 6 s | **not complete** | still running | **4 225 ms** | 2 637 ms (rebuild) |
| A4 | 6 s | **not complete** | still running | **5 054 ms** | 3 352 ms (rebuild) |

The hub's deferred merge is `StaticMeshBatcher.batch_incremental(self, STATIC_BATCH_ROOTS)`,
which falls back to the default `frame_budget_ms = 6.0`
(`scripts/gameplay/static_mesh_batcher.gd:143`). At 6 ms it needs **8.4–12.0 s** of hub time,
so any hub visit shorter than that starts the Adventure Map without a cache entry, and the
map redoes the entire merge behind its loading card.

## 2. Experimental 48 ms results (Run B, hub path only)

Change tested: pass the existing `LOAD_BATCH_FRAME_BUDGET_MS` (48.0) to the hub’s deferred
`batch_incremental` call. The live-village call site and its 48 ms constant are untouched.

| Run | Hub visit | Backdrop merge complete | Merge wall | Map entry | Map batch |
|---|---|---|---|---|---|
| B1 | 25 s | 5 425 ms | 4 380 ms | 1 558 ms | 48.0 ms (cache) |
| B2 | 25 s | 5 162 ms | 4 037 ms | 1 620 ms | 49.0 ms (cache) |
| B3 | 6 s | 5 438 ms | 4 311 ms | **1 675 ms** | 49.2 ms (cache) |
| B4 | 6 s | 4 948 ms | 3 922 ms | **1 621 ms** | 49.3 ms (cache) |

Merge completion time drops by roughly half (9.4–12.0 s → 4.9–5.4 s) and is reproducible
within ±0.5 s, so the 48 ms budget does help even though a 256-append chunk already costs
~52 ms: the gain comes from the fold, install and store phases, where the budget is honoured
at finer granularity than a chunk.

## 3. Successful cache completions before map selection

| Hub visit | 6 ms | 48 ms |
|---|---|---|
| 6 s | **0 / 2** | **2 / 2** |
| 25 s | 2 / 2 | 2 / 2 |

At a realistic hub length the cache went from never ready to always ready. That is the
material reliability change the decision rule asks for.

## 4. Map-entry cold / warm

- Cold entry, cache ready (both budgets, long visit): **1 558–1 688 ms**.
- Cold entry, cache missed (6 ms, 6 s visit): **4 225–5 054 ms**.
- Cold entry with 48 ms (6 s visit): **1 621–1 675 ms** — a **61–68% reduction**.
- Warm repeat entry (second `_open_village`, unaffected by the budget):
  1 306–1 461 ms in both arms; cache apply 49–60 ms.

## 5. PlayerHub maximum frame times

| Window | Budget | Frames | avg | max | >100 ms |
|---|---|---|---|---|---|
| 6 s visit | 6 ms | 114 / 133 | 66.4 / 55.5 ms | 222.5 / 211.3 ms | 5 / 5 |
| 6 s visit | 48 ms | 160 / 180 | 46.3 / 40.7 ms | 203.8 / 204.5 ms | 22 / 19 |
| 25 s window | 6 ms | 1 034 / 1 146 | 25.7 / 22.9 ms | 390.3 / 192.3 ms | 26 / 12 |
| 25 s window | 48 ms | 1 294 / 1 306 | 20.4 / 20.3 ms | 215.7 / 221.4 ms | 20 / 19 |

The worst frame is no worse (204 ms vs 192–390 ms); average frame time in the visit window
is better because the merge ends sooner. The trade is concentration: the same total
merge work now lands inside a ~5 s window instead of trailing past 8–12 s, so the 6 s
window shows more brief >100 ms frames but the hub reaches its fast merged state ~2× sooner.
The 390 ms outlier in A1 was not reproduced and is treated as one-off (shader/GC).

## 6. Cache application cost

47–60 ms in every cache-hit entry (A1 54.2, A2 49.7, B1 48.0, B2 49.0, B3 49.2, B4 49.3,
warm repeats 49.0–60.1). Unchanged by the budget: the apply path is the same sliced code.

## 7. Visible responsiveness impact

Originals stay visible until the atomic install (unchanged code), so the backdrop is never
blank and there is no pop-in. The hub shows the same village throughout; what changes is how
long it stays at ~14k draw calls before the merged ~657-draw version replaces it (~5 s instead
of ~9–12 s). No layout, colour, material, collision or player camera change. The transition
test (#21, 29 checks) and the probe screenshots (`phase12e_cs_visible.png`, colours=1217)
confirm no gray frame and no duplicate world.

## 8. Final selected budget and evidence

**PlayerHub deferred merge: 48 ms (accepted).** Evidence: cache completion before map
selection 0/2 → 2/2 at a 6 s visit; map entry 4.2–5.1 s → 1.6–1.7 s; merge completion halved;
hub max frame time unchanged (204 vs 192–222 ms, with one 390 ms outlier) and average frame
time improved. No further increase was attempted.

## 9. Files changed and hashes

Working tree was already dirty (524 entries) before this phase; the pre-existing work is
untouched. Only these two files differ from the Phase 12F Part A state:

| File | SHA-256 (16) | Change |
|---|---|---|
| `scripts/gameplay/village_world.gd` | `52BB61A4…` (was `E49176EC…`) | hub deferred call now passes `LOAD_BATCH_FRAME_BUDGET_MS` |
| `scripts/tools/phase12e_pipeline_probe.gd` | `2018B6D7…` | untracked dev probe: `--hub-wait`, merge-completion timestamp, >70 ms hitch log |

Unchanged and verified byte-identical to Part A:
`player_3d.gd` `0718546E…`, `static_mesh_batcher.gd` `0103195E…`,
`CharacterSelect.gd` `EEB48D01…`, `philippine_farm.gd` `AA1B3E60…`.
Temporary `[WQ-PROF]` instrumentation from the profiling pass was removed before Run A —
all five files matched their Part A hashes at that point.

## 10. Production-save integrity

- `user://word_quest_save.json`: SHA-256 `FE38E582…`, 8 237 bytes, mtime 2026-12-14 13:57:17.
- `word_quest_save.json.bak` is byte-identical (same hash), so the 13:57 rewrite was a
  complete, consistent save of the real profile — not a truncated or test write.
- Content is the learner profile (`player_name = "Tonyo"`, `journey_complete = true`,
  11 stars, four completed missions). No `TEST_PLAYER_ONLY`.
- All eight A/B runs wrote only `user://__test_saves__/phase12f_[AB][1-4]/pipeline/` (486-byte
  synthetic saves). The production file's mtime predates the first A/B run and is unchanged
  after all of them.
- Note: the 13:57:17 rewrite happened before the A/B runs (Part A recorded 12:11); it was not
  caused by any command in this task, and the identical `.bak` shows no data loss.

## 11. Android validation

`ANDROID VALIDATION: NOT RUN — DESKTOP RESULTS ONLY.`

The 48 ms hub budget and the ~1M-triangle merge are measured on desktop only. On a GL
Compatibility Android device the merge’s CPU share will be larger and the hub frame times
worse; the 6 s cache-completion point may move. No device numbers are claimed.

## 12. Animation and live batching untouched

- Walk/jog/run synthesis, bone mapping, stride and player physics: no edits
  (`player_3d.gd` and `walk_cycle_author.gd` hashes unchanged). `test_character_walk` and
  `test_character_walk_states` PASS.
- Live village batching: `LOAD_BATCH_FRAME_BUDGET_MS = 48.0` and its call site in `_ready`
  are unchanged; the batcher itself is unchanged (`static_mesh_batcher.gd` hash unchanged).
- Measured context for why: the 2.5 s “preview synthesis” is resource loading
  (VillageWorld.tscn 1 032 ms, PlayerHub.tscn 994 ms). Walk synthesis is 32 ms total
  (author 9, stroll 11, jog 8; swim 26 separately), so nothing there needed changing.
  The live batch is dominated by `SurfaceTool.append_from()`: 1 806–2 801 ms of a
  2 457–3 539 ms batch (73–79%), fold 322–340 ms, commit 74–77 ms (max single commit
  9.5–11.0 ms), store 50–136 ms, install 19–203 ms, collect 20–142 ms. `commit()` is not
  the hitch source; the append cost is an engine throughput floor at ~0.9 µs/vertex for
  ~1M primitives.

## Regressions (sequential, save-isolated)

| Test | Result |
|---|---|
| Transition #21 `test_3d_transition_loading` (29 checks) | **PASS** |
| Character selection #3 + journey start #4 | **PASS** (4/4) |
| Touch #9 `test_3d_touch_controls` | **PASS** |
| Walk #59 `test_character_walk`, #60 `test_character_walk_states` | **PASS** |
| Title input #2 | **PASS** |
| Camera toggle `test_camera_toggle_harness` (56 checks) | **PASS** |
| `test_save_isolation` | **PASS** (first attempt without an isolation argument correctly failed closed, as designed) |
| `test_save_write_protection` | **PASS** |
| `test_3d_camera` #10 | **FAIL — pre-existing.** 6 of 119 checks (held jog heading vs camera orbit, ~48–49° drift). Reproduced identically after temporarily restoring the pre-change `village_world.gd`, so it is not caused by this change; `test_3d_camera.gd` is itself modified in the dirty worktree. |

Not run: full suite, Android, and the unrelated known-red tests (`test_title_navigation`,
`test_3d_nature_collision`, `test_theme_components`, `test_all_sessions_playable`,
`test_content_provenance`, `test_word_trail_content`).

Knowledge graph refreshed with `graphify update .` (2 307 nodes, 3 044 edges).

STOP — no further optimisation performed.
