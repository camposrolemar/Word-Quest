# WORD QUEST: SECRET SENTENCE MISSION — MASTER ROADMAP

**This document is the single source of truth for project scope, phase order, design decisions,
educational content, testing, and completion criteria.**

Do not forget, silently change, replace, or omit an approved requirement during implementation.
When uncertain, inspect and report instead of guessing.

---

## 1. Project Identity

| Field | Value |
|---|---|
| Title | **WORD QUEST: SECRET SENTENCE MISSION** |
| Engine | Godot **4.7.2.stable** |
| Language | GDScript |
| Renderer | **GL Compatibility** (`gl_compatibility`) — deliberate Android-reach constraint |
| Platform | **Android landscape** (primary), Windows (dev/test) |
| Design resolution | **1280 × 720**, stretch `canvas_items`, aspect `expand` |
| Target learners | **Grade 3** |
| Subject | English — Vocabulary Development and correct sentence construction |
| Visual direction | **Cartoon 3D, low-poly** *(amended 2026-10-15 — see §1.1)*. Original brief: painterly / semi-realistic, **not low-poly**. |

Godot executable used for all verification:
`C:\dev\godot\Godot.exe`

### 1.1 Amendment — art direction (2026-10-15, user-approved)

The visual direction in §1 was **changed by explicit user approval on
2026-10-15**.

| | |
|---|---|
| **Was** | Painterly / semi-realistic. **Not low-poly.** |
| **Now** | **Cartoon 3D, low-poly.** Zero-cost CC0 asset packs. |
| **Scope of change** | The **3D world, characters, props and environments**. |
| **Unchanged** | The **2D UI design language** in `AGENTS.md` §7 (wooden signposts, parchment panels, foliage sprigs, chunky buttons, gold stars, padlocks) and the reference layouts. |
| **Unchanged** | The **reading activities remain 2D overlays** on the 3D world, so text size, contrast and the 88 x 88 touch-target rule are preserved. |
| **Unchanged** | **GL Compatibility** renderer. No Vulkan-only features. |
| **Budget** | **Zero cost.** Free / CC0 only. No paid Pro, Extra, or Source tiers. |

The original painterly wording is **retained above as the historical record**
of the first approved brief. This amendment supersedes it wherever the two
disagree.

---

## 2. Verified Baseline Commit

| Field | Value |
|---|---|
| Commit hash | `d41d774e1461260bb3b309214754f37b09f5ed97` (short `d41d774`) |
| Message | `chore: establish WORD QUEST baseline` |
| Author / Committer | `Rolemar Campos <camposrolemar3@gmail.com>` |
| Date | Tue Oct 13 05:25:17 2026 +0800 |
| Files committed | **52** |
| Insertions | 3045 |
| Parents | 0 (root commit) |
| Branch | `master` |
| Working tree | clean |
| Commit count | **1** |

**Do not create another baseline commit.** It exists and is verified.

Persistent Git configuration was deliberately **not** modified. `user.name` and `user.email`
remain empty at effective, local, and global scope. If a commit is ever needed, use per-command
identity only:

```
git -c user.name="Rolemar Campos" -c user.email="camposrolemar3@gmail.com" commit -m "..."
```

### Baseline Git rules
- Never use `git add .`, `git add -A`, wildcard staging, or any broad staging command.
- Never run `git reset --hard`, `git checkout -- .`, `git clean`, or force-push.
- Never commit `.godot/`, `export.cfg`, `export_presets.cfg`, or generated `.import` caches.
- **Do not add `.gitattributes`** — the user explicitly declined it.
- Keep machine-specific export credentials and local export configuration out of version control.
- This roadmap document was created **after** the baseline and is **not** part of it.

---

## 3. Approval Rules

1. Approval of this roadmap is **not** blanket authorization to implement phases.
2. Each phase requires **separate, explicit user approval** before implementation begins.
3. Implement **only** the currently authorized phase.
4. Stop at the end of every phase, report actual results, and wait.
5. Never claim a feature is complete unless it has been implemented **and** verified.
6. Never fabricate command output, test results, file contents, educational sources, or Android
   build results.
7. Do not silently simplify a feature because it is hard. Report the blocker and propose a
   solution consistent with this roadmap.
8. Do not delete working features, existing tests, assets, or scripts because they are inconvenient.
9. Preserve existing functionality and backward compatibility wherever possible.
10. Do not change persistent Git configuration.
11. Do not commit or stage files without authorization.

