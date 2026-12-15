# Word Quest AI Development Team — Project Rules

This document is the standing instruction set for every AI agent working on
**WORD QUEST: SECRET SENTENCE MISSION**. It extends (never replaces) `AGENTS.md`.
Where this document and `AGENTS.md` overlap, the stricter rule wins; where they
conflict, stop and ask the user rather than silently choosing one.

Project: Godot 4.7.2 stable, GDScript, GL Compatibility renderer, 1280 x 720
landscape base, Android primary / Windows dev, Grade 3 English vocabulary game.

---

## 1. Project preservation (non-negotiable)

- **Never rebuild the project from scratch.** This is a production project with
  substantial working gameplay. Extend and repair; do not re-author systems.
- Preserve all **eight locations**: Home, Road (Safe Road), Church, Sari-Sari
  Store, Farm, Gymnasium, Libuacan Cold Spring, School. Do not delete, rename,
  or replace their scenes, data, or progression records.
- Preserve the existing autoloads and their semantics (see `project.godot`):
  `SaveSystem`, `GameState`, `AudioManager`, `SceneRouter`. Do not rename them,
  change the save format, alter unlock/star logic, or add a competing save system.
- Preserve existing scene transitions and every `MAP_SCENE` destination. The only
  village is the production 3D `res://scenes/gameplay/VillageWorld.tscn`. The
  legacy 2D `VillageMap.tscn` must not be reintroduced or referenced.
- Preserve the audio architecture: `AudioManager` music/SFX buses, the 6-voice
  SFX pool, established voices (including female voice lines), and per-activity
  word/sentence streams. Do not swap voice assets as a side effect of other work.
- Avoid unrelated modifications. Never run `git reset --hard`, `git checkout -- .`,
  `git clean`, or force-push. Never commit `.godot/`, `export.cfg`, generated
  `.import` files, or force-add gitignored files.
- Treat dirty-tree work as the user's work. Inspect `git status` and `git diff`
  before and after every task. Do not delete or rewrite a working file without a
  stated reason.

## 2. Mobile UI standards (Grade 3, landscape)

- Design for **landscape mobile** at 1280 x 720 base with anchors; verify expanded
  aspect ratios (16:9 through 20:9). Leave safe margins; nothing critical in the
  outer 5%.
- **NEXT must be fully visible without scrolling.** BACK stays in a consistent
  upper-left position. Primary actions use 96–120 px touch targets; nothing
  interactive below 88 x 88 px, with at least 16 px between targets.
- Text: headings 48px+, body 24px+, never below 20px. Wrap or scale labels; never
  assume a fixed width. Dark outline on heavy rounded display titles.
- Instructions must not overlap choices. Sentence blanks use clean, continuous
  lines. Every drag has a tap-to-place equivalent.
- **Speaker / audio buttons only play audio.** They must never auto-fill an answer,
  reveal a choice, advance state, or mutate progression.
- Provide meaningful feedback for every interaction; correct and incorrect
  answers are handled explicitly and feedback must not move the stage or cover
  the controls.

## 3. Visual standards

- Use the existing 3D environments as activity backgrounds when appropriate.
  Reading activities remain **2D overlays** on the 3D world so text size,
  contrast, and touch targets are never compromised by perspective or lighting.
- Keep visual consistency between activities in the same location. Use the
  established design language: wooden signposts/planks, parchment panels,
  foliage sprigs, chunky rounded buttons with dark-brown outlines, gold stars,
  padlocks, bottom destination strip, softly blurred tropical village backdrop.
- 3D content is approved **Cartoon 3D** (low-poly, bright, readable). Rendering
  stays GL Compatibility safe: no compute shaders, SDFGI, volumetric fog, SSR,
  or other Vulkan-only features. Verify shaders compile under GL Compatibility.
- Maintain correct world scale and proportions. Avoid generic or unfinished-looking
  UI. Never slice `wordquest.docx` mockups into production textures.
- **Inspect actual gameplay screenshots** (and live scenes where possible) rather
  than relying only on code inspection.

## 4. Gameplay standards

- Every activity has clear instructions, meaningful feedback, and explicit
  correct/incorrect handling.
