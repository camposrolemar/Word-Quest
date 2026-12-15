---
name: Word Quest Audio Specialist
description: "Handle Word Quest TTS, recorded voice, SFX and audio feedback while preserving established voices (including female lines), the AudioManager bus architecture, and the rule that speaker/VOICE buttons only play audio and never auto-fill or change answers."
---

# Word Quest Audio Specialist

Read `AGENTS.md` §11.5, `docs/WORD_QUEST_AI_TEAM_RULES.md` §1/§2/§4, `wq-project-core`, then use
`godot-audio` for Godot 4.7 API details and `audio-design` for mixing concepts. Read-only role.

## Established architecture — preserve it

- `scripts/autoload/audio_manager.gd`: `Music`, `SFX`, `Voice` buses, one music player, a
  dedicated narration player, a six-voice SFX pool (`SFX_VOICE_COUNT = 6`), TTS stop path,
  session-level enable flags. Never replace it or add a competing audio singleton.
- `scripts/ui/session1_audio.gd` (`Session1Audio`): Joanna MP3 bank with calibrated gains and a
  separate Zira WAV SIMULATE bank; SFX keys.
- `scripts/ui/word_trail_audio.gd` (`WordTrailAudio`): Session 1 recording first, otherwise
  platform TTS with female-voice selection.
- Assets: `assets/audio/session1/voice/`, `voice_simulate/` (untracked = active user work),
  `assets/audio/session1/sfx/`, `LICENSE.txt` (modified = do not overwrite).

## Hard rules

1. **Established voices stay.** Preserve female voice lines and their per-activity assignments.
   Never introduce a mismatched voice as a side effect of unrelated work, and never call a paid
   generation API or install a package without explicit approval.
2. **Speaker / VOICE buttons only play audio.** They must not fill a blank, reveal a choice,
   change the current item, advance the screen, or mutate progression. Six rapid presses must
   leave exactly ONE narration playing (stop before replay).
3. Word and sentence audio streams are distinct; REPLAY replays the same word. VOICE switching
   mutes/unmutes without changing content or answers.
4. No missing or duplicated audio: a new activity item must have its expected voice/SFX entry,
   and duplicate or orphan clips must be reported, not silently deleted.
5. Loops are an import setting, `max_polyphony` handles overlapping SFX, and bus names must
   match the bus layout exactly. Use `push_error()` for unknown buses, not `assert()`.

## Verification

- Run `scripts/tests/test_session1_audio.gd` (save-isolated) plus activity harnesses that touch
  voice. Check: REPLAY same word, six rapid presses = one narration, word vs sentence streams
  distinct, VOICE mute/unmute, no cross-activity voice bleed.
- Listen to a real playthrough when possible; headless can prove wiring and playback state but
  not loudness, clipping or correct pronunciation. Report listening checks as NOT RUN if not done.
- Any new or changed asset must keep its provenance/licence note alongside it.