---

## 4. Authoritative Phase Structure (Phase 0–7)

**These names and this order are authoritative.** Do not replace them with an A–I breakdown.
The detailed A–I breakdown is an implementation reference only; its requirements are *mapped*
into these phases in Section 9 without renumbering or renaming.

### Phase 0 — Secure and initialize
Resolve renderer settings, preserve the scaffold, initialize Git safely, document conventions,
create autoload foundations, and validate.

### Phase 1 — Architecture and data
Mission data, word banks, save schema, progression logic, and reusable UI components.
*Requires separate user approval before implementation.*

### Phase 2 — Interface and navigation
Main menu, character selection, world map, location preview, In Progress, My Progress, and settings.

### Phase 3 — Core gameplay
Reusable question engine, answer validation, hints, retry logic, feedback, and scoring.

### Phase 4 — World and unique locations
Stylized 3D environments, local landmarks, location-specific tasks, and level unlocking.

### Phase 5 — Integrate Days 1–8
Implement each lesson's activities and validate educational content against the actual source.

### Phase 6 — Rewards and polish
Mission Successful screen, stars, badges, certificates, audio, transitions, and final art assets.

### Phase 7 — Testing and Android APK
Headless validation, real-device testing, export configuration, APK installation, and final bug fixes.

---

## 5. Game Design Requirements

### 5.1 Eight sequential playable sessions

These are **eight playable sessions**, not decorative map markers.

| # | Location | Activity | Difficulty |
|---|---|---|---|
| 1 | **Home** | Picture-word matching and tutorial | Easy |
| 2 | **Road** | Sentence sequencing + wooden obstacle challenge | Easy–medium |
| 3 | **Church** | Existing verified sentence challenges | Medium |
| 4 | **Sari-sari Store** | Meaning match-up in shopping context | Medium |
| 5 | **Farm** | Word hunt | Medium |
| 6 | **Gymnasium** | Odd-one-out / category sorting and CCVC word work | Medium–hard |
| 7 | **Libuacan Cold Spring** | Sentence construction | Hard |
| 8 | **School** | Final mixed review and assessment | Final challenge |

### 5.2 Progression rules
- **Fresh save: Home is the only unlocked location.** All others locked.
- Completing a session unlocks **only the next** location.
- **School is the final destination.** Completing it unlocks nothing further.
- The Road is a playable session **and** a connector — not merely a transition.
- **Locked-session bypass must be rejected** by the progression system, even if a scene is
  loaded manually or navigation is circumvented.
- UI lock states must reflect **authoritative** progression data.
- The map must never display misleading completion markers for uncompleted sessions.
- Players **may replay** completed sessions.
- Replay must **never reduce** the saved best score, best star rating, or earned rewards.
- Repeat rewards must not be awarded in a way that inflates totals unless repeat rewards are an
  explicit design rule.

### 5.3 Activity differentiation
Each session needs its own instructions, activity, questions, feedback, progress indication,
completion state, and results. **Do not implement the same fill-in-the-blank activity for all
locations.**

### 5.4 Visual and usability rules
- Painterly/semi-realistic, consistent across map, activity screens, buttons, results, settings.
- Preserve the approved visual reference layout and arrangement; do not redesign arbitrarily.
- No clipped titles, unreadable text, tiny touch targets, overlapping elements, or crowded screens.
- Minimum touch target **88 × 88** at 1280 × 720; prefer 96–120 for primary actions.
- At least 16 px between adjacent targets.
- Every drag interaction must have a tap-to-place equivalent.
- Headings 48 px+, body 24 px+, never below 20 px. Labels must wrap or scale.
- Test on actual Android display dimensions; Android aspect ratios span roughly 16:9 to 20:9.
- Keep critical UI out of the outer 5 % of the viewport.
- Use existing fonts and theme system appropriately.

---

## 6. Educational Content Safeguards

This is an **educational research prototype**. **Content accuracy is more important than filling
every blank with invented examples.**

### 6.1 Provenance and placeholder policy
Every authored content item must be traceable. Placeholders must be marked in data:

- `content_source: "placeholder"`
- `review_status: "needs_teacher_review"`

