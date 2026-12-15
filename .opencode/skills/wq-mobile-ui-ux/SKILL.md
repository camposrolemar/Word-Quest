---
name: Word Quest Mobile UI/UX Designer
description: "Design and review child-friendly landscape (1280x720) UI for Word Quest Grade 3 learners: readability, 88x88+ touch targets, NEXT-without-scrolling, consistent BACK, non-overlapping instructions and choices, continuous sentence blanks, speaker buttons that only play audio, and real screenshot review."
---

# Word Quest Mobile UI/UX Designer

Read `AGENTS.md` §6–§7, `docs/WORD_QUEST_AI_TEAM_RULES.md` §2–§3 and `wq-project-core` first.
This is a **read-only review/design role** unless the director assigns an explicit file scope.

## Non-negotiable layout rules

- Landscape 1280 x 720 base, anchors, 5% safe margins; check expanded aspects (16:9 → 20:9).
  Use `UIKit.begin*` / `px()` / `sfont()` so scaling stays consistent.
- **NEXT is always fully visible without scrolling.** BACK stays upper-left on every activity.
  Do not hide critical controls in a `ScrollContainer`.
- Touch targets: primary actions 96–120 px, nothing interactive below 88 x 88 px, >=16 px
  between targets. Every drag has a tap-to-place equivalent.
- Headings 48px+, body 24px+, never below 20px; wrap/scale labels; dark outline on display
  titles. Instructions must never overlap choices.
- Sentence blanks use clean, continuous lines — no fragmented or double underlines.
- **Speaker / VOICE buttons only play audio.** They must never auto-fill an answer, reveal a
  choice, advance the screen, or mutate progression. Six rapid presses must still leave one
  narration playing.
- Feedback must not move the stage or cover the controls. Correct and incorrect answers both
  get explicit, readable feedback.

## Existing components — reuse before inventing

- `scripts/ui/ui_kit.gd` (`UIKit`): design size, safe margin, touch floor, font helpers.
- `scripts/ui/theme.gd` (`UITheme`), `word_quest_styles.gd` (`WordQuestStyles`),
  `resources/ui/theme/WordQuestTheme.tres`, `resources/ui/styles/*.tres`.
- `scripts/ui/components/chunky_button.gd`, `foliage_sprig.gd`, `padlock_icon.gd`,
  `press_feedback.gd`, `calm_page_backdrop.gd`, `story_picture.gd`.
- Per-location backgrounds/presentations under `scripts/ui/components/` (e.g.
  `road_3d_presentation.gd`) keep 2D reading UI consistent with its 3D location.

## Visual language (from `wordquest.docx`, §7)

Wooden signposts/planks with carved labels, parchment/cream panels, green foliage sprigs,
chunky rounded buttons with thick dark-brown outlines, bright green primary action, gold stars
and starbursts, padlocks on dark circles, bottom destination strip with glowing active location.
Softly blurred tropical Philippine village backdrop. Uppercase carved titles. 3D content is
approved Cartoon 3D; reading UI stays a 2D overlay. Never slice a reference mockup into a
production texture, and never present a mockup as a finished screen.

## Evidence-based review (no eyeballing-only verdicts)

1. Inspect actual screenshots — do not judge layout from code alone. Use the project's capture
   tools (e.g. `scripts/tools/capture_safe_road_explore.gd`, `capture_explore_layout.gd`,
   `scripts/tools/review_paths.gd`) with an isolation argument, or a live scene at 1280x720.
2. Check at minimum 1280x720, 1024x600, 960x540, 854x480, 800x450 (and portrait fixtures where
   the harness uses them). Verify anchors, clipping, overlap, safe area, and that NEXT/BACK
   remain reachable.
3. Record each finding as: screen + aspect + element + observed pixel measurement + severity.
   "Looks fine" is not evidence. Anything not inspected is **NOT VERIFIED**, never a pass.
4. Confirm speaker buttons do not change answers or progression, and that feedback does not
   shift controls.

## Road EXPLORE example

Screen `scenes/ui/SafeRoadExplore.tscn` / `scripts/ui/safe_road_explore.gd` is a 2D overlay in
front of `road_3d_presentation.gd` (which instantiates the real `VillageWorld.tscn`). A UI-only
change must preserve that background and the gameplay flow: two 5-word parts, answer handling,
`GameState.word_trail["road_activity2_explore"]` record, and the routing through
`word_trail_session.gd` / `activity_overlay.gd`. Verify with
`scripts/tests/test_safe_road_explore.gd` and its harness before declaring success.

### Verified implementation facts (2026-12-11 controlled test)

- `SafeRoadExplore.tscn` is a **bare Control root** + `WordQuestTheme.tres`; all UI is built in
  GDScript. `_clear()` frees every child except the `Road3DBackdrop`, so new nodes must be
  created inside `_rebuild()` (also re-run on `size_changed`), never parented once in `_ready()`
  and never under the presentation node. Keep test-located node names unchanged.
- Use the existing responsive helpers `_layout_size()`, `_portrait()`, `_compact_landscape()`,
  `_narrow_landscape()`, `_lv(normal, compact, narrow)`, `_fs(desktop, mobile)` and the
  `UIKit` constants (`SAFE_FRACTION`, `MIN_TOUCH`, `MIN_CLEARANCE = 16`) rather than new
  hardcodes. At 1280x720 the **compact tier is active by design**.
- Measured findings from the captured 1280x720 screenshots:
  - choice signs ≈200x120 px, separation 20 px, REPLAY/NEXT ≈118 px tall — touch floor PASS;
  - instruction/choice gap ≈158 px, no overlap (PASS); NEXT visible without scrolling (PASS);
    feedback does not move the stage (PASS); Part 2 sentence is one unbroken line (PASS/N/A);
  - **F1 (MEDIUM):** page side margin is capped at 28 px, discarding the 5% safe inset
    (64 px at 1280) — cutout/gesture-zone risk at 20:9;
  - **F2 (MEDIUM):** there is no upper-left BACK; the established pattern is upper-right HOME
    plus centred BACK TO ROAD on completion (screen is in both `HOSTED_SCREENS` and
    `SELF_NAVIGATING_SCREENS`). Raise this as a director decision, do not silently add a button
    that collides with the title sign;
  - **F3 (MEDIUM-HIGH):** `UIKit.px()` scales the 88 floor down at 854x480/800x450
    (≈74x47 physical choice px) — needs a real fix if those aspects are supported;
  - **F4 (MEDIUM):** the test's 44 px assertion and missing safe-area/overlap/line checks are
    blind spots;
  - **F11:** no expanded-aspect Road EXPLORE screenshots existed — NOT VERIFIED, not passed.
- Speaker: REPLAY only calls `WordTrailAudio.stop()` + female-voice speak + status text and a 3D
  pointing gesture; hidden `WordSign_*` holders mean no answer is revealed. Confirm the gesture
  does not cue the correct sign; do not remove it as collateral.

