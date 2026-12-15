# Word Quest AI Skills Guide

**Project:** WORD QUEST: SECRET SENTENCE MISSION (Godot 4.7.2, GDScript, GL Compatibility)
**OpenCode:** v2.4.4
**Installed:** 2026-12-11
**Scope:** project-level skills and agents in `.opencode/`; no global configuration was changed.

This guide documents the verified installation, how OpenCode discovers and invokes each item,
and how to run the collaborative team. It complements (never replaces) `AGENTS.md` and
`docs/WORD_QUEST_AI_TEAM_RULES.md`.

---

## 1. Installation locations

| Item | Location | Notes |
|---|---|---|
| Project skills | `.opencode/skills/<skill-id>/SKILL.md` | Officially supported in OpenCode v2; IDs are **path-derived**, not from frontmatter `name`. |
| Skill support files | `.opencode/skills/<id>/references/`, `LOCAL_NOTES.md` | Read on demand; not auto-loaded into context. |
| Third-party licences | `.opencode/skills/licenses/` | Required by MIT / Apache-2.0 attribution terms. |
| Project agents | `.opencode/agents/<id>.md` | V2 Markdown format: `description`, `mode`, `permissions`; body = system prompt. |
| Project instructions | `docs/WORD_QUEST_AI_TEAM_RULES.md` | Registered via `instructions` in `.opencode/opencode.json`. |
| Project config | `.opencode/opencode.json` | Only `instructions` was added; existing `plugin` + `mcp` preserved verbatim. |
| This guide | `WORD_QUEST_AI_SKILLS_GUIDE.md` | You are reading it. |

No file under `assets/`, `scenes/`, `scripts/`, `data/`, `project.godot` or `AGENTS.md` was
changed by this installation.

---

## 2. Installed skills (20)

### 2.1 Custom Word Quest skills (10) — created because no verified open-source skill covers them

| ID | Purpose |
|---|---|
| `wq-project-core` | Load first for any task: exact autoload names, layer boundaries, eight locations, Road EXPLORE file map, GL Compatibility rule, preservation gates. |
| `wq-game-director` | Task intake, role assignment, conflict prevention, integration and honest reporting. |
| `wq-mobile-ui-ux` | Grade 3 landscape layout, touch targets, NEXT/BACK, overlap, continuous blanks, speaker-button safety, screenshot evidence. |
| `wq-3d-environment` | VillageWorld, location builders, lighting/materials/scale, GL Compatibility safety, screenshot review. |
| `wq-game-mechanics` | LEARN/EXPLORE/SIMULATE/PLAY rules, feedback, correct/incorrect handling, replay, progression preservation. |
| `wq-character-animation` | Player rigs, bone mapping, authored clips, walk-cycle and animation regression gates. |
| `wq-educational-design` | High-frequency words in meaningful sentences, child-friendly instructions, Matatag context, Grade 3 difficulty. |
| `wq-audio` | Voice/TTS/SFX consistency, established voices, six-voice SFX pool, speaker-button audio-only rule. |
| `wq-mobile-performance` | Frame/memory budgets, batching, loading, shader pre-warming, honest desktop-vs-device reporting. |
| `wq-qa-regression` | Exact headless commands, save isolation, red baseline, regression checklist, PASS/FAIL/NOT RUN reporting. |

### 2.2 Open-source skills installed (10) — prose only, with attribution

| ID | Source repo | License | Pinned commit | What it adds |
|---|---|---|---|---|
| `godot-3d-gameplay` | `pbzona/godot-skills` | MIT | `0ad8f3c58d54580a57a1a6de3cd345a1d9376e3d` | CharacterBody3D, cameras, environment/lighting, physics testing. |
| `godot-mobile` | `pbzona/godot-skills` | MIT | same | Viewport/safe area/touch, lifecycle, device profiling, export. |
| `godot-animation` | `gamedev-skills/awesome-gamedev-agent-skills` | Apache-2.0 | `38c4a0267b7fc7e454a53186992ba30d209f04ac` | AnimationPlayer/AnimationTree/Tween APIs, headless state checks (Godot 4.7). |
| `godot-audio` | same | Apache-2.0 | same | Bus layout, AudioServer, polyphony, loop imports (Godot 4.7). |
| `godot-3d-essentials` | same | Apache-2.0 | same | Camera/lights/Environment/StandardMaterial3D; explicitly GL Compatibility-aware. |
| `level-design` | same | Apache-2.0 | same | Measure real controller, blockout, reachability/soft-lock and pacing checks. |
| `performance-optimization` | same | Apache-2.0 | same | Measure → bottleneck → fix → re-measure; frame budgets and CI gating. |
| `audio-design` | same | Apache-2.0 | same | Bus groups, dB sliders, LUFS targets, ducking, SFX variation. |
| `rigging-skinning-pipeline` | `MRCalderon3D/everything-game-dev-code` | MIT | `a483ba7850f0081f0d47247e3bf67f4a3d4709c8` | Skeleton/skinning/attachment conventions, bone and influence budgets. |
| `3d-animation-pipeline` | same | MIT | same | Clip naming, root-motion policy, loop/blend/retarget validation. |

