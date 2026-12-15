# PHASE 12E — STARTUP / GAMEPLAY-ENTRY PERFORMANCE REPORT

Desktop measurement and low-risk optimisation of the
Title → CharacterSelect → PlayerHub → VillageWorld pipeline.

Date: 2026-12-14
Engine: Godot 4.7.2.stable (ed1daf0bf), GL Compatibility
Machine: Windows, AMD Radeon(TM) Graphics (integrated, 512 MB reported)
Viewport: 1280 x 720 windowed
Android: **UNVERIFIED** — no device was connected or tested (see §10).

---

## 1. Scope and constraints

- Profile first, then change only what the numbers justify; no broad refactor.
- Preserve the production 3D `VillageWorld`, all eight locations, save format,
  unlocks, scoring, audio, female voice assets and offline operation.
- Do not lower visual quality, remove recognisable village assets, or change the
  48 ms batching budget without evidence.
- Never write the production save; every automated run used
  `-- --test-save-suite=…` or `-- --test-save-dir=user://__test_saves__/…`.
- Preserve the dirty worktree. All measurements below are desktop results and are
  separated from estimates in §15.

## 2. Baseline capture (before any Phase 12E change)

Method: windowed probe at `res://scenes/tools/phase12e_pipeline_probe.tscn`
(new, test-only) drives the real screens through `SceneRouter` and records a
mark for each pipeline stage, per-phase frame gaps, and the live village's
counts. Baseline log:
`%TEMP%/opencode/phase12e_pipeline_baseline.log`.

| Stage | Baseline |
|---|---|
| Autoloads ready | 1 816 ms after process start |
| Title painted | 3 121 ms |
| PLAY → CharacterSelect progress 1.0 | **6 459 ms** |
| — VillageWorld resource load inside that gate | 2 317 ms |
| — CS worst frame | 691 ms (19 frames > 100 ms) |
| — Hub village fully built (39 steps) | 10 336 ms, 5.6 s after CS activation |
| START → PlayerHub ready | **2 824 ms** (2 349 ms hub scene load) |
| Hub backdrop built (second full village) | 2 202 ms after hub activation |
| Adventure Map → village router ready | **8 178 ms** |
| — Village build (`last_ready_ms`, includes batch) | 7 493 ms |
| — Static batch share | 5 302 ms |
| — Steps | 39 / 39 |
| PLAY → playable village (router ready) | **23.68 s** |

World after arrival: 13 975 mesh instances, 14 370 surfaces, 1 201 colliders,
185 MB static memory.

## 3. Root causes found

1. **The 12D-A readiness gate waited for the whole hub village build.** The gate
   was added to stop the empty gray SubViewport appearing; it waited for all 39
   scenery steps (school, farm, electrical, props), not for the first painted
   frame. Cost: 5.6 s of the 6.46 s CharacterSelect gate.
2. **The hub PackedScene was prewarmed at the wrong moment.** CharacterSelect
   requested it in `_ready()`, while the router's single prewarm slot was still
   loading VillageWorld, so the request was refused. START therefore paid a fresh
   2.35 s hub load. This was a real ordering bug, not just a cold cache.
3. **The title screen's chained VillageWorld prewarm was fragile.** On a cold
   script cache the second threaded load failed while recompiling Player3D from
   VillageWorld's `Player` node (`Parse Error: Failed …
   VillageWorld.tscn:31`), printing engine errors and falling back anyway.
4. **The live village build is dominated by static batching**, not by the scenery
   steps: 4.8–5.3 s of the 7.0–7.5 s build.

## 4. Part C — preview-first CharacterSelect (implemented)

`scripts/ui/CharacterSelect.gd` now reports readiness when the screen itself is
ready: village obtained, instantiated, camera current, both previews built, and
**two yielded frames** so the SubViewport has painted. The village keeps slicing
its remaining build behind the cards at `BUILD_FRAME_BUDGET_MS` (10 ms).

Why this cannot bring the gray screen back: the overlay only leaves after the
router's own destination + frame stages, and the two yields happen after the
world exists and the camera is current. Evidence — the first frame visible after
the router removed its overlay was captured and inspected
(`user://phase12e_cs_visible.png`): sky, road, church, cottage, trees, grass and
both characters fully painted; the probe measured **1 217 distinct sampled
colours** (a gray/empty viewport is uniform).

Measured: CharacterSelect gate **6 459 → 3 650–3 806 ms**.

