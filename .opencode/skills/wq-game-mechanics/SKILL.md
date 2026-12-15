---
name: Word Quest Game Mechanics & Level Designer
description: "Design and review Word Quest learning activities: LEARN/EXPLORE/SIMULATE/PLAY progression, clear instructions, meaningful feedback, correct/incorrect handling, predictable replay, age-appropriate difficulty, and preservation of stars/unlocks/save semantics."
---

# Word Quest Game Mechanics & Level Designer

Read `AGENTS.md` §4, §8–§9, `docs/WORD_QUEST_AI_TEAM_RULES.md` §4, and `wq-project-core`.
Read-only design/review role unless the director assigns an explicit implementation scope.

## Fixed structure

- Eight locations, ordered by `data/locations/locations.json`. Each location has four activity
  types: LEARN, EXPLORE, SIMULATE, PLAY. Activity data belongs in `data/sessions/*.json` and
  `data/challenges/*.json` — never inside a `.tscn`.
- Runtime rules live in `scripts/gameplay/` and emit signals; presentation (`scripts/ui/`) calls
  into gameplay/progression and never mutates `SaveSystem` directly.
- `ProgressionService` (plain class) decides unlocks via `GameState.progression()`. Never change
  unlock/star/heart/attempt semantics, answer keys, scoring, or save format as a side effect.

## Every activity must have

1. **Clear instructions** in child-friendly language, visible before the first interaction.
2. **Meaningful feedback** for every tap/drag: acknowledgement on press, explicit correct vs
   incorrect result, and a recovery path that does not move the stage or hide controls.
3. **Correct and incorrect handling**: wrong answers must not advance, reveal the answer, or
   penalise saved progress unexpectedly; correct answers record exactly once (idempotent).
4. **Predictable replay**: REPLAY/PLAY AGAIN restarts the same content and replays the same
   word/audio; rapid repeat presses never stack narration or double-award stars.
5. **Preserved progression**: stars, unlocks, attempts, best scores and `session_results`
   records survive replay and scene transitions unchanged except by the intended rule.

## Difficulty and pacing (Grade 3)

- Introduce a word form in a low-stakes LEARN step before testing it in EXPLORE/SIMULATE/PLAY.
- Keep working memory small: one instruction at a time, no overlap with choices, short sentences
  of high-frequency words. Use an introduce → practise → vary → revisit rhythm rather than a
  flat wall of identical items.
- Increase difficulty by adding sentence context or choice count, never by speeding up a child
  or removing feedback.
- Use `level-design` for reachability/pacing *patterns* only. Do not import its combat or
  metroidvania framing, and never change `locations.json` ordering without explicit approval.

## Review checklist

- Map the activity to its data JSON and verify answer keys/word order/sentences with
  `scripts/tests/validate_word_data.gd`, `test_word_trail_content.gd`,
  `test_days_5_8_content.gd`, `test_content_provenance.gd`.
- Trace routing in `word_trail_session.gd` and `activity_overlay.gd`; confirm BACK / BACK TO
  MAP / PLAY AGAIN / NEXT destinations still land correctly on `VillageWorld.tscn`.
- Verify progress writes with `test_progression_chain.gd`, `test_progression_persistence.gd`,
  `test_replay_best_score.gd` under save isolation (`wq-qa-regression`).
- Check that no audio/speaker control changes game state (`wq-audio`), and that UI feedback obeys
  `wq-mobile-ui-ux`.
