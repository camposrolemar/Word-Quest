# AGENTS.md — WORD QUEST: SECRET SENTENCE MISSION

Conventions and constraints for AI agents and developers working in this repository.
Read this file before creating or modifying any project file.

---

## 1. Project Identity

| Field | Value |
|---|---|
| Title | **WORD QUEST: SECRET SENTENCE MISSION** |
| Engine | Godot **4.7.2.stable** |
| Language | GDScript |
| Renderer | **GL Compatibility** (`gl_compatibility`) |
| Platform target | Android (primary), Windows (dev/test) |
| Orientation | Landscape (`display/window/handheld/orientation = 0`) |
| Base viewport | 1280 x 720, stretch `canvas_items`, aspect `expand` |
| Environment | Stylized, colorful, low-poly 3D village |
| Interface | 2D `CanvasLayer` overlays |
| Audience | Grade 3 learners |
| Subject | English vocabulary via high-frequency words in meaningful sentences |

**OFFICIAL VILLAGE: Production 3D Village** — `res://scenes/gameplay/VillageWorld.tscn`
(script: `scripts/gameplay/village_world.gd`).

This is the **only** village in the game. Landing Page, Character Selection, Player Hub,
HOME → Home Activity Selection, Discussion and all four activities navigate to and from
this scene, and every "BACK TO MAP" destination declares it as `MAP_SCENE`.

The legacy 2D Village (`res://scenes/ui/VillageMap.tscn` with
`scripts/ui/village_map.gd`, `map_scenery.gd`, `location_marker.gd`,
`scripts/player/player_character.gd`, `scripts/ui/touch_joystick.gd`) was **removed**.
**Legacy 2D Village scenes must not be used for new development, tests, tools or
diagnostics** — instantiate the production 3D Village instead. `test_3d_navigation.gd`
fails if anything reintroduces a reference to it.

Not affected by this rule: the shared menu backdrop art (`village_sky/far/near.svg`,
`VillageBackdrop`) is UI, not the 2D village; and the separate legacy 3D prototype
(`scenes/gameplay/prototype/Village3DPrototype.tscn`) still requires explicit user
approval before it may be removed.

**Renderer rule:** the project is on GL Compatibility for maximum Android device
reach. This is a deliberate constraint, not a default. It means no Vulkan-only
features: no compute shaders, no SDFGI, no volumetric fog, no screen-space
reflections. Use baked `LightmapGI`, `DirectionalLight3D` shadows sparingly,
and `StandardMaterial3D` over `ShaderMaterial` for anything exotic. Verify any
shader actually compiles under GL Compatibility before relying on it.

---

## 2. GDScript Conventions

- **Always type your GDScript.** Annotate parameters and return values
  (`: void`, `: int`, `: String`, `: Dictionary`). Use typed collections
  (`Array[String]`, `Dictionary`) where practical.
- **Tab indentation only.** Never spaces. The editor default is enforced.
- One `extends` per file. Prefer composition over inheritance.
- `snake_case` for file and function names, `PascalCase` for classes, enums,
  signals, and constants, `SCREAMING_SNAKE_CASE` for constants.
- Prefer explicit types over `:=` inference for function signatures.
- Guard blocks and null checks at system boundaries (file I/O, JSON, scenes).
- Emit a signal rather than letting callers poll. Signals must be declared at
  the top of the file.

---

## 3. Naming and Folder Layout

```
res://
├── assets/
│   ├── audio/          # sfx/, music/, voice/
│   ├── fonts/          # bundled .ttf/.otf
│   ├── sprites/        # 2D textures, UI nine-patches
│   └── models/         # 3D assets (low-poly)
├── data/               # .json word banks, level definitions (NOT scenes)
├── scenes/
│   ├── ui/             # screens built from Control nodes
│   ├── gameplay/       # mission / sentence-building scenes
│   └── world/          # 3D environment scenes
├── scripts/
│   ├── autoload/       # singletons — see section 5
│   ├── ui/             # per-screen scripts
│   ├── gameplay/       # gameplay logic
│   └── data/           # data model + loaders
└── resources/          # .tres themes, materials, shared resources
```

