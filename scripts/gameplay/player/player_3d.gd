class_name Player3D
extends CharacterBody3D
## Learner avatar for the 3D village world.
##
## The Kenney characterMedium is the approved primary learner avatar: an imported CC0
## character renders under GL Compatibility, its separately-imported animation set plays
## without a retargeting step, WASD/arrow input drives it, an on-screen D-pad drives the
## same code path for touch, and a grounded jump obeys gravity and the floor collider.
##
## See docs/DECISION_RUN_ONLY_LOCOMOTION.md for the documented decision on run-only ground
## locomotion. That decision covers the walk cycle, not the jump: a grounded jump remains part
## of the avatar and is driven by SPACE, the HUD's JUMP button, or `external_jump`.

const GRAVITY: float = 26.0
## The Girl-only hair layer. The scene is instantiated under a BoneAttachment3D on the
## Head bone; it is never added to the Boy, and it carries no gameplay behaviour.
const GIRL_HAIR_SCENE: PackedScene = preload("res://scenes/gameplay/player/GirlHair.tscn")
const GIRL_SKIRT_SCENE: PackedScene = preload("res://scenes/gameplay/player/GirlSkirt.tscn")
const BACKPACK_SCENE: PackedScene = preload("res://scenes/gameplay/player/CharacterBackpack.tscn")
const SOMBRERO_SCENE: PackedScene = preload("res://scenes/gameplay/player/CharacterSombrero.tscn")
const BASEBALL_CAP_SCENE: PackedScene = preload("res://scenes/gameplay/player/CharacterBaseballCap.tscn")
## Ground speeds, taken from the gait the packs actually ship rather than from feel.
##
## The walk was 5.0 m/s once, tuned for responsiveness, and that cannot be a natural walk:
## cadence is speed / step length, and the authored step is 0.60 m, so 5.0 m/s forces
## 5.0 / 0.60 = 8.33 steps/s against a natural 1.8-2.2. No amount of pose work hides that -- the
## legs visibly scurry. 2.0 m/s over the same 0.60 m step gives a 0.60 s cycle (3.33 steps/s),
## the fastest gait this rig can walk without shortening its step or leaving the ground, and a
## 25% increase on the 1.6 m/s it shipped at. 6.0 m/s is not a walk on this rig at all: it needs
## either a 2.25 m stride or ten steps a second.
## RUN is 10.0: the run clip cadence-locks (up to `CADENCE_MAX` 4.5x) so its feet plant, and
## `ACCELERATION` stays on a firm ramp so the feet plant between strides. The authored run clip
## measures 2.5061 m/s, so 10.0 m/s asks for 3.99x playback -- inside the band with a little
## headroom, and the same planted-foot rule as the old 8.0 m/s run (3.19x).
##
## The walk's legs are authored in-engine at the stride and cycle that make it planted at exactly
## this speed (`WalkCycleAuthor`), so the clip measures 2.0 m/s as its own ground speed and the
## lock plays it at 1x -- no retime, and no residual slide left behind.
## `WALK_CLIP_MAX_RATE` stays as a ceiling for a rig that ships its own, slower walk clip.
const WALK_SPEED: float = 2.0
const RUN_SPEED: float = 10.0
## Slight bump from 14 so the new higher target speeds are reached in a fraction of a second rather
## than the ~half second the old pair needed. Still a firm (not instant) ramp, so the avatar
## plants between strides instead of snapping.
const ACCELERATION: float = 18.0
## Stop rate while no movement is commanded (thumb released): faster than the
## launch ramp so the avatar halts promptly instead of coasting. Gear-release
## down-ramps while still commanded keep ACCELERATION (hand-over behaviour).
const DECELERATION: float = 36.0
const TURN_LERP: float = 12.0
## First-person look (Phase 11D): pitch clamp (+-75 degrees, comfortable for
## child learners; prevents full-body flipping) and drag sensitivity matched
## to the third-person rig's look_sensitivity so both modes turn alike.
const FP_PITCH_LIMIT: float = 1.309
const FP_LOOK_SENSITIVITY_DEG: float = 0.16
const MOVING_THRESHOLD: float = 0.35

## v^2 / 2g with the gravity above puts the apex at about 1.35 m -- a hop a child would
## clear comfortably, and low enough that the follow camera does not have to lurch.
const JUMP_VELOCITY: float = 8.4

## --- water ----------------------------------------------------------------
## The spring's basin reports its own depth (see `WaterVolume3D`). The avatar wades while the floor
## is close under its feet and floats once the water is deep enough to hold it up, so the same
## volume answers both states and there is no second area to keep in sync.
##
## The swimming speed is deliberately well under the walking speed: a child pushing through water
## covers about 70% of the ground they would on grass -- 1.1 m/s against WALK_SPEED 2.0.
const SWIM_SPEED: float = 1.1
## Wading is slower than walking but not as slow as swimming: 1.3 m/s against WALK_SPEED 2.0,
## keeping walk > wade > swim. RUN never applies in water.
const WADE_SPEED: float = 1.3
## How quickly the horizontal velocity is driven toward the swim/wade target. Lower than on land:
## water has drag.
const WATER_ACCELERATION: float = 9.0
## Buoyancy is a proportional pull toward the float line, clamped to a sane rise/sink rate and
## accelerated into so the avatar eases up rather than snapping to the surface.
const SWIM_LIFT_ACCELERATION: float = 14.0
const SWIM_SINK_ACCELERATION: float = 18.0
const SWIM_MAX_RISE: float = 2.2
const SWIM_MAX_SINK: float = 2.8
## A slow vertical bob while floating, so the avatar reads as held up by the water rather than
## parked at a height.
const SWIM_BOB_AMPLITUDE: float = 0.025
const SWIM_BOB_SPEED: float = 2.1
## Turning in water is slower than on land.
const SWIM_TURN_LERP: float = 7.0
## How far below the waterline the body rides while the horizontal swim clip plays. The authored
## cycle lays the avatar out flat at hip height, which is exactly the waterline, so the body would
## otherwise float on top of the sheet like a plank: this drops it in until the torso is in the
## water, the back breaks the surface and the recovering arm clears it. Eased like the lean.
## Tuned against `swim_pose_check`, which prints the waterline offset of the hips, the head and
## each hand: the hips ride just under the sheet and the head a little above it.
const SWIM_BODY_SUBMERGE: float = 0.10
## How far below the waterline the body rides while the *float* plays. The float sits up out of the
## swimming line (see `SwimCycleAuthor.FLOAT_PITCH`), so it has to ride deeper than the prone
## stroke: the chest and face stay clear of the sheet, the hips sink under it, and the legs hang
## into the pool instead of skimming the surface. Eased between the two, so releasing or grabbing
## the pad settles the body rather than teleporting it.
const FLOAT_BODY_SUBMERGE: float = 0.16
## The stand-in for a rig the authored swim cannot be built on: the walk cycle, slowed, and not
## cadence-locked to the ground speed (there is no ground). See `_play_swim_clip()`.
const SWIM_CLIP_SPEED: float = 0.80
const SWIM_CLIP_LOW: float = 0.55
## Forward lean of the whole model while swimming, in radians.
const SWIM_LEAN: float = 0.16
const SWIM_LEAN_RATE: float = 1.1
## How long the crossfade between the stroke and the float takes. Longer than `ANIM_BLEND`: the two
## are different postures, not two strides of one gait, so the child has to sit up, drop the arms
## and let the legs hang over about a quarter of a second. Anything shorter snaps the body upright,
## anything much longer leaves the crawl pose hanging after the learner has let go.
const SWIM_BLEND: float = 0.28

## --- locomotion cadence ------------------------------------------------------
## Every ground clip is authored for one particular ground speed. Playing it at exactly 1x while
## the avatar travels at a different speed is what makes the feet skate: the planted foot is
## driven backwards at the clip's speed, not the avatar's. `_measure_clip_ground_speed()` reads
## the authored speed out of the clip itself, and the playback is scaled by speed / authored so
## the planted foot stands still in the world -- which is the whole of "no foot sliding".
const CADENCE_MIN: float = 0.45
## Raised from 1.9 to 4.0 when RUN was 8.0 m/s (authored 2.52 -> ~3.19x playback), because the old
## cap clamped the cadence in the middle and left the feet skating. Raised again to 4.5 for
## RUN_SPEED 10.0: the shipped run needs ~3.99x, which is inside this band. The run state now has
## its own, deliberately lower ceiling (`RUN_CADENCE_MAX`) so the original clip's cadence stays
## readable; this constant remains the outer safety band for the wade and any uncapped gait. The
## authored walk measures its own WALK_SPEED off the clip and therefore plays at 1x, well inside
## the band.
const CADENCE_MAX: float = 4.5
## Ceiling on the *run* clip's playback rate, applied independently of the ground speed.
##
## The shipped `Root|Run` clip measures 2.5061 m/s as its own ground speed, so 10.0 m/s asks for
## a 3.99x playback: a 0.167 s cycle and about 12 steps/s. The clip's poses are built for a
## deliberate run, and at 3.99x the leg and arm swing read as frantic. This ceiling slows the
## original clip to 3.25x -- a 0.205 s cycle, about 9.75 steps/s -- without replacing its poses,
## its arm synchronization or its vertical movement (the hips and head stay flat across the cycle).
##
## The measured cost is foot slide: the planted ankle travels at `authored * rate` while the
## avatar travels at RUN_SPEED, so it glides by `RUN_SPEED - authored * rate` = 1.855 m/s (18.6%
## of the ground covered) and about 0.123 m per stance. That is the unavoidable trade at a fixed
## 10.0 m/s: eliminating it requires a longer stride in the poses (a different gait) or a lower
## run speed. The slide is kept visible in `cadence_report()` and asserted by the focused run test
## rather than hidden. Only the run state is capped; walk, jog and wade are untouched.
const RUN_CADENCE_MAX: float = 3.25
## Ceiling on the *walk* clip's playback rate, applied independently of the ground speed.
##
## It does not bind on the Kenney rigs. Their walk is authored in-engine so that the planted foot
## stands still at WALK_SPEED, which makes the clip measure 2.0 m/s as its own ground speed and
## the lock ask for 1x -- a 0.60 s cycle and 3.33 steps/s.
##
## A rig that ships its own slower walk is the case this exists for. Cadence locking alone would
## force such a clip to the lock's 3.0x at the old 5.0 m/s run hand-over, which reads as a run.
## Capping the playback keeps the steps readable and accepts the measured cost: the planted foot
## then glides by (travel - authored * rate). On the old 1.57 m/s run-derived clip that was
## 5.0 - 3.14 = 1.86 m/s, about 37% of the ground covered -- which is exactly why the walk is now
## authored as a gait instead of being retimed.
##
## The authored walk is retimed by the lock to speed / 2.0, so at the old 5.0 m/s run hand-over it
## asks for only 2.5x and sits well under this ceiling: there is no speed band where the walk
## clip is capped and sliding.
const WALK_CLIP_MAX_RATE: float = 3.0
## Poses sampled per cycle while measuring. A foot's contact window is a fraction of a cycle, so
## this has to be fine enough that the planted band holds several samples.
const CADENCE_SAMPLES: int = 48
## How close to the lowest point it reaches in a cycle an ankle has to be to count as planted, in
## world metres. This is the whole definition of contact used by the measurement and by the
## play-through harness's runtime check: no clip name and no assumed gait fraction, just where the
## ankle actually is. 0.03 m is under the 0.1 m an ankle joint sits at.
const PLANT_HEIGHT: float = 0.03
## A measured authored speed outside this band means the measurement is not trustworthy, and the
## clip is played unmodified rather than cadence-locked to a garbage number.
const MIN_AUTHORED_SPEED: float = 0.30
const MAX_AUTHORED_SPEED: float = 14.0
## How high above the ground a bone has to stay, as a fraction of standing height, to stop being
## part of a foot. Measured on the staged rigs: the ankle joint's lowest point sits 0.10 m up on
## Kenney's character and 0.09 m up on KayKit's, while the knee's lowest is 0.30 m up on both, so
## this threshold separates the ankle from the shin with room to spare on either side.
const FOOT_CLUSTER_HEIGHT: float = 0.10
## Short crossfade between locomotion states so the avatar never snaps from one pose to
## another. Kept short: a long blend reads as sliding through poses, which is worse than a
## clean cut on a low-poly child avatar.
const ANIM_BLEND: float = 0.15
## How far a bone has to rotate across a cycle to count as driven by the clip, in radians.
const MOVING_BONE_ANGLE: float = 0.0087
## Poses sampled while scanning the rig for its feet, per cycle.
const RIG_SAMPLES: int = 12
## Name given to the synthesized gait. Already present in WALK_CLIPS, so nothing else changes.
const SYNTH_WALK_NAME: String = "Walk"
## How far one ankle travels over the ground during a single stance, in metres, for the authored
## walk. Shorter than the rig's absolute reach (0.66 m) on purpose: a 0.66 m step forces an 8 cm
## pelvis drop, which reads as hopping. 0.60 m keeps the pelvis travel at ~7 cm while the foot
## still plants with zero solve error. The cadence follows from it -- at WALK_SPEED 2.0 that is
## 2.0 / 0.60 = 3.33 steps/s, a brisk but real walking cadence.
const WALK_STRIDE: float = 0.55
const TRAVEL_STRIDE: float = 0.60

## --- dedicated slow walk -----------------------------------------------------
## A second, deliberately slower gait for the walk mode, authored by the same solver as `Walk`.
## At 1.2 m/s a 0.55 m step gives a 0.917 s cycle (2.18 steps/s), a relaxed walking cadence on
## this rig; the travel gait at 2.0 m/s runs 3.33 steps/s. The travel clip and its whole authoring
## path stay exactly as they are; this is an additive sibling.
const STROLL_SPEED: float = 1.2
const STROLL_STRIDE: float = 0.55
## Name given to the slow gait. Kept out of `WALK_CLIPS` on purpose: the 120-assertion walk test
## resolves the travel gait through that list, and adding this clip there could change which clip
## that test gets depending on library order.
const STROLL_CLIP_NAME: String = "WalkStroll"
const STROLL_CLIPS: Array[String] = ["WalkStroll"]
## The speed where the slow walk hands over to the travel gait, and back: the midpoint between the
## two cruise speeds, so the switch always happens while both clips are inside their own playback
## range (WalkStroll up to 1.6 / 1.2 = 1.33x, Walk from 1.6 / 2.0 = 0.80x) and neither foot
## slides through the crossfade. It must sit below WALK_SPEED, or the hand-over speed would be
## unreachable and the slow clip would never let go of the travel walk.
const STROLL_TO_JOG_SPEED: float = (STROLL_SPEED + WALK_SPEED) * 0.5
## The slow walk's arms are retimed from the run like the travel walk's, but a walk swings them
## less than a run. 0.55 is the same idea as the travel walk's 0.40, taken further.
const STROLL_IDLE_BLEND: float = 0.55

