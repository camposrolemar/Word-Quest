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
## Ground speeds, taken from the gait the packs actually ship rather than from feel. Measured by
## Focused review pass: the movement pair was tuned back up to 5.0 / 8.0 m/s for responsiveness,
## but the cadence pipeline above is allowed to range up to 4.0x, so at 8.0 m/s the run clip
## still cadence-locks to ~3.17x instead of skating by 5.48 m/s of leftover speed. ACCELERATION
## stays on a firm ramp so the feet plant between strides.
const WALK_SPEED: float = 5.0
const RUN_SPEED: float = 8.0
## Slight bump from 14 so the new higher target speeds are reached in a fraction of a second rather
## than the ~half second the old pair needed. Still a firm (not instant) ramp, so the avatar
## plants between strides instead of snapping.
const ACCELERATION: float = 18.0
const TURN_LERP: float = 12.0
const MOVING_THRESHOLD: float = 0.35
## v^2 / 2g with the gravity above puts the apex at about 1.35 m -- a hop a child would
## clear comfortably, and low enough that the follow camera does not have to lurch.
const JUMP_VELOCITY: float = 8.4

## --- locomotion cadence ------------------------------------------------------
## Every ground clip is authored for one particular ground speed. Playing it at exactly 1x while
## the avatar travels at a different speed is what makes the feet skate: the planted foot is
## driven backwards at the clip's speed, not the avatar's. `_measure_clip_ground_speed()` reads
## the authored speed out of the clip itself, and the playback is scaled by speed / authored so
## the planted foot stands still in the world -- which is the whole of "no foot sliding".
const CADENCE_MIN: float = 0.45
## Raised from 1.9: at 5.0 / 8.0 m/s the walk (authored 1.59) needs ~3.14x playback and the run
## (authored 2.52) needs ~3.17x, so the old cap of 1.9 clamped the cadence in the middle, leaving
## the feet to skate by the difference rather than standing them still.
const CADENCE_MAX: float = 4.0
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

## Set by the village scene from the on-screen pad. Kept as plain properties rather than
## signals so the prototype has no ordering dependency between the two scripts.
var external_direction: Vector2 = Vector2.ZERO
var external_jump: bool = false
## Touch has no SHIFT key, so the on-screen RUN toggle drives the same sprint path. Without
## this a tablet learner could never reach RUN_SPEED.
var external_sprint: bool = false
## Direction from the learner to the camera, set by the village from its orbit rig. The pad's
## UP arrow and the keyboard's forward key must both walk away from the camera, not along a
## fixed world axis, once the learner has dragged the view around. Zero is the shipped
## behind-the-avatar stance, so a player used without a camera keeps world-relative controls.
var camera_yaw: float = 0.0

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
static var _animation_library_cache: Dictionary = {}

var _model_root: Node3D
var _skeleton: Skeleton3D
var _animation_player: AnimationPlayer
var _hair_attachment: BoneAttachment3D
var _skirt_attachment: BoneAttachment3D
var _backpack_attachment: BoneAttachment3D
var _sombrero_attachment: BoneAttachment3D
var _cap_attachment: BoneAttachment3D
var _current_clip: String = ""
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
## Ankle, knee-parent and hip bones of both legs, found from the rig's own rest pose.
var _foot_bones: Array[int] = []
var _knee_bones: Array[int] = []
var _hip_bones: Array[int] = []
## The pelvis the legs hang from; the frame the feet's travel is measured in.
var _hips_bone: int = -1
## Set when the gait measurement passed its own sanity checks and cadence locking is in use.
var _cadence_measured: bool = false


func _ready() -> void:
	# Idempotent: the village also installs these. Called here so a bare Player3D
	# dropped into any scene cannot query a missing action.
	GameInput.install()
	_build_model()

func _build_model() -> void:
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
	_install_animations(visual)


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
	var cache_key: String = "%s|%s" % [character_key, _skeleton.name]
	var library: AnimationLibrary = _animation_library_cache.get(cache_key) as AnimationLibrary
	var first_build: bool = library == null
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
	_resolve_leg_bones()
	if first_build:
		_synthesize_walk(library)
		_strip_ik_controls_from_jump(library)
		_animation_library_cache[cache_key] = library
	if analyze_gait:
		_measure_cadence()
	_play_first_available(IDLE_CLIPS)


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
	library.add_animation(
		SYNTH_WALK_NAME,
		WalkCycleSynth.build(
			run, track_bones, standing[0], running,
			WalkCycleSynth.IDLE_BLEND,
			WalkCycleSynth.PERIOD_SCALE,
			WalkCycleSynth.BOB_SCALE,
			profile["weights"],
			profile["warp"]
		)
	)


