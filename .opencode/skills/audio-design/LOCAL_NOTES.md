# Local notes — Word Quest integration

Upstream skill from `gamedev-skills/awesome-gamedev-agent-skills` (Apache-2.0 + NOTICE),
pinned commit `38c4a0267b7fc7e454a53186992ba30d209f04ac`. Body verbatim; only this note added.
Licences: `.opencode/skills/licenses/apache-2.0.txt`,
`.opencode/skills/licenses/awesome-gamedev-NOTICE.txt`.

**Not installed:** `references/adaptive-music.md`; the Unity / FMOD / Wwise sections and the
`xvfb-run` capture command are not applicable on this Windows dev machine. No upstream script
was copied. Use `scripts/autoload/audio_manager.gd`, `scripts/ui/session1_audio.gd`,
`scripts/ui/word_trail_audio.gd` and `scripts/tests/test_session1_audio.gd`.

Project overrides: preserve established voices (including female lines) and the existing
`Music`/`SFX`/`Voice` bus architecture (§11.5, §1). A speaker/VOICE button only plays audio —
never auto-fill answers or change progression. Adaptive-music ideas are analysis only; do not
rebuild the audio system as a side effect. `wq-audio` takes precedence.