- Autoload script files live in `scripts/autoload/` and are named
  `snake_case.gd` (`game_state.gd`) while registering under a `PascalCase`
  autoload name (`GameState`). This matches the existing `main.gd`.
- Scene files: `PascalCase.tscn` (`MissionSelect.tscn`).
- Never put game data inside a `.tscn`. Vocabulary, sentences, and level
  definitions belong in `data/` as JSON so they can be edited and validated
  without touching scene files.

---

## 4. Architecture Separation

Keep these layers strictly separate. A lower layer must never import a higher one.

| Layer | Responsibility | Location |
|---|---|---|
| **Data** | Pure vocabulary/sentence models and JSON loading. No scene knowledge. | `scripts/data/` |
| **Gameplay** | Mission rules, sentence assembly, scoring. Emits results as signals. | `scripts/gameplay/` |
| **Progression** | Levels, unlocks, stars, competency tracking. Persists via SaveSystem. | `GameState` |
| **Presentation** | Control nodes, 3D visuals, animation, audio triggers. Never mutates progression directly; calls into gameplay/progression. | `scripts/ui/`, `scenes/` |

- UI must not call `SaveSystem` directly. It goes through `GameState`.
- Gameplay must not reach into scene nodes. It returns data and emits signals.
- **No circular autoload dependencies.** The chain is one-directional:
  `GameState -> SaveSystem`. `AudioManager` and `SceneRouter` depend on nothing.

---

## 5. Autoload Singletons

| Autoload | Script | Responsibility |
|---|---|---|
| `SaveSystem` | `scripts/autoload/save_system.gd` | Owns `user://word_quest_save.json`. Versioned JSON read/write with corrupt-file tolerance. Depends on nothing. |
| `GameState` | `scripts/autoload/game_state.gd` | Player profile, level, XP, stars, hearts, unlocks, competency scores. Persists via `SaveSystem`. |
| `AudioManager` | `scripts/autoload/audio_manager.gd` | Ensures `Music`/`SFX` buses exist; music player plus a 6-voice SFX pool. |
| `SceneRouter` | `scripts/autoload/scene_router.gd` | Single validated entry point for scene transitions. |

Rules:
- **Registration order in `project.godot` is significant.** GDScript resolves an
  autoload name as a compile-time global. An autoload that *references* another
  autoload must therefore be registered *after* it, or the reference silently
  fails to resolve and the dependent autoload never loads. Register bottom-up:
  `SaveSystem` → `GameState` → `AudioManager` → `SceneRouter`.
- Persist player data with `user://` **only**, never `res://`.
- Never add `await get_tree().process_frame` to autoload `_ready()`.
- Do not add an autoload that could be expressed as a scene child instead.

---

## 6. Mobile & Touch UI Rules

- Base design resolution is **1280 x 720**. Use anchors, never hardcoded
  absolute positions, for anything that must survive aspect-ratio changes.
- Android aspect ratios range roughly 16:9 to 20:9. Leave safe margins; do not
  place critical UI in the outer 5% of the viewport.
- **Minimum touch target: 88 x 88 px** at 1280x720 base. For Grade 3 learners
  with developing motor control, prefer 96-120 px for primary actions.
- Spacing between adjacent targets: at least 16 px.
- Every drag interaction **must** have a tap-to-place equivalent.
- Text for children should be large. Headings 48px+, body 24px+, never below
  20px. Do not rely on the engine default font at large sizes.
- Labels must wrap or scale; never assume a fixed string width.

---

## 7. Visual Fidelity — Authoritative Reference

The supplied reference document `wordquest.docx` is the **primary visual
specification**. Match its layouts and element arrangements. Do not
substitute a generic modern dashboard, flat minimalist UI, or an unrelated art
style.

### 7.1 Approved art direction: Cartoon 3D *(amended 2026-10-15, user-approved)*