## How the source cycle is re-timed and re-blended to make a walk out of a run, measured from where
## the feet actually are rather than from assumptions.
##
## Two things separate a walk from a run and both are in the *timing*: a walk holds its stance much
## longer, and it never leaves the ground. This run clip spends a measured 36% of its cycle with both
## feet up, so the source cycle is warped so that the phases where at least one foot is down fill
## WALK_DOWN_SHARE of the output and the airborne phases are squeezed into what is left -- a hop per
## step becomes a brief pass instead of a third of the cycle.
##
## **The legs are left exactly as the pack authored them**, and that is a measured decision rather
## than a stylistic one. The pack's own run clip scores zero skate: its planted foot moves precisely
## as the avatar's own motion carries it, which `--verify`'s planted-foot probe and the play-through
## harness both measure. Blending the stance leg toward the standing pose destroys that, because
## straightening the knee during the stance pushes the ankle forwards while the hip swing carries it
## backwards, and the two nearly cancel -- the foot then travels *with* the body instead of over the
## ground, which measured as 1.5 m/s of skate, the whole walking speed. So the blend is applied to
## everything a walk actually differs in -- arms, torso, and the pelvis travel through BOB_SCALE --
## and the leg bones are held.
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
	for side: bool in [true, false]:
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
	var walk_clip: String = _find_clip(WALK_CLIPS)
	var run_clip: String = _find_clip(RUN_CLIPS)
	for clip: String in [walk_clip, run_clip]:
		if clip == "" or _ground_speeds.has(clip):
			continue
		var measured: Dictionary = _measure_clip_ground_speed(clip)
		var speed: float = measured.get("speed", 0.0)
		if speed >= MIN_AUTHORED_SPEED and speed <= MAX_AUTHORED_SPEED:
			_ground_speeds[clip] = speed
		_authored_speeds[clip] = measured
	_cadence_measured = _ground_speeds.has(walk_clip) and walk_clip != ""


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
func _lock_cadence() -> void:
	if _animation_player == null:
		return
	if not _cadence_measured or not _ground_speeds.has(_current_clip):
		_animation_player.speed_scale = 1.0
		return
	var authored: float = float(_ground_speeds[_current_clip])
	var speed: float = planar_speed()
	_animation_player.speed_scale = clampf(speed / authored, CADENCE_MIN, CADENCE_MAX)


func _physics_process(delta: float) -> void:
	if not simulate_physics:
		return
	var direction: Vector2 = _read_direction()
	var wish: Vector3 = Vector3(direction.x, 0.0, direction.y)
	if wish.length_squared() > 1.0:
		wish = wish.normalized()
	# The pad is screen-relative: UP is toward the top of the screen. Rotating the wish by the
	# camera's orbit makes it walk toward the top of the screen whichever way the view points.
	# A zero yaw is a no-op, so keyboard-only play without a rig is unchanged.
	if not is_zero_approx(camera_yaw):
		wish = wish.rotated(Vector3.UP, camera_yaw)

	var sprinting: bool = external_sprint or Input.is_physical_key_pressed(KEY_SHIFT)
	var target_speed: float = RUN_SPEED if sprinting else WALK_SPEED
	var target: Vector3 = wish * target_speed
	velocity.x = move_toward(velocity.x, target.x, ACCELERATION * delta)
	velocity.z = move_toward(velocity.z, target.z, ACCELERATION * delta)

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

	if face_movement and wish.length_squared() > 0.01:
		var target_yaw: float = atan2(wish.x, wish.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, TURN_LERP * delta))

	_update_animation()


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
	if control_enabled and jump_enabled:
		_jump_queued = true


func _read_direction() -> Vector2:
	if not control_enabled:
		return external_direction
	var keyboard: Vector2 = Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_up", "move_down"),
	)
	return (keyboard + external_direction).limit_length(1.0)


func _update_animation() -> void:
	if not is_on_floor():
		_just_landed = false
		_play_or_fallback(JUMP_CLIPS, RUN_CLIPS)
		_lock_cadence()
		return
	var speed: float = planar_speed()
	if speed <= MOVING_THRESHOLD:
		_play_first_available(IDLE_CLIPS)
	elif speed >= (WALK_SPEED + RUN_SPEED) * 0.5:
		_play_first_available(RUN_CLIPS)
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
	for names: Array[String] in [IDLE_CLIPS, WALK_CLIPS, RUN_CLIPS]:
		if names.has(_short_name(clip)):
			return true
	return false


func _try_play(clip: String) -> bool:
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
		_animation_player.play(clip, ANIM_BLEND)
	return true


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
		"run": _resolved(RUN_CLIPS),
		"jump": _resolved(JUMP_CLIPS),
	}


func _resolved(preferences: Array[String]) -> String:
	var clip: String = _find_clip(preferences)
	return "-" if clip == "" else _short_name(clip)


## What the gait work actually measured, in one line. Reports the authored ground speed of each
## locomotion clip, the cycle's stride, and the knee flexion range per clip -- the number that
## shows the synthesized walk is a gentler gait than the run it came from, rather than a claim
## that it "looks right".
func gait_report() -> String:
	if _foot_bones.size() != 2:
		return "no ankle pair found on the rig; cadence locking off"
	var resume: String = _current_clip
	var parts: PackedStringArray = PackedStringArray()
	parts.append("probe=%s/%s" % [
		_skeleton.get_bone_name(_foot_bones[0]), _skeleton.get_bone_name(_foot_bones[1])
	])
	parts.append("chain=%s" % _chain_names(_foot_bones[0]))
	for clip: String in [_find_clip(WALK_CLIPS), _find_clip(RUN_CLIPS)]:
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


## The clip the walk state resolves to on this rig: the pack's own walk if it ships one, otherwise
## the synthesized `Walk`.
func walk_clip() -> String:
	return _find_clip(WALK_CLIPS)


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
	var authored: String = "none"
	if _ground_speeds.has(_current_clip):
		authored = "%.2f" % float(_ground_speeds[_current_clip])
	return "%s at %.2fx (authored %s m/s, ground %.2f m/s)" % [
		_short_name(_current_clip), _animation_player.speed_scale, authored, planar_speed(),
	]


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
	lines.append("  states: idle=%s walk=%s run=%s jump=%s" % [
		resolution["idle"], resolution["walk"], resolution["run"], resolution["jump"],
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

