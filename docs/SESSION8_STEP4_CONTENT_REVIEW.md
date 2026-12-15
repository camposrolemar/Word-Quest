# Session 8 Step 4 PLAY — Content Review (final_quest, 20 items)

Status of this document: review record for the hardening audit. It does **not**
mark content as teacher-approved. Step 4 remains
`content_status: "pending_teacher_approval"` in
`data/sessions/day_8_school.json`. Everything authored for the dedicated
PLAY screen (choice sets, new sentences, the fourth story sentence, pictures)
still requires teacher approval before it can be described as verified.

## Provenance

| Content | Status |
|---|---|
| Story sentences 1–3 | Source-supplied verbatim (step4 `passage`) |
| Story sentence 4 (“It is a good choice…”) | Authored extension (also in step3 `final_challenge`) |
| Added sentence “She returned it to Lola Nena.” | Authored in hardening audit (see correction 2) — pending approval |
| Item 12 stem “It ___ a purse.” / answer `is` | Source example, retained verbatim |
| Item 1 target `they`, item 6 target `help` | Source example types/targets; sentences and distractors authored |
| All other items, choice orderings, pictures | Authored — pending teacher approval |

## Per-item verdicts

Stages: 1 Listen and Choose ×5, 2 Find the Word ×5, 3 Complete the
Sentence ×4, 4 Read the Story ×3, 5 Answer the Question ×3 = 20.
All ten review words are targeted (they/help/said/can/is ×3 after
correction 1 re-tagging is unchanged; I/a/the/we/it ×1).

| # | Item | Verdict |
|---|---|---|
| 1 | Listen “they” (they/help/can) | PASS — unambiguous auditory match |
| 2 | Listen “help” (can/help/we) | PASS |
| 3 | Listen “I” (it/a/I) | PASS |
| 4 | Listen “said” (said/they/is) | PASS |
| 5 | Listen “can” (we/they/can) | PASS |
| 6 | Find `help` in “We can help keep our school clean.” | PASS — exact token, grammar clean |
| 7 | Find `the` in “I like the storybook at school.” | PASS |
| 8 | Find `is` in “It is a good place to learn.” | PASS (primed by item 11; see note) |
| 9 | Find `a` in “We read a story together.” | PASS |
| 10 | Find `can` in “I can help my friends at school.” | PASS |
| 11 | “It ___ a good place.” (is/can/they) | PASS — only `is` fits; required example, retained |
| 12 | “It ___ a purse.” (the/is/they) | PASS grammatically; source-supplied — retained (semantic note for teacher) |
| 13 | “I ___ help my friends.” (can/is/they) | PASS — only `can` fits |
| 14 | “___ read a story together.” | **CORRECTED** (see below) |
| 15 | Story chunk 1, find `they` | PASS — sentence-initial “They” is the same word (case-insensitive by design) |
| 16 | Story chunk 2, find `said` | PASS — verbatim story sentence |
| 17 | Story chunk 3, find `it` | PASS with corrections — picture changed to `returning`; “It” now has an antecedent (correction 2); sentence-initial “It” ≡ `it` |
| 18 | “How did Jelian help Lola Nena?” | PASS after correction 2 — recipient now explicit in passage |
| 19 | “Who said, ‘We can help’?” → Jelian | PASS — verbatim support |
| 20 | “What did they read about Jelian?” | PASS — near-verbatim support |

## Corrections applied in this audit (data only, documented)

1. **Item 14 dual-correct answer (hard defect).** Choices were
   `["We", "They", "It"]` — “They read a story together.” is also fully
   correct. Changed to `["Is", "We", "Can"]`: only “We” supplies a subject.
   All choices remain drawn from the ten review words. This also balances
   Stage 3 answer positions (1, 2, 1, 2).
2. **Item 18 unsupported recipient.** The passage never named Lola Nena, so
   “How did Jelian help Lola Nena?” could not be derived from the on-screen
   text. The required question wording is retained; one authored sentence,
   “She returned it to Lola Nena.”, was inserted into the PLAY story passage
   after sentence 3. This also gives item 17’s “It” a clear antecedent.
3. **Item 17 picture.** `school` → `returning` (the praised choice is
   returning the purse).

## Decisions recorded (no change)

- **Sentence-initial capitalisation** (`They`/`It`/`We`): treated as the same
  word. The screen normalises tokens case-insensitively; this is the correct
  Grade-3 reading rule and avoids mangling source text.
- **Priming** (items 8→11, 10→13, 9→14): Stage 2 finds words in complete
  sentences before Stage 3 completes them — an intentional teach-then-apply
  spiral. Items 11/13 were already unambiguous; item 14 was fixed regardless
  of the priming.
- **Item 12 semantics** (“It is a purse.”): grammatically correct and
  source-supplied; retained verbatim for the teacher to confirm or revise.
- **Uneven word weighting** (some words ×3, some ×1): retained. Mastery is a
  per-word status (first-try correct and never missed), not a raw count;
  singleton words are all-or-nothing by design. Rebalancing fill-blanks
  between `a`/`the` is risky (mutually substitutable) and was not attempted.
- **Stage 5 word tags** (`help`/`said`/`they`): retained — each question
  requires locating/using that word in the passage (“We can help,” said
  Jelian / They read how…).

## Still requiring teacher approval

- All authored sentences in Stages 2–3 and the added story sentence.
- All choice sets and orderings in the 20-item set.
- All pictures (`sharing_story`, `girl`, `returning`, `keeping`, `throwing`,
  `lola`, `shopkeeper`, `ball`, `book`).
- Item 12’s retained source sentence in its new context.
- The uneven per-word item weighting and Stage 5 word-tagging decisions above.