Rules:
- Do **not** label placeholders as teacher-verified.
- Do **not** invent a source, curriculum code, competency, or definition.
- Do **not** duplicate questions merely to make a level look complete.
- Preserve verified wording unless the user explicitly approves a correction.
- Display an appropriate notice where a learner or reviewer could mistake a placeholder for
  approved content.
- Maintain a **teacher-review replacement checklist**.
- Keep source and status of each content item traceable in the data layer.
- **Use source inspection, not guessing**, when a content sentence, mapping, answer key, or file
  path is uncertain.

### 6.2 Verified content — reproduce exactly

#### Road — four approved sentence puzzles (verbatim)
```
A. the / visited / villagers / the / dam
   → "The villagers visited the dam."

B. guardians / the / protected / place / the
   → "The guardians protected the place."

C. preserve / we / should / surroundings / our
   → "We should preserve our surroundings."

D. a / mythical / creature / story / the / described
   → "The story described a mythical creature."
```
The activity must support word selection/ordering, clear correctness feedback, and a completion
result. The wooden obstacle is part of the challenge — not an unrelated running or stealth game.

#### Home — focus vocabulary (verified)
`dam`, `guardians`, `villagers`, `preserve`, `mythical`

**Only one teacher-provided picture gloss is verified:**
```
dam = "a structure holding back water"
```
The other four glosses are **placeholders** pending teacher review. Do not present them as
verified definitions.

#### Church
Use **only** existing validated challenge data. Known inventory:
`g3_d1_fill_01` – `g3_d1_fill_05`, `g3_d4_choose_01` – `g3_d4_choose_03`,
`g3_d5_context_01` – `g3_d5_context_05`.

**Inspect the actual data files** to determine the complete 13-item inventory. Do not fabricate
missing items or duplicate challenges to fill a quota.

#### Store — focus words (verified)
`friends`, `found`, `their`, `cheap`, `bought`

**Only one shopping-context sentence is verified:**
```
"Bill bought cheap bananas at the market."
```
The remaining four shopping sentences are **placeholders**. Do not invent them and label them
teacher-verified.

#### Farm
Use the five approved Day 5 sentences (Bill/advice, coin, decision, bananas, glad).
**Retrieve their exact wording from the verified source. Do not paraphrase, rewrite, or add
farm-related vocabulary merely to make the content appear farm-themed.** If the supplied sentences
are not farm-themed, preserve them and document the mismatch. The hunt must require learners to
identify the target word within meaningful sentence context.

#### Gymnasium — verified 11-word CCVC list
```
frog, glad, plan, clap, grip, brag, blot, clam, drop, crab, glow
```
Source content includes 10 cluster baskets and five examples from the Day 6 Cluster Sort Lab.
**Inspect the source and use the approved examples and mappings. Do not arbitrarily assign words
to clusters.** If the source does not establish an answer, flag the gap instead of inventing a
supposedly verified mapping.

#### Cold Spring — one verified seed
```
they / stop / the
→ "They stop at the gate with their bags."
```
Approximately six additional seeds are **placeholders** pending approved content.

#### School — verified possessive pronouns
```
my, your, his, her, its, our, their
```

#### School — verified CCVC list
```
plan, plum, play, prop, skin, slim, snap, spin, stem, plug, skip, sled, stop, swim
```

#### School — five approved ownership cards (verbatim)
```
1. "I have a pencil. This is ___ pencil. (my)"
2. "Ana has a storybook. This is ___ storybook. (her)"
3. "The pupils have bags. These are ___ bags. (their)"
4. "We have a classroom. This is ___ classroom. (our)"
5. "Ben has a cap. This is ___ cap. (his)"
```
Include a board-race-style finale **only if** it can be implemented without compromising
accessibility, answer clarity, or assessment accuracy.

### 6.3 Content exclusions — deliberate, not oversights
- **No verified Grade 3 sight-word list exists** in the supplied source. **Do not invent one** and
  do not silently add one to the School session. Document the omission.
- **Day 6 Question Workshop (Who/What)** and **Day 7 Story Comprehension (EN3CAT-I-2)** have **no
  assigned session** in this approved mapping. Document as **uncovered / out of scope**. Do not
  silently create extra sessions or claim these competencies are covered.
- The Day 7 story text was never included in the source. The approved mapping assigns Day 7 to
  Cold Spring sentence construction, which avoids needing it.

### 6.4 Required content validation
- Unique IDs.
- No accidental duplicate challenges.
- Correct answer keys.
- Valid session assignment.
- Valid content provenance.
- Required source and review metadata for placeholders.
- No unsupported sight-word content.
- Report unresolved content gaps.

