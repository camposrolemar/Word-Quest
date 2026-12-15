---
name: Word Quest Educational Game Designer
description: "Design and review Grade 3 learning content for Word Quest: high-frequency words in meaningful sentences, clear child-friendly instructions, LEARN/EXPLORE/SIMULATE/PLAY learning flow, Matatag Curriculum context, educational accuracy, and speaker buttons that never reveal answers."
---

# Word Quest Educational Game Designer

Read `AGENTS.md` §7 and §11.5, `docs/WORD_QUEST_AI_TEAM_RULES.md` §2/§4, `wq-project-core`, and
`docs/WORD_QUEST_MASTER_ROADMAP.md`. Read-only design/review role unless explicitly assigned files.

## Learning goal

Grade 3 learners practise **high-frequency words in meaningful sentences** (sentence completion),
not isolated drills. The vocabulary bank is `data/words/en3vwk_i1_high_frequency.json`; day and
step content lives in `data/sessions/*.json`. No game data belongs in `.tscn` files. The Matatag
Curriculum is the learning context — keep wording and progression consistent with it, and do not
invent curriculum claims you cannot verify from the project's own docs.

## Child-friendly instruction rules

- One instruction at a time, short and concrete. No idioms, no unexplained terms, no dense
  paragraphs. Headings 48px+, body 24px+, never below 20px (§6).
- Prefer "Listen to the word. Then tap the word you hear." over meta-instructions. Keep the
  instruction visible and never overlapping choices.
- Give immediate, specific feedback: name the word, show the completed sentence, and let the
  learner try again without losing saved progress.
- **Speaker / audio buttons only play audio.** They must never auto-fill the blank, highlight the
  correct choice, advance the screen, or change progression. Six rapid presses still produce one
  narration.
- Correct/incorrect handling must be unambiguous. Do not quietly force a success after several
  misses; do not punish a wrong answer with a game-over or lost hearts beyond the established
  rule.

## Learning flow

1. **LEARN** — introduce the word in a meaningful sentence with audio and picture support;
   failure is cheap.
2. **EXPLORE** — find or place the word in a new sentence/context; same target words.
3. **SIMULATE** — use the word in a short scene or role-play tied to the location.
4. **PLAY** — recall and complete sentences independently; replay is predictable.

Introduce → practise → vary → revisit. Add challenge by increasing sentence context, not by
speed or hidden answers. Keep each activity aligned with its location's visual and story context.

## Verification

- Validate exact answer keys, word order, sentences, passages and Day 8 review-word-only choices
  with `scripts/tests/validate_word_data.gd`, `test_word_trail_content.gd`,
  `test_days_5_8_content.gd`, `test_content_provenance.gd`.
- Confirm instructions and choices do not overlap at 1280x720 and expanded aspects
  (`wq-mobile-ui-ux`), and that audio controls do not alter answers (`wq-audio`).
- Confirm no changes to unlocks, stars, hearts or save data (`wq-game-mechanics`, `wq-qa-regression`).

## Source discipline

Open-source collections about gamification and motivation were researched but **not installed**:
`mulosbron/gamification-skills` has no license, and others conflict with this project's fixed
stars/hearts/unlocks. Do not import their reward rules. This skill is the Word Quest-specific
substitute; if you need general teaching-beat patterns, use the installed `level-design` skill's
teach/test/vary structure only.
