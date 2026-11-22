# Defect: TitleScreen settings/sound buttons below touch minimum at small landscape sizes

## Status
Resolved — 2026-11-22.

## Root cause
TitleScreen uses invisible Buttons aligned to the top-right icons in the background artwork.
Their rects came directly from normalized source-image rects, with a 0.04 minimum. At 854x480
that produced ~54x53 px Settings and ~62x53 px Sound; at 800x360 it produced ~50x50 px Settings
and ~58x50 px Sound — below the 56 px scaled touch floor. The visible artwork was not the
problem; only the clickable area was too small.

## Fix
`scripts/ui/TitleScreen.gd`:
- The artwork-to-viewport conversion now enforces a **57 px minimum** on both axes, leaving
  headroom against anchor rounding. The background and icons are untouched.
- The two adjacent top-right targets are separated by a 1 px clear gap after enlargement. The
  Settings target is nudged outward; the visible icon still stays inside its target.
- Both targets are clamped inside the viewport. No other controls overlap them.

## Measured clickable areas

| Resolution | Settings target | Sound target | Play target |
|---|---|---|---|
| 854x480 | 57.0 x 57.0 (icon 53.8 x 53.3) | 62.3 x 57.0 (icon 62.3 x 53.8) | 332.2 x 89.4 |
| 800x360 | 57.0 x 57.0 (icon 50.4 x 50.0) | 58.4 x 57.0 (icon 58.4 x 50.4) | 311.2 x 83.7 |
| 1280x720 | 80.6 x 80.0 | 93.4 x 80.7 | 497.9 x 134.0 |
| 1920x1080 | 121.0 x 119.9 | 140.2 x 121.0 | 746.9 x 201.0 |

All values are rendered-control sizes, not icon dimensions.

## Verification
- `test_ui_layout`: **389 checks, 0 failures**, including 854x480 and 800x360.
- `test_title_input`: PASS — real GUI hover resolves to PLAY.
- `test_title_navigation`: PASS — PLAY, character selection, typed name entry, START and BACK.
- Real GUI click QA at 1280x720: SOUND toggled the Master bus mute false → true → false;
  SETTINGS reached `SettingsScreen.tscn`.
- Screenshots at 854x480 and 800x360 inspected: background artwork unchanged, both icons fully
  visible, no visual overlap or clipping introduced.