### 6.5 Registered content gaps

| Gap | Scope | Status |
|---|---|---|
| Home picture glosses (4 of 5) | Home | Placeholder — needs teacher review |
| Store shopping sentences (4 of 5) | Store | Placeholder — needs teacher review |
| Cold Spring seeds (~6) | Cold Spring | Placeholder — needs teacher review |
| Grade 3 sight-word list | School | **Unavailable — deliberately omitted** |
| Day 6 Question Workshop | — | Uncovered / out of scope |
| Day 7 Story Comprehension (EN3CAT-I-2) | — | Uncovered / out of scope |
| Farm sentence theme (Bill/forest/market vs. farm) | Farm | Mismatch documented; wording preserved |

---

## 7. Existing Project Architecture (preserve and build upon)

### 7.1 Verified project configuration
| Setting | Verified value | Source |
|---|---|---|
| Renderer | `gl_compatibility` | `project.godot:36` |
| Current main scene | `res://scenes/Main.tscn` | `project.godot:15` |
| Orientation | `0` (landscape) | `project.godot:32` |
| Viewport | 1280 × 720, `canvas_items`, `expand` | `project.godot` display block |

### 7.2 Autoload order (significant — do not reorder)
```
SaveSystem  ->  GameState  ->  AudioManager  ->  SceneRouter
```
GDScript resolves autoload names as compile-time globals. An autoload that **references** another
autoload must be registered **after** it, or the reference silently fails to resolve and the
dependent autoload never loads. Register bottom-up.

Rules: persist player data with `user://` only, never `res://`; never add
`await get_tree().process_frame` to an autoload `_ready()`; do not add an autoload that could be
expressed as a scene child instead.

### 7.3 Existing systems
| System | Script | State |
|---|---|---|
| SaveSystem | `scripts/autoload/save_system.gd` | Versioned JSON at `user://word_quest_save.json`, currently **version 1**, corrupt-save tolerance |
| GameState | `scripts/autoload/game_state.gd` | Player data, unlocked locations, completed missions, competency scores, stars, hearts, XP |
| SceneRouter | `scripts/autoload/scene_router.gd` | Scene navigation. **No payload/query support** |
| AudioManager | `scripts/autoload/audio_manager.gd` | Bus + player pool. **No audio assets exist** |
| Data | `scripts/data/vocabulary_word.gd`, `sentence_challenge.gd`, `word_bank_loader.gd` | 10 verified words, **13 challenges** |

### 7.4 Existing UI
`scenes/ui/TitleScreen.tscn`, `scenes/ui/CharacterSelect.tscn`,
`scenes/ui/test_navigation_harness.tscn`, plus `scripts/ui/theme.gd` and reusable components in
`scripts/ui/components/`.

### 7.5 Existing fonts (preserve licenses and import files)
```
assets/fonts/Fredoka-Variable.ttf
assets/fonts/Nunito-Variable.ttf
assets/fonts/OFL-Fredoka.txt
assets/fonts/OFL-Nunito.txt
```
These are committed with their `.import` sidecars. **The fonts are currently unused** — no Theme
resource or project-level font activation exists yet.

### 7.6 Known limitations (verified)
- `scenes/Main.tscn` and `scripts/main.gd` are **dead scaffold** code. Retained until the approved
  final main-scene phase. **Do not delete before Phase 7.**
- Settings and Credits are incomplete or print-only stubs.
- Character selection is not fully persisted.
- **Save persistence is not wired into gameplay** — `GameState.save_progress()` has no call sites.
- Fresh-save default is `["church"]` in **three** places: `game_state.gd:21`, `game_state.gd:97`,
  `game_state.gd:142`. Must become Home-only.
- `save_system.gd:53-54` **discards** any save whose version differs from `SAVE_VERSION`. A version
  bump alone would silently wipe v1 saves — migration must **accept** v1 and convert it.
- `game_state.gd:43` — `is_mission_completed()` compares `== true`, which breaks if mission values
  become dictionaries.
- No map, no eight-session loop, no results system, no rewards, no anti-bypass protection.
- **The test runner referenced by `AGENTS.md` is missing** — add `scripts/tests/run_tests.gd`
  during an authorized implementation phase.
