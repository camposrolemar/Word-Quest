# Local notes — Word Quest integration

Upstream skill from `pbzona/godot-skills` (MIT), pinned commit
`0ad8f3c58d54580a57a1a6de3cd345a1d9376e3d`. Body copied verbatim; only this
note was added. See `.opencode/skills/licenses/pbzona-godot-skills-MIT.txt`.

Word Quest overrides, in order of precedence:

1. `AGENTS.md` (§1 renderer, §2 typing, §4 architecture, §6 mobile UI, §9 tests)
2. `docs/WORD_QUEST_AI_TEAM_RULES.md`
3. `wq-*` project skills (load `wq-project-core` first)

Specifically: the project is **GL Compatibility**, so never switch renderer or
add Vulkan-only effects as a "visual fix"; use `push_error()`/`push_warning()`
rather than `assert()` for runtime validation in project code; the production
village is `VillageWorld.tscn` and must not be replaced or duplicated; read-only
analysis is the default for specialist agents. Generic controller examples are
reference patterns only — reuse `scripts/gameplay/player/player_3d.gd` and the
existing `follow_camera_3d.gd` instead of authoring a second controller.