## --- optional jog ------------------------------------------------------------
## The middle gear between the travel walk and the sprint, authored by the same solver as the two
## walks. 3.5 m/s sits inside the requested 3.5-4.0 band and is as fast as this rig can jog before
## the gait stops reading as a jog at all.
##
## A jog is not a walk with a longer step: it has a flight phase, both feet off the ground. The legs
## are authored at `JOG_DUTY` 0.32, so each foot is down 32% of the cycle and 36% of the cycle has
## neither foot down. That is what keeps the cadence real: 0.66 m of stance at 3.5 m/s is a 0.589 s
## cycle (3.4 steps/s, 204 steps/min), where the walk's duty 0.5 would need 5.3 steps/s -- the
## scurry the walk speed was already reduced to avoid. The stance still travels at exactly the
## travel speed, so the clip measures 3.5 m/s as its own ground speed and the cadence lock plays
## it at 1x.
##
## A rig that ships its own walk clip is not touched by `_synthesize_walk`, so it gets no authored
## jog either: the jog tier falls back to that rig's own run clip and is still cadence-locked.
const JOG_SPEED: float = 3.5
const JOG_STRIDE: float = 0.66
const JOG_DUTY: float = 0.32
## Name given to the jog gait. Kept out of `WALK_CLIPS` and `RUN_CLIPS` on purpose: the walk suite
## resolves the travel gait through `WALK_CLIPS`, and the sprint suite through `RUN_CLIPS`.
const JOG_CLIP_NAME: String = "WalkJog"
const JOG_CLIPS: Array[String] = ["WalkJog"]
## A jog's arms swing wider than a walk's and narrower than a sprint's, so the run-derived upper
## body keeps more of its own motion than the travel walk's 0.40 idle blend: 0.22.
const JOG_IDLE_BLEND: float = 0.22
## The speed where the jog hands over to the travel walk, and back: the midpoint between the two
## cruise speeds, so the switch happens while both clips are inside their own playback band (Walk
## up to 2.75 / 2.0 = 1.38x, WalkJog from 2.75 / 3.5 = 0.79x) and neither foot slides through the
## crossfade.
const WALK_TO_JOG_SPEED: float = (WALK_SPEED + JOG_SPEED) * 0.5
## ...and the jog/sprint midpoint (3.5 and 10.0 -> 6.75), for the same reason: the run is authored
## at a measured 2.5061 m/s, so at the hand-over it plays at 2.69x and the jog at 1.93x, both well
## inside `CADENCE_MAX`.
const JOG_TO_SPRINT_SPEED: float = (JOG_SPEED + RUN_SPEED) * 0.5

## Preference order per state. Godot silently ignores a missing clip, so each state names
## every spelling the imported packs use, and a state with a fallback list stays animated
## rather than freezing when its own clip is absent. That matters here: Kenney's free tier
## ships idle/run/jump only, so the walk state legitimately falls through to run.
const IDLE_CLIPS: Array[String] = ["Idle_A", "Idle", "Idle_B", "Idle_No"]
const WALK_CLIPS: Array[String] = ["Walking_A", "Walk", "Walking_B", "Walking_C", "Walk_Fwd"]
const RUN_CLIPS: Array[String] = ["Running_A", "Run", "Running_B", "Jog_Fwd"]
const JUMP_CLIPS: Array[String] = [
	"Jump_Start", "Jump_Idle", "Jump_Full_Short", "Jump_Full_Long", "Jump", "Jump_Land",
]
## The swim clips: `SwimForward` / `SwimIdle` are authored on this rig at load time by
## `SwimCycleAuthor` (see `_add_swim_clips`), and the extra spellings cover a rig that ships its
## own swim clip. These are preferred over the walk stand-in below.
const SWIM_IDLE_CLIPS: Array[String] = ["SwimIdle", "Idle_Swim", "Swim_Idle"]
const SWIM_CLIPS: Array[String] = ["SwimForward", "Swim", "Swim_Fwd", "SwimFwd"]

## Set by the village scene from the on-screen pad. Kept as plain properties rather than
## signals so the prototype has no ordering dependency between the two scripts.
var external_direction: Vector2 = Vector2.ZERO
## True while a finger owns the village joystick, even inside its dead zone
## (direction zero). Set by the village beside external_direction; false for
## keyboard-only play, which keeps the release-clears-latch behaviour.
var external_touch_active: bool = false
var external_jump: bool = false
## Touch has no SHIFT key, so the on-screen RUN toggle drives the same sprint path. Without
## this a tablet learner could never reach RUN_SPEED.
var external_sprint: bool = false
## Touch has no ALT key, so the on-screen JOG toggle drives the same jog path. Kept as a plain
## property for the same reason as `external_sprint`: no ordering dependency.
var external_jog: bool = false
## Touch has no CTRL key either, so the walk mode's toggle drives this same slow-walk path.
## Kept as a plain property for the same reason as `external_sprint`: no ordering dependency.
var external_walk: bool = false
## Direction from the learner to the camera, set by the village from its orbit rig. The pad's
## UP arrow and the keyboard's forward key must both walk away from the camera, not along a
## fixed world axis, once the learner has dragged the view around. Zero is the shipped
## behind-the-avatar stance, so a player used without a camera keeps world-relative controls.
var camera_yaw: float = 0.0
## Movement reference frame (Phase 11B): touch steering refreshes it from
## the active camera every tick (_update_live_move_basis); keyboard keeps
## the onset capture in _base_right/_base_fwd, held while its command stays
## active (see _physics_process). The former front gate is gone: with a
## live touch basis there is no second frame for it to flip between.
var _move_right: Vector3 = Vector3.RIGHT
var _move_fwd: Vector3 = Vector3(0.0, 0.0, -1.0)
var _move_ref_active: bool = false
var _base_right: Vector3 = Vector3.RIGHT
var _base_fwd: Vector3 = Vector3(0.0, 0.0, -1.0)

@export var character_key: String = "kenney_medium"
@export var control_enabled: bool = true
@export var face_movement: bool = true
## Display figures stand on pedestals, have no collision shape, and must not be marched
## down through the ground by gravity.
@export var simulate_physics: bool = true
## Optional ModelLibrary.SKINS key. Only Kenney's packs need one: their FBX exports carry no
## material, so the character is a white mannequin until a skin texture is applied. The
## production village assigns this from CharacterProfiles; NPCs clear it so their own
## embedded KayKit textures are not overridden.
@export var skin_key: String = "kenney_skater_male"
## Optional Girl-only 3D hair style. Empty for the Boy and for every NPC. The current
## value, `girl_long`, adds the separate low-poly hair mesh from GirlHair.tscn to the
## Head bone without changing the Kenney mesh, skeleton or animation set.
@export var hair_style: String = ""
## Girl-only school skirt. Empty for the Boy; when `wear_skirt` is true the
## separate low-poly pleated skirt mesh from GirlSkirt.tscn is attached to the Hips
## bone without changing the Kenney mesh, skeleton or animation set.
@export var wear_skirt: bool = false
## Shared school backpack from CharacterBackpack.tscn. NPC avatars leave this off so
## their KayKit meshes stay unmodified. The colour comes from CharacterProfiles.
@export var wear_backpack: bool = false
@export var backpack_color: Color = Color(0.12, 0.36, 0.72)
@export var backpack_accent_color: Color = Color(0.09, 0.26, 0.56)
## Shared straw sombrero from CharacterSombrero.tscn. NPC avatars leave this off.
@export var wear_sombrero: bool = false
@export var sombrero_band_color: Color = Color(0.949, 0.439, 0.541)
## Boy's baseball cap from CharacterBaseballCap.tscn. NPC avatars leave this off.
@export var wear_baseball_cap: bool = false
@export var cap_crown_color: Color = Color(0.22, 0.42, 0.76)
@export var cap_panel_color: Color = Color(0.78, 0.18, 0.18)
@export var cap_brim_color: Color = Color(0.18, 0.36, 0.70)
@export var cap_emblem_color: Color = Color(0.95, 0.78, 0.15)
## Corrects a pack whose native scale is not in metres. Recorded per character in the
## prototype report; left at 1.0 for every pack checked so far.
@export var model_scale: float = 1.0
## Optional gate for a scene that has to suppress jumping, such as a prompt that owns the
## action key. `VillageWorld` leaves it true and resolves SPACE's `jump`/`interact` overlap
## in `_update_interaction()` instead.
@export var jump_enabled: bool = true
## NPC display figures idle on the spot and never run the gait solver. The solver samples
## every locomotion clip on the rig, which is wasted work for a character whose only clip is
## Idle. Leave true for anything the learner can drive.
@export var analyze_gait: bool = true

## One prepared library per character rig. Boy and Girl share the same Kenney 58-bone rig
## and animation files, and the two KayKit NPCs share their 23-bone rig, so building the
## merged, rebased and synthesised library more than once was duplicate work and duplicate
## memory. The library is read-only after install.
## Increment this version when WalkCycleAuthor, SwimCycleAuthor or synthesis logic changes to
## invalidate caches.
## Bumped to 25: SwimForward now uses the target-rig authored alternating crawl instead of the
## baked symmetric two-arm reference clip, whose hands move in lockstep and read as both arms
## swinging backward together.
## Bumped to 26: cache key hardened with bone count and a gait-constant fingerprint, the swim
## clip list is restored on cache hits, locomotion loops freeze before publish, and the caches
## are bounded (LIBRARY_CACHE_MAX) with hit/miss counters (library_cache_report()).
const LIBRARY_VERSION: int = 26
## Bounded retention for prepared libraries. Four covers the Kenney learner rig, both KayKit
## NPC rigs and one spare; evicting only drops the cache reference (live players keep theirs),
## so novel (rig x scale) combinations in tools/tests cannot grow the caches without bound.
const LIBRARY_CACHE_MAX: int = 4
static var _animation_library_cache: Dictionary = {}
static var _cadence_cache: Dictionary = {}
static var _authoring_cache: Dictionary = {}
static var _library_hits: int = 0
static var _library_misses: int = 0
static var _cadence_hits: int = 0
static var _cadence_misses: int = 0

var _model_root: Node3D
var _skeleton: Skeleton3D
var _animation_player: AnimationPlayer
var _hair_attachment: BoneAttachment3D
var _skirt_attachment: BoneAttachment3D
var _backpack_attachment: BoneAttachment3D
var _sombrero_attachment: BoneAttachment3D
var _cap_attachment: BoneAttachment3D
var _current_clip: String = ""
## --- water state -----------------------------------------------------------
## The volume the avatar is over right now, or null on dry land. Refreshed every physics step.
var _water_volume: WaterVolume3D = null
## Cached water volumes, rebuilt only when a cached one stops being valid.
var _water_cache: Array[WaterVolume3D] = []
## World height of the water sheet under the avatar (only meaningful inside a volume).
var water_surface_y: float = 0.0
## Depth of the water the avatar is standing over, in metres. Zero on dry land.
var water_depth: float = 0.0
## Floating: the water is deep enough to hold the avatar up.
var is_swimming: bool = false
## Standing on the bed with the water over the feet, but not deep enough to float in.
var is_wading: bool = false
## Whether the learner is actually asking to swim right now. The water clip is chosen from this,
## not from planar speed: coasting after the pad is released must not keep the crawl running,
## and pushing off from rest must start the stroke without waiting for velocity to build up.
var _swim_input_active: bool = false
var _swim_bob_time: float = 0.0
var _lean_applied: float = 0.0
## Vertical lift applied to the model root while the horizontal swim clip plays, so the body
## sits at the surface instead of a metre under it. Eased like the lean.
var _swim_lift_applied: float = 0.0
## Short names of the swim clips this file authored on the rig (see `SwimCycleAuthor`). A clip in
## here already lays the body out flat, so it rides at the waterline instead of standing in it.
var _authored_swim_clips: Array[String] = []
var _jump_was_down: bool = false
var _jump_count: int = 0
## One-shot request raised by the HUD's JUMP button. It is consumed by the next grounded
## physics step, so a tap is never lost to the order of input and physics frames and a held
## button can never turn into a repeated hop.
var _jump_queued: bool = false
## Highest point reached since the last take-off, for the jump verification pass.
var _apex_y: float = 0.0
var _was_airborne: bool = false
## One-shot flag raised on the physics frame in which the avatar first becomes grounded again
## after an airborne stretch, so `_update_animation` can re-seat the new clip at its starting frame.
## Different from `_was_airborne`: `_was_airborne` is cleared immediately, so a flag surviving into
## `_update_animation` has to be its own field.
var _just_landed: bool = false
## Only used by the airborne->grounded transition. Holds the idle clip for a tiny window
## (about a tenth of a second) so that the gait clip's first stride begins on an upright stance
## frame rather than mid-crouch from the jump's last pose.
var _post_landing_idle_until: int = 0
## Clip id -> ground speed the clip is authored for, in m/s at speed_scale 1. Only the ground
## locomotion clips are in here: the idle must not be slowed down to 0.35x while standing still.
var _ground_speeds: Dictionary = {}
## Clip id -> the raw measurement, including the ones rejected by the sanity band, so
## `gait_report()` can print why a clip was not cadence-locked.
var _authored_speeds: Dictionary = {}
## What the authored walk measured when it was built, for `walk_authoring_report()`.
var _walk_authoring: Dictionary = {}
## What the authored slow walk measured. Kept separately so the travel walk's report is never overwritten.
var _stroll_authoring: Dictionary = {}
## What the authored jog measured. Kept separately for the same reason.
var _jog_authoring: Dictionary = {}
## Ankle, knee-parent and hip bones of both legs, found from the rig's own rest pose.
var _foot_bones: Array[int] = []
var _knee_bones: Array[int] = []
var _hip_bones: Array[int] = []
## The pelvis the legs hang from; the frame the feet's travel is measured in.
var _hips_bone: int = -1
## Rest height of the hips bone in the skeleton's own space, in metres before model_scale. Used
## to lift the horizontal swim clip so the body floats at the surface.
var _hips_rest_height: float = 1.0
## Set when the gait measurement passed its own sanity checks and cadence locking is in use.
var _cadence_measured: bool = false
var _cache_key: String = ""
var _clip_names_cache: PackedStringArray = PackedStringArray()
var _clip_names_cached: bool = false
var _animations_installed: bool = false
## First-person camera (Phase 11D). Test-mode only for now: the inspector
## export below starts the village in first person when checked; production
## default (false) is the existing third-person follow camera. No save data
## is involved either way. The HUD toggle arrives in a later phase.
@export var first_person_test_start: bool = false
var first_person_active: bool = false
var _head_pivot: Node3D = null
var _fp_camera: Camera3D = null
var _fp_pitch: float = 0.0


func _ready() -> void:
	# Idempotent: the village also installs these. Called here so a bare Player3D
	# dropped into any scene cannot query a missing action.
	GameInput.install()
	_build_model()
	_setup_first_person()

func _build_model() -> void:
	print("[WQ-START] Player3D._build_model key=%s skin=%s cap=%s gait=%s" % [
		character_key, skin_key, str(wear_baseball_cap), str(analyze_gait)])
	var packed: PackedScene = ModelLibrary.character(character_key)
	if packed == null:
		push_error("Player3D: no model for '%s'" % character_key)
		return
	_model_root = Node3D.new()
	_model_root.name = "Model"
	_model_root.scale = Vector3.ONE * model_scale
	add_child(_model_root)
	var visual: Node = packed.instantiate()
	_model_root.add_child(visual)
	_skeleton = ModelLibrary.find_node_of_class(visual, "Skeleton3D") as Skeleton3D
	_apply_skin(visual)
	_attach_hair()
	_attach_skirt()
	_attach_accessories()
	print("[WQ-START] Player3D accessories done key=%s" % character_key)
	_install_animations(visual)
	print("[WQ-START] Player3D animations done key=%s" % character_key)