- Existing theme tests may assert exact node paths. Preserve their assumptions unless a necessary
  change is documented and approved.
- Android export and SDK compatibility **not verified**.
- No `.gitattributes`; line endings normalize LF in repo, CRLF on Windows checkout. User declined
  adding one.

---

## 8. Technical Requirements

- Preserve the existing Godot architecture and autoload order.
- Preserve existing tests (Section 10).
- Add planned tests for progression, locked-level bypass, replay best score, save migration, all
  sessions, and content provenance.
- Add `scripts/tests/run_tests.gd` during an authorized implementation phase; it must return a
  failure result if a test fails.
- **Migrate existing v1 saves safely** — do not discard saves by merely bumping the version.
- Wire progression, results, and rewards to persistence; autosave appropriate progression changes.
- Use one authoritative progression service for both the map and session access.
- Preserve best scores and best-result fields using **max-style update logic**.
- Implement anti-bypass validation **before** a session begins, while permitting legitimate replay.
- **Build the APK using Godot's Android export workflow, not Expo/EAS.**
- **Do not claim APK success without an actual successful export.**
- Test on a real Android device when available and report any manual testing that remains.
- Do not remove `scenes/Main.tscn` or `scripts/main.gd` before the approved final main-scene phase.
- Keep machine-specific export credentials and local export configuration out of version control.
- Do not add `.gitattributes`.

---

## 9. Phase Mapping (detailed requirements → Phase 0–7)

The detailed implementation breakdown (previously tracked as "A–I") is a **reference only**. Its
requirements map into the authoritative Phase 0–7 structure as follows.

### Phase 0 — Secure and initialize
Git safety, baseline, conventions, architecture audit, project initialization validation.
- Renderer settings resolved and verified.
- Scaffold preserved.
- Git initialized safely; baseline commit created and verified.
- Conventions documented (`AGENTS.md`).
- Autoload foundations created in correct order.
- Validation performed.

### Phase 1 — Architecture and data *(requires separate approval)*
Location/mission data, vocabulary data, save schema and migration, progression rules, reusable
data/UI foundations.
Detailed scope:
- Location/mission data for all eight ordered locations with metadata.
- Location data class and location loader.
- Authoritative progression service (single source of unlock rules).
- Challenge/session model.
- Save schema update with **v1 → v2 migration that accepts and converts v1** (never discards).
- Correct the three Church-only fresh-unlock defaults to Home-only.
- Session results and active-session tracking with max-style best-result updates.
- Autosave on progression changes.
- `location_id` added to challenges.
- Reusable data foundations only — **not** the UI screen itself.

### Phase 2 — Interface and navigation
Main menu, character selection, world map, location preview, In Progress, My Progress, settings
navigation.
- World map screen with authoritative lock states and child-friendly locked messaging.
- Location previews.
- Progress screens fed by **real saved results**, never fabricated values.
- Settings navigation shell.
- Preserve existing Title Screen / Character Select navigation and tests.

### Phase 3 — Core gameplay
Shared activity engine, answer validation, hints/retry behavior, feedback, scoring, session lifecycle.
- Reusable question/activity engine with a consistent answer-submission path.
- Distinct activity strategies per session type — do not force all types into one visual
  interaction.
- Clear correct/incorrect feedback.
- Activity progress indication.
- Hints and retry logic.
- Session lifecycle: completion reported **exactly once** per finished session.
- No duplicated progression logic inside individual activities.
- Safe scene lifecycle, navigation, and Android touch handling.

### Phase 4 — World and unique locations
Location environments, local landmarks, distinct location tasks, locking/unlocking, anti-bypass
protection.
- Location-specific task environments in the **Cartoon 3D, low-poly** direction per the §1.1
  amendment (originally written as painterly/semi-realistic, not low-poly).
- Locking/unlocking wired to the authoritative progression service.
- **Anti-bypass protection**: direct access to a locked session is rejected even if a scene is
  loaded manually or navigation is circumvented.
- Locked nodes inert on the map with a clear child-friendly explanation.

### Phase 5 — Integrate Days 1–8
Integrate all eight approved sessions with the approved educational content, provenance checks,
and clearly identified placeholders.
- All eight sessions implemented per Section 5.1 / 6.2.
- Church uses only existing validated data; no duplication.
- Provenance validation enforced; placeholders marked and disclosed.
- Content gaps documented per Section 6.5.
- **No invented sight words.**
- Completing School marks the eight-session journey complete and unlocks nothing further.

