# WORD QUEST Development Protocol

How Superpowers, Ponytail and Graphify cooperate on this project. This
document routes the toolchains; it does not replace `AGENTS.md`,
`docs/WORD_QUEST_AI_TEAM_RULES.md`, or the `wq-*` skills.

- Project rules and conventions: `AGENTS.md`
- Standing team rules and precedence: `docs/WORD_QUEST_AI_TEAM_RULES.md`
- Project facts and architecture: `.opencode/skills/wq-project-core/`
- QA commands and baseline: `.opencode/skills/wq-qa-regression/`
- Skill and agent catalogue: `WORD_QUEST_AI_SKILLS_GUIDE.md`

---

## 1. Purpose and scope

Three toolchains are installed:

- **Superpowers** (global): the development process.
- **Ponytail 5.4.0** (project-scoped): implementation simplicity and
  complexity review.
- **Graphify** (existing installation): codebase relationship evidence.

They overlap, so this protocol decides which one governs when they disagree.
It applies to every Word Quest task that involves more than one toolchain, and
to every task that changes code, scenes, assets, data, tests, UI or docs.

## 2. Tool responsibility matrix

| Tool | Owns | Must never do | Evidence it must leave |
|---|---|---|---|
| **Superpowers** | Process: brainstorming, design/spec, plans and acceptance criteria, TDD, systematic debugging, correctness review, verification before completion, subagent workflows | Override preservation rules or the Grade 3 / mobile UI standards; spawn overlapping writers | Design/plan, RED→GREEN output, review findings, verification commands and output |
| **Ponytail** | Implementation shape: smallest complete solution, reuse before new code, no speculative abstraction, complexity and debt audit, over-engineering review | Override TDD where it applies; remove required behaviour, validation, security, accessibility or tests; minimize release/verification procedure; act as a second requirements authority | Ladder decision (what was skipped and why), `shortcut:` markers, review/audit findings |
| **Graphify** | Relationship evidence: existing implementations, callers, dependencies, scene/script/data/test connections, architecture tracing | Decide policy or requirements; replace reading the code; run on trivial isolated changes; be edited by hand | Scoped `query`/`path`/`explain` output referenced in the task notes; `graphify update .` after code changes |

The `wq-*` skills specialize all three tools for this codebase and remain the
project-specific authority.

## 3. Conflict-resolution hierarchy

Highest authority first:

1. **User instructions and project preservation rules** (`AGENTS.md`,
   `docs/WORD_QUEST_AI_TEAM_RULES.md`, `wq-*` skills, save/security
   invariants).
2. **Superpowers process** for how the work is done.
3. **Ponytail** for implementation simplicity inside the approved scope.
4. **Graphify** as retrieval evidence that informs 1-3.

If a tie remains, stop and ask the user. Never silently pick a side.

| Area | Rule |
|---|---|
| **TDD** | Superpowers TDD governs every task classified T1 (non-trivial logic). Ponytail may not remove or defer those tests. Set Ponytail to `off`/`lite` while writing the failing test. Ponytail may trim tests only for T0/T2/T4 work, and the QA owner must agree. |
| **Planning** | New features and architecture decisions require brainstorming and a written plan with acceptance criteria. Ponytail may argue for a smaller design inside that process; it cannot skip the design or the plan. |
| **Simplicity** | Ponytail wins on implementation choices inside approved requirements: reuse, stdlib, fewer files, deletion over addition. It loses against required behaviour, acceptance criteria, validation, accessibility, tests and project conventions. |
| **Debugging** | `systematic-debugging` owns the process (root cause before fixes). Ponytail's "grep every caller, fix once at the root" is a supporting heuristic. |
| **Verification** | `verification-before-completion` owns it. Every workflow ends with fresh commands and output. Ponytail may add findings but cannot waive evidence. |
| **Code review** | Two passes, in order: (a) correctness/security/regression review (Superpowers); (b) complexity/over-engineering review (`ponytail-review`). Correctness blocks; complexity is advisory unless it creates real risk. Never merge them into one verdict. |
| **Subagents** | `wq-director` owns assignment. Specialists stay read-only. Never two writers on one file. Superpowers subagent workflows are used only for genuinely independent tasks. Ponytail does not spawn agents; Graphify does not edit. |

## 4. Task classification

Classify before choosing skills or a Ponytail mode. **When in doubt, classify
as T1.** Only the user or the QA owner may downgrade a class; Ponytail cannot
reclassify work to avoid a test.

