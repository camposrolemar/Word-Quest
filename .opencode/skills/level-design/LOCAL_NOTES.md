# Local notes — Word Quest integration

Upstream skill from `gamedev-skills/awesome-gamedev-agent-skills` (Apache-2.0 + NOTICE),
pinned commit `38c4a0267b7fc7e454a53186992ba30d209f04ac`. Body verbatim; only this note added.
Licences: `.opencode/skills/licenses/apache-2.0.txt`,
`.opencode/skills/licenses/awesome-gamedev-NOTICE.txt`.

**Not installed:** `references/pacing-and-flow.md`, `tools/measure_jump.gd` and the sibling
engine skills referenced by name. No upstream script was copied into this project. Word
Quest's real movement controller is `scripts/gameplay/player/player_3d.gd`; measure against it,
not the 2D example. Use `data/locations/locations.json` as the authoritative gating/order
source and never change unlock semantics (`GameState` / `ProgressionService`).

Project overrides: the eight locations and LEARN → EXPLORE → SIMULATE → PLAY flow are fixed
(§1, §4); progression is preserved exactly; Grade 3 difficulty must stay age-appropriate;
no "combat" framing. `wq-game-mechanics` and `wq-educational-design` take precedence for
activity sequencing; `wq-qa-regression` defines the acceptance checks.
