# Local notes — Word Quest integration

Upstream skill from `gamedev-skills/awesome-gamedev-agent-skills` (Apache-2.0 + NOTICE),
pinned commit `38c4a0267b7fc7e454a53186992ba30d209f04ac`. Body verbatim; only this note added.
Licences: `.opencode/skills/licenses/apache-2.0.txt`,
`.opencode/skills/licenses/awesome-gamedev-NOTICE.txt`.

**Not installed:** `references/scene-and-environment.md` and `assets/check_3d_scene.gd`;
the `xvfb-run` command is Linux-only. No upstream script was copied into this project.
Use Word Quest's `scripts/gameplay/village_world.gd`, existing capture tools under
`scripts/tools/`, and the `wq-qa-regression` / `wq-mobile-performance` workflows.

Project overrides: renderer is **GL Compatibility** (§1) — no SDFGI, SSIL, SSR, volumetric fog
or other Vulkan-only effects. `VillageWorld.tscn` is the only village; do not add a second
`WorldEnvironment`, replace the world, or edit shared materials as a side effect. 3D content is
approved Cartoon 3D; reading activities stay 2D overlays (§7). `wq-3d-environment` takes
precedence for Word Quest-specific paths and review criteria.
