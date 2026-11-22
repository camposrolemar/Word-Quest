# Project Stability Checkpoint — 2026-11-22

## Purpose
Documented rollback point after the Activity Overlay Routing and TitleScreen responsive-UI
repairs, with the frozen Girl/Boy WALK movement baseline verified.

- **Checkpoint tag:** `stable-2026-11-22`
- **Parent commit:** `e0b7e19`
- **Rollback:** `git checkout stable-2026-11-22` (inspect), or `git switch -c restore-checkpoint stable-2026-11-22`
  to continue from the checkpoint on a new branch.
- **Scope:** checkpoint only. No production functionality was changed while creating it.

## Defect documents
Both are marked **Resolved**:

- `docs/defects/defect_activity_overlay_routing.md`
- `docs/defects/defect_titlescreen_layout_buttons.md`

## Frozen movement baseline
The Girl/Boy WALK implementation is unchanged by this checkpoint:

- `scripts/gameplay/player/player_3d.gd`
- `scripts/gameplay/prototype/walk_cycle_author.gd`
- `resources/animation/*` walk/run resources
- WALK at 1.2 m/s, travel at 5.0 m/s, RUN at 8.0 m/s
- Mobile WALK/RUN toggles and desktop Ctrl/Shift controls

## Files included
The checkpoint includes the current production source, data, assets, tests, tools, and docs that
make up the verified project state, including:

- `scripts/` production, autoload, data, gameplay, UI, test, and supporting tool scripts.
- `scenes/` production UI, gameplay, test harnesses, and loading screens.
- `resources/` animation resources, theme, and materials.
- `assets/` art, models, audio, and fonts used by the project.
- `data/` sessions, challenges, and locations.
- `docs/` design documents, defect records, and this checkpoint report.
- `project.godot`, `AGENTS.md`, `resources/wq_theme.tres`, and graphify project metadata.

Disposable local scratch files (`_tmp_*`), preview experiments, and generated `.import` files are
intentionally **not** committed; they remain on disk and were not discarded.

## Final critical regression results

| Gate | Result |
|---|---|
| `test_character_walk` | **120 checks, 0 failures — PASS** |
| `test_character_walk_states` | **138 checks, 0 failures — PASS** |
| `test_3d_touch_controls` | **180 checks, 0 failures — PASS** |
| `test_3d_cold_spring_water` | **PASS, 84 checks** |
| `test_village_flow` | **PASS** |
| `test_3d_navigation` | **PASS, 0 failures** |
| `test_ui_layout` | **PASS, 0 failures** |
| `test_title_input` | **PASS** |
| `test_title_navigation` | **PASS** |
| `test_home_word_corner` | **PASS** |
| `test_3d_back_navigation` | **75 checks, 0 failures — PASS** |
| Project import | **Exit 0, no errors** |
| Main scene headless startup | **Exit 0, no errors** |

## Stability confirmation

- **Character movement:** Girl and Boy walk/run states, contact quality, transitions, mobile
  controls, desktop controls, water behavior, and village navigation all pass. The WALK baseline
  is frozen and was not modified.
- **Activity navigation:** Home → activity selection → Word Corner hub → activity → BACK/VILLAGE
  works over the live 3D village; router handoff, session state, progression, rewards, preview,
  and NEXT MISSION paths pass.
- **TitleScreen responsive UI:** Settings and Sound hit areas meet the 56 px floor at 854x480,
  800x360, 1280x720, and 1920x1080; artwork is unchanged; real clicks reach SettingsScreen and
  toggle the Master mute.

## Known limitations
These are headless Godot checks plus a windowed UI measurement/click pass; they are not a physical
Android device test. No new functional defects were found during checkpoint verification.
