# Local notes — Word Quest integration

Upstream skill from `gamedev-skills/awesome-gamedev-agent-skills` (Apache-2.0 + NOTICE),
pinned commit `38c4a0267b7fc7e454a53186992ba30d209f04ac`. SKILL.md body copied verbatim;
only this note was added. Licence texts:
`.opencode/skills/licenses/apache-2.0.txt` and `.opencode/skills/licenses/awesome-gamedev-NOTICE.txt`.

**Not installed:** the upstream `assets/check_audio_buses.gd` helper and the sibling
`godot-nodes-scenes` checker. No upstream script was copied into this project. Use Word
Quest's `scripts/tests/test_session1_audio.gd` and the `wq-qa-regression` workflow instead.

Project overrides: `scripts/autoload/audio_manager.gd` owns the `Music`, `SFX` and `Voice`
buses plus a six-voice SFX pool; `scripts/ui/session1_audio.gd` and
`word_trail_audio.gd` are the established registries. `AGENTS.md` §11.5 and
`docs/WORD_QUEST_AI_TEAM_RULES.md` §1 require preserving established voices (including
female lines) and audio architecture. A speaker/VOICE button must only play audio — never
auto-fill an answer or change progression. Do not introduce mismatched voice assets or
paid-generation API calls as a side effect of unrelated work.