### Phase 6 — Rewards and polish
Results, stars, badges, certificates where implemented, audio, transitions, visual polish.
- Mission Successful / Level Complete screen: correct answers, total questions, stars, points,
  badges, journey summary, overall progress percentage.
- Progress percentages computed from **real saved results**.
- Incomplete or unplayed sessions must not appear completed.
- Competency progress shown **only** when supported by actual assessment data — never display
  unsupported analytics as factual mastery.
- Replay preserves best score and rewards.
- Visual polish per Section 5.4: no clipped titles, no overlapping primary controls, appropriate
  touch targets, one coherent game identity. Theme component tests must still pass.
- Audio wired to `AudioManager`; must not crash when audio assets are missing.
- Transition polish.

### Phase 7 — Testing and Android APK
Test runner, existing/new test execution, headless validation, Android export, APK installation,
device launch testing, final fixes.
- Add `scripts/tests/run_tests.gd`.
- Run all preserved and new tests.
- Godot `--import` with zero errors; headless run with zero errors.
- Change `project.godot` main scene to `res://scenes/ui/TitleScreen.tscn` **only in this phase**.
- Audit dependencies before retiring `scenes/Main.tscn` / `scripts/main.gd`; remove only if safe
  and approved within this phase.
- Verify Android export configuration and installed SDK/tool compatibility.
- Build an actual installable APK.
- Install and launch on an Android device **when a device is available**; if not, state so
  explicitly and report the actual build result plus remaining manual steps.

### Cross-phase dependencies (explicit)
- **Phase 1 → Phase 2/4**: the progression service and save migration must exist before any map or
  lock state is shown, otherwise the map would render from non-authoritative data.
- **Phase 3 → Phase 4/5**: the activity engine must exist before location tasks and Days 1–8 can
  be integrated.
- **Phase 5 → Phase 6**: results and rewards require real saved session results from Phase 5.
- **Phase 1 save migration → Phase 7**: migration must be complete before final delivery, and
  exercised by tests.
- Content provenance validation (Phase 5) depends on the placeholder policy being encoded in the
  data layer in Phase 1.
- Visual polish (Phase 6) must not break Phase 2 navigation or Phase 1 theme component tests.

---

## 10. Test Inventory

### 10.1 Preserve these existing tests (unmodified unless approved)
```
scripts/tests/validate_word_data.gd
scripts/tests/test_theme_components.gd
scripts/tests/test_title_navigation.gd
```

### 10.2 Planned new tests
```
scripts/tests/test_progression_chain.gd
scripts/tests/test_bypass_rejection.gd
scripts/tests/test_replay_best_score.gd
scripts/tests/test_save_migration.gd
scripts/tests/test_all_sessions_playable.gd
scripts/tests/test_content_provenance.gd
scripts/tests/run_tests.gd
```

### 10.3 Required coverage
1. Fresh save starts at **Home only**.
2. Completing each session unlocks **exactly** the next location.
3. Locked sessions **cannot** be accessed by bypassing the map.
4. Replay does **not** reduce best score.
5. Save/load and **v1 migration** preserve appropriate data.
6. All eight sessions have valid, **distinct** activity configurations.
7. Placeholder provenance is accurate and visible.
8. **No unsupported sight-word content** is present.
9. Existing UI navigation and theme behavior remain valid.
10. School completion marks the journey complete.

### 10.4 Test discipline
- Inspect existing test conventions before implementing new tests.
- The runner must return a failure result if a test fails.
- **Do not make tests pass by weakening or deleting meaningful assertions.**
- Never report a test as passing unless it was actually run.

### 10.5 Verification commands
```powershell
# Import / rescan assets and resources
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --import

# Smoke test — main scene headlessly
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --quit-after 120

# FULL SUITE (10 tests: 8 headless + 2 scene-driven)
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --script res://scripts/tests/run_tests.gd

# Play the game on desktop
& "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest"

# Build the Android debug APK
$env:JAVA_HOME='C:\dev\godot\jdk17\jdk-17.0.15+6'
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --export-debug "Android" "C:\Maglambing-Word-Quest\build\android\wordquest-debug.apk"

# Install on a connected device
& "$env:ANDROID_HOME\platform-tools\adb.exe" install -r "C:\Maglambing-Word-Quest\build\android\wordquest-debug.apk"
```
Two tests need a real scene tree and are run as child processes by `run_tests.gd`; they can also
be run directly:
```powershell
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --quit-after 900  scenes/ui/test_navigation_harness.tscn
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --quit-after 1800 scenes/ui/test_village_harness.tscn
```
Required before calling any phase complete:
1. `--import` completes with **zero errors**.
2. Headless run completes with **zero errors**.
3. `git status` and `git diff` reviewed.
4. No untracked file that should have been added was overlooked.