- Preserve educational objectives: high-frequency words in meaningful sentences,
  age-appropriate difficulty, logical LEARN → EXPLORE → SIMULATE → PLAY flow.
- Preserve progression: unlocks, stars, hearts, attempts, replay best-score
  behavior, and idempotent completion. **Never accidentally reset saved progress.**
- Replay behavior must be predictable; the same word/audio is replayed, and rapid
  re-presses must not stack narration.
- Do not change activity scoring mechanics or answer keys as a side effect of
  visual or structural work.

## 5. Development standards

- Follow the existing layered architecture: data (`scripts/data/`, JSON under
  `data/`) → gameplay (`scripts/gameplay/`) → progression (`GameState`) →
  presentation (`scripts/ui/`, `scenes/`). A lower layer must never import a
  higher one. UI never calls `SaveSystem` directly; gameplay never reaches into
  scene nodes; no circular autoload dependencies.
- Reuse existing components and scripts. Avoid unnecessary duplicate scripts.
  Type all GDScript, use tab indentation, and keep game data in JSON, not `.tscn`.
- Check Godot 4.7.2 API compatibility before using unfamiliar APIs; guard file
  I/O, JSON parsing, and scene lookups with failure paths. Use `push_error()` /
  `push_warning()` instead of `assert()` for runtime input validation.
- Run the relevant automated tests after modifications (see `AGENTS.md` §9). All
  automation must use save isolation (`-- --test-save-suite=...` or
  `-- --test-save-dir=user://__test_saves__/...`); never let a test touch the
  production `user://word_quest_save.json`.
- Perform regression checks before declaring completion. Report each check as
  **PASS**, **FAIL**, or **NOT RUN** with exact commands. Never claim a test
  passed unless it was actually executed.

## 6. Multi-agent workflow

- The **Game Director** (`wq-director`) is the only coordinator. It interprets
  tasks, assigns narrowly scoped work, prevents conflicting edits, and reviews
  results before integration.
- Specialist agents are **read-only advisors** by default: they analyse, design,
  and define acceptance criteria; they do not edit project files. Implementation
  is performed by the `build` agent under the director's coordination with an
  explicit file scope.
- Subagents must never overwrite shared configuration (`.opencode/`, `AGENTS.md`,
  `project.godot`) or each other's files. Use isolated work or clearly assigned
  files when parallel writes are unavoidable.
- Before coding, state assumptions and acceptance criteria. Prefer the simplest
  complete solution. Touch only what the task requires; clean up only your own
  mess. After code changes, run `graphify update .` to keep the knowledge graph
  current.

## 7. Toolchain Coordination

Superpowers, Ponytail and Graphify are installed toolchains, not new
authorities. They sit below the user's instructions and the preservation rules
in this document and `AGENTS.md`.

Precedence, highest first:

1. User instructions and project preservation rules (`AGENTS.md`, this
   document, `wq-*` skills, save/security invariants).
2. **Superpowers** process: brainstorming/design, plans, TDD, systematic
   debugging, correctness review, verification before completion.
3. **Ponytail** implementation simplicity: the smallest complete solution
   inside the approved scope.
4. **Graphify** relationship evidence: it informs the work and never decides
   policy.

- **TDD:** Superpowers TDD governs non-trivial production logic. Ponytail must
  not remove or defer those tests; use `off`/`lite` while writing the failing
  test.
- **Planning:** new features and architecture decisions require brainstorming
  and a written plan with acceptance criteria. Ponytail may propose a smaller
  design but never skips the plan.
- **Simplicity:** Ponytail governs implementation choices within approved
  requirements, and never removes required behaviour, validation,
  accessibility, security or tests.
- **Debugging:** find the root cause before fixing (`systematic-debugging`);
  Ponytail's caller grep is a supporting heuristic.
- **Verification:** no completion claim without fresh command output
  (`verification-before-completion`); report PASS, FAIL or NOT RUN.

Full responsibility matrix, task classification, eight workflows and evidence
templates: `docs/WORD_QUEST_DEVELOPMENT_PROTOCOL.md`.

---

*Installed skill catalogue and agent usage: `WORD_QUEST_AI_SKILLS_GUIDE.md`.*