| Class | Meaning | Examples | TDD required? | Default Ponytail mode |
|---|---|---|---|---|
| **T0 trivial** | No behaviour change | typo, comment, formatting, label wording, constant with no branch | No; one targeted check | `full` |
| **T1 non-trivial logic** | Behaviour, branch/loop/parser, save/progression, scoring, routing, security, migration | new activity rule, unlock logic, save schema, data loader | **Yes, Superpowers TDD** | `off`/`lite` during RED, `full` for GREEN |
| **T2 visual/UX** | Appearance only, no logic change | anchors, colours, text size, layout, 3D presentation | Not applicable; screenshot + measurement | `full` |
| **T3 performance** | Measured optimization | draw calls, shader cost, memory, loading | Measurement first; regression check | `lite` while measuring, `full` for the fix |
| **T4 docs/config** | No runtime behaviour | Markdown, JSON config validated by its parser | No | `full` |
| **T5 release/acceptance** | Build and ship | APK, full-suite acceptance | Full verification | `off` |

## 5. Standard workflows

Every workflow uses the evidence templates in section 6. Commands come from
`wq-qa-regression`; do not invent them here.

### 5.1 New gameplay activity

- **Required skills:** `brainstorming`, `writing-plans`, `wq-project-core`,
  `wq-game-mechanics`, `wq-educational-design`, `wq-ui-ux`, `wq-qa-regression`,
  `test-driven-development`.
- **Ponytail mode:** `off` during brainstorming/design, `full` during
  implementation, `ultra` for the final simplification pass after tests pass.
- **Graphify:** yes at the start (similar activities, routing, data loader,
  scene structure) and before review (callers).
- **Required tests:** data validation; a new targeted test or harness
  registered in `run_tests.gd`; full save-isolated suite;
  progression/replay/idempotent-completion checks; UI screenshots at 1280x720
  and expanded aspects; touch-target and text-size measurements.
- **Acceptance criteria:** LEARN → EXPLORE → SIMULATE → PLAY flow, Grade 3
  wording, progression preserved, no sibling activity changed.
- **Completion evidence:** commands, PASS/FAIL/NOT RUN table, baseline delta,
  screenshots, `git diff` scope.

### 5.2 Existing activity modification

- **Required skills:** `wq-project-core`, `wq-mechanics`, the relevant
  specialist (`wq-ui-ux`/`wq-audio`/`wq-3d-environment`), `wq-qa-regression`,
  `test-driven-development` for logic.
- **Ponytail mode:** `lite` during planning, `full` during implementation.
- **Graphify:** yes, to trace scene → script → data → test dependencies.
- **Required tests:** affected harness plus full suite; before/after
  screenshots if UI; save semantics unchanged.
- **Acceptance criteria:** only the requested behaviour changes; siblings,
  scoring, unlocks and save format are untouched.
- **Completion evidence:** before/after results, regression delta, explicit
  "not changed" list.

### 5.3 Bug fixing

- **Required skills:** `systematic-debugging`, `test-driven-development`,
  `wq-qa-regression`, `wq-project-core`.
- **Ponytail mode:** `full`.
- **Graphify:** yes when the caller chain spans files; skip for an isolated
  one-file bug with a clear reproduction.
- **Required tests:** failing reproduction first (or screenshot reproduction
  for visual bugs), then passing; full suite; no weakened assertions.
- **Acceptance criteria:** root cause identified, reproduction now passes, no
  new failures.
- **Completion evidence:** RED→GREEN output, baseline delta.

### 5.4 Visual and UX correction

- **Required skills:** `wq-ui-ux`, `wq-mobile-ui-ux`, `wq-project-core`,
  `godot-mobile`, `wq-qa-regression`, `verification-before-completion`.
- **Ponytail mode:** `full`; never cut accessibility, readability or required
  UI.
- **Graphify:** only if the scene/script/theme relationship spans more than
  one file.
- **Required tests:** layout harness at 1280x720 plus 16:9-20:9; real
  screenshots; measured touch targets (≥88 px, primary 96-120 px), text sizes
  (headings 48+, body 24+, never below 20), no overlap, NEXT visible without
  scrolling, BACK upper-left, speaker buttons audio-only.
- **Acceptance criteria:** `AGENTS.md` §6/§7 and the reference design language
  hold.
- **Completion evidence:** before/after screenshots at multiple aspects,
  measurements, full-suite result if code changed.

### 5.5 Performance optimization

- **Required skills:** `performance-optimization`, `wq-mobile-performance`,
  `godot-mobile`, `wq-qa-regression`.
- **Ponytail mode:** `lite` while measuring (no pre-optimizing), `full` for the
  measured fix.
- **Graphify:** optional, only to locate connected systems; the Godot profiler
  is the evidence source.
- **Required tests:** baseline metrics → fix → re-measure; full suite; device
  run if available.
- **Acceptance criteria:** measurable improvement or no regression inside
  60 FPS ≈ 16.7 ms / 30 FPS ≈ 33.3 ms with 20-30% headroom; Grade 3
  readability and touch targets untouched.
- **Completion evidence:** before/after numbers, hardware named, Android
  marked UNVERIFIED if no device.

### 5.6 Test development

- **Required skills:** `test-driven-development`, `wq-qa-regression`,
  `wq-project-core`.
- **Ponytail mode:** `off` while authoring tests; `lite` for test refactoring.
- **Graphify:** yes, to find existing harness and registration patterns.
- **Required tests:** the new test must fail first for the right reason, then
  pass; full suite.