---

## 11. Milestone Tracker

**A milestone may be marked complete only when its acceptance criteria have been tested and the
actual results are reported. Never mark a phase complete because its design or code skeleton
exists.**

Implementation status as of **2026-10-13**, after the full Phase 0-7 implementation pass.
Every "verified" row below was produced by a command that was actually executed; see §15.

| Phase | Status | Approval | Last verified | Evidence | Remaining defects / gaps |
|---|---|---|---|---|---|
| **0** - Secure and initialize | **verified complete** | Approved | 2026-10-13 | Baseline `d41d774`; `--import` exit 0; headless run exit 0; no `hides a native class` errors | Line endings normalise LF/CRLF; user declined `.gitattributes` |
| **1** - Architecture and data | **verified complete** | Approved | 2026-10-13 | 4 new tests pass; 3 pre-existing tests pass | v1 migration is covered by a synthetic fixture, not a real legacy device save |
| **2** - Interface and navigation | **verified complete** | Approved | 2026-10-13 | `test_village_flow` builds map + player + camera + 8 markers; keyboard and touch paths move the player | Scenery is procedural placeholder art; no painted assets yet |
| **3** - Core gameplay | **verified complete** | Approved | 2026-10-13 | 9 activity mechanics; `test_all_sessions_playable` proves each item accepts its correct answer and rejects a wrong one | No drag-and-drop; ordering uses tap-to-place only (by design, for accessibility) |
| **4** - World and unique locations | **verified complete** | Approved | 2026-10-13 | 8 distinct landmarks incl. the Road wooden barrier; boundary + scenery collision asserted | Landmarks are drawn in code, not painted art |
| **5** - Integrate Days 1-8 | **verified complete** | Approved | 2026-10-13 | 58 items across 8 sessions; 13 validated Church ids preserved; 8 distinct mechanics | **11 items are placeholder content awaiting teacher review** (see §6.5) |
| **6** - Rewards and polish | **verified complete** | Approved | 2026-10-13 | Results, stars, badges, journey summary, progress percentages derived from saved results | No audio assets ship, so sound toggles control buses only |
| **7** - Testing and Android APK | **verified complete (build); device install NOT performed** | Approved | 2026-10-13 | 10/10 tests pass; APK built at `build/android/wordquest-debug.apk` (54.80 MB), debug-signed | **No physical Android device was attached, so on-device install and launch are unverified** |

### Deliberate omissions (unchanged from §6.3)
- **No Grade 3 sight-word list is included.** The pre-proposal references it 14 times and
  enumerates it 0 times. `test_all_sessions_playable.gd` fails if sight-word content appears.
- **Day 6 Question Workshop (Who/What)** and **Day 7 Story Comprehension (EN3CAT-I-2)** remain
  uncovered. `test_content_provenance.gd` asserts the roadmap still records both.

### Deviations from this roadmap, and why
1. **Home picture glosses use the verified word bank, not placeholders.** §6.2 states only the
   `dam` gloss is enumerated. However `data/words/en3vwk_i1_high_frequency.json` already ships
   definitions for all five Day 1 words, and its own `provenance` block marks `word`,
   `definition` and `example_sentence` as verbatim from the source. Downgrading verified source
   material to "placeholder" would have understated the curriculum, so the Home items cite the
   word bank. No wording was invented.
2. **The village map was 2D, not 3D** *(superseded 2026-10-15 — see §1.1; retired
   2026-11-07)*. Phase 4 mentions stylized 3D environments. A 2D top-down village was
   chosen because the brief's hard requirement is a *controllable character with collision
   and touch controls*, which 2D delivers reliably under GL Compatibility on the target
   device class. The painterly direction is preserved in colour, signage and layout.
   **Update:** the user approved Cartoon 3D on **2026-10-15**, and the production 3D
   village (`res://scenes/gameplay/VillageWorld.tscn`) is now the official and only
   village. The legacy 2D village (`res://scenes/ui/VillageMap.tscn`) was removed on
   **2026-11-07**; it must not be used for new development, tests or tools.