## First-person camera setup (Phase 11D): measures the eye height from the
## actual Head bone rest pose in world space (both avatars measure ~1.21 m;
## their model-root offsets differ, so no fixed height is assumed), parks the
## pivot there with a small forward offset, and rotates it 180 degrees so the
## camera looks along the model's facing (+Z) instead of backward (-Z).
## The pivot is a plain Node3D child -- never bone-attached -- so animation
## sway cannot move the camera. The head itself sits inside the near plane
## (0.05 m) and backface-culled, so no visibility layers are needed and the
## torso/arms stay visible when looking down.
func _setup_first_person() -> void:
	_head_pivot = get_node_or_null("HeadPivot") as Node3D
	_fp_camera = get_node_or_null("HeadPivot/FirstPersonCamera") as Camera3D
	if _head_pivot == null or _fp_camera == null:
		return
	# The first Camera3D to enter the tree auto-activates, and the Player
	# subtree enters before CameraRig -- so explicitly park this camera
	# inactive unless test-start (below) turns it on. The rig camera carries
	# current=true in the scene, so third person stays the default view.
	_fp_camera.current = false
	_head_pivot.rotation.y = PI
	if _skeleton != null:
		var head_bone: int = _skeleton.find_bone("Head")
		if head_bone >= 0:
			var head_global: Vector3 = _skeleton.to_global(
				_skeleton.get_bone_global_rest(head_bone).origin)
			_head_pivot.position = Vector3(0.0, head_global.y - global_position.y, 0.05)
	if first_person_test_start:
		set_first_person_active(true)


## Switches between the village third-person rig camera and the first-person
## camera. Exactly one camera is current at a time; position, velocity,
## gears, and save state are untouched (same CharacterBody3D throughout).
## The rig's orbit state is preserved across the switch; on return its
## follow resumes from the player's current position via resume_follow().
func set_first_person_active(active: bool) -> void:
	if _fp_camera == null:
		_setup_first_person()
	if _fp_camera == null:
		return
	first_person_active = active
	# Layered headwear (hair/cap/sombrero BoneAttachments) would intrude into
	# the eye-level view; the skinned head itself is clipped by the near
	# plane and backface-culled, so only these attachments need hiding.
	# Restored verbatim on return to third person.
	for attachment: BoneAttachment3D in [_hair_attachment, _cap_attachment, _sombrero_attachment]:
		if attachment != null and is_instance_valid(attachment):
			attachment.visible = not active
	var rig: Node = get_parent().get_node_or_null("CameraRig") if get_parent() != null else null
	if active:
		_fp_pitch = 0.0
		if _head_pivot != null:
			_head_pivot.rotation.x = 0.0
		_fp_camera.current = true
		if rig != null:
			rig.set("follow_paused", true)
	else:
		_fp_camera.current = false
		var tp_camera: Camera3D = get_parent().get_node_or_null("CameraRig/Camera3D") as Camera3D \
			if get_parent() != null else null
		if tp_camera != null:
			tp_camera.current = true
		if rig != null and rig.has_method("resume_follow"):
			rig.call("resume_follow")


## First-person look input, routed from the rig's look_by_pixels while FP is
## active: horizontal drag turns the BODY yaw (Minecraft-style), vertical
## drag pitches the head pivot, clamped to comfortable limits.
func fp_look_by_pixels(delta: Vector2) -> void:
	if not first_person_active or _head_pivot == null:
		return
	rotation.y = wrapf(
		rotation.y - deg_to_rad(delta.x * FP_LOOK_SENSITIVITY_DEG), -PI, PI)
	_fp_pitch = clampf(
		_fp_pitch - deg_to_rad(delta.y * FP_LOOK_SENSITIVITY_DEG),
		-FP_PITCH_LIMIT, FP_PITCH_LIMIT)
	_head_pivot.rotation.x = _fp_pitch


## Adds the Girl's separate hair layer to the Head bone. The Boy has `hair_style == ""`
## and never reaches this path. If a future rig has no Head bone the avatar still loads
## cleanly; the failure is reported instead of quietly attaching the hair to the root.
func _attach_hair() -> void:
	if hair_style == "":
		return
	if _skeleton == null:
		push_warning("Player3D: hair style '%s' requested but the rig has no Skeleton3D." % hair_style)
		return
	var head_bone: int = _skeleton.find_bone("Head")
	if head_bone < 0:
		push_warning("Player3D: hair style '%s' requested but the rig has no Head bone." % hair_style)
		return
	_hair_attachment = BoneAttachment3D.new()
	_hair_attachment.name = "HairAttachment"
	_hair_attachment.bone_name = "Head"
	_skeleton.add_child(_hair_attachment)
	_hair_attachment.bone_idx = head_bone
	var hair: Node3D = GIRL_HAIR_SCENE.instantiate() as Node3D
	if hair == null:
		push_warning("Player3D: GirlHair.tscn did not instantiate as Node3D.")
		return
	hair.name = "GirlHair"
	_hair_attachment.add_child(hair)

## Adds the Girl's separate school skirt layer to the Hips bone.
## The Boy has `wear_skirt == false` and never reaches this path.
## If a future rig has no Hips bone the avatar still loads cleanly; the failure
## is reported instead of quietly attaching the skirt to the root.
func _attach_skirt() -> void:
	if not wear_skirt:
		return
	if _skeleton == null:
		push_warning("Player3D: skirt requested but the rig has no Skeleton3D.")
		return
	var hips_bone: int = _skeleton.find_bone("Hips")
	if hips_bone < 0:
		push_warning("Player3D: skirt requested but the rig has no Hips bone.")
		return
	_skirt_attachment = BoneAttachment3D.new()
	_skirt_attachment.name = "SkirtAttachment"
	_skirt_attachment.bone_name = "Hips"
	_skeleton.add_child(_skirt_attachment)
	_skirt_attachment.bone_idx = hips_bone
	var skirt: Node3D = GIRL_SKIRT_SCENE.instantiate() as Node3D
	if skirt == null:
		push_warning("Player3D: GirlSkirt.tscn did not instantiate as Node3D.")
		return
	skirt.name = "Skirt"
	_skirt_attachment.add_child(skirt)


## Adds the shared backpack and sombrero to the rig's bones. The Boy and Girl both call
## this; NPCs leave the toggles off. A missing bone is reported instead of attaching to
## the root, so a future rig change cannot silently move the accessories.
func _attach_accessories() -> void:
	if _skeleton == null:
		return
	if wear_backpack:
		var chest_bone: int = _skeleton.find_bone("UpperChest")
		if chest_bone < 0:
			push_warning("Player3D: backpack requested but the rig has no UpperChest bone.")
		else:
			_backpack_attachment = BoneAttachment3D.new()
			_backpack_attachment.name = "BackpackAttachment"
			_backpack_attachment.bone_name = "UpperChest"
			_skeleton.add_child(_backpack_attachment)
			_backpack_attachment.bone_idx = chest_bone
			var backpack: Node3D = BACKPACK_SCENE.instantiate() as Node3D
			if backpack == null:
				push_warning("Player3D: CharacterBackpack.tscn did not instantiate as Node3D.")
			else:
				backpack.name = "CharacterBackpack"
				backpack.set("pack_color", backpack_color)
				backpack.set("accent_color", backpack_accent_color)
				backpack.set("strap_color", backpack_accent_color.darkened(0.08))
				_backpack_attachment.add_child(backpack)
	if wear_sombrero:
		var head_bone: int = _skeleton.find_bone("Head")
		if head_bone < 0:
			push_warning("Player3D: sombrero requested but the rig has no Head bone.")
		else:
			_sombrero_attachment = BoneAttachment3D.new()
			_sombrero_attachment.name = "SombreroAttachment"
			_sombrero_attachment.bone_name = "Head"
			_skeleton.add_child(_sombrero_attachment)
			_sombrero_attachment.bone_idx = head_bone
			var sombrero: Node3D = SOMBRERO_SCENE.instantiate() as Node3D
			if sombrero == null:
				push_warning("Player3D: CharacterSombrero.tscn did not instantiate as Node3D.")
			else:
				sombrero.name = "CharacterSombrero"
				sombrero.set("band_color", sombrero_band_color)
				sombrero.set("band_dark_color", sombrero_band_color.darkened(0.22))
				_sombrero_attachment.add_child(sombrero)
	if wear_baseball_cap:
		var cap_head_bone: int = _skeleton.find_bone("Head")
		if cap_head_bone < 0:
			push_warning("Player3D: baseball cap requested but the rig has no Head bone.")
		else:
			_cap_attachment = BoneAttachment3D.new()
			_cap_attachment.name = "BaseballCapAttachment"
			_cap_attachment.bone_name = "Head"
			_skeleton.add_child(_cap_attachment)
			_cap_attachment.bone_idx = cap_head_bone
			var cap: Node3D = BASEBALL_CAP_SCENE.instantiate() as Node3D
			if cap == null:
				push_warning("Player3D: CharacterBaseballCap.tscn did not instantiate as Node3D.")
			else:
				cap.name = "CharacterBaseballCap"
				cap.set("crown_color", cap_crown_color)
				cap.set("panel_color", cap_panel_color)
				cap.set("brim_color", cap_brim_color)
				cap.set("emblem_color", cap_emblem_color)
				_cap_attachment.add_child(cap)

func _apply_skin(visual: Node) -> void:
	if skin_key == "":
		return
	var texture: Texture2D = ModelLibrary.skin(skin_key)
	if texture == null:
		return
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_texture = texture
	material.roughness = 0.9
	# Force the material to override everything, including internal shaders
	material.shading_mode = StandardMaterial3D.SHADING_MODE_PER_PIXEL
	
	for mesh_node: Node in ModelLibrary.collect_nodes_of_class(visual, "MeshInstance3D"):
		var mi = mesh_node as MeshInstance3D
		# Clear any existing material overrides to ensure the new one takes
		mi.material_override = null 
		mi.material_override = material
		# Also attempt to set surface materials for maximum compatibility
		var surface_count: int = 0
		if mi.mesh != null:
			surface_count = mi.mesh.get_surface_count()
		for i in range(surface_count):
			mi.set_surface_override_material(i, material)


func _install_animations(visual: Node) -> void:
	if _skeleton == null:
		push_warning("Player3D: '%s' has no Skeleton3D; model stays static." % character_key)
		return
	# Skin does not affect clips (merged library is keyed by rig only), so it is
	# deliberately not part of the key: boy/girl share one synthesis. Bone count and the
	# gait-constant fingerprint harden the key so a rig swap or a stride/speed retune can
	# never silently reuse clips authored for different inputs; accessories and skin stay
	# out because they never change clips.
	var gait_fingerprint: String = "%.2f:%.2f:%.2f:%.2f:%.2f:%.2f:%.2f" % [
		WALK_SPEED, TRAVEL_STRIDE, STROLL_SPEED, STROLL_STRIDE, JOG_SPEED, JOG_STRIDE, JOG_DUTY,
	]
	var cache_key: String = "%s|%s|%d|%.4f|%s|%d" % [
		character_key, _skeleton.name, _skeleton.get_bone_count(), model_scale,
		gait_fingerprint, LIBRARY_VERSION,
	]
	_cache_key = cache_key
	var library: AnimationLibrary = _animation_library_cache.get(cache_key) as AnimationLibrary
	var first_build: bool = library == null
	if first_build:
		_library_misses += 1
	else:
		_library_hits += 1
	print("Player3D: cache_key=%s first_build=%s" % [cache_key, str(first_build)])
	if first_build:
		library = ModelLibrary.merged_animation_library(character_key, _skeleton.name)
		if library.get_animation_list().is_empty():
			push_warning("Player3D: '%s' ships no animations; model stays static." % character_key)
			return
	_animation_player = AnimationPlayer.new()
	_animation_player.name = "PrototypeAnimPlayer"
	_model_root.add_child(_animation_player)
	# Clips were rebased to "<skeleton>/<bone>", so the player has to sit on the skeleton's
	# parent rather than on the character root.
	_animation_player.root_node = _animation_player.get_path_to(_skeleton.get_parent())
	_animation_player.add_animation_library("", library)
	_clip_names_cached = false
	_resolve_leg_bones()
	if first_build:
		print("Player3D: synthesizing walk for %s" % character_key)
		_synthesize_walk(library)
		print("Player3D: walk_authoring=%s" % _walk_authoring)
		print("Player3D: stroll_authoring=%s" % str(_stroll_authoring))
		print("Player3D: jog_authoring=%s" % str(_jog_authoring))
		_strip_ik_controls_from_jump(library)
		_add_swim_clips(library)
		_restore_ground_upper_body_pose(library)
		_freeze_locomotion_loops(library)
		_evict_oldest_library_entry()
		_animation_library_cache[cache_key] = library
		_authoring_cache[cache_key] = {
			"walk": _walk_authoring.duplicate(),
			"stroll": _stroll_authoring.duplicate(),
			"jog": _jog_authoring.duplicate(),
			"swim": _authored_swim_clips.duplicate(),
		}
		print("Player3D: library cached, clips=%s" % str(library.get_animation_list()))
	else:
		print("Player3D: using cached library, clips=%s" % str(library.get_animation_list()))
		if _authoring_cache.has(cache_key):
			var saved_authoring: Dictionary = _authoring_cache[cache_key] as Dictionary
			_walk_authoring = (saved_authoring.get("walk", {}) as Dictionary).duplicate()
			_stroll_authoring = (saved_authoring.get("stroll", {}) as Dictionary).duplicate()
			_jog_authoring = (saved_authoring.get("jog", {}) as Dictionary).duplicate()
			_authored_swim_clips.clear()
			for swim_clip: Variant in saved_authoring.get("swim", []) as Array:
				_authored_swim_clips.append(str(swim_clip))
	if analyze_gait:
		_measure_cadence()
	_play_first_available(IDLE_CLIPS)
	_clip_names_cache = _compute_clip_names()
	_clip_names_cached = true
	_animations_installed = true


## Freezes the locomotion loop mode on the shared library BEFORE it is published to the
## cache, so per-instance playback never mutates a shared Animation resource afterwards.
## The jump stays one-shot; see _looped_locomotion.
func _freeze_locomotion_loops(library: AnimationLibrary) -> void:
	if library == null:
		return
	for clip_id: String in library.get_animation_list():
		if _looped_locomotion(clip_id):
			var animation: Animation = library.get_animation(clip_id)
			if animation != null and animation.loop_mode != Animation.LOOP_LINEAR:
				animation.loop_mode = Animation.LOOP_LINEAR


## Drops the oldest cached library (and its authoring/cadence entries) before a new one is
## stored, keeping the static caches bounded by LIBRARY_CACHE_MAX. Live players keep their
## own reference to the resource, so eviction never frees an in-use library.
func _evict_oldest_library_entry() -> void:
	while _animation_library_cache.size() >= LIBRARY_CACHE_MAX:
		var oldest: String = str(_animation_library_cache.keys()[0])
		_animation_library_cache.erase(oldest)
		_authoring_cache.erase(oldest)
		_cadence_cache.erase(oldest)


## The Jump clip drives Kenney's IK controllers (`LeftFootCtrl`, `LeftKneeCtrl` and the mirrors)
## into a landing squish. Idle and run leave those positions at rest (their only key is a constant
## near zero), so they never restore the controllers; the character keeps the landed-squish pose
## after the switch. Stripping those tracks from Jump lets the legs and feet run off the authored
## rotations and go back to rest once the locomotion state re-enters, which is what the symptom
## needs without changing the jump's trajectory.
##
## Only controller and IK bones are removed -- the hips, spine, legs and feet keep their authored
## motion, so the jump still reads as a jump.
func _strip_ik_controls_from_jump(library: AnimationLibrary) -> void:
	if library == null:
		return
	const CONTROLLER_NAMES: Array[String] = [
		"LeftFootCtrl", "RightFootCtrl", "LeftKneeCtrl", "RightKneeCtrl",
		"LeftHeelRoll", "RightHeelRoll", "LeftFootRollCtrl", "RightFootRollCtrl",
		"LeftToeRoll", "RightToeRoll", "LeftFootIK", "RightFootIK",
	]
	for clip_id: String in library.get_animation_list():
		var short: String = _short_name(clip_id)
		if short not in JUMP_CLIPS:
			continue
		var anim: Animation = library.get_animation(clip_id)
		var indices: Array[int] = []
		for t: int in anim.get_track_count():
			var path: NodePath = anim.track_get_path(t)
			var subs: int = path.get_subname_count()
			if subs == 0:
				continue
			var bone: String = path.get_subname(subs - 1)
			if CONTROLLER_NAMES.has(bone):
				indices.append(t)
		for t: int in range(indices.size() - 1, -1, -1):
			anim.remove_track(indices[t])


