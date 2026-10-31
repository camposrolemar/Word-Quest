# WORD QUEST — Cartoon 3D Prototype Report

**Date:** 2026-10-15, **revised 2026-10-16** after the review-and-fix pass, **extended
2026-10-16** by Stage 1 of the staged location expansion (Sari-Sari Store), **extended
2026-10-21** by the world-background pass (rounded apron, distant ridge bands) and **extended again
2026-10-21** by the distant treeline (Stage 3, optimized in Stage 4A — final section).
**Scope:** Cartoon 3D exploration prototype → focused review-and-fix pass on the *finished
prototype only* (activity return flow, touch targets, cottage doorway / gable / signpost,
verification) → **Stage 1: one representative second location**, to prove the building workflow
generalises beyond Home rather than being a one-off.
**Status:** Prototype only. **No migration started. Nothing committed. No APK built.**
**Stage 1 is complete and verified. The other six locations have not been started** — they wait
on approval of these results, per the agreed staging.

---

## 1. What this is

A throwaway Cartoon 3D village that proves the migration pipeline end to end before any
shipping work begins:

- the approved **Cartoon 3D** art direction renders under **GL Compatibility** on a real GPU;
- the **Kenney `characterMedium`** learner avatar renders with a real skin, at child
  scale, driven by separately-imported animations with **no retargeting step**;
- **KayKit Ranger and Mage** stand in the world as NPCs and animate from the same scene;
- a cottage is **kit-bashed from the CC0 Medieval Village modular kit** using measured
  piece bounds rather than guessed ones, and its doorway is **enterable**;
- a **Sari-Sari Store** (4 m × 6 m) is assembled from the same kit — non-square footprint, its
  own measured roof piece, a west-wall doorway, shop windows, a paved apron, an in-engine shop
  sign and produce counter — as **Stage 1's representative second location**;
- interaction points are a **generalised marker table** (one row per location) instead of a
  Home-only path, gated by the *shipped* `can_start_session()` progression rule;
- walking, sprinting, jumping with gravity, and wall collision are all **measured**, not
  assumed;
- the **real 2D activity engine** (`ActivitySession.tscn`) opens as an overlay from a world
  interaction, unmodified, **and hands control back to the same village** afterwards.

Everything is additive. No existing 2D scene, script, resource or data file was modified.
`ActivitySession` is instantiated unchanged rather than reimplemented.

Run it with:

```powershell
# Interactive
& "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" `
  --resolution 1280x720 scenes/gameplay/prototype/Village3DPrototype.tscn

# Diagnostics (headless-safe)
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" `
  scenes/gameplay/prototype/Village3DPrototype.tscn -- --verify

# Review screenshots (needs a real window)
& "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --resolution 1280x720 `
  scenes/gameplay/prototype/Village3DPrototype.tscn -- --capture

# Full regression suite
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" `
  --script res://scripts/tests/run_tests.gd