The original brief specified a *painterly / semi-realistic, not low-poly*
art direction. On **2026-10-15** the user **explicitly approved a change to
Cartoon 3D** for this project. That approval supersedes the painterly rule for
the **3D world, characters, props and environments**.

What this changes and what it does not:

- **3D content** (village, characters, buildings, props, effects) is
  **low-poly Cartoon 3D**. Stylised, chunky forms, bright readable colours.
- **2D UI** keeps the design language above unchanged: wooden signposts,
  parchment panels, foliage sprigs, chunky rounded buttons, gold stars,
  padlocks. The reference layouts still govern menus, activity overlays and
  results screens.
- The **reading activities stay 2D overlays** on the 3D world so that text
  size, contrast and the 88 x 88 touch-target rule are never compromised by
  3D perspective, distance or lighting.
- Rendering must remain **GL Compatibility** safe. No Vulkan-only features.

**Historical note:** the earlier "painterly / not low-poly" wording is retained
in `docs/WORD_QUEST_MASTER_ROADMAP.md` as the record of the original approved
brief, with the amendment recorded alongside it.

**Reference document content (verified):**

| Source image | Content |
|---|---|
| Title / Character Select / Hub (triptych) | Core UI screens |
| World map with wooden signposts | Adventure map layout |
| Blocked road (before / after) | Obstacle and cleared-state artwork |
| Child walking a winding road | Exploration traversal |
| Church, School, Sari-Sari Store, Farm, Gymnasium, Libuacan Cold Spring (exterior + interior pairs) | Location art |
| House interior, house exterior | Home / starting location |
| IN PROGRESS mission screen | Mission selection layout |
| MY PROGRESS screen | Progress dashboard layout |
| MISSION SUCCESSFUL screen | Completion / rewards screen |

**Recurring design language — required:**

- **Wooden signposts and planks** as the primary container and label element.
  Labels are dark-brown, carved or painted, with visible plank edges.
- **Parchment / cream panels** inset within the wooden frame for body content.
- **Green foliage sprigs** flanking titles and buttons as a recurring motif.
- **Chunky, rounded buttons** with thick dark-brown outlines and warm tan or
  parchment fills. Selected/primary action buttons are bright green.
- **Glowing gold star** for rewards, currency, and ratings. Gold starburst rays
  behind celebratory banners.
- **Padlock icons** on dark circular bases to mark locked destinations and
  missions; the unlocked mission uses a green `PLAY` button instead.
- **Bottom destination strip** on mission screens: a wooden bar carrying small
  location thumbnails joined by dashed lines, with the active location glowing
  and the others padlocked.
- **Backdrop:** vivid tropical Philippine village — mountains, palm trees,
  rivers, roads, warm sunlight, blue sky with cumulus clouds. Backgrounds
  behind UI panels are softly blurred so panels read clearly.
- **Typography:** heavy rounded display face with a dark outline for titles
  (wood-carved look), clean bold sans for body copy. Titles are uppercase.

**Asset reality check:** the reference images are illustrative mockups, not
production-ready assets. They define *composition, palette, spacing, and
element shape*. Build those as individual reusable assets and UI components.
Never slice a reference image directly into production textures, and never
present a reference mockup in-game as if it were a finished screen.

**Permitted deviations:** smoother animation, clearer hit areas, better
contrast, transitions between screens. Anything that keeps the screen
recognizable as the reference design.

---

## 8. Error Handling and Validation

- Every file read, JSON parse, and scene lookup must have a failure path.
  On corrupt player data, **fall back to defaults rather than crashing.**
- Use `push_error()` for unrecoverable problems and `push_warning()` for
  recoverable ones. Do not use `assert()` for runtime input validation.
- Never ship a method that returns a plausible-looking value without doing the
  work. A stub must either be honest about being a stub or not exist.
- Validate vocabulary/level JSON with a dedicated checker script before
  shipping content.

---

## 9. Testing