## SwimCycleAuthor writes upper-body rotation tracks (Spine..Head). The run-derived walk/jog/
## stroll clips have Head/Spine but no Chest/UpperChest/Neck. Godot does not reset a track that
## the incoming clip lacks, so after a swim crossfade those three bones keep the swim pose and
## the head looks up until a clip with full upper-body tracks (Idle/Jump) happens to play.
##
## The fix is NOT identity: on this rig the original Idle holds ~7 deg on Chest, ~11 deg on
## UpperChest and ~9 deg on Neck, and the run's Head track is authored against that chain.
## Forcing identity changed the parent chain and tipped the head upward in walk/jog/run. Use the
## Idle clip's own first-key values instead -- that is the pose those bones held before this
## helper existed, so ground locomotion looks the same while the swim pose is still cleared.
func _restore_ground_upper_body_pose(library: AnimationLibrary) -> void:
	if library == null or _skeleton == null:
		return
	const UPPER_BODY_BONES: Array[String] = ["Spine", "Chest", "UpperChest", "Neck", "Head"]
	const GROUND_GROUPS: Array = [WALK_CLIPS, STROLL_CLIPS, JOG_CLIPS, RUN_CLIPS, JUMP_CLIPS]
	var ground_names: Array[String] = []
	for group: Array in GROUND_GROUPS:
		for n: String in group:
			if not ground_names.has(n):
				ground_names.append(n)
	# The natural ground pose is whatever the original Idle clip holds for each bone at time 0.
	var natural_pose: Dictionary = {}
	var idle_clip: String = _find_clip(IDLE_CLIPS)
	if idle_clip != "":
		var idle_anim: Animation = library.get_animation(idle_clip)
		if idle_anim != null:
			for t: int in idle_anim.get_track_count():
				if idle_anim.track_get_type(t) != Animation.TYPE_ROTATION_3D:
					continue
				var tp: NodePath = idle_anim.track_get_path(t)
				var subs: int = tp.get_subname_count()
				if subs == 0 or idle_anim.track_get_key_count(t) == 0:
					continue
				var bone: String = String(tp.get_subname(subs - 1))
				var value: Variant = idle_anim.track_get_key_value(t, 0)
				if value is Quaternion:
					natural_pose[bone] = (value as Quaternion).normalized()
	for clip_id: String in library.get_animation_list():
		var short: String = _short_name(clip_id)
		if not ground_names.has(short):
			continue
		if _authored_swim_clips.has(short):
			continue
		var anim: Animation = library.get_animation(clip_id)
		if anim == null:
			continue
		var existing: Dictionary = {}
		for t: int in anim.get_track_count():
			if anim.track_get_type(t) != Animation.TYPE_ROTATION_3D:
				continue
			var path: NodePath = anim.track_get_path(t)
			var subs: int = path.get_subname_count()
			if subs > 0:
				existing[String(path.get_subname(subs - 1))] = true
		var added: Array[String] = []
		for bone_name: String in UPPER_BODY_BONES:
			if existing.has(bone_name):
				continue
			var bone_idx: int = _skeleton.find_bone(bone_name)
			if bone_idx < 0:
				continue
			var value: Quaternion = natural_pose.get(bone_name, Quaternion.IDENTITY) as Quaternion
			var track: int = anim.add_track(Animation.TYPE_ROTATION_3D)
			anim.track_set_path(track, NodePath("%s:%s" % [_skeleton.name, bone_name]))
			anim.track_set_interpolation_type(track, Animation.INTERPOLATION_LINEAR)
			anim.track_insert_key(track, 0.0, value)
			if anim.length > 0.0:
				anim.track_insert_key(track, anim.length, value)
			added.append(bone_name)
		if not added.is_empty():
			print("Player3D: restored Idle upper-body tracks on '%s': %s" % [short, str(added)])


## Gives a rig with no walk cycle one, built from the clips it does have. A rig that *ships* a
## walk clip is never touched -- KayKit's Ranger and Mage keep their authored `Walking_A`.
func _synthesize_walk(library: AnimationLibrary) -> void:
	if _find_clip(WALK_CLIPS) != "":
		return
	var idle_clip: String = _find_clip(IDLE_CLIPS)
	var run_clip: String = _find_clip(RUN_CLIPS)
	if idle_clip == "" or run_clip == "" or idle_clip == run_clip:
		push_warning(
			"Player3D: '%s' has no walk clip and no idle+run pair to build one from; "
			% character_key + "the walk state will fall back to the run."
		)
		return
	var run: Animation = library.get_animation(run_clip)
	var running: Array = _sample_local_rotations(run_clip, WalkCycleSynth.SAMPLES)
	var standing: Array = _sample_local_rotations(idle_clip, 1, 0.0)
	if running.is_empty() or standing.is_empty():
		return
	var track_bones: PackedInt32Array = PackedInt32Array()
	track_bones.resize(run.get_track_count())
	for track: int in run.get_track_count():
		track_bones[track] = _track_bone(run, track)
	var profile: Dictionary = _phase_profile(run_clip)
	# The authored cycle replaces the run-derived legs when the rig can support it. Its length is the
	# cycle the authored stride implies, so the upper body built from the run is retimed to that
	# cycle and the cadence lock then plays the whole thing at 1x.
	var gait: Dictionary = _authored_walk_settings(idle_clip, WALK_SPEED, TRAVEL_STRIDE, 0.5)
	# Measure the slow walk here too, before either clip is authored. Authoring the travel walk
	# leaves the skeleton in its last authored pose (the pelvis has no idle track to reset it),
	# so measuring afterwards would read a moved hip and a zero bob. Two measurements in a row,
	# both from the same clean idle pose, are the only way the two gaits share one geometry.
	var stroll_gait: Dictionary = {}
	if not gait.is_empty():
		stroll_gait = _authored_walk_settings(idle_clip, STROLL_SPEED, STROLL_STRIDE, 0.5)
	# The jog is measured here for the same reason as the slow walk, and before either gait is
	# authored: authoring leaves the skeleton in its last authored pose, so a third measurement
	# afterwards would read a moved pelvis.
	var jog_gait: Dictionary = {}
	if not gait.is_empty():
		jog_gait = _authored_walk_settings(idle_clip, JOG_SPEED, JOG_STRIDE, JOG_DUTY)
	var period_scale: float = WalkCycleSynth.PERIOD_SCALE
	# The stance warp exists to turn a run's leg timing into a walk's while the legs are kept.
	# Once the authored cycle replaces the legs, warping the upper body is actively wrong: the
	# arms would stall for most of the cycle and whip through the rest, and their swing would
	# drift out of phase with legs that now run at an even cadence. The upper body is retimed
	# evenly in that case, which is what makes it swing against the authored legs.
	var warp: PackedFloat32Array = PackedFloat32Array()
	if not gait.is_empty():
		period_scale = float(gait["cycle"]) / run.length
	var walk: Animation = WalkCycleSynth.build(
		run, track_bones, standing[0], running,
		WalkCycleSynth.IDLE_BLEND,
		period_scale,
		WalkCycleSynth.BOB_SCALE,
		profile["weights"],
		warp
	)
	library.add_animation(SYNTH_WALK_NAME, walk)
	if gait.is_empty():
		print("Player3D: gait empty, skipping WalkCycleAuthor")
		return
	print("Player3D: calling WalkCycleAuthor.author for Walk")
	_walk_authoring = WalkCycleAuthor.author(
		_animation_player, _skeleton, SYNTH_WALK_NAME, walk, gait
	)
	print("Player3D: WalkCycleAuthor.author returned: %s" % str(_walk_authoring))
	_synthesize_stroll(library, run, track_bones, running, standing, profile, stroll_gait)
	_synthesize_jog(library, run, track_bones, running, standing, profile, jog_gait)


## Builds the dedicated 1.2 m/s walk from the same run/idle pair and the same leg author as the
## travel walk. It is a separate clip, built only after the travel `Walk` exists, so the
## travel gait and its measurements are never touched. The upper body uses a stronger idle blend
## than the travel walk because at 2.18 steps/s the run's arm swing would otherwise read too wide.
func _synthesize_stroll(
	library: AnimationLibrary,
	run: Animation,
	track_bones: PackedInt32Array,
	running: Array,
	standing: Array,
	profile: Dictionary,
	gait: Dictionary
) -> void:
	if _animation_player == null or library == null or run == null or gait.is_empty():
		return
	if _find_clip(STROLL_CLIPS) != "":
		return
	var period_scale: float = float(gait["cycle"]) / run.length
	var stroll: Animation = WalkCycleSynth.build(
		run, track_bones, standing[0], running,
		STROLL_IDLE_BLEND,
		period_scale,
		WalkCycleSynth.BOB_SCALE,
		profile["weights"],
		PackedFloat32Array()
	)
	library.add_animation(STROLL_CLIP_NAME, stroll)
	print("Player3D: calling WalkCycleAuthor.author for WalkStroll")
	_stroll_authoring = WalkCycleAuthor.author(
		_animation_player, _skeleton, STROLL_CLIP_NAME, stroll, gait
	)
	print("Player3D: WalkCycleAuthor.author (stroll) returned: %s" % str(_stroll_authoring))


## Builds the optional jog from the same run/idle pair and the same leg author as the two walks.
## The only thing that makes it a jog instead of a walk is its duty: 0.32 of the cycle in stance
## leaves 36% of the cycle with neither foot down, which is the flight phase a jog needs. The
## stance still travels `JOG_STRIDE` at exactly `JOG_SPEED`, so the planted foot stands still and
## the cadence lock plays the clip at 1x. Duty 0.5 at this speed would need 5.3 steps/s.
func _synthesize_jog(
	library: AnimationLibrary,
	run: Animation,
	track_bones: PackedInt32Array,
	running: Array,
	standing: Array,
	profile: Dictionary,
	gait: Dictionary
) -> void:
	if _animation_player == null or library == null or run == null or gait.is_empty():
		return
	if _find_clip(JOG_CLIPS) != "":
		return
	var period_scale: float = float(gait["cycle"]) / run.length
	var jog: Animation = WalkCycleSynth.build(
		run, track_bones, standing[0], running,
		JOG_IDLE_BLEND,
		period_scale,
		WalkCycleSynth.BOB_SCALE,
		profile["weights"],
		PackedFloat32Array()
	)
	library.add_animation(JOG_CLIP_NAME, jog)
	print("Player3D: calling WalkCycleAuthor.author for WalkJog")
	_jog_authoring = WalkCycleAuthor.author(
		_animation_player, _skeleton, JOG_CLIP_NAME, jog, gait
	)
	print("Player3D: WalkCycleAuthor.author (jog) returned: %s" % str(_jog_authoring))


## Measures what a hand-authored walk needs from this rig, or returns {} when it cannot support one
## (legs unresolved, no toe below an ankle, no bone above the pelvis). The idle pose is applied
## before measuring, because bone lengths, the resting ankle height and the reference orientation of
## every leg bone are all read from it.
func _authored_walk_settings(
	idle_clip: String, speed: float = WALK_SPEED, stride: float = WALK_STRIDE, duty: float = 0.5
) -> Dictionary:
	if _skeleton == null or _animation_player == null:
		return {}
	if _foot_bones.size() != 2 or _hip_bones.size() != 2 or _knee_bones.size() != 2:
		return {}
	if _hips_bone < 0 or not _animation_player.has_animation(idle_clip):
		return {}
	# Instant switch, not a crossfade: `_sample_local_rotations` has just left the skeleton in the
	# run's pose, and measuring the idle reference through a blend would bake the blend into every
	# bone's reference orientation (measured: about 6 deg of shoe tilt). The reference pose has to
	# be the pose the avatar actually stands in.
	_animation_player.play(idle_clip, 0.0)
	_animation_player.seek(0.0, true)
	_skeleton.force_update_all_bone_transforms()
	var toes: Array[int] = []
	for foot: int in _foot_bones:
		var lowest: int = -1
		var height: float = INF
		for child: int in _skeleton.get_bone_children(foot):
			var height_now: float = (
				_skeleton.global_transform * _skeleton.get_bone_global_pose(child).origin
			).y
			if height_now < height:
				height = height_now
				lowest = child
		if lowest < 0:
			return {}
		toes.append(lowest)
	var head: int = _highest_above(_hips_bone)
	if head < 0:
		return {}
	var legs: Dictionary = {
		"hips": _hips_bone,
		"left": {
			"thigh": _hip_bones[0], "knee": _knee_bones[0],
			"foot": _foot_bones[0], "toe": toes[0],
		},
		"right": {
			"thigh": _hip_bones[1], "knee": _knee_bones[1],
			"foot": _foot_bones[1], "toe": toes[1],
		},
	}
	var settings: Dictionary = WalkCycleAuthor.settings(
		_skeleton, legs, head, speed, stride, duty
	)
	settings["legs"] = legs
	return settings


## Highest bone below `root`, in world height: the spine's top, used only to find the rig's "up".
func _highest_above(root: int) -> int:
	var best: int = -1
	var height: float = -INF
	var frontier: Array[int] = [root]
	while not frontier.is_empty():
		var next: Array[int] = []
		for bone: int in frontier:
			var world: Vector3 = _skeleton.global_transform * _skeleton.get_bone_global_pose(bone).origin
			if bone != root and world.y > height:
				height = world.y
				best = bone
			for child: int in _skeleton.get_bone_children(bone):
				next.append(child)
		frontier = next
	return best


## What the authored walk measured when it was built, or an empty string when the rig used its own
## clip or the synthesis fallback instead.
func walk_authoring_report() -> String:
	if _walk_authoring.is_empty():
		return ""
	return (
		"authored walk: stride=%.3f m cycle=%.3f s cadence=%.2f steps/s bob=%.3f m reach=%.0f%% "
		+ "solve_error=%.4f m replay_error=%.4f m hips_error=%.4f m toe_min=%.4f m "
		+ "sole_error=%.2f deg foot_droop=%.1f deg tracks=%d"
	) % [
		float(_walk_authoring.get("stride", 0.0)),
		float(_walk_authoring.get("cycle", 0.0)),
		float(_walk_authoring.get("cadence", 0.0)),
		float(_walk_authoring.get("bob", 0.0)),
		float(_walk_authoring.get("reach", 0.0)) * 100.0,
		float(_walk_authoring.get("error", 0.0)),
		float(_walk_authoring.get("replay_error", -1.0)),
		float(_walk_authoring.get("replay_hips", -1.0)),
		float(_walk_authoring.get("replay_toe", 0.0)),
		float(_walk_authoring.get("replay_sole", -1.0)),
		float(_walk_authoring.get("foot_droop", 0.0)),
		int(_walk_authoring.get("tracks", 0)),
	]