## 5. Part D — PlayerHub preparation (implemented, prewarm ordering)

`prewarm_scene(HUB_SCENE)` moved from `_ready()` to immediately after
`_obtain_village_scene()` returns, when the router's slot is free. The hub is now
loaded on the worker while the learner picks a character.

Measured: START → hub ready **2 824 → 452 ms**; the transition reports
`resource_ready(cached) load_ms=0`. If a learner taps START before the prewarm
finishes, the router's existing LOADING-join path is unchanged.

Higher-risk options (reusing the CharacterSelect village instance as the hub
backdrop; prepared build data) were **not** implemented: the measured hub
backdrop is not on the critical path once the hub is interactive, and instance
hand-off crosses two screen owners for no measured gain on this desktop.

## 6. Additional fix — title chained prewarm removed

`scripts/ui/TitleScreen.gd` no longer chains a second threaded prewarm for
VillageWorld. The chained load deterministically failed on a cold script cache
(engine parse errors) and CharacterSelect already starts the identical threaded
prewarm from `_obtain_village_scene()` and waits on it behind its loading card.
Measured effect on this desktop: none on the gate (still 3.65 s); the failures
and console errors are gone, and `test_title_input` passes cleanly again.

## 7. Part E — adaptive batching audit (no change)

- Batch = 4.83–5.06 s of a 7.05–7.53 s live build (65–69%), over 13 975 meshes /
  14 370 surfaces.
- The 48 ms budget changes how many frames the work is spread over, not the work
  itself; the loading card covers the whole phase, so a smaller budget would add
  frames without reducing total cost, and a larger one would worsen the worst
  frame.
- **48 ms is kept**; no alternative budget was benchmarked (NOT RUN). A cheaper
  fixed cost would require a different batching strategy, which is outside the
  "lowest-risk" scope.
- Re-entry uses the batcher's cache: second map entry batch **109 ms** (build
  2 236 ms, entry 2 629 ms).

## 8. Part F — rendering audit (measured, no change)

After arrival, desktop GL Compatibility, spawn view:

| Metric | Value |
|---|---|
| Draw calls | **657** |
| Primitives | 968 343 |
| Steady 60-frame average | **20.2–22.3 ms** (≈45–49 fps) |
| Worst steady frame | 133–147 ms (one post-arrival hitch) |
| Meshes / surfaces | 13 975 / 14 370 |
| Static memory | 185 MB |

The 657 draw calls confirm static batching is working (the batcher's own notes
quote ~1 297 pre-batch). No rendering change was made: no measurement showed a
safe, bounded win that would not trade away visual content.

## 9. Part G — Android readiness (UNVERIFIED)

No physical Android device and no export build were used. **No mobile claim is
made.** The changes are platform-independent in origin (fewer waits, better
prewarm ordering), but relative gains on a phone are an estimate only (§15).

The renderer remains GL Compatibility; no Vulkan-only feature was introduced.
The existing `OS.has_feature("mobile")` 0.85 3D scale and all Android settings
were left untouched.

## 10. Measured results vs baseline

Same machine, same probe, same 1280×720 window. Run-to-run variance on this
desktop is roughly ±0.5 s for the long stages.

| Metric | Baseline | Final | Change |
|---|---|---|---|
| CharacterSelect PLAY → ready | 6 459 ms | 3 650 ms | **−2 809 ms (−43%)** |
| START → PlayerHub ready | 2 824 ms | 452 ms | **−2 372 ms (−84%)** |
| PLAY → playable village | 23.68 s | 17.87 s | **−5.81 s (−25%)** |
| Map entry (hub → village) | 8 178 ms | 7 681 ms | −497 ms |
| — live build | 7 493 ms | 7 053 ms | −440 ms |
| — batch share | 5 302 ms | 4 834 ms | −468 ms |
| Repeat map entry | not measured | 2 629 ms | — |
| Repeat batch | not measured | 109 ms | — |

The map-entry change is within/at the edge of run variance; the two gated stages
are the reproducible wins. Repeat entry is a separate, repeatable result.

## 11. Cold / warm, rapid START, boy/girl, repeat entry, no-gray

- **Cold**: the baseline run above is a cold process with a cold OS file cache.
  Warm runs (later probes) differ by <1 s in autoloads/title only.
- **Rapid START / duplicate tap / bogus recovery**: `test_character_journey_start`
  PASS (both characters, both orders, duplicate tap, overlay cleanup).