Current capability is CLI-driven headless testing. There is no unit test
framework installed yet (GUT would need explicit approval to add).

```powershell
# Import / rescan assets and resources
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --import

# Run the main scene headlessly for a short window (smoke test)
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --quit-after 5

# Run the full suite in isolated test mode (the ONLY supported way: without the
# isolation argument the runner refuses to run and writes nothing)
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" `
    --script res://scripts/tests/run_tests.gd -- --test-save-suite=full

# Run one test script or harness in isolation
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" `
    --script res://scripts/tests/test_player_position.gd `
    -- --test-save-dir=user://__test_saves__/player_position/local
```

### 9.1 Save isolation (mandatory)

- **Production profile:** `user://word_quest_save.json`. Only a normal game launch may write it.
- **Test saves:** `user://__test_saves__/<suite>/<run id>/`. `SaveSystem` resolves that path in
  `_init()`, from `-- --test-save-suite=<suite>` or `-- --test-save-dir=<dir>`, before any save
  file is opened. No second save system exists.
- **Hard guard:** while test mode is active `SaveSystem` refuses every read, write and delete
  outside `user://__test_saves__/`, so a script that reassigns `save_path` still cannot reach the
  player's profile.
- **Fail closed:** automation started without either argument is write-locked and refuses all
  save I/O, and `run_tests.gd` exits before running anything. `TestSaveGuard` then reports a
  failure. There is no silent fallback to the production save.
- **Read-only exception:** `-- --allow-production-read` permits *reading* the production profile
  and nothing else; `scripts/tests/production_readonly_probe.gd` is the only user.
- **Fixtures:** synthetic identities only (`TEST_PLAYER_ONLY`). Never use a real learner's name.
- **Cleanup:** a green run deletes only its own run directory under `user://__test_saves__/`; a
  failed run keeps it for debugging. Production data and the parent folder are never removed.

Required before calling any phase complete:

1. `--import` completes with **zero errors**.
2. Main scene runs headlessly with **zero errors**.
3. `git status` and `git diff` reviewed.
4. No untracked file that should have been added was overlooked.

Never report a test as passing unless it was actually run. If a test was not
run, say so.

---

## 10. Preserving Existing Work

- Never delete or rewrite a working file without a stated reason.
- Never run `git reset --hard`, `git checkout -- .`, `git clean`, or force-push.
- Never force-add `.gitignore`d files.
- Inspect `git status` and `git diff` before every commit.
- Do not commit `.godot/`, `export.cfg`, or generated `.import` files.
- When changing `project.godot`, change only what the task requires. Display,
  texture-compression, and Android settings are stable and need a demonstrated
  reason to change.
- Ask before installing software, packages, plugins, or skills.

---

## 11. Karpathy-Inspired Coding Guidelines

Integrated from the globally installed `karpathy-guidelines` skill
(`~/.config/opencode/skills/karpathy-guidelines/SKILL.md`, source:
`multica-ai/andrej-karpathy-skills`). These principles govern *how* work is
approached; they complement — never replace — the hard rules above. Where
overlap exists, the specific section wins: §9 (testing and save isolation),
§8 (error handling), §10 (preserving existing work), §6 (mobile and Grade 3
UI), §7 (visual fidelity).

**Tradeoff:** bias toward caution over speed. For trivial tasks (typo fixes,
obvious one-liners), use judgment.

### 11.1 Think Before Coding

- Understand the actual request before implementing. Inspect the relevant
  scenes, scripts, architecture (§4), and existing behavior first.
- State assumptions explicitly. If multiple interpretations exist, present
  them — don't pick silently. Never invent requirements based on assumptions.
- Screenshots and explicit user instructions are specification inputs (§7):
  interpret them carefully against existing screens before coding, and ask
  when they are ambiguous.
- If something is unclear, stop, name what is confusing, and ask. If a
  simpler approach exists, say so — push back when warranted.

### 11.2 Simplicity First

- Minimum code that fully solves the problem. Nothing speculative: no
  features beyond what was asked, no abstractions for single-use code, no
  "flexibility" or "configurability" that was not requested.