## How the source cycle is re-timed and re-blended to make a walk out of a run, measured from where
## the feet actually are rather than from assumptions.
##
## Two things separate a walk from a run and both are in the *timing*: a walk holds its stance much
## longer, and it never leaves the ground. This run clip spends a measured 36% of its cycle with both
## feet up, so the source cycle is warped so that the phases where at least one foot is down fill
## WALK_DOWN_SHARE of the output and the airborne phases are squeezed into what is left -- a hop per
## step becomes a brief pass instead of a third of the cycle.
##
## **The legs of the intermediate clip are left exactly as the pack authored them**, and that is a
## measured decision rather than a stylistic one. Blending the stance leg toward the standing pose
## destroys the pack's contact, because straightening the knee during the stance pushes the ankle
## forwards while the hip swing carries it backwards, and the two nearly cancel -- the foot then
## travels *with* the body instead of over the ground, which measured as 1.5 m/s of skate, most of
## the walking speed. So the blend is applied to everything a walk actually differs in -- arms,
## torso, and the pelvis travel through BOB_SCALE -- and the leg bones are held.
##
## The held legs are not shipped as they are: `WalkCycleAuthor` replaces the pelvis and both leg
## chains with an authored stride right after this clip is built. Holding them here is what keeps
## the upper body's blend from being cancelled out by a stance leg moving two ways at once.
##
## Returns {"weights": bone indices held at the source motion, "warp": source phase -> output phase}.
## A bone with no entry keeps the plain constant blend. Both are empty if the rig's legs could not be
## resolved, in which case nothing is held back and nothing is warped.
func _phase_profile(clip: String) -> Dictionary:
	var weights: Dictionary = {}
	var warp: PackedFloat32Array = PackedFloat32Array()
	var result: Dictionary = {"weights": weights, "warp": warp}
	if _foot_bones.size() != 2 or _knee_bones[0] < 0 or _hip_bones[0] < 0:
		return result
	if _animation_player == null or not _animation_player.has_animation(clip):
		return result
	var animation: Animation = _animation_player.get_animation(clip)
	if animation.length <= 0.0:
		return result
	var count: int = WalkCycleSynth.SAMPLES
	var heights: Array = [[], []]
	var lowest: Array[float] = [INF, INF]
	_animation_player.play(clip)
	for sample: int in count:
		_animation_player.seek(animation.length * float(sample) / float(count), true)
		for foot_index: int in 2:
			var height: float = _bone_world(_foot_bones[foot_index]).y
			heights[foot_index].append(height)
			lowest[foot_index] = minf(lowest[foot_index], height)
	# Is either foot down at this phase?
	var grounded: Array[bool] = []
	var down_count: int = 0
	for sample: int in count:
		var down: bool = false
		for foot_index: int in 2:
			if heights[foot_index][sample] - lowest[foot_index] <= PLANT_HEIGHT:
				down = true
		grounded.append(down)
		if down:
			down_count += 1
	# Phase warp: stretch the grounded phases, squeeze the airborne ones.
	if down_count > 0 and down_count < count:
		var down_step: float = WalkCycleSynth.WALK_DOWN_SHARE / float(down_count)
		var air_step: float = (1.0 - WalkCycleSynth.WALK_DOWN_SHARE) / float(count - down_count)
		var cursor: float = 0.0
		for sample: int in count:
			warp.append(cursor)
			cursor += down_step if grounded[sample] else air_step
	# The legs keep the source motion: holding them at the source is what preserves the
	# planted-foot measurement, and damping the stance leg is what makes a foot travel with
	# the body rather than over the ground.
	var hold: PackedFloat32Array = PackedFloat32Array()
	hold.resize(count)
	for i: int in count:
		hold[i] = 0.0
	for foot_index: int in 2:
		weights[_hip_bones[foot_index]] = hold
		for bone: int in _bone_and_children(_foot_bones[foot_index], 2):
			weights[bone] = hold
		for bone: int in _bone_and_children(_knee_bones[foot_index], 0):
			weights[bone] = hold
	# ...and so does everything above the legs, up to the root. Damping the pelvis rotates the whole
	# leg chain's world orientation, which changes how far the foot travels across the stance and
	# where in the stance that travel happens; measured, that alone is about a metre a second of
	# skate. The hold has to reach every bone that can move a foot, and the pelvis and root can.
	var parent: int = _skeleton.get_bone_parent(_hip_bones[0])
	for _level: int in 2:
		if parent < 0:
			break
		weights[parent] = hold
		parent = _skeleton.get_bone_parent(parent)
	return result


## `bone` plus its descendants, `depth` levels further down.
func _bone_and_children(bone: int, depth: int) -> Array[int]:
	var found: Array[int] = []
	if bone < 0:
		return found
	found.append(bone)
	var frontier: Array[int] = [bone]
	for _level: int in depth:
		var next: Array[int] = []
		for parent: int in frontier:
			for child: int in _skeleton.get_bone_children(parent):
				found.append(child)
				next.append(child)
		frontier = next
	return found


## Bone a track drives, or -1. Skeleton tracks carry the bone name as their last subname.
func _track_bone(animation: Animation, track: int) -> int:
	var path: NodePath = animation.track_get_path(track)
	if path.get_subname_count() == 0:
		return -1
	return _skeleton.find_bone(path.get_subname(path.get_subname_count() - 1))


## Local rotation of every bone, sampled `count` times across `clip`. `fixed_time` pins every
## sample to one moment instead, which is how the idle's single standing pose is taken.
func _sample_local_rotations(clip: String, count: int, fixed_time: float = -1.0) -> Array:
	var poses: Array = []
	if _animation_player == null or _skeleton == null:
		return poses
	if not _animation_player.has_animation(clip):
		return poses
	var animation: Animation = _animation_player.get_animation(clip)
	_animation_player.play(clip)
	for sample: int in count:
		var at: float = fixed_time
		if at < 0.0:
			at = animation.length * float(sample) / float(count)
		_animation_player.seek(at, true)
		var frame: Array[Quaternion] = []
		for bone: int in _skeleton.get_bone_count():
			frame.append(_skeleton.get_bone_pose_rotation(bone))
		poses.append(frame)
	return poses


## Finds both legs from the posed skeleton and from which bones the clip actually drives, rather
## than from `get_bone_rest`. Both filters are needed on the packs actually staged here:
##
##   * Kenney's `characterMedium` ships IK-ish control bones (`LeftKneeCtrl`, `LeftToeRoll`)
##     that are never keyed, so "the lowest bone" alone picks a bone that does not move.
##   * The same import reports a **degenerate rest pose**: every bone's rest origin measures
##     y = 0.00, so rest heights cannot rank the bones either (`measure_models.gd` reads the real
##     joint heights from the posed skeleton for the same reason).
##
## So the feet are the lowest-moving bones of the *posed* cycle: the bones that come closest to
## the ground while the clip plays. No bone is named anywhere in this.
func _resolve_leg_bones() -> void:
	_foot_bones.clear()
	_knee_bones.clear()
	_hip_bones.clear()
	_hips_bone = -1
	if _skeleton == null or _skeleton.get_bone_count() == 0:
		return
	var reference: String = _find_clip(RUN_CLIPS)
	if reference == "":
		reference = _find_clip(WALK_CLIPS)
	if reference == "":
		push_warning("Player3D: no locomotion clip to find the feet from; cadence off.")
		return
	var moving: Array[bool] = _moving_bones(reference)
	var scan: Dictionary = _scan_rig(reference)
	var low_y: Array[float] = scan["low_y"]
	var low_x: Array[float] = scan["low_x"]
	var ground: float = INF
	var head: float = -INF
	for bone: int in _skeleton.get_bone_count():
		if not moving[bone]:
			continue
		ground = minf(ground, low_y[bone])
		head = maxf(head, low_y[bone])
	var ceiling: float = ground + FOOT_CLUSTER_HEIGHT * (head - ground)
	for side: bool in [false, true]:
		# Among the driven bones that come down into the foot cluster, take the one whose parent
		# chain reaches highest into the body. An unkeyed IK control bone at the foot tops out at
		# the rig root; the real toe's chain reaches the thigh.
		var toe: int = -1
		var best_reach: float = -INF
		for bone: int in _skeleton.get_bone_count():
			if not moving[bone] or low_y[bone] > ceiling:
				continue
			if (low_x[bone] >= 0.0) != side:
				continue
			var reach: float = _chain_reach(bone, low_y)
			if reach > best_reach:
				best_reach = reach
				toe = bone
		if toe < 0:
			push_warning("Player3D: no driven bone on one side of the rig; cadence off.")
			_foot_bones.clear()
			return
		# Climb out of the foot cluster: the last joint still inside it is the ankle, the one
		# above it is the shin (its origin is the knee) and the next is the thigh (the hip).
		var ankle: int = toe
		for step: int in 8:
			var parent: int = _skeleton.get_bone_parent(ankle)
			if parent < 0 or low_y[parent] > ceiling:
				break
			ankle = parent
		var shin: int = _skeleton.get_bone_parent(ankle)
		_foot_bones.append(ankle)
		_knee_bones.append(shin)
		_hip_bones.append(-1 if shin < 0 else _skeleton.get_bone_parent(shin))
	if _hip_bones[0] >= 0:
		_hips_bone = _skeleton.get_bone_parent(_hip_bones[0])
	if _hips_bone >= 0:
		_hips_rest_height = _skeleton.get_bone_global_rest(_hips_bone).origin.y
		if _hips_rest_height < 0.05:
			_hips_rest_height = 1.0


## Highest point the bone's own chain reaches, looking a few parents up. Used to tell a rig's real
## limb chain from a control hierarchy parked on the ground.
func _chain_reach(bone: int, low_y: Array[float]) -> float:
	var reach: float = -INF
	var current: int = bone
	for step: int in 4:
		if current < 0:
			break
		reach = maxf(reach, low_y[current])
		current = _skeleton.get_bone_parent(current)
	return reach


## Lowest world height each bone reaches over one cycle of `clip`, plus the rig-space side it is
## on at that moment. Read from the posed skeleton, because the rest pose of at least one staged
## rig is degenerate (every Kenney joint's rest origin measures y = 0.00). Heights are converted to
## world metres here so the foot-cluster threshold is a real distance rather than a fraction of a
## unit scale that one pack stores 100x smaller than another.
func _scan_rig(clip: String) -> Dictionary:
	var low_y: Array[float] = []
	var low_x: Array[float] = []
	for bone: int in _skeleton.get_bone_count():
		low_y.append(INF)
		low_x.append(0.0)
	if _animation_player == null or not _animation_player.has_animation(clip):
		return {"low_y": low_y, "low_x": low_x}
	var animation: Animation = _animation_player.get_animation(clip)
	_animation_player.play(clip)
	for sample: int in RIG_SAMPLES:
		_animation_player.seek(animation.length * float(sample) / float(RIG_SAMPLES), true)
		for bone: int in _skeleton.get_bone_count():
			var rig: Vector3 = _posed_global(bone).origin
			var world: Vector3 = _skeleton.global_transform * rig
			if world.y < low_y[bone]:
				low_y[bone] = world.y
				low_x[bone] = rig.x
	return {"low_y": low_y, "low_x": low_x}


## Which bones `clip` actually poses, measured by comparing their local rotation across the cycle.
func _moving_bones(clip: String) -> Array[bool]:
	var moving: Array[bool] = []
	for bone: int in _skeleton.get_bone_count():
		moving.append(false)
	var poses: Array = _sample_local_rotations(clip, 8)
	if poses.size() < 2:
		return moving
	var first: Array = poses[0]
	for index: int in range(1, poses.size()):
		var frame: Array = poses[index]
		for bone: int in _skeleton.get_bone_count():
			var posed: Quaternion = frame[bone]
			var rest: Quaternion = first[bone]
			if posed.angle_to(rest) > MOVING_BONE_ANGLE:
				moving[bone] = true
	return moving


## Measures what ground speed each locomotion clip is authored for, then turns cadence locking on
## only if the numbers pass a sanity band. A rig the measurement cannot make sense of keeps the
## old fixed-cadence behaviour instead of being driven by a bad number.
func _measure_cadence() -> void:
	_ground_speeds.clear()
	_cadence_measured = false
	if _foot_bones.size() != 2 or _hip_bones[0] < 0:
		return
	if not _cache_key.is_empty() and _cadence_cache.has(_cache_key):
		var cached: Dictionary = _cadence_cache[_cache_key] as Dictionary
		_ground_speeds = (cached.get("speeds", {}) as Dictionary).duplicate()
		_authored_speeds = (cached.get("authored", {}) as Dictionary).duplicate()
		_cadence_measured = bool(cached.get("measured", false))
		_cadence_hits += 1
		print("[WQ-START] Player3D: cadence restored from cache key=%s" % _cache_key)
		return
	var measure_started_ms: int = Time.get_ticks_msec()
	var walk_clip: String = _find_clip(WALK_CLIPS)
	var run_clip: String = _find_clip(RUN_CLIPS)
	var stroll_clip: String = _find_clip(STROLL_CLIPS)
	var jog_clip: String = _find_clip(JOG_CLIPS)
	for clip: String in [walk_clip, stroll_clip, jog_clip, run_clip]:
		if clip == "" or _ground_speeds.has(clip):
			continue
		var measured: Dictionary = _measure_clip_ground_speed(clip)
		var speed: float = measured.get("speed", 0.0)
		if speed >= MIN_AUTHORED_SPEED and speed <= MAX_AUTHORED_SPEED:
			_ground_speeds[clip] = speed
		_authored_speeds[clip] = measured
	_cadence_measured = _ground_speeds.has(walk_clip) and walk_clip != ""
	if not _cache_key.is_empty():
		_cadence_cache[_cache_key] = {
			"speeds": _ground_speeds.duplicate(),
			"authored": _authored_speeds.duplicate(),
			"measured": _cadence_measured,
		}
		_cadence_misses += 1
	print("[WQ-START] Player3D: cadence measured in %d ms key=%s" % [
		Time.get_ticks_msec() - measure_started_ms, _cache_key])


