---
name: Word Quest Project Core
description: "Load first for ANY Word Quest task. Authoritative map of the real autoloads (SaveSystem, GameState, AudioManager, SceneRouter), the ProgressionService class, the eight locations, Road EXPLORE files, GL Compatibility constraint, and preservation rules. Prevents using wrong system names or touching the wrong files."
---

# Word Quest Project Core

Load this before any Word Quest analysis, design, review or implementation. It supplies the
facts that every other `wq-*` skill assumes.

## Read these first

1. `C:\Maglambing-Word-Quest\AGENTS.md` — authoritative conventions (§1–§11).
2. `docs/WORD_QUEST_AI_TEAM_RULES.md` — registered project instructions.
3. `project.godot` — `[autoload]`, `config/features`, display and rendering settings.

Never replace or rewrite those files as a side effect of a task.

## Exact system names (do not guess)

| Common name used by humans | **Actual name in code** | Location / role |
|---|---|---|
| SaveManager | `SaveSystem` (autoload) | `scripts/autoload/save_system.gd` — `user://word_quest_save.json`, schema v2/v1 migration, test-save isolation |
| GameManager | `GameState` (autoload) | `scripts/autoload/game_state.gd` — profile, XP, stars/hearts, unlocks, `session_results`, `word_trail`, saved position |
| ProgressionManager | `ProgressionService` (**plain class**, `class_name`, `RefCounted`) | `scripts/gameplay/progression_service.gd` — created in `GameState._init()`, exposed via `GameState.progression()`; `data/locations/locations.json` is authoritative |
| AudioManager | `AudioManager` (autoload) | `scripts/autoload/audio_manager.gd` — `Music`, `SFX`, `Voice` buses + 6-voice SFX pool + narration |
| SceneRouter | `SceneRouter` (autoload) | `scripts/autoload/scene_router.gd` — validated transitions, fading/prewarm/loading screen |
| UIThemeManager | **does not exist** | Theme layer is `UITheme` (`scripts/ui/theme.gd`), `WordQuestStyles` (`scripts/ui/word_quest_styles.gd`), `UIKit` (`scripts/ui/ui_kit.gd`), resources under `resources/ui/theme/` |

Autoload registration order is significant: `SaveSystem → GameState → AudioManager → SceneRouter`.
Never add a competing save system, rename an autoload, or change save format/unlock/star semantics.

## Architecture layers

- **Data** (`scripts/data/`, `data/*.json`): pure models and loaders, no scene knowledge.
  Game data lives in JSON, never in `.tscn`.
- **Gameplay** (`scripts/gameplay/`): rules, 3D builders, player/camera, activity logic; emits
  signals, does not reach into scene nodes from UI.
- **Progression** (`GameState` + `ProgressionService`): levels, unlocks, stars, hearts, competency.
- **Presentation** (`scripts/ui/`, `scenes/`): Control screens and 3D visuals; calls into
  gameplay/progression, never mutates save data directly.

## Eight locations (all must be preserved)

Home · Road (Safe Road) · Church · Sari-Sari Store · Farm · Gymnasium ·
Libuacan Cold Spring · School. Ordered unlocks live in `data/locations/locations.json`.
Each has LEARN / EXPLORE / SIMULATE / PLAY activity screens under `scenes/ui/` and
`scripts/ui/`, with paired harnesses/tests.

## The ONLY village

`scenes/gameplay/VillageWorld.tscn` + `scripts/gameplay/village_world.gd`.
Every `MAP_SCENE` / BACK TO MAP destination resolves here. The legacy 2D `VillageMap.tscn`
was removed; `scripts/tests/test_3d_navigation.gd` fails if it returns. The separate 3D
prototype (`scenes/gameplay/prototype/Village3DPrototype.tscn`) requires explicit user
approval before any removal. Do not duplicate or rebuild the world.

## Road EXPLORE — worked map (controlled-test target)

- Screen: `scenes/ui/SafeRoadExplore.tscn` → `scripts/ui/safe_road_explore.gd`
  (`class_name SafeRoadExplore`; two 5-item parts; words `we, can, help, said, and`;
  progress at `GameState.word_trail["road_activity2_explore"]`).
- Data contract: `data/sessions/day_2_road.json`; loader `scripts/data/word_trail_content.gd`.
- Routing: `scripts/ui/word_trail_session.gd` (`SAFE_ROAD_EXPLORE_SCENE`),
  `scripts/gameplay/activity_overlay.gd` (`HOSTED_SCREENS`, `SELF_NAVIGATING_SCREENS`).
- 3D background: `scripts/ui/components/road_3d_presentation.gd` — a `SubViewport`
  instantiating the **real** `VillageWorld.tscn` in `hub_mode`, plus player and signposts.
- Tests: `scripts/tests/test_safe_road_explore.gd`, harness
  `scenes/ui/test_safe_road_explore_harness.tscn`, registered in `run_tests.gd`.
- Screenshot tools: `scripts/tools/capture_safe_road_explore.gd`, `capture_explore_layout.gd`,
  `scripts/tools/review_paths.gd`.

## Renderer and UI constraints

- `gl_compatibility` is deliberate. No compute shaders, SDFGI, volumetric fog, SSR or other
  Vulkan-only features. Verify shaders compile under GL Compatibility.
- Base viewport 1280 x 720, `canvas_items` / `expand`, landscape. `UIKit` owns the 5% safe
  margin and 88 x 88 px touch floor. Reuse `ChunkyButton`, `FoliageSprig`, `PadlockIcon`,
  shared styleboxes under `resources/ui/styles/` and `WordQuestTheme.tres`.
- 3D content is approved low-poly **Cartoon 3D**; reading activities remain **2D overlays** on
  the 3D world so text contrast and touch targets are never compromised by perspective.

## Quality gates (always)

1. `git status` / `git diff` before and after; treat all pre-existing changes as the user's work.
2. Save-isolated headless tests via `wq-qa-regression`; never let a test write the production save.
3. Report PASS / FAIL / NOT RUN with exact commands; never claim an unrun check passed.
4. After code changes, `graphify update .` keeps `graphify-out/` current.

## Skill precedence

`AGENTS.md` → `docs/WORD_QUEST_AI_TEAM_RULES.md` → `wq-*` skills → upstream `godot-*`,
`level-design`, `performance-optimization`, `audio-design`, `rigging-skinning-pipeline`,
`3d-animation-pipeline` (whose `LOCAL_NOTES.md` state project overrides). Generic upstream
examples are patterns only, never permission to replace a working Word Quest system.
