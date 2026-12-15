---
name: Word Quest QA & Regression
description: "Run and interpret the Word Quest (Godot 4.7.2, GDScript, GL Compatibility) headless QA and regression workflow. Use before calling any phase complete, after changing gameplay/UI/save/audio code, when triaging failing tests, or when verifying the production 3D Village, the 8 locations, save isolation, progression, voice assets, mobile landscape layout, touch targets and Grade 3 readability. Reports passed / failed / not run honestly against the known red baseline."
license: MIT
---

# Word Quest QA & Regression

## 0. Read first

Read `C:\Maglambing-Word-Quest\AGENTS.md`, especially §9 (Testing), §9.1 (Save isolation),
§7 (Visual fidelity), §6 (Mobile & touch UI), §10 (Preserving existing work) and §11
(Karpathy guidelines). This skill implements that policy; it does not replace it.
Also read `docs/WORD_QUEST_AI_TEAM_RULES.md`.

Project constants: Godot `C:\dev\godot\Godot.exe`, project `C:\Maglambing-Word-Quest`,
base viewport 1280 x 720 landscape, renderer `gl_compatibility` (no Vulkan-only features).

**Hard rule: never write a file during a QA-only task.** Everything below runs the game;
only the integration lead edits files. Never edit a test just to make it pass.

## 1. Exact commands (PowerShell)

```powershell
# 1. Import / rescan assets and resources — must complete with ZERO errors.
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --import

# 2. Main-scene smoke test — must run with ZERO errors.
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --quit-after 5

# 3. FULL suite — the ONLY supported way to run all tests.
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" `
    --script res://scripts/tests/run_tests.gd -- --test-save-suite=full

# 4. Isolated SINGLE SceneTree test script.
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" `
    --script res://scripts/tests/test_player_position.gd `
    -- --test-save-dir=user://__test_saves__/player_position/local

# 5. Isolated SINGLE scene-driven harness (they quit the live tree; give --quit-after frames).
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" `
    --quit-after 3000 res://scenes/ui/test_3d_navigation_harness.tscn `
    -- --test-save-dir=user://__test_saves__/3d_nav/local

# 6. Production READ-ONLY boot probe (never writes; only user of this exception).
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --quit-after 600 `
    res://scenes/tests/production_readonly_probe.tscn -- --allow-production-read
```

Frame budgets for scene tests live in `run_tests.gd` (`SCENE_TESTS`): reuse the registered
value (900–60,000). Exit code alone is not proof: scan child output for `SCRIPT ERROR`,
`Parse Error`, `Failed to load script` and `RESULT: FAIL`. In-process tests must be
`SceneTree` scripts exposing `_failures`; a missing counter is a FAIL, not a pass.

## 2. Save isolation — mandatory, fail closed

- Production profile: `user://word_quest_save.json`. Test tree: `user://__test_saves__/<suite>/<run>/`.
- Every automated Godot invocation that touches saves MUST pass `-- --test-save-suite=<suite>`
  or `-- --test-save-dir=user://__test_saves__/<suite>/<run>`. `SaveSystem` resolves this in
  `_init()` before any file opens; `TestSaveGuard` then refuses every path outside the tree,
  even if a script reassigns `save_path`.
- **No argument = write-locked.** Automation is detected, all save I/O refused, `run_tests.gd`
  aborts before running anything, `TestSaveGuard` reports a failure. There is NO silent
  fallback to production. Never "fix" a locked run by removing the isolation argument.
- `-- --allow-production-read` is the **read-only exception**: permits reading the production
  profile only, keeps writes locked, must be used ALONE (no `--test-save-*` arg) and ONLY with
  `production_readonly_probe.tscn`. It prints hashes/booleans, never a learner's name.
- Full-suite children each get `<run_dir>/<test_name>`, and the runner compares the production
  file fingerprint before/after (`production_save_integrity` must PASS). A green run deletes
  only its own run directory; a failed run keeps it for debugging; production and the parent
  `__test_saves__` folder are never removed.
- Fixtures use synthetic identities only (`TEST_PLAYER_ONLY`). Corrupt data must fall back to
  defaults, never crash. `SaveSystem`/`GameState` semantics, unlocks, stars and JSON format are
  not to change incidentally.

## 3. Known red baseline — do not claim green

The suite has documented pre-existing failures. Compare counts against the last report
(`docs/PHASE3_1_PERFORMANCE_REPORT.md`: 58 run / 52 passed / 6 failed;
`PHASE3_2`: 58 / 53 / 5) and report any *change* in count or label:

- `test_3d_nature_collision` — 4 fixed assertions (NatureShape005/029).
- `test_theme_components` (17), `test_all_sessions_playable` (24),
  `test_content_provenance` (4), `test_word_trail_content` (6) — earlier dirty-tree state.
- `test_title_navigation` — settle/timing flake; stock budget is 1,200 frames.
- `production_save_integrity` — documented intermittent (Phase 3.0).

A regression is a NEW failing label or a higher assertion count. Record which tests were
actually run; do not infer passes from prior reports.

### Known verification gaps (verified 2026-12-11 — do not call these passes)

- `scripts/tests/test_safe_road_explore.gd` asserts only a **44 px** touch floor for choice signs
  (legacy test), which is half the project's 88 x 88 px rule. A green layout assertion there is
  NOT compliance; measure actual bounds at >=88 px before reporting PASS.
- `scripts/ui/safe_road_explore.gd::_fs()` sets `floor_px = 16` in narrow landscape
  (`width <= 900`), below the "body never below 20px" rule. Confirm by screenshot before PASS.