## Measures what ground speed `clip` is authored for by watching its ankles, in world metres.
##
## The definition is the one the play-through harness independently checks at runtime: while a foot
## is on the ground it has to travel backwards through the body at exactly the speed the avatar
## moves forwards, so the clip's authored speed is the rate at which the *planted* ankle closes on
## the body. Contact is not assumed -- an ankle counts as planted only while it is within
## PLANT_HEIGHT of the lowest point it reaches in that cycle.
##
## The whole profile is returned, because it is also what says whether a clip is walk-shaped:
## `plant` (the fraction of the cycle each foot is down), `lift` (how far the ankle clears the
## ground) and `stride`. A gait whose foot is down for 90% of the cycle is a shuffle however well
## its speed matches, and that is a number rather than an opinion.
##
## Everything is computed with this file's own forward kinematics: Skeleton3D's cached global
## poses are not guaranteed to have been refreshed at the moment an animation player is seeked.
func _measure_clip_ground_speed(clip: String) -> Dictionary:
	var result: Dictionary = {
		"speed": 0.0, "stride": 0.0, "plant": 0.0, "lift": 0.0, "bones": _foot_bones.size(),
	}
	if _animation_player == null or not _animation_player.has_animation(clip):
		return result
	var animation: Animation = _animation_player.get_animation(clip)
	if animation.length <= 0.01:
		return result
	# The imported clips arrive as one-shots (LOOP_NONE); a locomotion clip played once freezes on
	# its last pose, which would make both the static measurement and the runtime reading meaningless.
	# This is the same fix `_try_play` carries, repeated here because measurement plays the clip
	# directly.
	if _looped_locomotion(clip) and animation.loop_mode != Animation.LOOP_LINEAR:
		animation.loop_mode = Animation.LOOP_LINEAR
	_animation_player.play(clip)
	var origin: Vector3 = global_transform.origin
	var speeds: Array[float] = []
	var strides: Array[float] = []
	var plants: Array[float] = []
	var lifts: Array[float] = []
	var stance: Array[float] = []
	var step_seconds: float = animation.length / float(CADENCE_SAMPLES)
	for foot: int in _foot_bones:
		var points: Array[Vector3] = []
		for sample: int in CADENCE_SAMPLES:
			_animation_player.seek(
				animation.length * float(sample) / float(CADENCE_SAMPLES), true
			)
			points.append(_bone_world(foot) - origin)
		# The leg swings along one horizontal axis; take whichever it actually uses, so this works
		# for a rig that faces any direction without being told which way it faces.
		var span_x: float = _axis_span(points, true)
		var span_z: float = _axis_span(points, false)
		var along_x: bool = span_x >= span_z
		var offsets: PackedFloat32Array = PackedFloat32Array()
		for point: Vector3 in points:
			offsets.append(point.x if along_x else point.z)
		var lowest: float = INF
		var highest: float = -INF
		for point: Vector3 in points:
			lowest = minf(lowest, point.y)
			highest = maxf(highest, point.y)
		lifts.append(highest - lowest)
		var stride_low: float = INF
		var stride_high: float = -INF
		for offset: float in offsets:
			stride_low = minf(stride_low, offset)
			stride_high = maxf(stride_high, offset)
		strides.append(stride_high - stride_low)
		# Planted samples: the ankle near its own lowest point, which is where it is actually
		# touching. The authored speed is the median rate it closes on the body across those
		# samples -- the same quantity the play-through harness measures live, so the two are
		# independent readings of one definition rather than two different opinions.
		#
		# The whole stance distribution is kept as well, not only its median, because a foot whose
		# travel is spread across the stance and a foot that is dragged for most of it and snaps
		# backwards once can share a median. `p25`/`p75` are what tells those two apart.
		var rates: Array[float] = []
		var contact_samples: int = 0
		for sample: int in CADENCE_SAMPLES:
			var next: int = (sample + 1) % CADENCE_SAMPLES
			if points[sample].y - lowest > PLANT_HEIGHT:
				continue
			contact_samples += 1
			if points[next].y - lowest > PLANT_HEIGHT:
				continue
			var signed: float = (offsets[sample] - offsets[next]) / step_seconds
			rates.append(absf(signed))
			stance.append(signed)
		plants.append(float(contact_samples) / float(CADENCE_SAMPLES))
		if not rates.is_empty():
			rates.sort()
			speeds.append(rates[rates.size() / 2])
	if speeds.is_empty():
		return result
	stance.sort()
	var backwards: float = 0.0
	for value: float in stance:
		if value > 0.0:
			backwards += 1.0
	if not stance.is_empty():
		backwards /= float(stance.size())
	return {
		"speed": _mean(speeds),
		"stride": _mean(strides),
		"plant": _mean(plants),
		"lift": _mean(lifts),
		"p25": stance[int(float(stance.size()) * 0.25)] if not stance.is_empty() else 0.0,
		"p75": stance[int(float(stance.size()) * 0.75)] if not stance.is_empty() else 0.0,
		"backwards": backwards,
		"bones": _foot_bones.size(),
	}


func _axis_span(points: Array[Vector3], use_x: bool) -> float:
	var low: float = INF
	var high: float = -INF
	for point: Vector3 in points:
		var value: float = point.x if use_x else point.z
		low = minf(low, value)
		high = maxf(high, value)
	return high - low


func _mean(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var total: float = 0.0
	for value: float in values:
		total += value
	return total / float(values.size())


## Posed transform of a bone, relative to the skeleton root, composed here rather than read from
## `get_bone_global_pose`. Godot's pose is the bone's full local transform (the rest is the
## default pose), so the chain is a plain product of the local poses.
func _posed_global(bone: int) -> Transform3D:
	var chain: Array[int] = []
	var current: int = bone
	while current >= 0:
		chain.append(current)
		current = _skeleton.get_bone_parent(current)
	var result: Transform3D = Transform3D.IDENTITY
	for i: int in range(chain.size() - 1, -1, -1):
		result = result * _skeleton.get_bone_pose(chain[i])
	return result


func _bone_world(bone: int) -> Vector3:
	return _skeleton.global_transform * _posed_global(bone).origin


## Sets playback speed so the planted foot stands still in the world. Clips with no trustworthy
## measurement, and states with no cadence at all (idle, airborne), play at 1x.
##
## The walk is the one exception: its rate is additionally held under `WALK_CLIP_MAX_RATE`. The
## authored Kenney walk is planted at WALK_SPEED and so plays at 1x, where that ceiling does
## nothing; a rig with its own, slower walk clip would otherwise be pushed to the sprint's cadence.
## See the constant.
func _lock_cadence() -> void:
	if _animation_player == null:
		return
	if not _cadence_measured or not _ground_speeds.has(_current_clip):
		_animation_player.speed_scale = 1.0
		return
	var authored: float = float(_ground_speeds[_current_clip])
	var speed: float = planar_speed()
	var rate: float = clampf(speed / authored, CADENCE_MIN, CADENCE_MAX)
	var short: String = _short_name(_current_clip)
	if WALK_CLIPS.has(short) or STROLL_CLIPS.has(short):
		rate = minf(rate, WALK_CLIP_MAX_RATE)
	elif RUN_CLIPS.has(short):
		rate = minf(rate, RUN_CADENCE_MAX)
	_animation_player.speed_scale = rate


## Live ground-plane camera basis [right, forward] from the ACTIVE camera:
## projected screen-right (+basis.x) and screen-forward (-basis.z), normalized
## so camera pitch can never change horizontal speed or direction. Reading the
## camera itself (not the orbit_yaw scalar) keeps movement exact even where a
## framing's look_offset skews the true basis away from orbit_yaw. Falls back
## to the village-fed scalar yaw when no camera exists (unit scenes w/o a rig).
func _live_move_basis() -> Array:
	var cam: Camera3D = null
	if is_inside_tree():
		cam = get_viewport().get_camera_3d()
	if cam != null:
		var right: Vector3 = cam.global_transform.basis.x
		right.y = 0.0
		var forward: Vector3 = -cam.global_transform.basis.z
		forward.y = 0.0
		if right.length_squared() > 0.0001 and forward.length_squared() > 0.0001:
			return [right.normalized(), forward.normalized()]
	return [
		Vector3.RIGHT.rotated(Vector3.UP, camera_yaw),
		Vector3(0.0, 0.0, -1.0).rotated(Vector3.UP, camera_yaw),
	]


## Captures the onset (base) movement basis for a new command. Rear/side play
## holds this basis for the whole command; the front gate may later catch up
## to the live basis, and gate exit restores this onset basis unchanged.
func _capture_move_basis() -> void:
	var basis: Array = _live_move_basis()
	_move_right = basis[0] as Vector3
	_move_fwd = basis[1] as Vector3
	_base_right = _move_right
	_base_fwd = _move_fwd


## Touch steering basis: the ACTIVE camera's basis, refreshed every tick so
## joystick directions stay screen-relative while the camera orbits mid-hold
## (Phase 11B). No capture/hold, no front gate -- the basis simply follows
## the view, and _face() turns the character along the resulting wish.
func _update_live_move_basis() -> void:
	var basis: Array = _live_move_basis()
	_move_right = basis[0] as Vector3
	_move_fwd = basis[1] as Vector3


func _physics_process(delta: float) -> void:
	if not simulate_physics:
		# No tick observes wish while physics is off (overlay), so clear the latch
		# here: a stale basis must never survive into the next command after the gap.
		_move_ref_active = false
		return
	var direction: Vector2 = _read_direction()
	var wish: Vector3 = Vector3(direction.x, 0.0, direction.y)
	if wish.length_squared() > 1.0:
		wish = wish.normalized()
	# The pad is screen-relative: UP is toward the top of the screen. Touch
	# commands refresh the basis from the active camera every tick below;
	# keyboard commands keep the onset basis held for the whole command.
	# A zero direction while the touch stays active (knob inside the dead
	# zone mid-slide) keeps the latch: clearing it there would recapture
	# basis+facing at the wrong moment.
	if wish.length_squared() > MOVING_THRESHOLD * MOVING_THRESHOLD:
		# Touch steering is relative to the ACTIVE camera every tick (Phase
		# 11B): orbiting mid-hold steers with the view instead of snapping
		# against a stale onset basis or flipping at the old front gate.
		# Keyboard keeps the original onset hold, unchanged.
		if external_touch_active or external_direction.length_squared() > 0.0:
			_update_live_move_basis()
		elif not _move_ref_active:
			_capture_move_basis()
		_move_ref_active = true
	elif not (external_touch_active and _move_ref_active):
		_move_ref_active = false
	if _move_ref_active:
		wish = _move_right * wish.x - _move_fwd * wish.z
	_swim_input_active = wish.length_squared() > MOVING_THRESHOLD * MOVING_THRESHOLD

	_update_water_state()
	if is_swimming:
		_swim(delta, wish)
		_update_model_lean(delta)
		_face(wish, delta, SWIM_TURN_LERP)
		_update_animation()
		return

	var sprinting: bool = external_sprint or Input.is_physical_key_pressed(KEY_SHIFT)
	var jogging: bool = _jog_requested() and not sprinting
	var strolling: bool = _walk_requested() and not sprinting and not jogging
	var target_speed: float = RUN_SPEED if sprinting else (
		JOG_SPEED if jogging else (STROLL_SPEED if strolling else WALK_SPEED)
	)
	if is_wading:
		# Knees under water: no sprint and no walk mode. Wading keeps its own speed whatever the
		# dry-land gear is, so the water feel and its frame budgets do not change.
		target_speed = WADE_SPEED
	var target: Vector3 = wish * target_speed
	var acceleration: float = WATER_ACCELERATION if is_wading else (
		ACCELERATION if wish.length_squared() > 0.0 else DECELERATION)
	velocity.x = move_toward(velocity.x, target.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target.z, acceleration * delta)

	var grounded: bool = is_on_floor()
	var jump_down: bool = _jump_input_down()
	if grounded:
		velocity.y = 0.0
		_try_jump(jump_down)
	else:
		# Track the rising edge while airborne too. Otherwise a jump released in mid-air
		# leaves `_jump_was_down` stuck true, and the first tap after landing is swallowed.
		_jump_was_down = jump_down
		# A tap in mid-air is not buffered into an automatic hop the moment the avatar lands.
		_jump_queued = false
		velocity.y -= GRAVITY * delta

	move_and_slide()

	var now_grounded: bool = is_on_floor()
	if now_grounded and _was_airborne:
		_was_airborne = false
		_just_landed = true
	elif not now_grounded:
		_was_airborne = true
	_apex_y = maxf(_apex_y, global_position.y)

	_update_model_lean(delta)
	_face(wish, delta, TURN_LERP)
	_update_animation()


## Reads the water state for this step. The volume is found by group and the depth under the
## avatar's own feet decides between wading and swimming, so walking up the beach and swimming
## across the pool are the same continuous curve rather than a state that flips on a trigger.
func _update_water_state() -> void:
	_water_volume = _volume_at(global_position)
	if _water_volume == null:
		water_surface_y = 0.0
		water_depth = 0.0
		is_swimming = false
		is_wading = false
		_swim_input_active = false
		_swim_bob_time = 0.0
		return
	water_surface_y = _water_volume.surface_y
	water_depth = _water_volume.depth_at(global_position)
	is_swimming = _water_volume.is_deep_at(global_position)
	is_wading = not is_swimming and water_depth > 0.02


func _volume_at(point: Vector3) -> WaterVolume3D:
	for volume: WaterVolume3D in _water_volumes():
		if is_instance_valid(volume) and volume.contains_xz(point):
			return volume
	return null


func _water_volumes() -> Array[WaterVolume3D]:
	var stale: bool = _water_cache.is_empty()
	if not stale:
		for volume: WaterVolume3D in _water_cache:
			if not is_instance_valid(volume):
				stale = true
				break
	if stale:
		_water_cache.clear()
		var tree: SceneTree = get_tree()
		if tree == null:
			return _water_cache
		for node: Node in tree.get_nodes_in_group(WaterVolume3D.GROUP):
			var volume: WaterVolume3D = node as WaterVolume3D
			if volume != null:
				_water_cache.append(volume)
	return _water_cache


## Floating: buoyancy instead of gravity, no jump, and the water drives the animation state.
func _swim(delta: float, wish: Vector3) -> void:
	var target: Vector3 = wish * SWIM_SPEED
	velocity.x = move_toward(velocity.x, target.x, WATER_ACCELERATION * delta)
	velocity.z = move_toward(velocity.z, target.z, WATER_ACCELERATION * delta)
	_swim_bob_time += delta
	var float_feet: float = water_surface_y - WaterVolume3D.SWIM_DEPTH \
		+ sin(_swim_bob_time * SWIM_BOB_SPEED) * SWIM_BOB_AMPLITUDE
	var desired: float = clampf(
		(float_feet - global_position.y) * 5.0, -SWIM_MAX_SINK, SWIM_MAX_RISE
	)
	var rate: float = SWIM_LIFT_ACCELERATION if desired > velocity.y else SWIM_SINK_ACCELERATION
	velocity.y = move_toward(velocity.y, desired, rate * delta)
	# A jump in deep water is not a ground jump: the tap is swallowed rather than queued for the
	# first step back on land.
	_jump_queued = false
	_jump_was_down = _jump_input_down()
	_was_airborne = false
	_just_landed = false
	move_and_slide()


func _face(wish: Vector3, delta: float, rate: float) -> void:
	# In first person the look drag owns body yaw; _face must not fight it.
	if first_person_active:
		return
	if face_movement and wish.length_squared() > 0.01:
		var target_yaw: float = atan2(wish.x, wish.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, rate * delta))


## A slight forward lean while swimming, eased in and out so the avatar does not snap upright the
## instant it touches the beach. The real swim clips already pitch the body, so the lean only
## applies to the stand-in. The model is also lifted while the horizontal clip plays so the
## swimmer floats at the surface instead of a metre under it.
func _update_model_lean(delta: float) -> void:
	if _model_root == null:
		return
	var using_stand_in: bool = is_swimming and not _uses_real_swim_clip()
	var lean_target: float = SWIM_LEAN if (is_swimming and using_stand_in) else 0.0
	_lean_applied = move_toward(_lean_applied, lean_target, SWIM_LEAN_RATE * delta)
	_model_root.rotation.x = _lean_applied
	# Place the body only while a clip that lies the avatar out is the one playing. Both authored
	# clips are prone, so the float and the stroke have to ride at the same depth: dropping only the
	# stroke made the avatar bob up the moment the learner released the pad.
	var lift_target: float = 0.0
	if is_swimming and (_uses_horizontal_swim_clip() or _uses_authored_swim_clip()):
		var float_lift: float = WaterVolume3D.SWIM_DEPTH - _hips_rest_height * model_scale
		if _uses_authored_swim_clip():
			# The authored clips place the body themselves, so the surface is where their hips are:
			# drop the stroke in to the chest, and the float deeper, because it sits up out of the
			# swimming line.
			var submerge: float = FLOAT_BODY_SUBMERGE if _uses_float_clip() else SWIM_BODY_SUBMERGE
			lift_target = float_lift - submerge
		else:
			# A rig using its own upright stand-in is lifted, never dropped below its own feet.
			lift_target = maxf(0.0, float_lift - SWIM_BODY_SUBMERGE)
	_swim_lift_applied = move_toward(_swim_lift_applied, lift_target, SWIM_LEAN_RATE * delta)
	_model_root.position.y = _swim_lift_applied