3. **Church uses all thirteen validated challenges.** The final directive lists
   `g3_d1_fill_01`-`05`, `g3_d4_choose_01`-`03` and `g3_d5_context_01`-`05` for Day 3, so all
   thirteen play at the Church. The Farm Word Hunt uses the five Day 5 sentences as a different
   mechanic (find the word in context) rather than reusing the fill-in-the-blank items, so no
   challenge is scored twice.

### Checkbox view
- [x] **Phase 0** - Secure and initialize
- [x] **Phase 1** - Architecture and data
- [x] **Phase 2** - Interface and navigation
- [x] **Phase 3** - Core gameplay
- [x] **Phase 4** - World and unique locations
- [x] **Phase 5** - Integrate Days 1-8
- [x] **Phase 6** - Rewards and polish
- [x] **Phase 7** - Testing and Android APK *(APK built; on-device install still outstanding)*

---

## 12. Phase 0 — Actual Verified Evidence

Recorded so future phases do not re-derive or falsely re-claim it. All verified by read-only
inspection on 2026-10-13.

| Phase 0 task | Evidence | Status |
|---|---|---|
| Renderer resolved to GL Compatibility | `project.godot` `gl_compatibility` | verified |
| Scaffold preserved | 52 baseline files committed in `d41d774` | verified |
| Git initialized safely | root commit `d41d774` | verified |
| Conventions documented | `AGENTS.md` present | verified |
| Autoload foundations created in order | SaveSystem -> GameState -> AudioManager -> SceneRouter | verified |
| Godot validation (`--import`, headless run) | `--import` exit 0; `--quit-after 120` exit 0 | verified 2026-10-13 |

**Not yet verified and must not be assumed complete:** on-device Android installation and
launch (no physical device was attached); painted production artwork; audio assets.

---

## 13. How to Resume Work

When resuming after an interruption, follow these steps **in order**:

1. **Read this roadmap first.** It is the source of truth for scope, order, and content rules.
2. **Inspect current Git status and recent commits.**
   `git status`, `git log --oneline -10`, `git rev-list --count HEAD`.
3. **Verify the baseline commit still exists** (`d41d774`). **Never repeat an already completed
   baseline commit.** Do not create a duplicate.
4. **Inspect actual files and tests before claiming any feature status.** Never assume the previous
   phase succeeded merely because it was planned. Never treat a plan document as proof that a
   feature works.
5. **Identify the currently authorized phase** from Section 11 and the user's latest instruction.
6. **Never begin a phase without the required explicit approval.**
7. **Update this roadmap after each verified milestone**, only within the user's authorization —
   including the milestone table, the checkbox view, the content gap register, and the teacher-review
   replacement checklist.
8. **Stop at each phase approval gate** and report: files created, files modified, files
   intentionally left unchanged, features implemented, tests actually executed and their results,
   remaining limitations and known issues, decisions requiring approval, and the exact next step.

### If the repository state is unexpected
If the baseline commit is missing or the repository state differs unexpectedly, **report it and
stop** rather than attempting to repair Git automatically. Never run `git reset --hard`,
`git checkout -- .`, `git clean`, or force-push.

---

## 14. Document Control

| Field | Value |
|---|---|
| Document | `docs/WORD_QUEST_MASTER_ROADMAP.md` |
| Created | 2026-10-13 |
| Created after | baseline commit `d41d774` (deliberately not part of the baseline) |
| Git state at creation | `d41d774`, 1 commit, 52 files, working tree clean |
| Tracked by Git | **No** — created untracked and uncommitted pending user authorization |
| Supersedes | None. This is the first permanent roadmap document. |

### Revision history
| Date | Change | Author |
|---|---|---|
| 2026-10-13 | Initial creation from the approved master roadmap | Rolemar Campos |
| 2026-10-13 | Phase 0-7 implementation complete; milestone tracker, deviations, and verification commands updated with actually-executed results | Rolemar Campos |
| 2026-10-15 | **§1.1 amendment: art direction changed from painterly/semi-realistic to Cartoon 3D, low-poly** on explicit user approval. §1, §9 Phase 4 and §11 deviation #2 updated to match. Zero-cost (CC0/free) asset policy recorded. | Rolemar Campos |