- **Acceptance criteria:** no assertion weakened, isolation respected,
  registered if part of the suite.
- **Completion evidence:** RED/GREEN output plus suite delta.

### 5.7 Code review

- **Required skills:** `requesting-code-review` / `receiving-code-review`,
  `ponytail-review`, `wq-project-core`; `wq-qa` if tests must be rerun.
- **Ponytail mode:** `full` for the complexity pass; `off` during the
  correctness pass to avoid scope mixing.
- **Graphify:** yes, to inspect callers outside the diff.
- **Required tests:** review existing evidence; rerun only if it is missing or
  suspect.
- **Acceptance criteria:** correctness findings separated from complexity
  findings; every finding has location, impact and fix; no self-certification.
- **Completion evidence:** review report, diff scope, referenced test output.

### 5.8 APK release and acceptance

- **Required skills:** `wq-qa-regression`, `wq-mobile-performance`,
  `godot-mobile`, `verification-before-completion`,
  `finishing-a-development-branch`.
- **Ponytail mode:** `off`; release steps are never minimized.
- **Graphify:** no, unless tracing export/resource dependencies.
- **Required tests:** `--import` zero errors; main-scene smoke zero errors;
  full suite against the baseline; `git status`/`git diff`; build with the
  existing `export_presets.cfg`; install/run on a device if available.
- **Acceptance criteria:** build succeeds, OpenCode/Godot versions unchanged,
  production save untouched, honest device-verification statement.
- **Completion evidence:** commands, exit codes, APK path/hash, device results
  or NOT VERIFIED.

## 6. Evidence templates

Use the shortest template that proves the claim. Never report a check as
passing unless it was actually executed.

**PASS / FAIL / NOT RUN table**

```markdown
| Check | Result | Evidence |
|---|---|---|
| <what> | PASS / FAIL / NOT RUN | <command and key output, or reason for NOT RUN> |
```

**Test evidence**

```text
Command:
Exit code:
Summary line:
Baseline delta (new failures / higher assertion counts):
Kept run directory (failed runs):
```

**Visual evidence**

```text
Viewport(s):
Screenshot paths:
Touch targets (measured):
Text sizes (measured):
Overlap / NEXT visible / BACK position:
Speaker button audio-only:
```

**Performance evidence**

```text
Hardware:
Before (frame time, draw calls, memory):
After (frame time, draw calls, memory):
Budget and headroom:
Android device verified: YES / NO (UNVERIFIED)
```

**Release evidence**

```text
Godot version:
Import:
Smoke:
Suite and baseline delta:
git status / git diff:
APK path and hash:
Device result:
```

## 7. Operational warnings

- **Ponytail mode state is global.** `/ponytail <level>` writes one shared flag
  file (`%USERPROFILE%\.config\opencode\.ponytail-active` on Windows), so a
  mode change made in Word Quest affects every project that uses Ponytail.
  Set it deliberately and reset it when you leave the task. In a QA-only task,
  do not switch modes at all: that is a file write.
- **`ponytail-task-to-pr` is restricted.** It creates worktrees and branches,
  pushes, and posts GitHub comments. Run it only when the user explicitly
  invokes it by name; never as part of another workflow or on your own.
- **Android performance is UNVERIFIED without a device.** There is no Helio
  A22-class device profile in this repository. Treat A22-class hardware as a
  low-end target, keep measurements honest, and label desktop numbers as
  desktop-only.
- **The suite has a documented red baseline.** A full run is not expected to be
  green. Use `wq-qa-regression` §3, compare labels and assertion counts, and
  never weaken assertions to manufacture a pass.
- **Save isolation is a precondition.** Every automated Godot run that touches
  saves needs `-- --test-save-suite=...` or `-- --test-save-dir=...`. No
  argument means the runner refuses to run.
- **Preserve the dirty tree.** Pre-existing modifications and untracked files
  are the user's work.

## 8. Ownership and subagents

- `wq-director` is the only coordinator.
- Specialist `wq-*` agents are read-only advisors.
- Implementation is done by `build` with an explicit file list.
- One writable owner per file; parallel writers are forbidden.
- Superpowers subagent workflows (`subagent-driven-development`,
  `dispatching-parallel-agents`) require genuinely independent tasks.
- Specialists must never touch `.opencode/`, `AGENTS.md`, `project.godot`,
  `graphify-out/` or another agent's files.

## 9. Maintenance

- Keep `docs/WORD_QUEST_AI_TEAM_RULES.md` §7 as the short always-loaded
  summary; put detail here, not there.
- Do not duplicate `AGENTS.md` or `wq-*` skill content. Reference them.
- Update this document when a toolchain's responsibilities or versions change
  (for example a Ponytail upgrade), and keep the precedence in sync with the
  team rules.
- `WORD_QUEST_AI_SKILLS_GUIDE.md` is a catalogue, not a protocol; update it
  only when skills or agents are added or removed.