## Rising edge only, so holding the key does not turn into a double jump. `_jump_was_down`
## is updated every physics frame -- including airborne ones in `_physics_process` -- so the
## next press after landing starts a fresh hop.
##
## Gated on `control_enabled` as well as `jump_enabled`: while the activity overlay owns the
## screen the learner is not steering, and a stray key must not quietly hop the avatar off the
## spot the overlay is supposed to preserve.
func _try_jump(jump_down: bool) -> void:
	var requested: bool = _jump_queued
	_jump_queued = false
	if control_enabled and jump_enabled and (
		requested or (jump_down and not _jump_was_down)
	):
		velocity.y = JUMP_VELOCITY
		_jump_count += 1
		_was_airborne = true
		_apex_y = global_position.y
	_jump_was_down = jump_down or requested


## The raw hold state of every jump input. A queued HUD request is deliberately separate:
## it is one press, so it starts a hop even if a held key was already down.
func _jump_input_down() -> bool:
	return (
		Input.is_action_pressed("jump")
		or Input.is_action_pressed("prototype_jump")
		or external_jump
	)


## Queues one jump for the next grounded physics step. The HUD calls this instead of holding
## `external_jump` true: a button release that lands outside its own rect cannot leave the
## avatar permanently unable to jump again, and a tap during a frame gap is not lost.
func request_jump() -> void:
	# A tap while floating is not a jump, so it is not queued for the next step on land either.
	if control_enabled and jump_enabled and not is_swimming:
		_jump_queued = true


## Authors the two water clips onto the rig that owns `library` (see `SwimCycleAuthor`).
##
## It used to duplicate the retargeted `swim_*` resources. That retarget carried the source rig's
## world-space rotation delta per bone, which is only correct when both rigs share a rest pose;
## measured, this rig's arms sit 69-92 deg away from the source's, so the limbs landed 60-76 deg
## off the stroke and the avatar stood upright with its arms out. The clips are now built from the
## rig's own bones instead, the same way the walk and jog are authored, so there is no rest-pose
## compensation to get wrong. `SwimIdle` is a separate floating posture, not a slowed stroke.
##
## Runs once per cached library, after the synthesized gaits, and leaves the skeleton in the idle
## pose the caller expects.
func _add_swim_clips(library: AnimationLibrary) -> void:
	_authored_swim_clips.clear()
	if library == null or _skeleton == null or _animation_player == null:
		return
	if library.has_animation("SwimForward") or library.has_animation("SwimIdle"):
		return
	# The cycle is measured from the pose the learner actually stands in, so the idle pose has to be
	# the one applied while `settings()` reads it.
	var idle_clip: String = _find_clip(IDLE_CLIPS)
	if idle_clip == "":
		return
	_animation_player.play(idle_clip, 0.0)
	_animation_player.seek(0.0, true)
	_skeleton.force_update_all_bone_transforms()
	var options: Dictionary = SwimCycleAuthor.settings(_skeleton)
	if options.is_empty():
		push_warning(
			"Player3D: '%s' has no arm/leg chain an authored swim can be built on; " % character_key
			+ "the walk cycle stands in for it in water."
		)
		return
	var clips: Array[Dictionary] = [
		{"name": "SwimIdle", "cycle": SwimCycleAuthor.FLOAT_CYCLE, "stroking": false},
		{"name": "SwimForward", "cycle": SwimCycleAuthor.FORWARD_CYCLE, "stroking": true},
	]
	# SwimIdle keeps the baked CC0 Quaternius/KinemIQ idle: it is a good upright tread and its
	# small full-body motion is hard to improve procedurally.
	# SwimForward deliberately does NOT use the baked clip. Measured over its cycle, both hands
	# move in lockstep (left/right wrist Z within ~0.01 m at every sample) and never reach past
	# the head or back to the hip -- it is a symmetric two-arm stroke, not an alternating crawl,
	# so it reads as both arms swinging backward together. `SwimCycleAuthor` authors an
	# alternating front crawl directly on this rig, from the rig's own forward axis (toe
	# direction) and rest transforms, with one hand reaching in front while the other pulls to
	# the hip and recovers forward over its own side. Keep the baked clip only as a last-resort
	# fallback if authoring fails.
	for entry: Dictionary in clips:
		var clip_name: String = str(entry["name"])
		var baked_path: String = "res://resources/animation/%s.tres" % clip_name.to_snake_case()
		var prefer_baked: bool = clip_name != "SwimForward"
		var baked: Animation = load(baked_path) as Animation if ResourceLoader.exists(baked_path) else null
		var clip: Animation = baked if prefer_baked else null
		var source: String = "baked" if prefer_baked else "authored"
		if clip == null or clip.get_track_count() == 0:
			clip = SwimCycleAuthor.author(
				_skeleton, options, clip_name, float(entry["cycle"]), bool(entry["stroking"])
			)
			source = "authored"
			if clip.get_track_count() == 0 and baked != null and baked.get_track_count() > 0:
				clip = baked
				source = "baked-fallback"
		if clip.get_track_count() == 0:
			push_warning("Player3D: could not build '%s'." % clip_name)
			continue
		library.add_animation(clip_name, clip)
		_authored_swim_clips.append(clip_name)
		print("Player3D: %s %s clip '%s' (%.2f s, %d tracks)" % [
			source, "stroke" if bool(entry["stroking"]) else "float", clip_name, clip.length,
			clip.get_track_count(),
		])
	# Leave the rig in the idle pose: `_install_animations` measures the cadence next.
	_animation_player.play(idle_clip, 0.0)
	_animation_player.seek(0.0, true)
	_skeleton.force_update_all_bone_transforms()


## A rig with neither an authored swim (`_add_swim_clips`) nor a swim clip of its own keeps the
## walk cycle as its stand-in: played slowly, without cadence locking, with the legs cycling under
## the surface. The rig, skeleton and animation set are untouched.
func _uses_real_swim_clip() -> bool:
	var short: String = _short_name(_current_clip)
	return SWIM_IDLE_CLIPS.has(short) or SWIM_CLIPS.has(short)

func _uses_horizontal_swim_clip() -> bool:
	return SWIM_CLIPS.has(_short_name(_current_clip))

func _uses_authored_swim_clip() -> bool:
	return _authored_swim_clips.has(_short_name(_current_clip))


## Treading water rather than swimming: the authored float is the clip playing. It is a different
## posture from the stroke and rides at a different depth, so the water placement and the transition
## blend both have to know which one it is.
func _uses_float_clip() -> bool:
	return _uses_authored_swim_clip() and _short_name(_current_clip) == "SwimIdle"

func _play_swim_clip() -> void:
	# Prefer the real swim clips. The float while holding position, the stroke once the learner is
	# actually pushing, so the two are never confused. The hand-over between them is a posture
	# change, so it gets the longer `SWIM_BLEND` rather than the locomotion crossfade.
	# The state follows the control, not the velocity: releasing the pad must drop the crawl at
	# once instead of coasting through it while drag slows the body down. `planar_speed` is still
	# used for the stroke's playback effort, which is what it is good for.
	var idle: bool = not _swim_input_active
	var clip: String = _find_clip(SWIM_IDLE_CLIPS if idle else SWIM_CLIPS)
	if clip != "":
		_try_play(clip, SWIM_BLEND)
		if _animation_player != null:
			if idle:
				# The float is authored at its own pace; scaling it by speed would make holding
				# position look like effort.
				_animation_player.speed_scale = 1.0
			else:
				var effort: float = clampf(planar_speed() / SWIM_SPEED, 0.0, 1.0)
				_animation_player.speed_scale = lerpf(0.85, 1.10, effort)
		return
	# Stand-in: the walk cycle, played slowly and without cadence locking.
	clip = _find_clip(WALK_CLIPS)
	if clip == "":
		clip = _find_clip(RUN_CLIPS)
	if clip == "":
		_play_first_available(IDLE_CLIPS)
		return
	_try_play(clip)
	if _animation_player != null:
		var effort: float = clampf(planar_speed() / SWIM_SPEED, 0.0, 1.0)
		_animation_player.speed_scale = SWIM_CLIP_SPEED * lerpf(SWIM_CLIP_LOW, 1.0, effort)


## True when the walk mode is asked for: the touch WALK toggle or the desktop CTRL key.
func _walk_requested() -> bool:
	return external_walk or Input.is_physical_key_pressed(KEY_CTRL)


## True when the jog gear is asked for: the touch JOG toggle or the desktop ALT key. ALT is the one
## desktop modifier the other gears do not use -- SHIFT is the sprint and CTRL the stroll -- so the
## three gears stay one key each and none of them steals another's binding.
func _jog_requested() -> bool:
	return external_jog or Input.is_physical_key_pressed(KEY_ALT)


func _read_direction() -> Vector2:
	# The touch pad is a direction control, not a throttle (digital response):
	# past the joystick's deadzone the pad vector is normalised to unit
	# length, so any valid deflection commands the full gear speed while
	# direction stays proportional to the stick vector. Normalising as a
	# whole (never per-axis) keeps diagonals at straight speed. The keyboard
	# vector is untouched, exactly as before, so desktop input is unchanged.
	var pad: Vector2 = external_direction
	if pad.length_squared() > 0.0:
		pad = pad.normalized()
	if not control_enabled:
		return pad
	var keyboard: Vector2 = Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_up", "move_down"),
	)
	return (keyboard + pad).limit_length(1.0)


func _update_animation() -> void:
	if is_swimming:
		_play_swim_clip()
		return
	if is_wading:
		# The ordinary run animation never plays in water: at wading speed the walk cycle is what
		# reads as pushing through it.
		_just_landed = false
		_play_or_fallback(WALK_CLIPS, RUN_CLIPS)
		_lock_cadence()
		return
	if not is_on_floor():
		_just_landed = false
		_play_or_fallback(JUMP_CLIPS, RUN_CLIPS)
		_lock_cadence()
		return
	var speed: float = planar_speed()
	var sprinting: bool = external_sprint or Input.is_physical_key_pressed(KEY_SHIFT)
	var jogging: bool = _jog_requested() and not sprinting
	var wants_stroll: bool = _walk_requested() and not sprinting and not jogging
	# The slow walk is selected by intent while below its hand-over speed, and held through that
	# hand-over in both directions: leaving walk mode keeps the slow clip until the avatar is fast
	# enough for the travel gait, so the switch always happens where the two contact speeds match.
	var strolling: bool = STROLL_CLIPS.has(_short_name(_current_clip))
	# The gears are chosen by ground speed rather than by which key is held, so a gear change is a
	# crossfade through the hand-over speed: walk -> jog at 2.75, jog -> sprint at 6.75, and the same
	# speeds on the way back down. Each of those is the midpoint of the two cruise speeds, where both
	# clips are inside their own playback band and neither planted foot has to slide.
	if speed <= MOVING_THRESHOLD:
		_play_first_available(IDLE_CLIPS)
	elif speed >= JOG_TO_SPRINT_SPEED:
		_play_first_available(RUN_CLIPS)
	elif speed >= WALK_TO_JOG_SPEED:
		_play_or_fallback(JOG_CLIPS, RUN_CLIPS)
	elif speed <= STROLL_TO_JOG_SPEED and (wants_stroll or strolling):
		_play_or_fallback(STROLL_CLIPS, WALK_CLIPS)
	else:
		_play_or_fallback(WALK_CLIPS, RUN_CLIPS)
	# On the first grounded frame after a jump, re-seat the locomotion animation on
	# an upright idle pose briefly (~0.12 s) so the gait clip's first phase is not an
	# airborne-inherited (crouched) pose. This is a state-transition one-shot, not a
	# per-frame reset: after the window the gait clip runs normally for the rest of
	# the movement.
	if _just_landed:
		_just_landed = false
		_post_landing_idle_until = Engine.get_process_frames() + 7
		_play_first_available(IDLE_CLIPS)
		if _animation_player != null:
			_animation_player.seek(0.0, true)
		_lock_cadence()
		return
	if Engine.get_process_frames() < _post_landing_idle_until:
		_play_first_available(IDLE_CLIPS)
		_lock_cadence()
		return
	_lock_cadence()


## Plays the first clip in `preferences` that the rig actually has, or the first of
## `fallback` when it has none. This is what keeps a pack with no walk cycle moving
## instead of sliding along in a T-pose.
func _play_or_fallback(preferences: Array[String], fallback: Array[String]) -> void:
	if _play_first_available(preferences):
		return
	_play_first_available(fallback)


func _play_first_available(preferences: Array[String]) -> bool:
	var clip: String = _find_clip(preferences)
	if clip == "":
		return false
	_try_play(clip)
	return true


## Packs name clips differently and Godot prefixes imported libraries, so "Idle" arrives as
## "Root|Idle" from Kenney while KayKit ships a flat "Idle_A". Match on the last segment.
func _find_clip(preferences: Array[String]) -> String:
	if _animation_player == null:
		return ""
	for clip_id: String in _animation_clip_names():
		if preferences.has(_short_name(clip_id)):
			return clip_id
	return ""


func _short_name(clip_id: String) -> String:
	var separator: int = clip_id.rfind("|")
	return clip_id if separator < 0 else clip_id.substr(separator + 1)


## The clips this player loops, as opposed to the jump, which is a one-shot by design.
func _looped_locomotion(clip: String) -> bool:
	for names: Array[String] in [
		IDLE_CLIPS, WALK_CLIPS, STROLL_CLIPS, JOG_CLIPS, RUN_CLIPS, SWIM_IDLE_CLIPS, SWIM_CLIPS,
	]:
		if names.has(_short_name(clip)):
			return true
	return false


func _try_play(clip: String, blend: float = ANIM_BLEND) -> bool:
	if _animation_player == null or not _animation_player.has_animation(clip):
		return false
	if _current_clip != clip:
		_current_clip = clip
		# The imported clips arrive as one-shots: Godot's glTF importer leaves `loop_mode` at
		# LOOP_NONE, so a locomotion clip plays a single cycle and then holds its last pose. That is
		# invisible in the idle -- its last pose is its first -- and correct for the jump, but the run
		# then freezes into a statue that slides along the road. Measured, not assumed: the play-through
		# harness's run leg showed both ankles at a constant height riding exactly with the body for
		# the whole probe, which is a frozen pose and not a contact-clean one.
		if _looped_locomotion(clip):
			var animation: Animation = _animation_player.get_animation(clip)
			if animation != null and animation.loop_mode != Animation.LOOP_LINEAR:
				animation.loop_mode = Animation.LOOP_LINEAR
		_animation_player.play(clip, blend)
	return true


## Plays the idle loop. Intended for display figures and embedded previews that drive
## their own movement outside the physics loop (simulate_physics=false).
func play_idle() -> void:
	_post_landing_idle_until = 0
	_play_first_available(IDLE_CLIPS)
	if _animation_player != null:
		_animation_player.speed_scale = 1.0


## Plays the walk loop, falling back to run like normal locomotion. Intended for display
## figures and embedded previews that move the avatar externally.
func play_walk() -> void:
	_post_landing_idle_until = 0
	_play_or_fallback(WALK_CLIPS, RUN_CLIPS)
	if _animation_player != null:
		_animation_player.speed_scale = 1.0