Each installed upstream directory contains a `LOCAL_NOTES.md` stating Word Quest overrides and
which upstream helper scripts were **not** copied. Licence texts are in
`.opencode/skills/licenses/` (MIT for `pbzona` and `MRCalderon3D`; Apache-2.0 + NOTICE for
`gamedev-skills`). Upstream SKILL.md bodies were copied verbatim; no upstream script, hook or
installer was copied or executed.

---

## 3. Agent responsibilities (10)

| Agent ID | Mode | Responsibility | Can edit? |
|---|---|---|---|
| `wq-director` | `all` | Interpret tasks, assign specialists, prevent conflicts, integrate reviewed results. | Yes (primary use); delegates implementation to `build`. |
| `wq-godot-architect` | `subagent` | System names, layers, routing, autoload order, GL Compatibility/API checks. | No |
| `wq-ui-ux` | `subagent` | Child-friendly landscape layout and screenshot-based review. | No |
| `wq-3d-environment` | `subagent` | Village/location visuals, lighting, scale, props. | No |
| `wq-mechanics` | `subagent` | Activity rules, feedback, difficulty, replay, progression. | No |
| `wq-character-animation` | `subagent` | Rigs, bone mapping, clips, animation regressions. | No |
| `wq-educational-design` | `subagent` | Grade 3 learning flow and wording. | No |
| `wq-audio` | `subagent` | Voice/TTS/SFX consistency and speaker-button safety. | No |
| `wq-mobile-performance` | `subagent` | Frame/memory budgets and GL Compatibility performance. | No |
| `wq-qa` | `subagent` | Test plans, save-isolated runs, regression triage, honest reporting. | No (shell allowed for tests) |

Specialists are deliberately read-only: they analyse and define acceptance criteria; the
director reviews their findings and delegates the actual edit to `build` with an explicit file
list. This prevents conflicting modifications to working gameplay.

---

## 4. How OpenCode discovers and invokes skills

- On startup (or `opencode reload`), OpenCode searches `.opencode/skills` from the current
  directory upward, plus global `~/.config/opencode/skills` and compatibility directories.
- A directory containing a file named exactly `SKILL.md` is one skill; its **directory name** is
  the ID (`wq-audio`, `godot-mobile`, …). Frontmatter `name` is only a display label.
- Skills with a `description` are advertised to the model at each step by ID, name and
  description only. The body is loaded on demand via the `skill` tool:
  `{"id": "wq-qa-regression"}`.
- You can force-load a skill by mentioning `@skill-id` in your prompt (for example
  `@wq-project-core`).
- `LOCAL_NOTES.md` and `references/*.md` are **not** auto-loaded; the skill tells the agent
  when to read them.
- Permissions can hide a skill: `{"action": "skill", "resource": "...", "effect": "deny"}`.

Verification: new skills appeared in the live skills list immediately after each file was
written, without a restart; `opencode reload` was also run successfully.

---

## 5. How to use the specialized agents

**Interactive TUI:** use `/agents` (or `Ctrl+X`, `A`) to select `wq-director` as the primary
agent for a session, then give it the task in plain language. Ask for collaborative work
explicitly, for example:

> Use the Word Quest director workflow: improve the mobile landscape UI of the Road EXPLORE
> activity while preserving its 3D Road background and gameplay. Analysis first, no edits yet.

The director will launch the appropriate specialist subagents with the `subagent` tool.

**Non-interactive:** `opencode run --agent wq-director "..."`.

**Direct specialist request:** "Use the `wq-ui-ux` subagent to review the Road EXPLORE layout."
OpenCode chooses subagents by their `description`, so each description was written to be specific.

**Launching rules:** subagents always run in the background; the parent receives a report when
each goes idle. Default `experimental.subagent_depth` is 1, so a subagent cannot launch its own
subagents — the director must be the primary agent when real delegation is needed.

