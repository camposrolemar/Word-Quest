# WORD QUEST: SECRET SENTENCE MISSION

Word Quest is an interactive mobile learning game for Grade 3 learners. It builds English
vocabulary and sentence-completion skills with high-frequency words used in short,
meaningful sentences. Learners read, listen, and complete sentences in a colourful 3D
Philippine village, with progression through stars and unlocked destinations.

## Learning features

- Eight destinations: Home (Day 1), Road (Day 2), Church (Day 3), Sari-Sari Store (Day 4),
  Farm (Day 5), Gymnasium (Day 6), Libuacan Cold Spring (Day 7), and School (Day 8).
- Days 2-8 each have four activity steps: LEARN, EXPLORE, SIMULATE, and PLAY.
- Home has its own four modes in the Home Word Corner.
- Daily Word Warm-Up is available from the village.
- Words, sentences, and choices are stored in `data/sessions/*.json`.
- Progress, stars, unlocks, and activity results are stored locally. The game supports
  offline play.

## Technology

- Godot 4.7.2 with GDScript.
- GL Compatibility renderer.
- 1280 x 720 landscape base resolution.
- Android target in landscape orientation.
- Windows desktop development support.
- JSON-based educational content and procedural 3D environments.

## Requirements

- Godot 4.7.2 standard build, not .NET.
- Windows, macOS, or Linux for the editor.
- Android SDK and compatible export templates are optional for Android builds.

## Setup

1. Clone or download the repository.
2. Open Godot 4.7.2.
3. Select Import and choose `project.godot`.
4. Wait for the initial import to complete.
5. Run the project using F5 or the Run Project button.

Main scene:

`res://scenes/ui/TitleScreen.tscn`

## Controls

| Action | Keyboard | On-screen |
|---|---|---|
| Move | W, A, S, D or arrow keys | Joystick |
| Interact / enter destination | E, Enter, KP_Enter or Space | Tap prompt |
| Jump | Space | JUMP |
| Sprint | Hold Shift | RUN toggle |
| Jog | Hold Alt | JOG toggle |
| Walk | Hold Ctrl | - |
| Look around | Mouse | Touch drag |
| Toggle first/third person | - | 1ST PERSON |
| Re-centre camera | - | RESET |
| Back | Escape / Android Back | BACK |

Bindings are implemented in `scripts/gameplay/game_input.gd`.

## Project structure

- `scenes/` - Godot UI, gameplay, and world scenes.
- `scripts/` - GDScript implementation, including autoloads, UI, gameplay, data, tests, and
  tools.
- `assets/` - models, textures, fonts, audio, sprites, and visual assets.
- `data/` - session JSON content.
- `resources/` - shared materials, themes, and resources.
- `docs/` - project documentation and asset inventory.

## Testing

Full test runner:

```bash
godot --headless --path <project-dir> --script res://scripts/tests/run_tests.gd -- --test-save-suite=full
```

The suite runs against isolated save data (`user://__test_saves__/`) and never touches a real
player profile. This branch has known pre-existing test failures, so read the per-test output
rather than assuming a fully green run.

One harness on its own (arguments as registered by the runner):

```bash
godot --headless --path <project-dir> --quit-after 12000 res://scenes/tests/test_farm_word_cards_harness.tscn -- --test-save-dir=user://__test_saves__/farm/local
```

## Credits and licenses

- 3D models: Kenney, Quaternius, and KayKit assets documented in `docs/ASSET_INVENTORY.md`
  as CC0 1.0.
- Fonts: Fredoka and Nunito under the SIL Open Font License. See
  `assets/fonts/OFL-Fredoka.txt` and `assets/fonts/OFL-Nunito.txt`.
- Voice/audio: generated using ttsMP3 with Amazon Polly voices. See
  `assets/audio/session1/LICENSE.txt`.
- In-game credits: `scenes/ui/CreditsScreen.tscn`.

## Project status

This repository contains the Word Quest Godot source code and project assets. Android builds
have been produced, but compatibility with physical Android devices has not been verified for
the current repository state.