- Prefer the simplest complete solution, following existing architecture and
  conventions (§2–§5) instead of introducing new patterns — e.g., prefer the
  existing autoloads and scene structure (§5) over new systems.
- If 200 lines could be 50, rewrite it down to 50. Test: would a senior
  engineer call this overcomplicated? If yes, simplify.
- Priority exception: §8 error handling (failure paths, corrupt-save
  fallback to defaults) is mandatory project policy and is **not** waived by
  simplicity. Simplify the design, not required safety handling.

### 11.3 Surgical Changes

- Touch only what the task requires; every changed line should trace
  directly to the user's request. This builds on §10 — the git and
  file-preservation rules there still apply in full.
- Preserve existing working systems and unrelated work. In particular, never
  alter sibling sessions or activities, the production 3D VillageWorld and
  character systems (§1), or unrelated UI behavior as a side effect.
- Don't "improve" adjacent code, comments, or formatting, and don't refactor
  things that aren't broken. Match existing style, even if you would do it
  differently. If you notice unrelated dead code, mention it — don't delete it.
- Clean up only your own mess: remove imports/variables/functions that *your*
  changes made unused; leave pre-existing dead code unless asked.
- Respect existing save, progression, and gameplay behavior (§5, §9.1): no
  incidental changes to `SaveSystem`/`GameState` semantics, unlocks, stars,
  save format, or activity scoring and mechanics.

### 11.4 Goal-Driven Execution

- Before implementing, define clear, measurable acceptance criteria. For
  multi-step tasks, state a brief plan: `1. [Step] → verify: [check]`.
- Reproduce problems when possible: "fix the bug" means a failing
  reproduction/test first, then make it pass; "refactor X" means tests pass
  before *and* after.
- Verify actual behavior, not just code: run the relevant tests and
  regression checks via the headless workflow in §9 (§9.1 save isolation
  always applies), and exercise the real gameplay/visual result — e.g. the
  actual activity scene at 1280 x 720 landscape and expanded aspects (§6),
  confirming Grade 3 readability and touch targets.
- "Done" means the acceptance criteria are verified, not merely that code
  was written. Report honestly what passed, what failed, and what was not
  run (§9). Never claim a check passed if it was not actually executed.

### 11.5 Word Quest Scope

These principles apply particularly to:

- All 8 sessions and their LEARN, EXPLORE, SIMULATE, and PLAY activities.
- The production 3D `VillageWorld` (§1) and character systems.
- `SaveSystem` and `GameState` progression (§5).
- `AudioManager` playback and voice-clip consistency: preserve the
  established voices (including female voice lines) and do not introduce
  mismatched voice assets as a side effect of unrelated work.
- Desktop and mobile landscape UI, and Grade 3 readability and
  child-friendly interaction (§6).
- Screenshots and explicit user instructions (§7): interpret carefully
  before coding; when they conflict with existing code, surface the conflict
  instead of silently overriding either one.

## graphify

This project has a knowledge graph at graphify-out/ with god nodes, community structure, and cross-file relationships.

When the user types `/graphify`, use the installed graphify skill or instructions before doing anything else.

Rules:
- For codebase questions, first run `graphify query "<question>"` when graphify-out/graph.json exists. Use `graphify path "<A>" "<B>"` for relationships and `graphify explain "<concept>"` for focused concepts. These return a scoped subgraph, usually much smaller than GRAPH_REPORT.md or raw grep output.
- Dirty graphify-out/ files are expected after hooks or incremental updates; dirty graph files are not a reason to skip graphify. Only skip graphify if the task is about stale or incorrect graph output, or the user explicitly says not to use it.
- If graphify-out/wiki/index.md exists, use it for broad navigation instead of raw source browsing.
- Read graphify-out/GRAPH_REPORT.md only for broad architecture review or when query/path/explain do not surface enough context.
- After modifying code, run `graphify update .` to keep the graph current (AST-only, no API cost).