# --- state readout used by the village's verification pass -------------------

func planar_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func current_clip() -> String:
	return _current_clip


## How long one cycle of the clip that is playing takes right now, in seconds of wall clock: the
## clip's own length divided by the playback scale. This is what makes the foot-slide measurement
## comparable between clips -- a fixed time window covers most of a run's stance and only part of a
## walk's, so the walk's window has to be a fixed fraction of its longer cycle instead.
func cycle_seconds() -> float:
	if _animation_player == null:
		return 0.0
	var clip: Animation = _animation_player.get_animation(_current_clip)
	if clip == null or clip.length <= 0.0:
		return 0.0
	return clip.length / maxf(_animation_player.speed_scale, 0.01)


func is_airborne() -> bool:
	return simulate_physics and not is_on_floor()


## --- water readout ---------------------------------------------------------

## Water over the avatar's feet but not deep enough to float in.
func wading() -> bool:
	return is_wading


## Floating off the bed in deep water.
func swimming() -> bool:
	return is_swimming


## Whether a swim command is held right now. QA uses this to check that the state follows input,
## not the leftover velocity from a released pad.
func swim_input_active() -> bool:
	return _swim_input_active


func in_water() -> bool:
	return is_swimming or is_wading


## Depth of the water under the avatar's feet in metres; zero on dry land.
func water_depth_now() -> float:
	return water_depth


## World height of the water sheet the avatar is in; only meaningful while `in_water()`.
func water_line_y() -> float:
	return water_surface_y


func jump_count() -> int:
	return _jump_count


## Snapshot of what the animation is actually doing to the skeleton right now: the relevant
## core bones' custom position and rotation euler angles (degrees).Used only as a diagnostic,
## since there is no visual access.
func pose_diagnostic() -> String:
	if _skeleton == null:
		return "no skeleton"
	var bones: Array[String] = [
		"Hips", "HipsCtrl", "Spine", "Chest",
		"LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeRoll", "LeftFootCtrl",
		"RightUpLeg", "RightLeg", "RightFoot", "RightToes",
	]
	var parts: PackedStringArray = PackedStringArray()
	for bone_name: String in bones:
		var idx: int = _skeleton.find_bone(bone_name)
		if idx < 0:
			continue
		var pos: Vector3 = _skeleton.get_bone_pose_position(idx)
		var rot: Quaternion = _skeleton.get_bone_pose_rotation(idx)
		var e: Vector3 = rot.get_euler()
		parts.append(
			"%s(p=(%.3f,%.3f,%.3f) e=(%.0f,%.0f,%.0f))" % [
				bone_name, pos.x, pos.y, pos.z,
				rad_to_deg(e.x), rad_to_deg(e.y), rad_to_deg(e.z),
			]
		)
	return "clip=%s speed=%.2f scale=%.2f | sim=%s ctrl=%s | %s" % [
		_current_clip, planar_speed(), (_animation_player.speed_scale if _animation_player != null else 1.0),
		str(simulate_physics), str(control_enabled), " ".join(parts)
	]


func apex_height() -> float:
	return _apex_y


func reset_apex() -> void:
	_apex_y = global_position.y


## Which clip each state actually resolved to on this rig. Makes the pack's limits
## measurable rather than assumed: Kenney reports walk=- because it ships none.
func clip_resolution() -> Dictionary:
	return {
		"idle": _resolved(IDLE_CLIPS),
		"walk": _resolved(WALK_CLIPS),
		"jog": _resolved(JOG_CLIPS),
		"run": _resolved(RUN_CLIPS),
		"jump": _resolved(JUMP_CLIPS),
	}


func _resolved(preferences: Array[String]) -> String:
	var clip: String = _find_clip(preferences)
	return "-" if clip == "" else _short_name(clip)


## What the gait work actually measured, in one line. Reports the authored ground speed of each
## locomotion clip, the cycle's stride, and the knee flexion range per clip -- the numbers that show
## the walk is a distinct gait rather than the run slowed down, instead of a claim that it "looks
## right". The walk's legs are authored (`WalkCycleAuthor`); the run is the pack's own clip and
## stands as the reference.
func gait_report() -> String:
	if _foot_bones.size() != 2:
		return "no ankle pair found on the rig; cadence locking off"
	var resume: String = _current_clip
	var parts: PackedStringArray = PackedStringArray()
	parts.append("probe=%s/%s" % [
		_skeleton.get_bone_name(_foot_bones[0]), _skeleton.get_bone_name(_foot_bones[1])
	])
	parts.append("chain=%s" % _chain_names(_foot_bones[0]))
	for clip: String in [_find_clip(WALK_CLIPS), _find_clip(JOG_CLIPS), _find_clip(RUN_CLIPS)]:
		if clip == "":
			continue
		var measured: Dictionary = _authored_speeds.get(clip, {})
		var animation: Animation = _animation_player.get_animation(clip)
		parts.append(
			"%s speed=%.2f m/s stride=%.2f m planted=%.0f%% lift=%.2f m knee=%.0f deg stance(25..75)=%.2f..%.2f m/s backwards=%.0f%% %s loop=%s" % [
				_short_name(clip),
				float(measured.get("speed", 0.0)),
				float(measured.get("stride", 0.0)),
				float(measured.get("plant", 0.0)) * 100.0,
				float(measured.get("lift", 0.0)),
				knee_flexion(clip),
				float(measured.get("p25", 0.0)),
				float(measured.get("p75", 0.0)),
				float(measured.get("backwards", 0.0)) * 100.0,
				"cadence-locked" if _ground_speeds.has(clip) else "REJECTED",
				"linear" if animation != null and animation.loop_mode == Animation.LOOP_LINEAR else "once",
			]
		)
	# Probing the clips moved the player off whatever was playing; put it back.
	if resume != "" and _animation_player != null and _animation_player.has_animation(resume):
		_animation_player.play(resume)
	return "; ".join(parts) if not parts.is_empty() else "no locomotion clips"


## The measured profile of a locomotion clip -- authored speed, stride, planted fraction, ankle
## lift -- so callers can assert the *shape* of the gait rather than only that something moves.
func authored_profile(clip: String) -> Dictionary:
	if not _authored_speeds.has(clip):
		return {}
	return _authored_speeds[clip]


## The ground speed the cadence lock measured for `clip`, in m/s. Zero when the clip has no
## trustworthy measurement. This is the same number `_lock_cadence()` divides by, exposed so the
## focused tests can verify the lock and its slide without re-deriving it from the profile.
func authored_speed(clip: String) -> float:
	return float(_ground_speeds.get(clip, 0.0))


## The clip the walk state resolves to on this rig: the pack's own walk if it ships one, otherwise
## the synthesized `Walk`.
func walk_clip() -> String:
	return _find_clip(WALK_CLIPS)


## The clip the dedicated slow walk resolves to, or "" on a rig that did not get one (for example
## a pack with its own authored walk, which `_synthesize_walk` leaves untouched).
func stroll_clip() -> String:
	return _find_clip(STROLL_CLIPS)


## What the slow walk's authoring pass measured, for diagnostics and verification. Empty when the
## rig has no slow walk.
func stroll_authoring() -> Dictionary:
	return _stroll_authoring


## The clip the jog gear resolves to, or "" on a rig that did not get an authored jog.
func jog_clip() -> String:
	return _find_clip(JOG_CLIPS)


## What the jog's authoring pass measured, for diagnostics and verification. Empty when the rig
## has no authored jog.
func jog_authoring() -> Dictionary:
	return _jog_authoring


## The clip the sprint state resolves to on this rig: the pack's own run if it ships one, otherwise
## the synthesized walk standing in for it.
func run_clip() -> String:
	return _find_clip(RUN_CLIPS)


## What the gait is doing right now: the clip playing, the playback scale the cadence lock chose,
## the measured authored speed behind that choice, and the ground speed being covered. Printed by
## the play-through harness so a slide measurement can be explained rather than just observed.
func cadence_report() -> String:
	if _animation_player == null:
		return "no animation player"
	var ground: float = planar_speed()
	if not _ground_speeds.has(_current_clip):
		return "%s at %.2fx (authored none, ground %.2f m/s)" % [
			_short_name(_current_clip), _animation_player.speed_scale, ground,
		]
	var authored: float = float(_ground_speeds[_current_clip])
	var contact: float = authored * _animation_player.speed_scale
	return "%s at %.2fx (authored %.2f m/s, ground %.2f m/s, slide %.2f m/s)" % [
		_short_name(_current_clip), _animation_player.speed_scale,
		authored, ground, ground - contact,
	]


## Animation-cache counters for probes/tests: synthesis is paid once per cache key per
## process, so a cold launch should show exactly one library miss (plus one cadence miss
## for the gait-analysing learner) and hits for every later avatar on the same rig.
static func library_cache_report() -> Dictionary:
	return {
		"library_hits": _library_hits,
		"library_misses": _library_misses,
		"cadence_hits": _cadence_hits,
		"cadence_misses": _cadence_misses,
		"cached_libraries": _animation_library_cache.size(),
		"keys": _animation_library_cache.keys(),
	}


## How far the knee bends at its most bent over one cycle of `clip`, in degrees. Measured
## geometrically -- the angle between the thigh and the shin -- rather than from a bone's own
## rotation, because a rig can park an unkeyed IK control bone anywhere along the leg and a
## rotation span would then describe a bone that never moves. A straight leg reads 0.
func knee_flexion(clip: String) -> float:
	if _knee_bones.size() != 2 or _hip_bones[0] < 0 or _animation_player == null:
		return 0.0
	if not _animation_player.has_animation(clip):
		return 0.0
	var animation: Animation = _animation_player.get_animation(clip)
	if animation.length <= 0.0:
		return 0.0
	_animation_player.play(clip)
	var widest: float = 0.0
	var thinnest: float = 180.0
	for sample: int in CADENCE_SAMPLES:
		_animation_player.seek(animation.length * float(sample) / float(CADENCE_SAMPLES), true)
		var bend: float = _knee_bend(_hip_bones[0], _knee_bones[0], _foot_bones[0])
		widest = maxf(widest, bend)
		thinnest = minf(thinnest, bend)
	# The range, not the absolute angle: a rig whose rest pose has the knee already bent would
	# otherwise report a large number for a stiff clip.
	return widest - thinnest


## Interior angle at the knee: 0 is a straight leg, and larger is more bent.
func _knee_bend(thigh: int, shin: int, ankle: int) -> float:
	var upper: Vector3 = _bone_world(shin) - _bone_world(thigh)
	var lower: Vector3 = _bone_world(ankle) - _bone_world(shin)
	if upper.length_squared() < 0.00000001 or lower.length_squared() < 0.00000001:
		return 0.0
	return rad_to_deg(upper.normalized().angle_to(lower.normalized()))


## The leg chain the gait measurement resolved from the foot: toe/foot, shin, thigh, and the pelvis
## the hip hangs from. Printed so the probe choice is checkable rather than a guess -- on Kenney's
## rig this reads "LeftFoot <- LeftLeg <- LeftUpLeg <- Hips".
func _chain_names(bone: int) -> String:
	var names: PackedStringArray = PackedStringArray()
	var current: int = bone
	var depth: int = 0
	while current >= 0 and depth < 4:
		names.append(_skeleton.get_bone_name(current))
		current = _skeleton.get_bone_parent(current)
		depth += 1
	return " <- ".join(names)


## Ankle positions in world space, for the play-through harness's foot-slide check.
func foot_world_positions() -> Array[Vector3]:
	var positions: Array[Vector3] = []
	for foot: int in _foot_bones:
		positions.append(_bone_world(foot))
	return positions


## Playback speed currently applied to the clip that is playing.
func speed_scale() -> float:
	return 1.0 if _animation_player == null else _animation_player.speed_scale


func cadence_locked() -> bool:
	return _cadence_measured


## Cross-check of this file's own forward kinematics against the engine's cached bone globals.
## Zero means the stride and ground-speed numbers above are read off the same pose the renderer
## draws. Reported by --verify rather than trusted.
func forward_kinematics_error() -> float:
	if _skeleton == null or _foot_bones.is_empty():
		return 0.0
	var worst: float = 0.0
	for bone: int in _foot_bones:
		worst = maxf(
			worst, _skeleton.get_bone_global_pose(bone).origin.distance_to(_posed_global(bone).origin)
		)
	return worst


## Diagnostics for the prototype's --selfcheck pass. Answers the questions that a
## screenshot cannot: did the rig import, did the animation tracks bind, and does the
## skeleton pose actually change over time.
func animation_report() -> String:
	var lines: PackedStringArray = PackedStringArray()
	var bone_count: int = _skeleton.get_bone_count() if _skeleton != null else -1
	lines.append("  model=%s bones=%d clips=%d" % [
		character_key,
		bone_count,
		_animation_player.get_animation_list().size() if _animation_player != null else 0,
	])
	var resolution: Dictionary = clip_resolution()
	lines.append("  states: idle=%s walk=%s jog=%s run=%s jump=%s" % [
		resolution["idle"], resolution["walk"], resolution["jog"], resolution["run"],
		resolution["jump"],
	])
	lines.append("  skin=%s" % ("none" if skin_key == "" else skin_key))
	lines.append("  gait: %s" % gait_report())
	if _animation_player == null or _animation_player.get_animation_list().is_empty():
		lines.append("  MOTION: no animation player")
		return "\n".join(lines)
	lines.append("  all_clips=%s" % ", ".join(_animation_clip_names()))

	var clip: String = _current_clip
	if clip == "" or not _animation_player.has_animation(clip):
		clip = String(_animation_player.get_animation_list()[0])
	lines.append("  MOTION(%s): %s" % [clip, _probe_motion(clip)])
	return "\n".join(lines)


func _animation_clip_names() -> PackedStringArray:
	if _animations_installed and _clip_names_cached:
		return _clip_names_cache
	return _compute_clip_names()


func _compute_clip_names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	if _animation_player == null:
		return names
	for clip_id: StringName in _animation_player.get_animation_list():
		names.append(String(clip_id))
	return names


## Samples one bone at two points in the clip to prove the animation is actually driving
## the skeleton rather than merely being "playing". Compares bone-local rotation, because
## most clips animate rotation only.
func _probe_motion(clip: String) -> String:
	if _skeleton == null or _skeleton.get_bone_count() == 0:
		return "no skeleton"
	var animation: Animation = _animation_player.get_animation(clip)
	var midpoint: float = maxf(0.05, animation.length * 0.5)
	_animation_player.play(clip)
	_animation_player.seek(0.0, true)
	var first: Array[Quaternion] = _sample_rotations()
	_animation_player.seek(midpoint, true)
	var second: Array[Quaternion] = _sample_rotations()
	var best_bone: int = -1
	var best_degrees: float = 0.0
	for i: int in first.size():
		var degrees: float = rad_to_deg(absf(first[i].angle_to(second[i])))
		if degrees > best_degrees:
			best_degrees = degrees
			best_bone = i
	var verdict: String = "MOVES" if best_degrees > 0.05 else "STATIC (no track drives a skinning bone)"
	if best_bone < 0:
		return verdict
	return "%s  max bone[%d]='%s' rotated %.2f deg over %.2fs (tracks=%d)" % [
		verdict, best_bone, _skeleton.get_bone_name(best_bone), best_degrees, midpoint,
		animation.get_track_count(),
	]


func _sample_rotations() -> Array[Quaternion]:
	var rotations: Array[Quaternion] = []
	for i: int in _skeleton.get_bone_count():
		rotations.append(_skeleton.get_bone_pose_rotation(i))
	return rotations