- **Boy/girl previews**: both built and visible in the captured first frame.
- **Hub**: showcase and portrait avatars built; live backdrop built behind the UI.
- **Adventure map**: player configured, camera current, collision shape present,
  exactly one VillageWorld, no LoadingScreen left.
- **Repeat entry**: hub → map a second time, 2.63 s, one world, player present,
  overlay removed, batch 109 ms (cache hit).
- **Cancellation / supersession**: covered by `test_3d_transition_loading`
  (invalid async path fails cleanly, router not left stuck) and by the router's
  "superseded" path exercised in `test_title_navigation`; a learner cannot press
  BACK while the router overlay is up.
- **No gray frame**: see §4 and the captured PNG.

## 12. Regression results (PASS / FAIL / NOT RUN)

All runs headless, sequential, with isolated saves. Exact form:
`Godot.exe --headless --path C:\Maglambing-Word-Quest --script
res://scripts/tests/run_tests.gd -- --test-save-suite=<suite> --test-range=<n>-<n>`

| Item | Result |
|---|---|
| Journey #4 `test_character_journey_start` | **PASS** |
| Walk #59–62 (`test_character_walk`, `_walk_states`, `_jog`, `test_foot_alignment`) | **PASS** |
| Touch #9 `test_3d_touch_controls` | **PASS** |
| Camera Toggle #63 `test_camera_toggle` | **PASS** (56 checks) |
| Transition #21 `test_3d_transition_loading` | **PASS** (29/29 checks) |
| Title input #2 | **PASS** (after the prewarm fix) |
| Character selection #3 | **PASS** |
| Title navigation #1 | **FAIL** — 2 engine errors; **pre-existing**, same errors in the pre-change baseline log (`Nonexistent function 'get_loading_progress' … player_hub.gd`, router supersession race). Not caused by this phase. |
| Save isolation | **PASS** in every run |
| Production save integrity | **PASS** in every run; production save mtime unchanged (12:11 pm, before this work) |
| Full 64-test suite | **NOT RUN** (selective batches only; not credited as a suite run) |
| Import (`--import`) | completed; one unattributed `Parse JSON failed` line printed, no blocking error |
| Main-scene headless smoke (900 frames) | zero script/parse errors |
| Android device | **NOT RUN** |

## 13. Save protection

Each run printed its isolated directory and both guards passed. No reset, clean,
stash or force-push was run; no `.godot/`, `export.cfg` or generated `.import`
file was added to git. Worktree changes are listed in §14.

## 14. Files changed in this phase

- `scripts/ui/CharacterSelect.gd` — readiness gate now "painted", not "village
  complete"; hub prewarm moved after the village is in hand.
- `scripts/ui/TitleScreen.gd` — removed the fragile chained VillageWorld prewarm.
- `scripts/tools/phase12e_pipeline_probe.gd` + `scenes/tools/phase12e_pipeline_probe.tscn`
  — new measurement tool (test-only; not referenced by gameplay).

Everything else in the dirty tree is preserved user work.

## 15. Estimates, limits and risks

- **Estimated** (not measured): on a low-end Android phone the remaining ~7 s
  desktop live build will be slower, so the absolute gain should be similar or
  larger in seconds; the percentage may differ. Fraction of the 2.2 s VillageWorld
  prewarm that overlaps the CharacterSelect gate depends on how long the learner
  reads the title.
- The CharacterSelect reveal is now two frames after both previews instead of
  after the whole village. The village continues to build visibly behind the
  cards; this is intended, matches the pre-12D-A behaviour, and was visually
  verified. Risk on a much slower GPU is that those two frames paint less than on
  this desktop; the router still adds its own ready frames and fade.
- The hub is interactive while its backdrop builds (2.0 s of long frames). This
  was already true; not changed.
- `test_title_navigation`'s router race remains open (pre-existing).
- The `--import` JSON error line could not be attributed to a project file; it did
  not block import, and all project JSON parsed in a separate check.

## 16. Recommended next steps (not done here)

1. Reproduce the pipeline probe on a real Android build and record the same
   stages; mark mobile verified only then.
2. Treat the static batch (≈5 s) as the next target: measure per-surface cost and
   material equivalence before proposing a strategy change.
3. Fix the pre-existing router supersession race behind `test_title_navigation`.
4. Consider a preview that omits the walk-synthesis pass (the boy preview costs
   ~2.4 s of the 3.65 s CharacterSelect gate) — needs a separate character-pipeline
   review before touching Player3D.
