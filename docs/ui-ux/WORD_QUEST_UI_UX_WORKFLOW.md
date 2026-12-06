# WORD QUEST UI/UX WORKFLOW

Repeatable workflow for every future Word Quest activity UI improvement. Use this for UI/UX work only; do not mix gameplay redesign unless explicitly requested.

## Safety / Scope (before starting)

- Inspect the real target files and current behavior first.
- Do not touch production saves (`user://word_quest_save.json`). Use isolated test-save dirs only.
- Do not reset player progress.
- Do not modify gameplay logic, activity content, progression, scoring, or save systems unless explicitly authorized.
- Prefer project-level config; do not overwrite unrelated config.
- Do not create unnecessary backup copies.

## Workflow

1. **Identify the target**
   - Name the exact activity/screen and the requested problem.
   - Confirm the scene/script/data files involved.

2. **Inspect implementation**
   - Read the activity scene (`scenes/...`), script (`scripts/...`), reusable UI components, and related data.
   - Check existing conventions in `AGENTS.md`, `docs/ui-ux/WORD_QUEST_UI_UX_STANDARD.md`, and nearby activity scripts.

3. **Capture baseline**
   - Run the activity in windowed Godot and capture real screenshots before changes.
   - Use isolated test-save profile (`-- --test-save-dir=user://__test_saves__/<name>/local` or suite form).
   - Record viewport, state, and any visible defect.

4. **Diagnose**
   - Identify layout, usability, readability, and visual-consistency problems.
   - Measure actual runtime sizes/positions where needed (labels, buttons, panels, viewport fit).

5. **Plan**
   - Write a short implementation plan: files to change, states affected, risks, tests/captures to run.
   - Keep scope to approved files.

6. **Implement**
   - Modify only approved files.
   - Preserve gameplay logic and learning content unless explicitly authorized.
   - Keep mobile-first responsive layout and existing visual identity.

7. **Import / syntax check**
   - `& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --import`
   - Fix parse/import errors before claiming progress.

8. **Run focused automated checks**
   - Run the relevant harness/test with isolated save dir:
   - `& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --quit-after <frames> "res://<test_scene>.tscn" -- --test-save-dir=user://__test_saves__/<name>/local`
   - Use existing `scripts/tests/run_tests.gd` conventions for suite runs.

9. **Capture QA screenshots (required viewports)**
   - Capture at: 360x800, 390x844, 412x915, 600x800, 854x480, 1280x720 (plus any activity-specific sizes).
   - Capture key states (intro, in-progress, correct, incorrect/retry, next phase, completion) as applicable.
   - Test Boy and Girl where character is shown.
   - Use existing capture tools under `scripts/tools/` when available; add a scoped capture tool only when needed.

10. **Visual inspection**
    - Inspect the actual PNGs (not just test pass). Check for blank frames, clipping, overlap, unreadable text, off-screen CTAs, cramped touch targets, and broken state visuals.
    - Reject blank/invalid captures as failures.

11. **Fix and re-verify**
    - Fix issues found in screenshots/tests.
    - Re-run focused tests and recapture affected states.

12. **Regression checks**
    - Run nearby/focused regressions affected by the shared UI code.
    - Report unrelated pre-existing failures separately.

13. **Report**
    - Changed files.
    - Commands/tests run and results.
    - Screenshot paths/states inspected.
    - Measurements (viewport fit, START/CTA visibility, touch sizes) when relevant.
    - Known limitations / unresolved issues.
    - Explicit confirmation: gameplay logic and production saves untouched (when true).

## Useful existing infrastructure

- Test runner: `scripts/tests/run_tests.gd` (save-isolated; `--test-save-suite` / `--test-save-dir`).
- Save guard: `scripts/tests/save_guard.gd`.
- Screenshot/capture tools: `scripts/tools/capture_*.gd` (windowed captures, blank-frame checks).
- Review paths: `scripts/tools/review_paths.gd`.
- Beckett Godot MCP Lite (if editor running): local MCP for read-only/runtime inspection (scene tree, screenshot, logs) at localhost endpoint configured in OpenCode.