**Verification:** `opencode debug agents` lists built-ins plus all ten `wq-*` agents (confirmed
after installation). The experimental `/api/agent` and `/api/skill` endpoints returned empty
on this v2.4.4 install, so do not rely on them.

---

## 6. Requesting collaborative multi-agent development

A good request names the goal, the preservation constraints and the desired roles:

1. "Plan only first" — director interprets, specialists review, no files changed.
2. "Implement after review" — director produces an exact file list, then `build` edits only
   those files.
3. "Verify" — `wq-qa` runs save-isolated tests and reports PASS / FAIL / NOT RUN.

Every task must end with `git status`/`git diff` review, the relevant save-isolated tests, and
an explicit statement of what was **not** changed. See `wq-game-director` and
`docs/WORD_QUEST_AI_TEAM_RULES.md` §6.

---

## 7. Adding new skills in the future

1. Verify the source: repo exists, licence permits copying, inspect actual `SKILL.md` and
   scripts (never trust the README alone). Pin the commit SHA.
2. Prefer an existing skill; create a custom one only when a capability is genuinely missing.
   Use a unique lowercase kebab-case ID to avoid collisions (`wq-*` for Word Quest-specific).
3. Create `.opencode/skills/<id>/SKILL.md` with frontmatter `name` + `description`. Add a
   `LOCAL_NOTES.md` describing Word Quest overrides. Copy no executable scripts without review.
4. For Apache-2.0 material include `LICENSE` + `NOTICE` in `.opencode/skills/licenses/`; for
   MIT retain the copyright and permission notice; mark any modified file as changed.
5. Run `opencode reload`, confirm the skill appears in the live list, and check for duplicate
   IDs (later sources override earlier ones).
6. For a new agent, add `.opencode/agents/<id>.md` with `description`, `mode`, and `permissions`.
   Do not use deprecated V1 fields (`tools`, `prompt`, `temperature`, `permission`, `maxSteps`).
7. Update this guide and `docs/WORD_QUEST_AI_TEAM_RULES.md` if the workflow changes.

---

## 8. Candidates rejected (with reason)

| Repository | Decision | Reason |
|---|---|---|
| `hbilal9/godot-ai-skills` | **Rejected for installation** | Targets Godot 4.6.x; skills instruct the agent to source shell profiles via a credential probe; paid Tripo/Gemini/ElevenLabs API scripts; `install.sh` uses `rm -rf`. No scripts were run. |
| `thedivergentai/Game-Dev-Agentic-Skills` | **Rejected (licensing)** | LGPL-3.0 weak copyleft; several skills declare mandatory helper scripts and rules that conflict with fixed progression. |
| `jame581/GodotPrompter` | **Rejected** | Plugin with SessionStart context injection; `godot-testing` mandates GUT/gdUnit4, which `AGENTS.md` §9 says requires explicit approval; context bloat. |
| `mulosbron/gamification-skills` | **Rejected (licensing)** | No LICENSE file (`license: null`); content is a good educational match but cannot legally be copied. |
| `plugin87/ux-ui-agent-skills` | **Rejected** | Hooks run gates on every Write/Edit; web/WCAG numbers (24x24 targets, 18px text) conflict with Grade 3 rules. |
| `erkamyaman/unslop-anything` | **Rejected** | Installer performs recursive deletes and optional edit-hooks; not Godot-aware; duplicates `ui-craft` pass 1. |
| `twglhk/gamedev-agent-skills` | **Not installed (reference only)** | MIT and agent-compatible, but skills assume paid APIs/Blender/Forward+ and install CLIs; `render.py` uses `shutil.rmtree(out)`. Its teaching/design ideas are represented in custom skills. |
| `rondorkerin/gamestack` | **Not installed** | MIT and useful ideas (onboarding-and-teaching), but plugin plumbing uses Claude-only `!cat` expansion and `claude -p` loops. |
| `Owl-Listener/inclusive-design-skills`, `Community-Access/accessibility-agents` | **Not installed** | Generic web/HTML accessibility; browser/MCP gate infrastructure; Grade 3 game rules are project-specific. |

---

## 9. Known limitations and compatibility notes

- **Verified working:** `opencode --version` → v2.4.4; `opencode debug agents` lists all ten
  `wq-*` agents; `opencode reload` succeeds; skills appear live on creation; project
  `.opencode/opencode.json` merges with global config without conflicts.
- **Experimental API unreliable:** `/api/skill` and `/api/agent` returned empty arrays on this
  install despite skills/agents existing. Use `opencode debug agents` and an in-session
  `@skill-id` / `skill` tool test instead.