- The Road EXPLORE test builds seven headless sizes but has no **expanded-aspect visual capture**;
  20:9 Road EXPLORE screenshots did not exist at audit time. Mark those NOT VERIFIED, not passed.
- Node-based tests such as `test_safe_road_explore.gd` self-quit and must run through their
  harness scene with a frame cap (`--quit-after 4800 res://scenes/ui/test_safe_road_explore_harness.tscn`),
  plus a `--test-save-dir=...` argument. `--script` is only for `SceneTree` tests
  (e.g. `test_player_position.gd`). Never cite a `--script` run of a Node-based test.
- Before citing "six rapid presses = one narration" from `test_session1_audio.gd`, confirm that
  assertion actually exists in the current file.

## 4. Regression checklist

Run the full suite, then the targeted checks below relevant to the change:

1. **8 locations** — Home / Safe Road / Church / Sari-Sari Store / Farm / Gymnasium /
   Libuacan Cold Spring / School. Verify content, routing and hub cards. Content tests
   (`test_days_5_8_content.gd`, `validate_word_data.gd`, `test_content_provenance.gd`) check
   exact answer keys, word order, sentences, passages and Day 8 review-word-only choices.
2. **Scene transitions** — Title → CharacterSelect → PlayerHub → `VillageWorld.tscn` (3D) →
   `ActivityOverlay3D` → activity → back. Every `MAP_SCENE` must be the 3D village; legacy
   `res://scenes/ui/VillageMap.tscn` must stay deleted and unreferenced by shipping scripts.
   Overlay exit paths (BACK, BACK TO VILLAGE, BACK TO MAP, PLAY AGAIN, NEXT MISSION) must land
   on `VillageWorld.tscn`; `test_3d_navigation.gd` is the guard.
3. **Save / progression** — `test_save_isolation`, `test_save_migration`, `test_async_save`,
   `test_progression_chain`, `test_progression_persistence`, `test_replay_best_score`,
   `word_trail_*` progression. Verify unlocks, stars, attempts, idempotent completion,
   additive activity records and persistence across a restart process; sync writes still
   durable, generation ordering intact (newest wins).
4. **Audio voice consistency** — `test_session1_audio.gd`, `test_3d_*`/activity harnesses.
   Established voices (including female lines, Zira preference) must be preserved; `REPLAY`
   replays the same word; six rapid presses leave exactly ONE narration playing; word vs
   sentence streams are distinct; VOICE switch mutes/unmutes. Never swap in a mismatched voice
   as a side effect of unrelated work.
5. **Mobile landscape** — 1280 x 720 plus expanded aspects (e.g. 1024x600, 960x540, 854x480,
   800x450, and portrait 800x600/600x800 where used by the harness). Verify anchors, no
   clipping, scroll mode for landscape vs portrait, panels fit the viewport, and feedback does
   not move the stage. GL Compatibility only — no compute shaders, SDFGI, volumetric fog,
   SSR or Vulkan-only features; verify shaders actually compile.
6. **Touch targets & Grade 3 readability** — `AGENTS.md` §6 is authoritative: min 88 x 88 px at
   1280 x 720 (prefer 96–120 for primary actions), >= 16 px spacing, tap-to-place equivalent
   for every drag, headings 48px+, body 24px+, never below 20px, labels wrap/scale, dark
   outline on titles. Some legacy tests assert 44 px — flag that mismatch, do not silently
   accept it as compliance.
7. **Screenshot / visual review** — compare against `wordquest.docx` and §7: wooden signposts
   and planks, parchment panels, foliage sprigs, chunky rounded buttons with dark-brown
   outlines, gold stars, padlocks, bottom destination strip, softly blurred tropical Philippine
   village backdrop, uppercase carved titles. 3D content is approved Cartoon 3D; reading
   activities remain 2D overlays on the 3D world. Never slice a reference mockup into a
   production texture. Mobile performance numbers are desktop-only — Android is UNVERIFIED.

## 5. Detect unrelated regressions / preserve work

- `git status` and `git diff` BEFORE and AFTER; review untracked files. Never run
  `git reset --hard`, `git checkout -- .`, `git clean`, or force-push; never force-add
  gitignored files; never commit `.godot/`, `export.cfg` or generated `.import` files.
- Touch only what the task requires. Do not alter sibling sessions/activities, the production
  3D VillageWorld, character systems, AudioManager voices, or progression semantics as a side
  effect. Mention unrelated dead code; do not delete it. If `project.godot` must change, change
  only the required lines (display/compression/Android settings are stable).
- Triage: when a test fails, reproduce it in isolation, then check whether the same assertion
  existed before the change (see §3). A failure in a file nobody touched is usually baseline,
  not proof of safety — say which. Ask before installing packages, plugins or skills.
- After code changes, run `graphify update .` to keep `graphify-out/` current.

## 6. Honest reporting

For every check report one of: **PASS** (actually run, zero failures), **FAIL** (actually run,
with test name / assertion count / error text), or **NOT RUN** (with reason). Include:

- Exact commands and Godot version; import clean? smoke clean?
- Suite totals and the delta vs the red baseline; production-save integrity verdict.
- Which isolated run directory was kept (on failure) or removed (on green).
- Any dirty-tree state, machine-load caveat, timing flake, or desktop-only measurement.
- Explicit statement that Android performance is unverified if no device was used.

Evidence follows `docs/WORD_QUEST_DEVELOPMENT_PROTOCOL.md` §6 (PASS/FAIL/NOT RUN
template, baseline delta, device honesty); the commands and save-isolation rules
in this skill remain authoritative.

Acceptance gate: import zero errors AND smoke zero errors AND suite reviewed against baseline
AND `git status`/`git diff` reviewed AND no overlooked untracked file. Never report a test as
passing unless it was actually run.
