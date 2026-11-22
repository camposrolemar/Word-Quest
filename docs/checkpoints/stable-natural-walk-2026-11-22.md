# Natural-Walk Checkpoint — 2026-11-22

## Purpose
Rollback point after the natural-walking repair for Girl and Boy was visually accepted
in continuous runtime at 1.2 m/s (walk) and 5.0 m/s (travel). Supersedes the movement
baseline frozen by `stable-2026-11-22` only for the walk gait; all other behaviour is
unchanged.

- **Checkpoint tag:** `stable-natural-walk-2026-11-22`
- **Parent commit:** the commit that introduced this checkpoint
- **Previous checkpoint (still recoverable):** `stable-2026-11-22` (commit `2880e19`)
- **Rollback:** `git checkout stable-natural-walk-2026-11-22`, or
  `git switch -c restore-natural-walk stable-natural-walk-2026-11-22`.

## Scope
Only one production file changed: `scripts/gameplay/prototype/walk_cycle_author.gd`.
The 8.0 m/s `Root|Run` clip is **not** changed by this checkpoint (see Known limitations).

## Root cause
The authored walk solved the knee with a forward-only IK pole on a rig whose hip pivots
sit on the centreline. Both knees therefore folded onto the centreline, so the swing
leg disappeared behind the stance leg and the silhouette read as a tightrope. The
pelvis sway sign was also inverted relative to the stance leg, the foot track was too
narrow (0.06 m vs. the 0.12 m ankle rest), and the heel/toe roll (3°/8°) was too
small to read in the chunky shoes.

## Corrections
Constants and formulas in `walk_cycle_author.gd`:

| Item | Before | After |
|---|---|---|
| `TRACK_WIDTH` | 0.06 | 0.075 |
| `SWAY` | 0.015 | 0.022 |
| `STRIKE_PITCH` | 3.0° | 5.0° |
| `TOE_OFF_PITCH` | 8.0° | 12.0° |
| `HEEL_SHARE` | 0.20 | 0.25 |
| `STANCE_FLAT_IN` | 0.22 | 0.18 |
| `STANCE_TOE_OFF` | 0.78 | 0.72 |
| New `KNEE_OUTWARD` | — | 0.30 |

- Pelvis sway: sign flipped so the pelvis travels over the stance leg
  (`hips_origin += right * (-sway * sin(TAU * shifted))`).
- Knee pole: forward + outward (`forward + outward * KNEE_OUTWARD`), then
  projected off the hip-ankle chord, restoring the outward knee line without
  moving the feet outward.
- Foot roll kept at 5°/12° to preserve the strict 0.35 m/s ankle-slip test.

## Visual QA results (continuous runtime)
Continuous 5-second runs captured after ramp, three camera angles (front, side,
rear three-quarter), for Boy and Girl at 1.2, 5.0 and 8.0 m/s. Contact sheets:
`seq_boy_walk.png`, `seq_boy_travel.png`, `seq_boy_run.png`,
`seq_girl_walk.png`, `seq_girl_travel.png`, `seq_girl_run.png`.

| Speed | foot_y (m) | pitch (°) | pelvis_x (m) | pelvis_y (m) | knee-cross frames |
|---|---|---|---|---|---|
| 1.2 (walk) | 0.076–0.079 | −12..+5 | 0.044 | 0.023 | 0 |
| 5.0 (travel) | 0.088 | −12..+5 | 0.044 | 0.023 | 0 |
| 8.0 (run) | −0.035 | −83..+3 | 0.004 | 0.000 | 13–19 |

Walk and travel show zero knee-cross frames after the metric was corrected to a
movement-relative lateral axis. The run uses the pack's own `Root|Run` clip
cadence-locked at ~3.18× (authored 2.52 m/s); its minor penetration and extreme
toe pitch are pack-clip characteristics, not regressions from this repair.

## Final test results
| Gate | Result |
|---|---|
| `test_character_walk` | **PASS** — looping, contact-clean, correctly coordinated gait |
| `test_character_walk_states` | **138 checks, 0 failures — PASS** |
| `test_3d_cold_spring_water` | **84 checks — PASS** |
| `test_village_flow` | **PASS** |
| `test_3d_navigation` | **PASS** — returns to `VillageWorld.tscn` from every screen |
| Project import | **Exit 0, no errors** |
| Main scene headless startup | **Exit 0, no errors** |

## Known limitations
- The 8.0 m/s run is the pack's `Root|Run` clip played under cadence lock
  (authored 2.52 m/s, stride 0.73 m, 32% planted, 0.21 m ankle lift). It shows
  minor foot penetration (−3.5 cm) and extreme toe pitch (−83°..+3°). A dedicated
  authored run gait is a separate, future task and is **not** part of this checkpoint.
- Headless Godot checks plus captured frame sequences; not a physical Android
  device test.

## Files committed
- `scripts/gameplay/prototype/walk_cycle_author.gd`
- `docs/checkpoints/stable-natural-walk-2026-11-22.md`