- **Pre-existing config issue (not fixed):** the project graphify plugin fails to load under
  V2 (`PluginModule.LoadError ... must export a default definition with an id and an effect or
  setup function`). It was left untouched because changing plugins is outside this task.
  MCP `beckett` at `127.0.0.1:8770` was also not running at audit time.
- **Android unverified:** all PHASE3 performance figures are desktop GL Compatibility; no
  physical device validation was performed. Do not report them as device results.
- **No unit-test framework:** GUT/gdUnit4 are not installed and require explicit approval.
- **Upstream helpers omitted:** referenced `assets/*.gd` checkers and sibling skills from
  upstream repos were intentionally not copied, so those exact commands in upstream SKILL.md
  will not work here; use Word Quest's own tests and tools instead (see each `LOCAL_NOTES.md`).
- **Research limits:** web search returned HTTP 402 during research; GitHub REST/raw file reads
  were used instead. Some larger catalogues had only sampled skills verified; only fully
  verified items were installed.
- **Dirty working tree:** the project had 76 modified tracked files and 264 untracked entries
  before this installation. Those are user work and were not touched.
- **Skill bodies are instructions, not guarantees:** they describe expected behaviour; always
  verify actual gameplay, screenshots and test output before declaring success.

---

## 10. Concise installation report

| Phase | Result |
|---|---|
| Project/OpenCode inspection | COMPLETE — v2.4.4, existing config and dirty tree catalogued. |
| Parallel research (7 subagents) | COMPLETE — 4 named repos + 8 additional; source files, licences, commits and scripts inspected. |
| Compatibility audit | COMPLETE — official V2 docs; skill/agent formats verified; API caveat recorded. |
| Security/licensing audit | COMPLETE — no unsafe instructions in installed material; no upstream script executed. |
| Skills installed | **20** (10 custom + 10 open-source, all pinned/attributed). |
| Agents installed | **10** (`wq-director` + 9 specialists). |
| Config/instructions | 1 surgical addition to `.opencode/opencode.json`; new instruction doc registered. |
| Discovery verified | PASS — `opencode debug agents`, live skill list, `opencode reload`. |
| Gameplay/progression files changed | **NONE** beyond `.opencode/`, `docs/WORD_QUEST_AI_TEAM_RULES.md`, this guide. |
| Controlled multi-agent test | PASS — 4 specialist agents, analysis only, zero Road files changed. |

---

## 11. Controlled multi-agent test (Phase 5)

**Task:** "Improve the mobile landscape UI of the Road EXPLORE activity while preserving its
existing 3D Road background and gameplay."
**Mode:** analysis only — no Road activity file was modified, and no Godot suite was run.

| Participant | Result | What it demonstrated |
|---|---|---|
| `wq-director` | PASS | Restated goal/scope/assumptions, produced the 14-file map, assigned three narrow read-only roles (+ conditional `wq-audio`), set conflict rules, froze 3D background/gameplay/progression/audio, and defined save-isolated verification commands. |
| `wq-ui-ux` | PASS | Loaded the skills, inspected **actual 1280x720 screenshots**, reported measured findings (F1–F11), separated UI-only scope from preserved 3D background, and defined a screenshot-based acceptance checklist. |
| `wq-godot-architect` | PASS | Traced the end-to-end architecture, confirmed the bare-`Control`/`_rebuild()`/`_clear()` implementation model, exact autoload names, hosting in `ActivityOverlay3D`, GL Compatibility constraints, and reuse targets. |
| `wq-qa` | PASS | Defined visual + functional acceptance tests with the exact save-isolated harness command (4800 frames), regression checks against the red baseline, device limitations, and an honest PASS/FAIL/NOT RUN template. All gates marked NOT RUN by design. |

**Verified findings folded into the skills:** the real screenshot passes (no overlap, NEXT visible,
feedback-stable stage, continuous sentence line) and the four blockers — 28 px page margin vs the
5% safe inset, no upper-left BACK, 88 px touch floor scaling down at narrow landscape, and the
legacy 44 px test assertion — plus the absence of expanded-aspect Road EXPLORE captures. These
are recorded in `wq-mobile-ui-ux` and `wq-qa-regression`.

**Conclusion:** the director interpreted the task correctly; the UI/UX specialist identified
layout requirements from real screenshots; the Godot specialist understood the architecture;
and the QA specialist defined visual and functional acceptance criteria. The collaboration
workflow works. **No implementation was authorized or performed.**