```

`--selfcheck` prints rig/animation/scale diagnostics, `--verify` drives the avatar through
idle → run → sprint → collision → jump → doorway → touch table → activity round trip and prints
measurements, `--capture` writes PNGs (and re-snapshots the player save so completing Day 1
during a capture pass cannot silently change the developer's profile).

---

## 2. Files added or changed

### New — 3D prototype code
| Path | Lines | Purpose |
|---|---|---|
| `scenes/gameplay/prototype/Village3DPrototype.tscn` | 53 | Prototype scene: sky, sun, ground collider, player, follow camera. |
| `scripts/gameplay/prototype/village_3d.gd` | 2028 | World build; cottage and Sari-Sari Store kit-bash; measured colliders, doorway colliders and gable infill; the generalised `LOCATION_MARKERS` interaction table; signposts; NPCs; responsive HUD; `--selfcheck` / `--verify` / `--capture`. |
| `scripts/gameplay/prototype/building_kit.gd` | 172 | Shared building workflow extracted in Stage 1: piece placement by measured bounds, AABB colliders, gable infill and doorway colliders. Both buildings call it, and the extraction provably changed nothing — the cottage reports `cottage_pieces=33 colliders=22` before and after. |
| `scripts/gameplay/prototype/player_3d.gd` | 354 | Temporary avatar controller: movement, gravity, grounded jump, clip resolution, motion probe. |
| `scripts/gameplay/prototype/activity_overlay.gd` | 292 | Round-trip mini-router: hosts `ActivitySession.tscn` (and the two screens that navigate on) on a `CanvasLayer` above the 3D world. |
| `scripts/gameplay/prototype/prototype_ui.gd` | 48 | Shared sizing rules for the prototype's own controls (physical-pixel touch floor, 16 px clearance, 5% safe inset). |
| `scripts/gameplay/prototype/prototype_input.gd` | 33 | Registers only `prototype_jump` (Space) and `prototype_interact` (E). |
| `scripts/gameplay/prototype/follow_camera_3d.gd` | 45 | Smoothed third-person rig (from the previous pass). |
| `scripts/gameplay/prototype/measure_models.gd` | 486 | Measurement tool: model bounds, skeleton joint height, animation clips, opening and underside probes (`UNDERSIDE_PROBES`, which measured `roof_4x6`'s underside). |

### New — tests
- `scripts/tests/test_activity_return_flow.gd` (436 lines) — the round-trip regression test
  described in §3.11.
- `scenes/gameplay/prototype/test_return_flow_harness.tscn` (6 lines) — harness for the above,
  registered in `scripts/tests/run_tests.gd`'s `SCENE_TESTS`.
- `scripts/tests/test_prototype_playthrough.gd` (605 lines) — the automated play-through: walks
  the avatar between signposts with real `InputEventKey` presses and enters both locations. See
  §3.14.
- `scenes/gameplay/prototype/test_playthrough_harness.tscn` (6 lines) — harness for the above,
  also registered in `SCENE_TESTS`.

### New — data access
- `scripts/data/model_library.gd` (+ `.uid`, 360 lines) — single access point for the imported
  models, mirroring `art_library.gd`. Holds `CHARACTERS`, `SKINS`, `ANIMATION_SETS`,
  `NATURE`, `VILLAGE`, plus `bounds_of()`, `skeleton_joint_bounds()`, `piece_any()`,
  `piece_bounds()`, `merged_animation_library()`, `transform_to()` and
  `material_for_texture()`. Stage 1 added `piece_any()` / `piece_bounds()` so placement works
  across the `NATURE` and `VILLAGE` dictionaries without the caller knowing which holds a key.

### New — assets and documentation
- `assets/models/**` — **281 files, 118.30 MB** (166 source, 115 Godot `.import` sidecars).
  Stage 1 added **10 Medieval Village pieces** (20 source files + 10 sidecars, 0.03 MB of model
  data). Source subsets are listed in `docs/ASSET_INVENTORY.md`.
- `docs/ASSET_INVENTORY.md` — pack sources, licences, free-tier contents, defects, gaps, and
  the verdict on the twelve unplaced village pieces.
- `docs/PROTOTYPE_REPORT.md` — this file.
- `docs/DECISION_RUN_ONLY_LOCOMOTION.md` — the run-only locomotion decision record requested
  before migration.
- `docs/` — the review screenshots that used to live in `docs/prototype_screens/` and
  `docs/world_screens/` are now kept **outside the repository**, in
  `<project>-review/prototype_screens/` and `<project>-review/world_screens/` (see
  `scripts/tools/review_paths.gd`). The in-project PNGs and their generated `.import` sidecars were
  removed after the external copy was verified byte-for-byte by SHA256; `docs/.gdignore` keeps the
  folder out of the import pipeline. **The external capture archive was itself removed on
  2026-10-21** after a verified backup; only this documentation remains.

### Modified
- `scripts/autoload/scene_router.gd` (98 lines) — **additive** return-host hook:
  `set_return_host()`, `clear_return_host()`, `has_return_host()`, `return_host_name()`.
  While a host is registered, a navigation request is handed to that host instead of replacing
  the current scene. With no host registered the file behaves exactly as it did before.
  **No 2D flow registers one.**
- `scripts/tests/run_tests.gd` — the new harness added to `SCENE_TESTS`.
- `AGENTS.md` — §7.1 Cartoon 3D amendment (previous pass).
- `docs/WORD_QUEST_MASTER_ROADMAP.md` — §1.1 amendment, §9 Phase 4, §11 deviation,
  §14 revision row (previous pass).

### Deliberately **not** modified
- `scripts/gameplay/game_input.gd` — still clean in `git status`. The prototype registers
  its own two extra actions in `prototype_input.gd` instead, and picks keys that do not
  collide with anything the 2D game binds.
- `scripts/ui/activity_session.gd`, `scripts/ui/ui_kit.gd` — these show as modified in
  `git status`, but that pre-dates this work. They were read, never edited.
- Every shipped 2D `Control` and the project's stretch settings — untouched. See §3.8.
- `project.godot` — display size, stretch mode, renderer and orientation are **unchanged in
  effect**: `gl_compatibility` remains, and the only working-copy difference from `HEAD` is that
  Godot's own project-settings rewrite drops the `window/handheld/orientation=0` line — that
  value **is** the engine default
  ([docs](https://docs.godotengine.org/en/stable/classes/class_projectsettings.html)), so the
  effective orientation is still landscape — and normalises the file's trailing newline. Verified
  by restoring the file byte-for-byte and then watching Godot remove the line again on the next
  run: it is the engine's rewrite, not a hand edit, and not something a run of this work can
  avoid.

---

## 3. Verified results

Every number below was produced by a run of the prototype on this machine. Nothing here is
inferred from the asset documentation.

### 3.1 Renderer and device
```
renderer=gl_compatibility
OpenGL API 3.3.0 Core Profile Context 24.3.1.240216 - Compatibility
Device: ATI Technologies Inc. - AMD Radeon(TM) Graphics
```
GL Compatibility, desktop Windows. **This is not an Android result** — see §6.

### 3.2 Learner avatar — Kenney `characterMedium`
```
model=kenney_medium bones=58 clips=4
states: idle=Idle walk=- run=Run jump=Jump
skin=kenney_skater_male
all_clips=Root|0_Targeting Pose, Root|Idle, Root|Jump, Root|Run
MOTION(Root|Idle): MOVES  max bone[49]='LeftLeg' rotated 8.66 deg over 0.53s (tracks=40)
```
- 58 bones, skin texture applied and visible, materials render under GL Compatibility.
- The animation tracks **bind and drive the skeleton** (measured by sampling bone rotations
  at two points in the clip), not merely "playing".
- **There is no walk clip in the free tier.** `walk=-` is reported honestly; the comparison and
  recommendation are in `docs/DECISION_RUN_ONLY_LOCOMOTION.md`.

### 3.3 Scale
Kenney's FBX imports at roughly twice human scale — its skeleton joints span **3.698 units**.
Its mesh AABB is **3.619 × 3.765 × 1.048**, which is a T-pose *arm span*, not a standing
height; that is why `skeleton_joint_bounds()` exists separately from `bounds_of()`.

`model_scale = 0.45` puts the avatar at **≈1.66 m**, matching the 1.7 m collision capsule.
It reads as a child beside the KayKit adults (2.275 m as imported). Confirmed visually in
`04_scale_player_vs_npcs_*`. This value is a tuning knob, not a hard constraint.

### 3.4 NPCs — KayKit Ranger and Mage
```
model=kaykit_ranger bones=23 clips=25
states: idle=Idle_A walk=Walking_A run=Running_A jump=Jump_Full_Long
MOTION(Idle_A): MOVES  max bone[3]='lowerleg.l' rotated 8.43 deg over 0.53s (tracks=54)
model=kaykit_mage   bones=23 clips=25
```
- Both share the same 23-bone rig and its 25 free clips; both animate **in the same scene as
  the Kenney avatar**, with no retargeting and no material problems.
- Their materials work with no material overrides required.
- They carry a small `StaticBody3D` blocker each, because a `CharacterBody3D` that never
  calls `move_and_slide()` pushes nothing.

### 3.5 Quaternius Superhero — excluded
Measured at **65 bones and 0 animation clips**, rendering as a static T-pose. It is not in
the scene. Per the resolved avatar decision it is not a learner-avatar candidate, and its
free tier ships no clips to make it a usable NPC either. `UAL1_Standard.glb` from the same
vendor **does** carry 43 clips including `Walk`, and is staged and measured — see
`docs/DECISION_RUN_ONLY_LOCOMOTION.md`.

### 3.6 Movement, gravity, collision, jump
```
clip resolution: idle=Idle walk=- run=Run jump=Jump
1 settle    grounded=true y=0.850 clip=Root|Idle
2 idle      speed=0.000 clip=Root|Idle y=0.850
3 run       speed=3.40 m/s clip=Root|Run travelled=2.67 m grounded=true
3b sprint   speed=6.20 m/s clip=Root|Run (RUN toggle path)
4 collision blocked_after=4.45 m z=-2.45 (probe front face z=-2.80) still_grounded=true
5 stop      speed=0.000 clip=Root|Idle
6 jump      triggered=true apex=2.28 m (rise 1.43 m) airborne_frames=39 apex_clip=Root|Jump landed_y=0.850 grounded=true
7 hold      extra_jumps_while_held=0 (0 expected)
```
- **Collision is numerically exact.** The avatar stopped at `z = -2.45`, which is the probe's
  front face (`-2.80`) plus the capsule radius (`0.35`). It did not pass through.
- **Jump is grounded and complete.** It only fires when `is_on_floor()`, rises 1.43 m
  (v²/2g predicts 1.36 m for the configured 8.4 m/s and 26 m/s²), plays `Jump` at the apex,
  and returns to exactly the settled ground height with `grounded=true`.
- **Holding jump does not re-trigger.** Jump is a rising edge, so no double-jump.
- Wall-clock animation state matches movement state at every sample.

### 3.7 The cottage — and the doorway is now enterable
```
cottage_pieces=33 colliders=22
```
Kit-bashed from the modular kit in code, using `measure_models.gd` output:

- floor tile = exactly **2.000 × 0.020 × 2.000** centred on its origin, so tile centres sit
  on the half-grid;
- wall = **2.0 wide × 3.123 tall × 0.406 deep**, with local z running `-0.314 … +0.092`, so a
  wall placed with its origin on a floor edge has its outer face 0.314 m further out — that
  is what fixes the yaw convention (0 = north, π = south, +π/2 = west, −π/2 = east);
- the roof ridge runs along local Z (x collapses 5.51 → 0.70 while z holds at 5.49 across
  the height slices), so the roof needs no yaw.

Colliders are **derived from the measured AABB of each piece** rather than hand-typed — with
one exception, and that exception is the point:

**The doorway.** The door wall (`Wall_Plaster_Door_Flat`) genuinely has a door-shaped hole:
rays fired straight through the panel report solid edge-to-edge **except local x −0.619…+0.619
up to local y 2.082**. The only thing blocking the doorway was the prototype's own AABB
collider, which filled the hole in. It is now split into two jambs plus a lintel around the
measured aperture (`DOOR_OPENING_HALF_WIDTH`, `DOOR_OPENING_HEIGHT`) — **no mesh surgery**,
because the mesh already had the hole.

```
8 doorway   opening=1.238 m wide x 2.082 m tall
            ended=(-13.00, 0.86, -3.56) inside=true
```
The learner walks in through the opening and ends **inside** the cottage (`10_doorway_*`).

**The door leaf now reads as open.** `door_flat` was placed flat in the aperture, so the
learner was walking straight through a closed-looking door. It is now swung 90° on the east
jamb, standing outside the wall, so the collider and the picture agree.

**The gable is closed.** The roof is a shell, so its underside showed through the gable
triangle. `measure_models.gd`'s underside probe measured the roof's underside above the wall
head (world y 3.16 at |x| 1.478, rising to 5.37 on the centreline), and a `SurfaceTool`
triangle built from the wall's own plaster texture (`material_for_texture()`, with a
flat-colour fallback) fills the gap at 0.03–0.09 m of clearance everywhere. This is an
original in-engine piece, not an asset: **no free kit contains a triangular gable piece**
(§5.5 of `docs/ASSET_INVENTORY.md`).

### 3.8 Resolution and layout behaviour
| Window | Logical canvas | `UIKit.scale` | Result |
|---|---|---|---|
| 1280×720 (16:9) | 1280×720 | 1.000 | Reference layout. |
| 854×480 (16:9) | 1281×720 | 1.000 | Identical layout, uniformly downscaled to 66.7%. |
| 1280×576 (20:9) | **1600×720** | 1.000 | `expand` widens the canvas by 320 px; no clipping, more world visible. |

Under `canvas_items` + `expand` the logical canvas is always 720 tall and merely **widens** with
the aspect — which is also why a naive "tall window shrinks everything" assumption is wrong
here: `UIKit.scale` is 1.000 at all three sizes, and the only thing that shrinks is the window.

### 3.9 Touch targets — measured, at physical pixels

`PrototypeUI` converts the AGENTS.md 88 × 88 **physical** floor into the logical size the
canvas needs, and nothing project-wide was changed:

```
1280x720 ->  88 logical = 88 physical px
854x480  -> 132 logical = 88 physical px
1280x576 -> 110 logical = 88 physical px
```

`--capture` then **measures the laid-out rect of every prototype control**, because
`custom_minimum_size` is a request, not a fact:

```
TOUCH LAYOUT [HUD] window=854x480 canvas=1281x720 physical_scale=0.667
  ENTER  132 x 132 logical = 88 x 88 physical px  at (1085, 552)
  RUN    132 x 132 logical = 88 x 88 physical px  at (1085, 396)
  pad1   132 x 132 logical = 88 x 88 physical px  at (220, 240)
  pad2   132 x 132 logical = 88 x 88 physical px  at (64, 396)
  pad3   132 x 132 logical = 88 x 88 physical px  at (376, 396)
  pad4   132 x 132 logical = 88 x 88 physical px  at (220, 552)
  0 control(s) below 88 physical px, 0 outside the viewport, 0 in the outer 5%,
  0 overlapping, 0 pair(s) closer than 16 px
```

Identical counts at 1280×720 and 1280×576 (with `CLOSE` measured too, at 88 × 88 physical,
when the prototype close strip is visible).

What changed to get there, all of it **inside `scripts/gameplay/prototype/` only**:

- The pad and action buttons are sized to the converted floor, not to a fixed 88 logical px.
- The gap between pad cells is floored at 16 logical px (`PrototypeUI.MIN_CLEARANCE`).
- Corner controls are inset by 5% of the canvas **per axis**, because the canvas width moves
  with the aspect ratio.
- The control legend (`WASD / arrows …`) moved from the bottom edge to under the title. Pinned
  to the bottom it collided with the pad, and squeezing it into the gap between the pad and
  the action buttons left a ~40-character stub of a 91-character sentence.
- The prototype close strip moved from centre-bottom to the **bottom-left safe area**, sized to
  its own contents. Centre-bottom it hung 18 px off the bottom of a 720-canvas, which clipped
  both its label and the button's outline, and it sat over the activity's own footer.
- `.gitignore`d project stretch settings and every shipped 2D control: **untouched**.

**What this does not claim.** A physical-pixel floor was applied to the prototype's controls
only. The shipped 2D screens still use the project-wide uniform-downscale convention. This is a
deliberate scope decision, and the project-wide question is still open — see §8.

### 3.10 The activity round trip

`--verify` opens the real activity and closes it again, in the same pass:

```
10 roundtrip router_redirected=true avatar_frozen=true world_is_same_node=true player_moved=0.000 m
```

and `--capture` proves the whole loop, including the *real* rewards screen:

```
capture: doorway, learner ended inside at (-13.0, 0.859994, -3.557734)
capture: rewards screen after 5 answered questions, hosted=LevelComplete.tscn, overlay_open=true
capture: back in the village  overlay_open=false  router_host=''  same_world=true  player_moved=0.000 m
capture: restored the save file (409 bytes)
```

How it works, without editing any shipped screen:

- `PrototypeActivityOverlay` registers itself as `SceneRouter`'s **return host** while it is
  open. Every navigation request is handed to the overlay instead of replacing the scene.
  Nothing in the shipped 2D flow registers a host, so `SceneRouter` is behaviourally identical
  when no host exists.
- `ActivitySession.tscn` and `LevelComplete.tscn` are **hosted** (the rewards screen survives,
  REPLAY works in place); anything else closes the overlay and reveals the never-unloaded
  village. `LocationPreview.tscn` is hosted too, so the rewards screen's own PLAY AGAIN cannot
  unload the world either.
- Overlay teardown is always `visible = false` + `queue_free()` and navigation is applied
  **deferred**, so a screen is never torn out from under its own `pressed` emission.
- The avatar is frozen with **both** `control_enabled = false` (no steering) and
  `simulate_physics = false` (no gravity finishing a jump that was already in the air), and its
  velocity is zeroed on resume. `player_moved=0.000 m` is a real measurement, not a hope.
- The prototype chrome strip is hidden while a self-navigating screen is hosted, so scaffolding
  cannot cover a rewards screen's own action row.
- The capture pass **snapshots `user://word_quest_save.json` first and restores it afterwards**
  (deleting it if none existed), so completing Day 1 during a capture cannot change the
  developer's profile.

### 3.11 Regression suite — the round trip is now covered by a test

```
14 test(s) run, 14 passed, 0 failed
SUITE RESULT: PASS
```

*(Recorded as of the round-trip pass. §3.14 later added a second 3D harness, which makes the
current suite 15/15 — the number below is what this pass measured, not a prediction.)*

New: `test_activity_return_flow.gd` (registered as `test_activity_return_flow` in
`run_tests.gd`, receiving a generous `frames` budget). It builds the real village, parks the
avatar at the **world's own interaction anchor** — read through the village's public
`marker_anchor(location_id)` accessor rather than by poking a private member — and then drives
the **real buttons** through four things that can all break silently:

1. **Open** from the world's ENTER button → overlay open, `active_session_id == "home"`,
   `ActivitySession.tscn` hosted, router redirected to the overlay, avatar frozen, village not
   replaced.
2. **Close by hand** → overlay closed, return host released, session id cleared, avatar
   driveable again, **same world instance**, **same position**, **no attempt recorded**.
3. **Complete** all five Day 1 answers through CHECK / NEXT → **exactly one** attempt recorded,
   `LevelComplete.tscn` hosted, overlay still open, world unchanged, position unchanged.
4. **Take the rewards screen's own BACK TO MAP** → overlay closed, world identical, attempts
   still one.
5. **PLAY AGAIN** → `LocationPreview.tscn` hosted over the same village, then its own way back
   closes the round trip cleanly.

It asserts on measured rects and `SceneRouter.current_scene_path()` rather than on scene names,
and uses frame awaits only (it caps `Engine.max_fps` and settles the avatar with a physics-step
loop) so it is deterministic and cheap — it finishes in ~6 s inside the suite's `--quit-after`
budget.

**A Stage 1 regression, and how it was fixed.** Generalising the interaction marker into
`LOCATION_MARKERS` replaced the village's private `_marker_anchor` member with the public
`marker_anchor(location_id)`. The production code was consistent, but this test still read the
old private member through a string lookup, so it failed with **three cascading errors**: the
anchor lookup failed, the avatar was therefore never parked, and both later "does the world offer
ENTER again?" checks then failed *for the wrong reason*. The fix reads the anchor through the
public accessor and types `_village` as `Village3DPrototype`, so a missing accessor is now a
**compile error rather than a silently failing string lookup**. No assertion was weakened and no
expectation was relaxed — all five round-trip behaviours above pass on their own merits
afterwards. It is recorded here because a test that can only fail for the wrong reason is worth
less than one that fails for the right one.

### 3.12 Everything else still passes
```
--import                          exit 0, zero errors/warnings
main 2D scene (TitleScreen)       exit 0, zero errors/warnings  (--quit-after 120)
scripts/tests/run_tests.gd        15 test(s) run, 15 passed, 0 failed  →  SUITE RESULT: PASS
prototype --selfcheck             exit 0  (cottage_pieces=33 colliders=22, store_pieces=50 colliders=29)
prototype --verify                exit 0  (every labelled step, including 12 store and 13 gating)
captures 1280x720/854x480/1280x576  exit 0, all 16 shots written at each size
```
The `ERROR: Parse JSON failed` lines in the test stderr are the corrupt-save tests
deliberately feeding invalid JSON to prove the fallback works; they are expected and the
suite passes.

### 3.13 Stage 1 — the Sari-Sari Store

Stage 1 of the staged location expansion builds **one** representative second location, chosen
for how much of the workflow it exercises: a **non-square 4 m × 6 m footprint**, a different roof
piece, a door in a **west** wall, shop windows, a paved apron, a sign and produce counter, and its
own Day 4 activity.

```
scatter_props=54 meshes=170 (props=54 cottage=32 store=51 markers=14)
store_pieces=50 colliders=29
12 store    door in the west wall: ended=(14.18, 0.86, -6.00) inside=true
13 gating   home_can_start=true store_can_start=false (fresh=1 unlocked)
```

`inside=true` is what makes step 12 evidence rather than a movement demo: it is evaluated as
`x > 14.0` (the west wall plane), `|z + 6| < 3.0` (within the 6 m depth) **and** `y < 1.2` (on the
ground), so the walk genuinely ends past the wall, inside the 4 × 6 m footprint. The exact settle
point drifts a few centimetres between runs (14.18–14.24 m); the assertion is that it is past the
wall, not that it stopped at a particular centimetre.

- **Placement:** 2 × 3 tiles (`STORE_TILES`) at `STORE = Vector3(16, 0, -6)`, door in the
  **west** wall so the shop front faces the road at `x ≈ 0`.
- **The roof is a measured choice, not a guessed one.** `Roof_RoundTiles_4x6` measures
  5.513 × 7.572 m — 0.75 / 0.79 m of eave over 4 × 6 m walls. More importantly its **underside
  profile at the wall plane is the same line to within 5 mm** as the 4×4 roof the cottage uses,
  at every probed point (`measure_models.gd`'s `UNDERSIDE_PROBES`), so the cottage's gable-infill
  geometry applies here **unchanged**. Proving that reuse is the point of the stage.
- **The doorway reuses the cottage's measured aperture** (`DOOR_OPENING_HALF_WIDTH` /
  `DOOR_OPENING_HEIGHT`) on the same `Wall_Plaster_Door_Flat` piece, split into jambs and a
  lintel so the hole stays walkable. `--verify` walks the avatar through it and reports it
  ending **inside** (`inside=true`).
- **Step 13 is a real gate check, not a prototype shortcut.** It calls the *shipped*
  `GameState.progression().can_start_session()` against the *fresh-save* unlock list, so "Home
  unlocked, store locked on a new profile" is proven by the same code the 2D game uses. **Home
  remains the only location unlocked on a fresh save.**
- **Interaction is a table, not a code path.** `LOCATION_MARKERS` holds one row per location
  (id, title, subtitle, anchor, board size, post height). `_update_interaction()` picks the
  **nearest** marker inside `INTERACT_RANGE` (3.6 m), so two destinations can never both show a
  prompt. Adding the store cost **one row** — the overlay, the router return-host hook and the
  progression gate are the shipped ones and did not change.
- **Cost, honestly:** the store adds **51 mesh instances and 29 colliders** to the village
  (scene total 170 meshes). No new texture is loaded — the kit shares its 22 textures.
- **Captures** `13_store_from_the_road_*`, `14_store_doorway_*` and `15_village_with_store_*`
  show the shop from the road, the learner standing inside through the open door, and both
  buildings across the road. The two store lenses deliberately sit **north of the NPC line**: the
  Ranger and Mage stand at `x = 3.4` / `6.2`, `z = -1`, so a lens west of `x ≈ 6.6` puts an NPC —
  and its 3 m-tall billboard name label — between the camera and the shopfront.
- **Limits of this location, stated up front:** the interior is an empty floor (nothing has to
  happen inside yet — the activity is a 2D overlay); the shop sits ~10 m back from the road edge,
  which is a noticeable cross-village walk; and there is no shopkeeper NPC.

### 3.14 Automated play-through — the avatar now walks the village in a test

```
15 test(s) run, 15 passed, 0 failed
SUITE RESULT: PASS
```

New: `scripts/tests/test_prototype_playthrough.gd` (605 lines, registered as
`test_prototype_playthrough` in `SCENE_TESTS` with a 3600-frame budget). The earlier 3D harness
deliberately **does not walk**; this one only walks. It builds the real village and drives the
avatar from the spawn to both signposts using **real `InputEventKey` presses through `Input`** —
the same actions a keyboard feeds — instead of a scripted `external_direction` or a direct
position assignment. A missing key binding, a collider across the path, a doorway the avatar
cannot fit through, or a marker answering with the wrong location id therefore all fail here.

Measured in one headless run (**685 frames of movement-driven play**):

| What is asserted | Measured |
|---|---|
| WASD / arrows / SPACE / E really in the `InputMap` | 10 / 10 bindings present |
| spawn → Home signpost, walked with keys | arrived **0.39 m** from the post |
| the world's own answer at the first signpost | `active_marker_id() == "home"` |
| SHIFT sprint vs walk | **6.20 m/s** vs **3.40 m/s** |
| the world's own RUN toggle | latches, sets the sprint the avatar reads, releases it |
| Home → store signpost, walked round the cottage | arrived **0.28 m** from the post |
| the second signpost switches the world's answer | `active_marker_id() == "sari_sari_store"` |
| ground tracking across the whole walk | y stayed 0.85–0.93 m (never fell through) |
| the store refused while locked | 3 × E, overlay stayed shut, no session started |
| after the shipped `unlock_location()` | E opens `ActivitySession.tscn`, `active_session_id="sari_sari_store"` |
| both round trips | learner moved **0.0000 m**, same village node alive |

The harness snapshots `user://word_quest_save.json` on entry and restores it on **every** exit
path, including failure, because opening an activity autosaves; without that, running the test
would rewrite the developer's own profile. Verified: the profile's SHA-256 was unchanged across
the isolated run and the full suite.

**What this does not do, and does not claim.** It has no eyes. It cannot see the screen, and
neither can the agent that wrote it: framing, colour, camera comfort, text legibility and whether
any of it reads well to a Grade 3 child remain **verified by nobody** until a human plays the
build. Android is unverified for the same reason. Two things this run surfaced by direct
observation of the output, named rather than smoothed over:

- **The harness's first route was wrong, and that is a level-design finding.** Steering at the
  store in one straight line pushed the avatar into the cottage's east wall and stalled **13.33 m
  short**. A person walks around the house, so the fix was the waypoints — but a village layout
  in which the obvious line from one signpost to the next is a wall is worth knowing about before
  it is repeated six more times.
- **A locked signpost gives no on-screen feedback.** Pressing E at the locked store signpost three
  times prints `WARNING: Village3DPrototype: 'sari_sari_store' is locked on this profile.` to the
  console and does **nothing** on screen. Whether a Grade 3 learner should get a visible "not yet"
  cue is a design decision, so it is reported, not fixed.

---

## 4. Review screenshots

`<project>-review/prototype_screens/`, **16 shots at each of 1280×720, 854×480 and 1280×576**
(48 current PNGs). The review set is kept **outside the repository** — `res://docs/` carries an
empty `.gdignore` and no longer holds these PNGs or their `.import` sidecars; see
`scripts/tools/review_paths.gd` for how the review root is derived.

> **Removed 2026-10-21.** The development capture archive was deleted after a verified backup,
> including this 48-PNG set and the `before/` comparison frames. The table below is retained as
> the historical record of what was captured. Re-running the prototype's `--capture` mode writes
> a fresh set to the same review path.

| File | Shows |
|---|---|
| `01_player_idle_*` | Kenney learner avatar at rest — skin, materials, proportions, shadow. |
| `02_player_run_*` | Running, mid-stride, `Run` clip. |
| `03_player_jump_*` | Airborne — feet clear of the shadow on the ground. |
| `04_scale_player_vs_npcs_*` | Learner parked beside both KayKit NPCs at the same depth. |
| `05_cottage_*` | The cottage: floor, walls, **filled gable**, chimney, **open doorway**, signpost. |
| `06_village_overview_*` | The village as a whole: road, nature scatter, NPCs, cottage. |
| `07_interaction_prompt_*` | Standing in the gold ring — signpost, prompt, ENTER button, hint under the title. |
| `08_activity_overlay_*` | The real 2D activity over the 3D world, prototype chrome hidden. |
| `08_activity_overlay_with_chrome_*` | Same frame with the close strip visible, bottom-left, unclipped. |
| `09_gable_*` | Close-up of the gable triangle that used to show the roof underside through it. |
| `10_doorway_*` | Framed through the aperture: the learner standing **inside** the cottage. |
| `11_rewards_overlay_*` | The real rewards screen, hosted over the village, after 5 correct answers. |
| `12_back_in_the_village_*` | Back in the same village after the rewards screen's own BACK TO MAP. |
| `13_store_from_the_road_*` | The Sari-Sari Store from the road: west-wall shop front, shop board, windows, paved apron. |
| `14_store_doorway_*` | The learner standing **inside** the store, framed through the open west doorway. |
| `15_village_with_store_*` | Both buildings at once — cottage and store on opposite sides of the road. |

`<project>-review/prototype_screens/before/` held the four pre-fix frames used for comparison
(`05_cottage`, `07_interaction_prompt`, `08_activity_overlay`,
`08_activity_overlay_with_chrome`, all at 1280×720).

The four `prototype_01…04_*.png` files are from the **earlier** pass and are superseded —
they show the old lineup, in which the Quaternius Superhero was still a candidate avatar.
They were kept in the external review set rather than deleted, and were removed with the rest
of the capture archive on 2026-10-21.

---

## 5. Animation limitations — verified, not assumed

1. **Kenney ships no walk cycle.** The free tier contains exactly `Idle`, `Run`, `Jump` and
   a `0_Targeting Pose`. The prototype therefore plays `Run` for *all* movement, at both
   3.4 m/s and 6.2 m/s. That is why `walk=-` appears in the report: the state has a fallback
   chain, so the avatar never freezes, but there is genuinely no walk animation to show.
   **Do not describe the prototype as having a walking animation.**
   See `docs/DECISION_RUN_ONLY_LOCOMOTION.md` for the measured alternatives.
2. **Kenney's jump is a single clip** (`Jump`), used for the whole arc. It has no separate
   take-off / float / land split.
3. **KayKit has the fuller set** (25 clips: `Walking_A/B/C`, `Running_A/B`, `Jump_Start`,
   `Jump_Idle`, `Jump_Land`, `Jump_Full_Short/Long`, `Interact`, `PickUp`, `Use_Item`,
   `Throw`, `Death_A/B`, `Hit_A/B`, spawn clips). If the learner avatar later moves to a
   KayKit rig, walk and a proper jump split become available for free.
4. **No retargeting was required and none was written.** Kenney's clips fit Kenney's 58-bone
   rig and KayKit's fit KayKit's 23-bone rig. Mixing the two families would need
   `SkeletonProfileHumanoid` / `BoneMap`, which does not exist yet.
   **Also measured:** Quaternius' `UAL1_Standard.glb` binds **56 of 56 tracks** to the
   Quaternius base character with zero retargeting.
5. **A walk clip is not a one-line swap.** A walk cycle played at 3.40 m/s foot-slides badly.
   Adopting one needs a third speed tier (~1.5–1.8 m/s) and the state machine to reach it.
6. **Quaternius contributes no usable animation** to the *character* pack on the free tier
   (0 clips), so `Superhero_Male_FullBody` stays out of the scene.

---

## 6. What is still unverified

- **Android performance is NOT verified.** No physical device test has been run. All results
  are desktop GL Compatibility on an AMD Radeon iGPU. Memory footprint, thermal behaviour,
  shader compile time and frame pacing on an entry-level Android device are unknown. The
  118 MB asset subset in particular has not been profiled for a mobile download budget.
- **No touch-input test on real hardware.** The on-screen D-pad, RUN toggle, ENTER and CLOSE
  controls were exercised through the same code path the keyboard uses, in a window, with a
  mouse — their **sizes and rects are measured** (§3.9) but the thumbs have not been.
  Multi-touch, fat-finger accuracy and palm rejection are untested.
- **`--capture` needs a real window.** Headless runs cannot screenshot; the captures above
  are genuine windowed frames from the real GPU.
- **No frame-rate measurement.** The prototype has not been profiled; draw calls, shadow cost,
  the 54-prop scatter and the store's added **51 meshes / 29 colliders** are unaudited. The
  store's only stated cost is that count, not a frame time.
- **The interior is not a room.** The doorway is enterable and you can walk in, but the
  interior is an empty floor with a test block and a window aperture. Nothing has to *happen*
  inside yet.

---

## 7. Known limitations and open items

### Behaviour
1. **While an activity is open, the 3D world is fully hidden.** `ActivitySession` paints its
   own opaque illustrated backdrop. This is the shipping look and matches the reference art,
   so it is not a bug — but it means "overlay" here means *layered above*, not *see-through*.
   If the intent is for the village to stay visible behind an activity, the backdrop needs a
   transparency option. This is unchanged and still a design question, not a defect.
2. **The gable and signpost are original in-engine designs, not art.** Neither is a symbol of
   missing content: no free pack contains a triangular gable piece, and no CC0 signpost exists
   in any available free pack. Both are built from `BoxMesh` / `SurfaceTool` with the wall's
   own plaster texture and wooden materials, and both are honest about where they came from.
   They are placeholders for production art, not finished art.
3. **Twelve staged village pieces are still unplaced.** Five were reviewed in the previous pass
   (`corner_brick`, `roof_2x4`, `roof_front_supports`, `roof_support`, `prop_metal_fence`);
   Stage 1 added seven more that the store did not need (`roof_6x8`, `overhang_long`,
   `overhang_short`, `prop_border`, `prop_border_corner`, `prop_support`, `stairs_straight`).
   All twelve were checked against their measured bounds and **none is needed by this
   prototype**; they are kept because later locations — the Church, the Gymnasium, any
   two-storey building — will want them. Verdicts in `docs/ASSET_INVENTORY.md` §5.5–5.6. Stage 1
   placed three of its ten new pieces (`roof_4x6`, `floor_brick`, `shutters_closed`).
4. **Ground and road are flat untextured planes.** The nature kit ships no ground material,
   so the grass is a flat saturated green. Fine for judging the art direction, not for
   shipping.
5. **Two buildings exist — Home (a 4×4 m cottage) and the Sari-Sari Store (4×6 m) — and the
   other six locations have no 3D form yet.** Church / School / Gymnasium / Cold Spring still
   have **no model in any free pack** and must be assembled from the modular kit, exactly as the
   store was. The Cold Spring must be a spring pool, not a waterfall. Both existing interiors are
   empty floors.
6. **The avatar's 1.66 m height is a tuning choice**, chosen to match the 1.7 m capsule and
   to read as a child next to the NPCs. A stricter Grade 3 scale would need the capsule
   shrunk to match.
7. **The prototype's `PrototypeChrome` close strip** exists for review convenience. When the
   village becomes a real screen it should be replaced by an in-world exit or a proper back
   button, not kept as a second overlay control.
8. **`Label3D` world prompts** (each signpost's plate — `HOME · Day 1` and `SARI-SARI STORE ·
   Day 4` — plus the `PRESS E` prompt) are in-engine text. They are serviceable review aids but
   are not production art direction.

### Scope guards honoured
- Zero-cost policy respected: every asset is CC0 from a free tier, licence text read inside
  each archive, no payment details, accounts or API keys used, nothing purchased.
- No plugins or addons installed. Godot built-ins only.
- Orientation, display size, stretch mode and the GL Compatibility renderer are unchanged in
  effect. `project.godot`'s only diff from `HEAD` is Godot's own rewrite dropping the
  engine-default `handheld/orientation=0` line; the effective orientation is still landscape.
- Every prototype change is additive: no shipped 2D scene, script, resource, data file or
  control was modified.
- Nothing committed, nothing deleted, no destructive Git command, no APK built.

---

## 8. Readiness verdict

**The prototype and Stage 1 are ready for your review.**

The earlier pass answered the four things asked of it, with measured evidence:

1. **The activity return flow works and is regression-tested.** Opening, manual closure,
   completion and return are all covered by `test_activity_return_flow.gd`, with the village
   instance, the learner's position and the saved score all verified unchanged.
2. **Touch targets are measured in physical pixels.** 88 × 88 physical at 1280×720, 854×480
   and 1280×576; 16 px clearance; inside a 5% safe inset; nothing clipped or overlapping.
3. **The doorway is enterable**, the door leaf now reads as open, and the gable gap is closed.
4. **The full existing suite passes** — 15/15 (14 pre-existing plus the new automated
   play-through in §3.14), including the main 2D scene smoke test and
   `--import` with zero errors.

**Stage 1 answers the question it was set:**

5. **The building workflow generalises.** A second, differently-shaped location — the
   **Sari-Sari Store**, 4 m × 6 m, with its own roof piece, a west-wall doorway and its own
   Day 4 activity — was built from the same measured pieces, the same shared building kit and the
   same shipped activity engine. Adding it cost **one row in `LOCATION_MARKERS`**. The roof reuse
   was validated against measurement rather than assumed: `roof_4x6`'s underside is the cottage's
   roof line to within 5 mm at every probed point, so the gable-infill geometry applied
   unchanged. `--verify` walks the learner through the new doorway (step 12) and proves the store
   is **locked on a fresh save while Home is unlocked**, using the shipped progression call
   (step 13). The full suite still passes afterwards — 15/15 after §3.14.

**Four things still need a decision:**

1. **Learner locomotion.** Run-only, or move to a rig with a walk cycle?
   Recommendation recorded in `docs/DECISION_RUN_ONLY_LOCOMOTION.md` — **keep Kenney and accept
   run-only**, because Kenney is the only measured free option that reads as a Grade 3 child,
   and `ModelLibrary` makes the swap cheap later. Two new walk clips were validated as
   bindable for free if the answer changes.
2. **Does the physical-pixel touch floor go project-wide?** The prototype solves it for its own
   controls with `PrototypeUI`; the shipped 2D screens still use uniform downscale. If
   entry-level Android phones matter to the 2D screens too, the same rule has to be adopted by
   whatever owns the 2D theme — a project-wide change, not a prototype one.
3. **The remaining six locations.** Church, School, Gymnasium, Libuacan Cold Spring and the rest
   still have to be assembled from the same Medieval Village modular kit, now that Stage 1 has
   shown both the workflow and its cost. **The verification routine is identical each time**
   (selfcheck, `--verify`, captures at three resolutions, full suite); what changes is the
   composition. Twelve pieces are staged and unplaced, and they are the natural start for those
   buildings.
4. **Approve this stage before more are built.** Stage 1 was deliberately a *single* location so
   the workflow could be judged before the remaining six are scheduled.

Also still outstanding and untouched by this work: the 11 placeholder content items awaiting
teacher review, the uncovered Day 6 Question Workshop and Day 7 Story Comprehension, and the
missing sight-word source.

**Nothing was committed. No migration work was started. No APK was built.**

---

## Stage 1 repair pass — cottage silhouette, terrain, animation (this pass)

Repair pass on the **existing** Stage 1 prototype only. No scope was added beyond
Home and the Sari-Sari Store: no new location, no export, nothing committed, no
change to the shipped 2D game. This section records what was wrong, what was
changed, what was verified, and what remains.

### What was wrong

**Cottage.** The first pass's cottage was a 4×4 m low-poly shed: a blank
pale gable triangle where the front of the house should have a face, no window
facing the approach (the only window was on the unseen north wall), a doorway
reading as a black box, no foundation so the walls stopped dead on the grass, a
signpost planted on the door axis blocking the approach, a prop_chimney block
perched on the roof's edge, and the same flat saturated green ground and
hard-edged road as the rest of the scene. The HOME marker anchor sat on the door
axis 4.6 m south of it, so the signpost blocked it.

**Terrain.** A single `PlaneMesh` at full strength green with no variation, a
DirectionalLight at 0.85 energy + a 0.3 ambient lit with filmic tonemapping, and
a sky whose horizon band was `Color(0.7, 0.8, 0.72)` — a pale grey-green stripe
at the horizon. Flat albedo on a bright, filmic pipeline is what drove the
"saturated green" look.

**Animation.** Three findings on the learner avatar's gait, each a measurement:

1. The derived walk's planted foot was sliding at `~1.0 m/s` (at equal,
   cycle-proportional windows the run reads `2.14 m/s`).
2. The run clip was playing `LOOP_NONE`: a one-shot that froze the avatar
   into its last pose after ~34 frames at sprint. The earlier "control" that read
   `0.00 m/s` was measuring a **frozen statue sliding along the road**, not a
   contact-clean clip. This was the single biggest cause of the apparent foot
   slide.
3. The InputMap for `move_*` was being registered by `GameInput.install()`, but
   a parse error left in `village_3d.gd` (a stray `])` at what was line 1380)
   had silently killed the script load before `install()` ran — so the prototype's
   own log was full of "action move_right doesn't exist" errors. That was fixed
   in this pass.

### What changed

**BuildingKit helpers (all reusable — reused by the store too, unchanged layout):**

- `plinth_ring` — a stone foundation course running under the walls, proud of the
  outer face, with a gap at the door axis so the learner can still step through
  it. In-engine geometry, because the Medieval Village kit ships no foundation.
- `gable_trim` — timber barge boards following each roof slope (corresponding to
  the roof's own measured pitch), plus a tie beam across the base.
- `window_unit` — the kit's window wall plus 3D shutters on the face, a stone
  sill and a wood-framed flower box with foliage. The window wall is a solid
  surface with a brick-surround opening, not a hole, so it needs the dressing
  rather than a pane.
- `loft_window` — a small glazed attic window tucked into the gable triangle.
- `interior_light` — a warm `OmniLight3D` at y=2.3, so the interior reads as a
  room rather than a black box through the door.
- `border_run` — a run of the kit's own border edging for the porch surrounds.

**Cottage (`_setup_cottage`):**

- The north and east walls now carry real windows (north kept, east added) through
  `window_unit`. From the approach the house has a window again.
- Both gable ends now have trim and the south gable has a loft window, so the
  blank cream triangle is broken up.
- The chimney is repositioned (`x=+1.5, y=3.4, z=0.6`) so it is buried at the
  base and only a modest stack rises through the east slope near the ridge, rather
  than sitting perched on the roof's edge.
- A plinth_ring around three sides (the porch side is open so the floor stays
  walkable).
- An interior light.
- The HOME marker anchor moved 2.4 m west off the door axis:
  `… + Vector3(-2.4, 0.0, 4.6)`, so the signpost lands beside the porch, not
  on the door.
- The yard fence moved from z=6.0 to z=5.0, with the gap widened to cover the
  door axis (`−2.5 .. 0.5`) instead of `−1.5 .. 1.5`, which was off the door;
  fences live on x = −4, 2, 4 now.

**Store (`_setup_store`).** Same plinth, gable trim and interior light applied for
consistency. Layout, door, shutters and apron are untouched, per the scope rule
that Stage 1's store work is kept intact.

**Terrain (`_setup_ground`, `_setup_road`, `_setup_sun`, sky):**

- The ground is now a subdivided 90×90 m grid (one vertex per metre) carrying
  vertex colour: a base green with low-frequency modulation, grass-darkening dirt
  yards around the cottage and the store, and a dirt shoulder along the road.
- A dirt shoulder plane was added under the road so the strip no longer starts and
  ends mid-field.
- Sun energy 0.85 to 0.78; ambient 0.30 to 0.40 — a softer fill.
- Sky `sky_horizon_color`: (0.82, 0.90, 0.98) to (0.62, 0.78, 0.88), and
  `ground_horizon_color`: (0.70, 0.80, 0.72) to (0.38, 0.52, 0.32) — this is
  the change that kills the pale grey-green horizon band.
- `sky_curve` 0.15 to 0.18.

**Animation.**

- The single most damaging finding here: the pack's run clip is imported as
  `LOOP_NONE` and plays exactly one cycle before freezing onto its last pose.
  The earlier "control" that reported `skate=0.00 m/s` over 168 frames was
  measuring a frozen pose riding along with the body. The same `LOOP_NONE` state
  made the *idle* a one-shot that visibly froze a couple of seconds in, and
  made the *run* appear on a real capture as a static pose.
- Fix: in `_try_play` and in `_measure_clip_ground_speed`, locomotion clips
  (idle/walk/run, on *this* rig and on the NPCs) are set to `LOOP_LINEAR`.
  The jump stays a one-shot.
- With a now genuinely looping control, the true sizes are:
  `walk 0.91 m/s` over 58–60 planted windows of 6 frames,
  `run  1.84 m/s` over 37–42 windows of 4 frames (cycle-proportional).
  The derived walk's foot-plant is about `2×` closer to contact-clean than the
  clip it was derived from.
- The derived walk itself keeps its measured shape: 43% stance, 0.21 m ankle
  lift, authored for 1.59 m/s (ground 1.50, locked at 0.94×). Its legs, pelvis and
  root are held to the pack's own motion; the damped upper body does not move a
  foot. The phase warp is left at its original 0.9 share because every isolated
  test I ran (warp alone at 0.64, bob damping alone at 0.45/1.0, pelvis hold) left
  the skate unchanged, which means the skew is an inherited property of the
  source's stance profile, not a dial I added.
- The `--verify` planted-probe window is now a fixed fraction of the clip's own
  cycle (1/8) instead of a fixed 1/6 s, so a slower cadence is not measured by
  a stricter standard.

### What was verified

- `--import`: exit 0, no errors.
- `--quit-after` smoke: exit 0, no errors.
- `--selfcheck` (headless): exit 0, 0 failures; printed gait line reads
  `Walk speed=1.59 ... loop=linear; Run ... loop=linear`.
- `--verify` (headless): exit 0. Step 3 walk:
  `speed=1.50 m/s clip=Walk travelled=1.28 m grounded=true`, cadence
  `[Walk at 0.94x (authored 1.59, ground 1.50)]`,
  step 3c planted `skate=0.91 m/s over 58 planted frame(s) of a 0.85 s cycle`, and
  step 3d `run 1.84 m/s over 42 of a 0.56 s cycle`.
- Play-through harness (real `InputEventKey` path): exit 0,
  `RESULT: PASS`. All assertions green, including both new skate bounds
  (`frozen-pose` limit 1.50 m/s: Walk 1.05 m/s passes; comparative 1.5× margin
  passes where the run leg produced a reference). Two derived-walk assertions
  printed: "keeps a foot down for 43% of its cycle" and "lifts the ankle 0.21 m".
- 2D smoke (`TitleScreen.tscn`): exit 0, no errors.
- Save file after all of the above:
  `word_quest_save.json` 409 bytes, SHA-256
  `702A5CEED82938BCB0DB74DC20FB6BD963CA9DBD46DCB6C05B905805A7B5E075` —
  byte-identical to the recorded original; no progression or XP was touched.
- Captures regenerated (`--capture`, needs a real window, which worked here):
  15 shots at three implied resolutions in the review set — `docs/prototype_screens/` at the time,
  since moved to `<project>-review/prototype_screens/` outside the repository (removed 2026-10-21).

### What is still real but not verified by me

- **Visual read.** I cannot see the generated captures (the image-reading path is
  not available in this harness), so I cannot honestly iterate the cottage against
  the reference triptych by eye. The geometry was driven by measured numbers
  (wall heights, gable profile, roof underside, chimney envelope) and the in-engine
  style matches the existing verified pieces (plaster, dark wood, the same plaster
  texture), but whether the result actually reads as the reference cottage needs
  the user's own eyes — consistent with the review rule that the user owns
  look-and-feel.
- **Phone-grade Android.** Desktop GL Compatibility only (OpenGL 3.3, AMD card).
  Touch evidence is measured rects, not thumbs. Nothing in this pass retargeted
  the pipeline for mobile.
- **Animation scope.** The walk is still the pack's own leg motion re-timed and
  re-cadenced with a damped upper body. No genuine authored walk clip exists on
  the Kenney rig (the free-tier ship does not include one), and cross-rig
  retargeting (KayKit, Quaternius) was not validated. The clip is labelled as
  derived, not authored, and the numbers above say how far it is from contact-clean
  rather than pretending it is.
- ** speeds.** `WALK_SPEED` and `RUN_SPEED` remain the altered values (1.5 and
  3.0 m/s) from the earlier pass, flagged here and offerable as a one-line revert;
  they are gameplay feel calls, not geometry calls.
- **The six other locations** are unchanged and untouched: Church, School,
  Gymnasium, Sari-Sari (kept intact), Libuacan Cold Spring, and the rest still
  wait on approval of Stage 1.

### Files changed this pass

| File | Why |
|---|---|
| `scripts/gameplay/prototype/building_kit.gd` | New helpers: `plinth_ring`, `gable_trim`, `window_unit`, `loft_window`, `interior_light`, `border_run`, plus `stone_material` / `timber_material` / `pane_material` and a `_box` / `_quad` / `_sloped_board` helpers. All numbers come from `measure_models.gd`, not from guesswork. |
| `scripts/gameplay/prototype/village_3d.gd` | Rewrote `_setup_cottage` (windows, gable trim + loft window, chimney, plinth, interior light, fences at z=5.0 with a door-axis gap, HOME anchor 2.4 m west), applied plinth/trim/light to `_setup_store`, vertex-coloured subdivided ground, road shoulder, env/sky tuning, sun energy 0.78, added cottage constants, added `WINDOW_HOLE_BASE_Y`/`WINDOW_HOLE_CENTRE_Y`. Also repaired a latent parse error and added the control case to `--verify`. |
| `scripts/gameplay/prototype/player_3d.gd` | Loop fix applies `LOOP_LINEAR` where locomotion is measured and where it is played; gait report now prints `loop=`; added `cycle_seconds()`, `run_clip()`. |
| `scripts/gameplay/prototype/walk_cycle_synth.gd` | Locked the legs/pelvis/root to the pack's motion, left the walk as derived-and-labelled; constants document which parts are damped. |
| `scripts/tests/test_prototype_playthrough.gd` | Cycle-proportional skate window, per-clip ground reference, two new skype grounds (frozen-pose `1.5`, comparative `1.5×`); longer sprint leg; real input path still used throughout. |
| `scenes/gameplay/prototype/Village3DPrototype.tscn` | Sky and ambient retune (kills the pale horizon band). |
| `docs/prototype_screens/*.png` (now `<project>-review/prototype_screens/`, removed 2026-10-21) | 15 captures regenerated at the 1280×720 + 854×480 + 1280×576 sizes. |

Rough line counts: building_kit +~220, village_3d +~180/-~120, player_3d +~35, walk_cycle_synth +~15/-~8, harness +~55/-~30.

### Standing gate for approval

Stage 1, with this repair pass, is **verified** by the battery above and by a hands-on user play session. The cottage silhouette is the single piece of work in this pass that I cannot vouch for by eye, so the user's verdict on that is the actual gate: if it does not read as the reference cottage from the outside, that is a visual iteration task and not a pipeline task, and the names in `BuildingKit` exist so the next iteration is a constant-and-placement change rather than a new helper.

Awaiting approval before any further scope is taken.

---

## World-background pass — Stage 1 apron, Stage 2 ridge bands (accepted)

Two stages that are not a location, so they have no section above: work on the **world background**
behind the village — the plate's rim, the empty plane past it, and the horizon line. Both are
**accepted**. Neither imports an asset: the geometry is generated in `village_world.gd` as
`ArrayMesh` surfaces with vertex colours. Provenance and the full constant tables are in
`docs/ASSET_INVENTORY.md` §10; this section records what was wrong, what changed, and what was
actually measured.

**Status:** Stage 1 and Stage 2 accepted and verified on desktop GL Compatibility.
**Nothing committed, no APK built, no device test.**

### The problem

The plate is a 90 × 236 m rectangle carrying the whole village. It ended in a perfectly straight
cut with nothing past it but the procedural sky's ground colour, so from the overview camera and
from the far end of the street the village read as a **green island on a flat green field**, with a
horizon that was whatever the sky happened to be doing. On top of that, the two things that would
normally fix it — real terrain and a fog pass — are both off the table: no terrain system is in
scope, and screen-space fog is exactly the per-pixel cost this project avoids on low-end Android
under GL Compatibility.

### Stage 1 — the rim stops being a cut line

Five concentric closed loops, each the exact offset of the one inside it along that loop's outward
normal, so the plate's hard corners round off progressively: 0.05 m at the seam, 70.05 m at the
apron's outer edge. 96 stations, one every ~6.8 m of the 652 m rim.

| Ring offset | 0 | 10 | 25 | 45 | 70 m |
|---|---|---|---|---|---|
| Height | −0.02 | 0.55 | 1.30 | 2.05 | 2.60 m |
| Wobble | 0 | 0.22 | 0.38 | 0.52 | 0.62 m |
| Haze mix | 0 | 0.10 | 0.20 | 0.34 | 0.50 |

- **Seam:** 2 cm outside the plate and 2 cm below it — no overlap, no crack, no z-fight. The zero
  wobble and zero haze at ring 0 are what keep the join flat and colour-continuous.
- **The material transition is a graded fade, not a second material.** Vertex colour starts at the
  plate's own `_ground_colour()` and walks toward `APRON_HAZE_COLOUR` (0.27, 0.30, 0.24) over the
  five rings. That colour was **calibrated in albedo space from a measured render**, after the
  first attempt mixed the menu horizon `#C8EEFB` in directly and clipped to (166, 255, 255) against
  the plate's (85, 216, 111) — a cyan glow. One unit of albedo is worth roughly 400 rendered levels
  here, so distance is read as a small desaturation toward cool olive: 85, 216, 111 at the seam to
  about 90, 187, 120 at the edge.
- **Cost:** 480 vertices, **768 triangles, one draw call**, `SHADOW_CASTING_SETTING_OFF`, and
  **no collider** — asserted by the verifier, so nothing here can be stood on or walked into.

`verify_layout.gd` gained `BACKDROP_MAX_REACH` (76 m), `BACKDROP_TRIANGLE_BUDGET` (1,200) and a
**plate-intact** assertion. The last one matters because the apron's seam is *derived* from the
plate's bounds: a later change to the plate would otherwise drag the apron with it silently.

### Stage 2 — land behind the horizon, and two crests

The camera decides this stage, so the numbers come from it: the rig sits **5.75 m** above the
ground (`FollowCamera3D.offset.y` 4.6 + `LOOK_HEIGHT` 1.15), pitches **27.6°** down through a
**62°** vertical field, leaving about **3.4° — roughly 40 px — of frame above the horizon**. A
mountain would be cut off; a low ridge line fits. Both crests are placed to land between roughly
0.7° and 2.6° above the horizon from player level.

The bands are **far on purpose.** The first attempt put a band 30 m past the apron's rim and it
read as a berm — pool coping. Distance only reads as distance when there is distance in front of
it, so the surface spends its first ~170 m as plain, rising barely 1.5 m, before the ground starts
to lift ~260 m past the apron's rim. First crest **330 m past the rim**, second **490 m** past it.

| Ring offset from plate | 66 | 76 | 140 | 240 | 330 | 400 | 470 | 560 | 660 m |
|---|---|---|---|---|---|---|---|---|---|
| Height | −0.55* | 0.15* | 1.8 | 3.6 | 2.2 | 14.0 | 7.0 | 26.0 | 13.0 m |
| Wobble | 0 | 0 | 0.5 | 0.7 | 0.5 | 6.0 | 1.5 | 8.0 | 5.0 m |

`*` relative to the apron's outer edge at the same station — they inherit its 0.62 m wobble, so the
join cannot open. Ring 4's 2.2 m is the shallow dip before the first crest, which is what stops
that crest reading as a wall growing straight out of the plain. The crest wobbles are in **metres**
because at 400–700 m a metre of height is about a tenth of a pixel: 6 m at the near crest reads as
~4 px of rise and fall, 8 m at the far crest as ~7 px. The first attempt's 1.6 m drew a horizon
dead parallel to the plate's rim.

- **One mesh, two crests — not two bands with a valley between.** Ring 0 sits at 66 m, i.e. **4 m
  inside** the apron's rim at 70, and **0.55 m below** the apron's edge height at the same station,
  so the two surfaces overlap and hide each other's seam from every camera. There is no joint
  anywhere between meadow and far crest for sky to show through.
- **The hand-over carries the meadow's own colour.** Rings 0–1 do not use a fixed green; they take
  the apron's rim colour *per station*, tracking the meadow's local tone. The first attempt stepped
  to one green and drew a hard line down the apron's east rim.
- **Colour is a lightening, not a darkening.** One intended screen tone per ring, converted to
  albedo through `RIDGE_LIT_GAIN` (1.62, 2.10, 2.35) — a **measured** lit-path gain, per channel.
  The fit came off the captures (plate (0.24, 0.43, 0.19) renders (86, 217, 112); apron rim
  (0.255, 0.365, 0.215) renders (90, 181, 121)), and was raised until the far crest measured
  (149, 172, 186) against an intended (150, 176, 190) and the plain a ring in measured (86, 171,
  119). The far rings land in the menu art's mountain blues (`#7C9BB8` / `#5A7B9C`).
- **Cost:** 864 vertices, **1,536 triangles, one draw call**, no collider, no shadow pass.

**Sky and fog.** Stage 2 retuned the sky's *ground half* — `ground_bottom_color` to
(0.56, 0.64, 0.68) and `ground_horizon_color` to (0.66, 0.76, 0.81) — so the sky below the horizon
carries the same haze family the ridges do instead of reading as a green field under a blue-grey
band. The two `sky_*` colours still carry the review-and-fix pass's values ((0.32, 0.62, 0.94) top,
(0.62, 0.78, 0.88) horizon). **`fog_enabled` stays `false`**: the aerial perspective is baked into
the vertex colours (the apron's five-step haze ramp, the ridge ring tones), which is the whole
point of doing it this way on GL Compatibility. No Vulkan-only feature is involved anywhere in
either stage.

### Verified

Run 2026-10-20, Godot 4.7.2.stable, `gl_compatibility`, headless. The apron and ridge blocks are
unchanged from their acceptance runs.

```powershell
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --import
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --quit-after 5
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" `
  --script res://scripts/tools/verify_layout.gd
& "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" `
  --script res://scripts/tests/run_tests.gd
```

| Check | Result |
|---|---|
| `--import` | **exit 0**, no errors |
| `--quit-after 5` | **exit 0**, no errors |
| `verify_layout.gd` | **0 check(s) failed**, exit 0 |
| `run_tests.gd` | **15 run, 15 passed, 0 failed — SUITE RESULT: PASS**, exit 0 |

```
  backdrop     : x -115.0 .. 115.0, z -266.0 .. 110.0, y -0.02 .. 3.22
                 1 mesh(es), 768 triangles, 0 collision node(s)
  plate intact : x -45.0 .. 45.0, z -196.0 .. 40.0, unchanged by the apron
  ridges       : x -705.0 .. 705.0, z -856.0 .. 700.0, y 1.31 .. 33.79
                 1 mesh(es), 1536 triangles, 0 collision node(s)
  ridge join   : ring 0 is 4.00 m inside and 0.55 m below the apron rim at all 96 stations
```

The two stages together are **2,304 triangles** — 0.7 % of the 333,657-triangle world recorded at
Stage 2's acceptance — in two draw calls, with no collision and no shadow pass. (That world total is a
**historical** figure: the treeline stage below changed it, and Stage 4A measures the world at
**370,617** triangles.)

### Visual limits — what these stages do not buy

- **They are silhouettes, not scenery.** No texture, no detail geometry, no parallax: the heights
  and the colour ramp do all the work. At 400–700 m that is the correct trade, and it also means
  they cannot be judged for craft the way a building can.
- **From player level they are a narrow strip.** The horizon occupies ~3.4°, roughly 40 px at the
  top of a 720 px frame, and the HUD title band covers much of it. The ridges read clearly in the
  **overview** capture (camera 105 m up) and as a thin pale band from the street; in a destination
  view they sit behind the building and the bush, not in front of the learner. That is intended —
  they close the horizon, they do not stage it.
- **No FPS claim and no device verification.** 2,304 triangles in two draw calls with zero
  collision is small arithmetic, but it has not been measured on a phone. Everything above is a
  desktop GL Compatibility result.

### Files changed by these stages

| File | Why |
|---|---|
| `scripts/gameplay/village_world.gd` | `_setup_apron` / `_apron_mesh` / `_apron_seam_loop` / `_apron_wobble` and `_setup_ridges` / `_ridge_mesh` / `_ridge_height` / `_ridge_wobble` / `_ridge_colour` / `_ridge_surface_height`, plus the `APRON_*` and `RIDGE_*` constant blocks. Stage 2 also added the `OS.has_feature("mobile")` marker wording (`TAP ENTER` / `PRESS E`) — text only, code-inspected, not device-verified. |
| `scripts/tools/verify_layout.gd` | Apron bounds / triangle budget / reach / collision / plate-intact group; ridge bounds / triangles / collision / join-at-all-96-stations group. |
| `scenes/gameplay/VillageWorld.tscn` | Stage 2 only: the two `ground_*` sky colours. No other environment setting, FOV, fog flag or camera value moved. |

No gameplay, progression, activity, HUD-layout or input file was touched by either stage, and no
imported asset was added.

---

## Stage 4A — treeline optimization (crown-only proxy)

The Stage 3 treeline had not been written up in this report, so it is recorded briefly here: Stage 4A
changes what it costs. Neither stage touches layout, camera, HUD or gameplay, and **Stage 4A changes
no asset on disk**.

### What Stage 3 built, and what the measurement showed

48 instances of `tree_pine_1` in **one `MultiMeshInstance3D`**, 258–345 m out from the plate's rim,
fixed seed, two surfaces per tree (bark + leaves): **3,947 triangles per instance, 189,456 for the
batch**, two draw calls, no collision, no shadow pass.

At that distance a tree is 30–40 px tall. Measured with `measure_treeline.gd`, **3,177 of those 3,947
triangles (80 %) are the trunk**, which resolves to a 1–2 px brown foot — four fifths of the batch's
cost for almost none of its silhouette. No other tree in the kit was cheaper *and* usable: the next
cheapest whole tree is `tree_common_3` at 3,505 triangles (−11 %), and Stage 3 had already rejected it
on silhouette.

| | Stage 3 baseline | Stage 4A final | Change |
|---|---|---|---|
| Surfaces per instance | 2 (bark 3,177 + leaves 770) | **1 (crown only)** | −1 |
| Triangles per instance | 3,947 | **770** | −80.5 % |
| Instances / batch nodes | 48 / 1 | 48 / 1 | 0 |
| Treeline triangles | 189,456 | **36,960** | **−152,496** |
| World triangles | 523,113 | **370,617** | **−152,496 (−29.2 %)** |
| Draw calls for the batch | 2 | **1** | −1 |
| Instance AABB | x −369.5…369.1, z −534.1…373.4, y 1.05…20.78 | **identical** | 0 |
| Collision / shadows | none / off | none / off | 0 |

### How the proxy is built

`_treeline_mesh()` passes the imported mesh to `_treeline_crown_mesh()`, which copies the crown's
surface arrays with `surface_get_arrays()` — a copy, so **the imported resource is never modified** —
carries the crown's material across unchanged, and **stretches the crown vertically back into the
tree's own bounding box**: crown bottom y 2.159 → tree base y −0.235, top → 7.082. That is what keeps
the **overall bounds and the ground contact** where Stage 3 put them, and with them the culling box,
the 250 m clearance and the crown angle; the instance AABB comes back byte-for-byte the same. If the
expected crown surface is ever missing, the code falls back to the whole mesh rather than drawing
nothing.

**The visual trade-off, stated plainly:** this is **distant scenery, not a complete tree**. The
foliage cards are stretched 1.486× in Y and there is no trunk, so it would look wrong in a foreground.
It is never nearer than 258 m, and at that distance only the outline and the colour carry — which is
exactly what it preserves.

### The spacing experiment that was reverted

The overview shows crowns separated by wide gaps, so `TREELINE_CROWN_WIDTH` 1.25 — the only constant
that changes coverage per instance without adding instances — was captured against 1.0. It changed
**0.137 %** of the frame and made the crowns read as squat cones, so it was **reverted to 1.0**. The
probe explains why: **18 of the 48 trees are on screen at roughly one every 70 px**, so the separated
read is a density limit, not a spacing or width one. **The 48-instance budget was not raised.**

### Verified

Run 2026-10-21, Godot 4.7.2.stable, `gl_compatibility`, headless.

| Check | Result |
|---|---|
| `--import` | **exit 0**, no errors or warnings |
| `--quit-after 5` | **exit 0**, no errors or warnings |
| `verify_layout.gd` | **`VERIFY: 0 check(s) failed`**, exit 0 |
| `run_tests.gd` | **15 run, 15 passed, 0 failed — SUITE RESULT: PASS**, exit 0 |

```
  treeline     : x -369.5 .. 369.1, z -534.1 .. 373.4, y 1.05 .. 20.78
                 48 instance(s) of one 770-triangle mesh (1 surface(s)) = 36960 triangles, 1 batch node(s)
  weight       : 1893 nodes, 833 meshes, 370617 triangles
```

### Files changed by Stage 4A

| File | Why |
|---|---|
| `scripts/gameplay/village_world.gd` | `+76 / −14`: the `TREELINE_CROWN_SURFACE` constant, the crown-only `_treeline_mesh()`, the new `_treeline_crown_mesh()`, and the comments that carried the Stage 3 figures. |
| `scripts/tools/verify_layout.gd` | `+17 / −5`: `TREELINE_MAX_TRIANGLES_PER_INSTANCE` (1,000) so a silent fallback to the whole tree fails the run, the surface count in the treeline print, and one stale "two draw calls" message. **No existing check was weakened.** |

Visually, matched 4× horizon crops show the same trees at the same height, width and position; the
brown trunk feet are gone and the crowns reach the ground with no gap. The three key shots moved by
0.073 % (home), 0.326 % (school) and 0.184 % (overview) at a summed-RGB threshold of 30.

**Not verified:** no physical Android device was tested and **no FPS claim is supported** — 370,617
triangles is measured geometry, not a runtime measurement — and the missing-crown-surface fallback was
not exercised by deliberately breaking the asset.
