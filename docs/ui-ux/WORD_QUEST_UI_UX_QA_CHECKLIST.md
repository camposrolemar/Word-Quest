# WORD QUEST UI/UX QA CHECKLIST

Use this checklist before calling a UI/UX change complete.

## Scope & Safety
- [ ] Target activity/screen and problem identified.
- [ ] Only approved files changed.
- [ ] Gameplay logic/content/progression/scoring/save systems unchanged (unless explicitly authorized).
- [ ] No production save modified (`user://word_quest_save.json` untouched).
- [ ] Tests/captures used isolated save dirs (`--test-save-dir` / `--test-save-suite`).

## Visual Consistency
- [ ] Matches Word Quest storybook Filipino-village style.
- [ ] Uses established wooden/cream/rounded panel language.
- [ ] Fredoka for headings, Nunito for body/UI text.
- [ ] Colors/states consistent (green correct/primary, supportive incorrect, gold rewards).
- [ ] No unrelated UI style introduced.

## Mobile-First Layout
- [ ] Portrait mobile is usable first.
- [ ] Landscape remains usable.
- [ ] Tested at 360x800, 390x844, 412x915, 600x800, 854x480, 1280x720.
- [ ] No unnecessary scrolling.
- [ ] Primary CTA (START/NEXT/FINISH/answer) visible in viewport.
- [ ] No clipped/overlapping/off-screen controls.

## Readability (Grade 3)
- [ ] Instructions are short and clear.
- [ ] Text is readable at target sizes.
- [ ] No dense paragraphs or worksheet-like blocks.
- [ ] Labels do not wrap into confusing vertical single-character stacks.
- [ ] Correct/incorrect feedback is easy to understand.

## Touch & Interaction
- [ ] Interactive targets >= 48 logical px (prefer 88x88 px base for primary actions).
- [ ] Adequate spacing between buttons.
- [ ] Disabled/selected/correct/incorrect/completed states are visible.
- [ ] Audio/replay controls remain easy to tap.
- [ ] Keyboard/mouse/controller focus not broken (where applicable).

## Character & Learning Content
- [ ] Actual selected 3D Boy/Girl shown where appropriate.
- [ ] Character does not block learning content or CTA.
- [ ] Instructions/objectives preserved.
- [ ] Required learning phases shown at the right time (progressive disclosure).

## Technical Verification
- [ ] `--import` completed with no new errors.
- [ ] Relevant harness/test passed (isolated save).
- [ ] Focused regressions run for nearby affected activities.
- [ ] Blank-frame screenshot detection passed.
- [ ] Real PNG screenshots inspected manually.
- [ ] Known limitations reported honestly.
