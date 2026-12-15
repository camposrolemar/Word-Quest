# Local notes — Word Quest integration

Upstream skill from `pbzona/godot-skills` (MIT), pinned commit
`0ad8f3c58d54580a57a1a6de3cd345a1d9376e3d`. Body copied verbatim; only this
note was added. See `.opencode/skills/licenses/pbzona-godot-skills-MIT.txt`.

Word Quest overrides: `AGENTS.md` §1 (GL Compatibility is a deliberate
constraint — never switch renderer), §6 (1280x720 landscape, 88x88 px minimum
touch targets, 96-120 px preferred, BACK upper-left, NEXT without scrolling),
§7 (reference layouts), §9 (save-isolated headless tests), plus
`docs/WORD_QUEST_AI_TEAM_RULES.md` and the `wq-*` skills. Upstream touch examples
are patterns only; reuse `scripts/ui/touch_camera_control.gd`,
`analog_joystick.gd` and `touch_direction_pad.gd`. Android performance reports in
`docs/PHASE3*` are desktop measurements only — never present them as device data.
