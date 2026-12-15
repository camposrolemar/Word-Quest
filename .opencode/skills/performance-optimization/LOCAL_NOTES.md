# Local notes — Word Quest integration

Upstream skill from `gamedev-skills/awesome-gamedev-agent-skills` (Apache-2.0 + NOTICE),
pinned commit `38c4a0267b7fc7e454a53186992ba30d209f04ac`. Body verbatim; only this note added.
Licences: `.opencode/skills/licenses/apache-2.0.txt`,
`.opencode/skills/licenses/awesome-gamedev-NOTICE.txt`.

**Not installed:** `references/profiling-and-budgets.md`; the Unity/Unreal/Roblox sections are
not applicable to this Godot-only project. No upstream script was copied. Use Word Quest's
`scripts/tools/perf_probe.gd`, `perf_probe_village.gd`, `scripts/gameplay/static_mesh_batcher.gd`
and `docs/PHASE3*_PERFORMANCE_REPORT.md`.

Project overrides: renderer is **GL Compatibility**; Unity GPU Resident Drawer / Forward+
advice does not apply. Existing performance reports are desktop measurements only — Android is
UNVERIFIED, and any Android claim needs a real device. Never trade Grade 3 readability or
88x88 px touch targets for frame time. `wq-mobile-performance` takes precedence for Word
Quest-specific thresholds, and `wq-qa-regression` for test commands.
