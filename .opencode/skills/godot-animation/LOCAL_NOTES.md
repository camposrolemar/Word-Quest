# Local notes — Word Quest integration

Upstream skill from `gamedev-skills/awesome-gamedev-agent-skills` (Apache-2.0 + NOTICE),
pinned commit `38c4a0267b7fc7e454a53186992ba30d209f04ac`. SKILL.md body copied
verbatim; only this note was added. Licence texts:
`.opencode/skills/licenses/apache-2.0.txt` and `.opencode/skills/licenses/awesome-gamedev-NOTICE.txt`.

**Not installed:** the upstream `assets/test_animation_states.gd` helper and the sibling
`godot-nodes-scenes` checker. No script from the upstream repo was copied into this
project. Do not copy those helpers into `res://` automatically. Use Word Quest's existing
animation tests (`scripts/tests/test_character_walk.gd`, `test_character_walk_states.gd`,
`test_character_jog.gd`, `test_foot_alignment.gd`) and the save-isolated runner in
`wq-qa-regression` instead.

Project overrides: `AGENTS.md` §11.5 preserves existing player rigs/animations and scene
transitions; §10 forbids editing unrelated working files; `docs/WORD_QUEST_AI_TEAM_RULES.md`
§1 and the `wq-character-animation` skill take precedence. The controlled test for any
animation change is: walk cycle plays, feet do not slide, no bone/scale regressions, and
the existing character tests still pass against the documented red baseline.
