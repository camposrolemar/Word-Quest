---
name: Word Quest Visual QA
description: "Score Word Quest screens against a numeric visual-QA rubric: ten ordered passes (AI-tell gate, usability, readability/contrast, hierarchy, feedback timing, state-matrix completeness, consistency, fit) adapted to 1280x720 landscape GL Compatibility, Grade 3 readability floors, 88px touch targets, and evidence rules where anything without a capture is unverified, never a pass. Use when reviewing a screen, HUD, activity overlay, or screenshot for clutter, unreadability, generic look, or half-finished states. Extends wq-mobile-ui-ux and wq-qa-regression; never replaces them."
license: MIT
---

# Word Quest Visual QA

Read `AGENTS.md` §6–§7, `docs/WORD_QUEST_AI_TEAM_RULES.md` §2–§3, `wq-project-core`,
`wq-mobile-ui-ux` and `wq-qa-regression` first. This skill supplies the **scored
rubric and evidence discipline**; layout rules stay owned by `wq-mobile-ui-ux` and
test execution by `wq-qa-regression` (save-isolated, honest PASS/FAIL/NOT RUN).
The bar: **the learner reads the state, knows what to do, sees that it worked, and
it looks like nothing but this game.**

## Evidence rules (non-negotiable)

- Anything without evidence is `unverified`, never a pass. One line of evidence per
  verdict: where, what, method, conditions, result, evidence path.
- Review the **real build/scene capture**, not a mock or a scaled-down screenshot.
  Look at captures at 100% zoom; a thumbnail pass proves nothing.
- Same conditions as the approved reference (`wordquest.docx` layouts, §7): same
  camera/scene/seed/speed, reference beside the capture.
- Agent observation is never a human playtest. `human` checks mean a real Grade 3
  learner with the screen in hand; label agent runs as such.
- Criteria are **mandatory** (fail the screen) or **diagnostic** (measured and
  reported). If a fix touches an approved value (size, colour, timing), show the
  human — never change it silently to meet a criterion.

## Project numbers (these override the upstream 1080p defaults)

- Capture sizes: **1280×720 base plus one expanded aspect** (16:9 → 20:9). Never
  1920×1080-only evidence for a 720p-base game.
- Text: headings 48px+, body 24px+, **never below 20px**. Contrast: **4.5:1** body
  text, **3:1** large text/icons — measured (WCAG relative luminance between the
  glyph colour and its actual background pixels), not eyeballed. Colour-vision
  safety: meaning must never ride on colour alone (correct ≠ green-only).
- Touch: primary actions 96–120px, nothing interactive below **88×88px**, ≥16px
  between targets, nothing critical in the outer 5% safe margin. **NEXT fully
  visible without scrolling**; BACK consistent upper-left.
- Timing (diagnostic): input response within 0.1s; blocking transitions within
  1s. Calm Grade 3 pacing may justify slower — that is a human's call, recorded.
- Speaker/VOICE buttons: **play audio only** — never auto-fill, reveal, advance,
  or mutate progression (mandatory fail if violated).

## The ten passes (run in order; a pass-1 fail stops the review)

0. **Evidence setup** — real captures per screen/state at both aspects, reference
   image beside each, motion timing by frame-stepped capture where claimed.
1. **Gate: AI tells** — stock gradients, blur/translucent panels hiding unreadable
   text, default fades, mismatched icon styles, ornament competing with words or
   numbers, anything that could belong to any game. Any hit = fail, fix, re-run.
2. **Usability** — can a first-time Grade 3 player do each job this screen exists
   for, without reading instructions twice? Instructions never overlap choices;
   every drag has a tap-to-place equivalent.
3. **Readability** — text size/contrast at real display size over the actual 3D
   background (2D overlay legibility is the project's core promise), backing
   plates where the background is busy, sentence blanks clean and continuous.
4. **Hierarchy** — one primary action per screen; reading order = deciding order;
   only what the job needs is on screen.
5. **Feedback & timing** — every press responds visibly; correct **and** incorrect
   answers get explicit feedback that never moves the stage or covers controls;
   input never swallowed; rapid re-presses never stack narration.
6. **Completeness (state matrix)** — every state of every part (idle, pressed,
   disabled, correct, incorrect, locked, complete) has a capture or `N/A: why`.
7. **Consistency** — one mark, one meaning; `UIKit`/`UITheme`/`WordQuestTheme`
   kit parts only; screen text from `data/*.json`, never baked into `.tscn`.
8. **Fit** — wooden signposts, parchment panels, foliage sprigs, chunky outlined
   buttons, gold stars, padlocks (AGENTS.md §7); transplant test: would this
   screen look wrong in any other game? Taste calls go to the human.
9. **Verdict & record** — per screen: `needs new work` / `not enough evidence` /
   `meets the bar` / `human's call`, with the evidence lines attached. Show the
   human one state per image, same size/camera, readable at phone width.

## Per-screen minimums for Word Quest

Title, Character Selection, Player Hub, HOME activity select, and for **each of
the eight locations**: LEARN, EXPLORE, SIMULATE, PLAY, plus HUD (`VillageWorld`:
joystick, RUN/camera controls, signposts) and results/progress screens. A screen
with no capture is reported **NOT RUN** with the reason — never omitted silently.

## Tooling status

Contrast measurement is by WCAG luminance formula over captured pixels (glyph box
vs median background box). No contrast script is vendored with this skill yet —
vendoring one (e.g. upstream `contrast.py`, Pillow/numpy) requires separate
explicit approval under the project's toolchain rules.

## Provenance

Adapted from twglhk `ui-craft`
(https://github.com/twglhk/gamedev-agent-skills, MIT): ten-pass structure,
evidence rules, and verdict vocabulary retained; display sizes, text floors,
touch targets, and subject matter (Grade 3 sentences, speaker safety, eight
locations) rewritten for Word Quest's 1280×720 GL Compatibility reality.
