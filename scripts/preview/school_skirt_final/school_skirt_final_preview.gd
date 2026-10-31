extends Node3D
## ISOLATED FINAL PREVIEW HARNESS (not wired into production).
##
## Builds the REAL production avatars through `VillageWorld.configure_avatar` - the exact
## function the village uses - so model, skin, hair, sombrero, backpack, rig, Hips
## BoneAttachment3D and animation set are all production-authentic. Nothing is forced
## through a test flag: `wear_skirt` comes from CharacterProfiles exactly as in the game
## (girl = true, boy = false).
##
## Three avatars share the studio:
##   * `Boy`      - untouched production appearance; must keep his original shorts.
##   * `GirlProd` - keeps the current production GirlSkirt (the "before" reference).
##   * `GirlFinal`- production skirt removed from the SAME Hips BoneAttachment3D and the
##                  proposed FinalSchoolSkirt attached in its place (the "after").
## The swap changes no production file; it only replaces the preview node's content on
## the attachment the production profile already created.
##
## The skirt is fitted from live measurements (SkirtFitMeasure): natural-waist / pelvis /
## mid-thigh heights above the Hips bone, arm-excluded body cross-section radii, and the
## measured Hips attachment scale. Dimensions are never hard-coded.
##
## Cameras:
##   * an inspection camera (fov 34) for the close idle / run / jump views,
##   * the PRODUCTION gameplay framing: the real FollowCamera3D script with
##     VillageWorld's shipped offset (0, 4.6, 6.6) and the VillageWorld Camera3D fov 62,
##     so the "actual gameplay camera distance" shots show exactly what the learner sees.
##
## Run windowed (the blank-frame check rejects a headless buffer):
##   Godot.exe --path <project> --resolution 1280x720 \
##       res://scenes/preview/school_skirt_final/SchoolSkirtFinalPreview.tscn

const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/school_skirt_final_preview"
const SETTLE: int = 24

## Preloaded by path so the preview does not depend on global class_name registration
## order (which --check-only and a cold import can resolve differently).
const FINAL_SKIRT_SCRIPT: GDScript = preload("res://scripts/preview/school_skirt_final/final_school_skirt.gd")
const MEASURE_SCRIPT: GDScript = preload("res://scripts/preview/school_skirt_final/skirt_fit_measure.gd")
## The production camera script, used read-only at the production framing values.
const PROD_CAMERA_SCRIPT: GDScript = preload("res://scripts/gameplay/camera/follow_camera_3d.gd")

## Copies of the shipped production framing (VillageWorld.CAMERA_DEFAULT_OFFSET and the
## VillageWorld.tscn Camera3D.fov). Read-only: the production files stay untouched.
const GAMEPLAY_OFFSET: Vector3 = Vector3(0.0, 4.6, 6.6)
const GAMEPLAY_FOV: float = 62.0

## Studio layout (metres).
const BOY_X: float = -2.6
const PROD_GIRL_X: float = -1.5
const FINAL_GIRL_X: float = 0.65

var _failures: int = 0
var _written: int = 0
var _save: TestSaveGuard = null
var _close_cam: Camera3D = null
var _game_rig: Node3D = null
var _game_cam: Camera3D = null


func _ready() -> void:
	_save = TestSaveGuard.new("school_skirt_final_preview")
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	print("skirt_final_preview: writing to %s" % OUT_DIR)
	await get_tree().process_frame
	await _run()
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("SKIRT FINAL PREVIEW RESULT: PASS (%d shots)." % _written)
		get_tree().quit(0)
	else:
		print("SKIRT FINAL PREVIEW RESULT: FAIL - %d issue(s), %d shots." % [_failures, _written])
		get_tree().quit(1)


func _run() -> void:
	_build_studio()

	# --- Real production avatars (profile-driven, nothing forced) ---------------
	var boy: Player3D = _make_avatar("boy", "Boy", BOY_X)
	add_child(boy)
	var prod: Player3D = _make_avatar("girl", "GirlProd", PROD_GIRL_X)
	add_child(prod)
	var girl: Player3D = _make_avatar("girl", "GirlFinal", FINAL_GIRL_X)
	add_child(girl)
	await _frames(SETTLE)

	# --- Profile / attachment checks -------------------------------------------
	_check(boy.wear_skirt == false, "BOY wear_skirt=false (profile default, nothing forced)")
	_check(_find_named(boy, "Skirt") == null, "BOY has no Skirt node (keeps original shorts)")
	_check(prod.wear_skirt == true, "GIRL wear_skirt=true via CharacterProfiles.appearance()")
	_check(girl.wear_skirt == true, "GIRL-FINAL wear_skirt=true via CharacterProfiles.appearance()")
	_report_accessories("BOY", boy)
	_report_accessories("GIRL-PROD", prod)
	_report_accessories("GIRL-FINAL", girl)

	var prod_skirt: Node3D = _find_named(prod, "Skirt") as Node3D
	_check(prod_skirt != null, "PROD girl keeps the untouched production Skirt node")
	if prod_skirt != null:
		var att: Node = prod_skirt.get_parent()
		_check(
			att is BoneAttachment3D and (att as BoneAttachment3D).bone_name == "Hips",
			"PROD skirt still on the Hips BoneAttachment3D"
		)
	var girl_skirt: Node3D = _find_named(girl, "Skirt") as Node3D
	_check(girl_skirt != null, "GIRL-FINAL starts with the production skirt on the real profile")

	# --- Live fit measurement (before any swap or animation) --------------------
	var meas: Dictionary = MEASURE_SCRIPT.measure(girl)
	if meas.is_empty():
		_fail("SkirtFitMeasure returned nothing - cannot fit the skirt from measurements")
		return
	_report_measurements(meas)

	var scale_vec: Vector3 = meas["scale_vec"] as Vector3
	var scale_spread: float = maxf(
		maxf(absf(scale_vec.x - scale_vec.y), absf(scale_vec.y - scale_vec.z)),
		absf(scale_vec.x - scale_vec.z)
	)
	_check(
		scale_spread <= 0.05 * float(meas["bone_scale"]),
		"Hips attachment scale is uniform (%.2f, %.2f, %.2f)" % [scale_vec.x, scale_vec.y, scale_vec.z]
	)
	_check(
		float(meas["up_dot"]) > 0.98,
		"attachment local-up maps to world-up (dot %.3f) - heights map correctly" % float(meas["up_dot"])
	)
	_check(float(meas["waist_h"]) > 0.02, "natural waist sits above the Hips bone (%.3f m)" % float(meas["waist_h"]))
	_check(
		float(meas["waist_r"]) < float(meas["hip_r"]) + 0.02,
		"waist radius %.3f m <= pelvis radius %.3f m + ease (fitted waist)" % [float(meas["waist_r"]), float(meas["hip_r"])]
	)
	_check(
		float(meas["hem_h"]) > float(meas["knee_h"]),
		"hem sits above the knee: hem %+.3f m vs knee %+.3f m above Hips (mid-thigh)" % [
			float(meas["hem_h"]), float(meas["knee_h"]),
		]
	)

	# --- Install the proposed skirt on the SAME Hips attachment -----------------
	var final_skirt: Node3D = _install_final(girl, meas)
	_check(final_skirt != null, "FINAL skirt installed on the same Hips BoneAttachment3D")
	if final_skirt != null:
		var att2: Node = final_skirt.get_parent()
		_check(
			att2 is BoneAttachment3D and (att2 as BoneAttachment3D).bone_name == "Hips",
			"FINAL skirt attached to the Hips bone"
		)
		var mi: MeshInstance3D = _find_mesh(final_skirt)
		if mi == null or mi.mesh == null:
			_fail("FINAL skirt has no mesh")
		else:
			_report_size(mi, final_skirt, meas)

	# --- Inspection camera: idle, run, jump, comparison, boy+girl ---------------
	_close_cam = _add_camera(34.0)
	_close_cam.current = true
	await _frames(4)

	var boy_anim: AnimationPlayer = _find_anim(boy)
	var prod_anim: AnimationPlayer = _find_anim(prod)
	var girl_anim: AnimationPlayer = _find_anim(girl)
	if boy_anim == null or prod_anim == null or girl_anim == null:
		_fail("at least one avatar has no AnimationPlayer - pose checks impossible")
		return

	# Idle views of the final skirt (requirement 1-4).
	_play_idle(prod_anim)
	_play_idle(girl_anim)
	await _frames(4)
	await _capture_girl_views(girl, "girl_idle")

	# Side-by-side comparison (current production vs proposed).
	await _capture_compare(prod, girl, "compare_idle")

	# Running pose (requirement 5) + comparison.
	_play_run(prod_anim)
	_play_run(girl_anim)
	await _frames(4)
	await _capture_close(girl, "girl_run_pose", Vector3(0.0, 0.85, 0.0), 3.2)
	await _capture_pair_angle(prod, girl, "compare_run_quarter")

	# Jumping pose (requirement 6).
	_play_jump(girl_anim)
	await _frames(4)
	await _capture_close(girl, "girl_jump_pose", Vector3(0.0, 0.85, 0.0), 3.2)

	# Boy + girl together (requirement 8): only the girl wears a skirt.
	boy.position = Vector3(FINAL_GIRL_X - 1.2, 0.0, 0.0)
	_play_idle(boy_anim)
	_play_idle(girl_anim)
	await _frames(4)
	await _capture_pair_centered(boy, girl, "boy_girl_together")

	# --- Actual gameplay camera distance (requirement 7) ------------------------
	_game_rig = PROD_CAMERA_SCRIPT.new()
	_game_rig.name = "PreviewGameplayRig"
	(_game_rig as Node3D).target_path = NodePath("../GirlFinal")
	(_game_rig as Node3D).offset = GAMEPLAY_OFFSET
	var game_cam: Camera3D = Camera3D.new()
	game_cam.fov = GAMEPLAY_FOV
	game_cam.near = 0.05
	game_cam.far = 80.0
	(_game_rig as Node3D).add_child(game_cam)
	add_child(_game_rig)
	_game_cam = game_cam
	_game_cam.current = true
	_play_idle(girl_anim)
	await _frames(6)

	var rig: FollowCamera3D = _game_rig as FollowCamera3D
	_check(
		rig != null and rig.offset.distance_to(GAMEPLAY_OFFSET) < 0.001,
		"gameplay rig uses the shipped production offset (0, 4.6, 6.6), fov %.0f" % GAMEPLAY_FOV
	)
	# Default pose: camera on +Z, the avatar's front.
	if rig != null:
		rig.orbit_yaw = 0.0
	await _frames(4)
	await _write("gameplay_distance_front")

	# Quarter angle: straw hat AND pink backpack both in frame at gameplay distance.
	if rig != null:
		rig.orbit_yaw = deg_to_rad(40.0)
	await _frames(4)
	await _write("gameplay_distance_quarter")

	# Behind: the backpack view a learner mostly sees while walking.
	if rig != null:
		rig.orbit_yaw = PI
	await _frames(4)
	await _write("gameplay_distance_back")


## The studio inspection camera. Focus keeps the full figure (hat included) while giving
## the skirt ~100 px of height at 720p for inspection.
func _add_camera(fov: float) -> Camera3D:
	var camera: Camera3D = Camera3D.new()
	camera.fov = fov
	camera.near = 0.05
	camera.far = 60.0
	add_child(camera)
	return camera


# --- capture helpers -------------------------------------------------------------

## Idle front / quarter / side / back of the girl wearing the final skirt.
func _capture_girl_views(subject: Node3D, prefix: String) -> void:
	await _capture_close(subject, "%s_front" % prefix, Vector3(0.0, 0.88, 0.0), 3.2, "front")
	await _capture_close(subject, "%s_quarter" % prefix, Vector3(0.0, 0.88, 0.0), 3.2, "quarter")
	await _capture_close(subject, "%s_side" % prefix, Vector3(0.0, 0.88, 0.0), 3.2, "side")
	await _capture_close(subject, "%s_back" % prefix, Vector3(0.0, 0.88, 0.0), 3.2, "back")


## One inspection shot of `subject`: camera orbiting its position at `distance`,
## looking at subject position + `focus`. The avatar faces +Z, so "front" is +Z.
func _capture_close(
	subject: Node3D,
	shot_name: String,
	focus: Vector3,
	distance: float,
	view: String = "front"
) -> void:
	var centre: Vector3 = subject.global_position + focus
	var camera_pos: Vector3
	match view:
		"quarter":
			camera_pos = Vector3(centre.x + distance * 0.7, centre.y + 0.06, centre.z + distance * 0.7)
		"side":
			camera_pos = Vector3(centre.x + distance, centre.y + 0.06, centre.z)
		"back":
			camera_pos = Vector3(centre.x, centre.y + 0.06, centre.z - distance)
		_:
			camera_pos = Vector3(centre.x, centre.y + 0.06, centre.z + distance)
	_close_cam.look_at_from_position(camera_pos, centre, Vector3.UP)
	await _write(shot_name)


## Current-production girl (left) vs final-skirt girl (right), front and quarter.
func _capture_compare(prod: Node3D, final: Node3D, prefix: String) -> void:
	var centre: Vector3 = Vector3(
		(prod.global_position.x + final.global_position.x) * 0.5, 0.85, 0.0
	)
	_close_cam.look_at_from_position(Vector3(centre.x, 0.91, 3.7), centre, Vector3.UP)
	await _write("%s_front" % prefix)
	_close_cam.look_at_from_position(
		Vector3(centre.x + 2.6, 0.91, 2.6), centre, Vector3.UP
	)
	await _write("%s_quarter" % prefix)


func _capture_pair_angle(prod: Node3D, final: Node3D, shot_name: String) -> void:
	var centre: Vector3 = Vector3(
		(prod.global_position.x + final.global_position.x) * 0.5, 0.85, 0.0
	)
	_close_cam.look_at_from_position(
		Vector3(centre.x + 2.6, 0.91, 2.6), centre, Vector3.UP
	)
	await _write(shot_name)


func _capture_pair_centered(a: Node3D, b: Node3D, shot_name: String) -> void:
	var centre: Vector3 = Vector3(
		(a.global_position.x + b.global_position.x) * 0.5, 0.85, 0.0
	)
	_close_cam.look_at_from_position(Vector3(centre.x, 0.91, 3.4), centre, Vector3.UP)
	await _write(shot_name)


# --- skirt installation ----------------------------------------------------------

## Removes the production Skirt from the girl's existing Hips BoneAttachment3D and
## attaches the proposed FinalSchoolSkirt - configured from the live measurements - to
## that very same attachment node.
func _install_final(girl: Player3D, meas: Dictionary) -> Node3D:
	var prod_skirt: Node3D = _find_named(girl, "Skirt") as Node3D
	if prod_skirt == null:
		_fail("GIRL-FINAL has no production Skirt to replace")
		return null
	var attachment: Node = prod_skirt.get_parent()
	prod_skirt.get_parent().remove_child(prod_skirt)
	prod_skirt.free()
	var final: Node3D = FINAL_SKIRT_SCRIPT.new() as Node3D
	final.name = "Skirt"
	final.call(
		"configure",
		float(meas["waist_h"]), float(meas["waist_r"]),
		float(meas["hip_h"]), float(meas["hip_r"]),
		float(meas["mid_h"]), float(meas["mid_r"]),
		float(meas["hem_h"]), float(meas["hem_r"]),
		float(meas["bone_scale"])
	)
	attachment.add_child(final)
	return final


# --- reports / checks ------------------------------------------------------------

func _report_measurements(meas: Dictionary) -> void:
	print(
		"   info measured: bone_scale=%.2f up_dot=%.3f waist_h=%+.3f r=%.3f | hip_h=%+.3f r=%.3f | mid_h=%+.3f r=%.3f | hem_h=%+.3f r=%.3f (knee %+.3f)" % [
			float(meas["bone_scale"]), float(meas["up_dot"]),
			float(meas["waist_h"]), float(meas["waist_r"]),
			float(meas["hip_h"]), float(meas["hip_r"]),
			float(meas["mid_h"]), float(meas["mid_r"]),
			float(meas["hem_h"]), float(meas["hem_r"]),
			float(meas["knee_h"]),
		]
	)
	print("   info radius profile (offset from Hips : max body radius): %s" % str(meas["profile"]))
	if meas.has("diagnostic"):
		print("   info diagnostic: %s" % str(meas["diagnostic"]))


func _report_accessories(label: String, avatar: Player3D) -> void:
	var sombrero: Node = _find_named(avatar, "CharacterSombrero")
	var cap: Node = _find_named(avatar, "CharacterBaseballCap")
	var backpack: Node = _find_named(avatar, "CharacterBackpack")
	var hair: Node = _find_named(avatar, "GirlHair")
	print("   info %s accessories: hair=%s sombrero=%s cap=%s backpack=%s" % [
		label, str(hair != null), str(sombrero != null), str(cap != null), str(backpack != null),
	])


func _report_size(mi: MeshInstance3D, skirt: Node3D, meas: Dictionary) -> void:
	var arrays: Array = mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	if verts.is_empty():
		_fail("FINAL skirt mesh has no vertices")
		return
	var lo: Vector3 = Vector3(INF, INF, INF)
	var hi: Vector3 = Vector3(-INF, -INF, -INF)
	var to_world: Transform3D = mi.global_transform
	for v: Vector3 in verts:
		var w: Vector3 = to_world * v
		lo = Vector3(minf(lo.x, w.x), minf(lo.y, w.y), minf(lo.z, w.z))
		hi = Vector3(maxf(hi.x, w.x), maxf(hi.y, w.y), maxf(hi.z, w.z))
	var size: Vector3 = hi - lo
	print("   info FINAL skirt world AABB size=(x=%.3f y=%.3f z=%.3f)" % [size.x, size.y, size.z])

	var design: Dictionary = skirt.get("last_design") as Dictionary
	if not design.is_empty():
		var flare: float = float(design["flare"])
		var band_gap: float = float(design["band_r"]) - float(meas["waist_r"])
		print(
			"   info design: waist_peak=%.3f hem_peak=%.3f hem_valley=%.3f flare=%.2f band_gap=%.3f m" % [
				float(design["waist_peak"]), float(design["hem_peak"]),
				float(design["hem_valley"]), flare, band_gap,
			]
		)
		# Waist->hem flare is body-driven on this rig (the pelvis is wider than the
		# natural waist), so the honest test of "gentle A-line" is the design's own
		# contribution: how far the hem opens beyond the hips.
		_check(flare >= 1.15 and flare <= 2.2, "A-line flare %.2f x waist (body-driven waist->hem, no tube)" % flare)
		_check(
			float(design["hem_peak"]) <= float(design["hip_peak"]) * 1.15,
			"hem adds at most 15%% beyond the hips (%.3f <= %.3f x 1.15) - fitted A-line, not a cone" % [
				float(design["hem_peak"]), float(design["hip_peak"]),
			]
		)
		_check(
			float(design["hem_valley"]) >= float(meas["hem_r"]) + 0.003,
			"hem valleys clear the thighs (%.3f >= %.3f + 0.003)" % [
				float(design["hem_valley"]), float(meas["hem_r"]),
			]
		)
		_check(
			band_gap >= 0.004 and band_gap <= 0.030,
			"waistband sits %.3f m off the measured waist - fitted, not floating, no gap" % band_gap
		)
		_check(
			float(design["hem_peak"]) > float(design["hip_peak"]),
			"hem (%.3f m) wider than hips (%.3f m) - reads as a skirt, not shorts" % [
				float(design["hem_peak"]), float(design["hip_peak"]),
			]
		)

	_check(size.y >= 0.15 and size.y <= 0.35, "skirt height %.3f m is mid-thigh school-skirt scale (0.15-0.35)" % size.y)
	_check(size.x <= 0.60, "skirt width %.3f m is not an oversized cone" % size.x)


# --- studio / avatars -------------------------------------------------------------

func _build_studio() -> void:
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.54, 0.72, 0.86)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.85, 0.90, 1.0)
	environment.ambient_light_energy = 0.9
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.15
	sun.shadow_enabled = false
	add_child(sun)
	var ground_mesh: PlaneMesh = PlaneMesh.new()
	ground_mesh.size = Vector2(24.0, 24.0)
	var ground_material: StandardMaterial3D = StandardMaterial3D.new()
	ground_material.albedo_color = Color(0.31, 0.48, 0.22)
	ground_material.roughness = 0.95
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.mesh = ground_mesh
	ground.material_override = ground_material
	add_child(ground)


## Builds an avatar through the REAL production avatar-configuration path.
func _make_avatar(character_id: String, node_name: String, x: float) -> Player3D:
	var player: Player3D = Player3D.new()
	player.name = node_name
	player.control_enabled = false
	player.face_movement = false
	player.simulate_physics = false
	player.analyze_gait = false
	VillageWorld.configure_avatar(player, character_id)
	player.position = Vector3(x, 0.0, 0.0)
	return player


# --- animation helpers -----------------------------------------------------------

func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var found: AnimationPlayer = _find_anim(child)
		if found != null:
			return found
	return null


func _pick_clip(player: AnimationPlayer, options: Array) -> String:
	if player == null:
		return ""
	var all: PackedStringArray = player.get_animation_list()
	for clip: String in options:
		if player.has_animation(clip):
			return clip
	for want: String in options:
		for existing: String in all:
			if existing.contains(want):
				return existing
	return ""


func _play_idle(player: AnimationPlayer) -> void:
	var clip: String = _pick_clip(player, ["Idle_A", "Idle", "Idle_B", "Idle_No"])
	if clip != "" and player != null:
		player.play(clip)
		player.seek(0.4, true)


func _play_run(player: AnimationPlayer) -> void:
	var clip: String = _pick_clip(player, ["Walk", "Walking_A", "Running_A", "Run"])
	if clip != "" and player != null:
		player.play(clip)
		player.seek(player.get_animation(clip).length * 0.5, true)


func _play_jump(player: AnimationPlayer) -> void:
	var clip: String = _pick_clip(player, ["Jump_Full_Short", "Jump_Full_Long", "Jump_Start", "Jump_Idle", "Jump"])
	if clip != "" and player != null:
		player.play(clip)
		player.seek(player.get_animation(clip).length * 0.4, true)


# --- generic helpers -------------------------------------------------------------

func _find_named(node: Node, target: String) -> Node:
	if String(node.name).to_lower() == target.to_lower():
		return node
	for child: Node in node.get_children():
		var found: Node = _find_named(child, target)
		if found != null:
			return found
	return null


func _find_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child: Node in node.get_children():
		var found: MeshInstance3D = _find_mesh(child)
		if found != null:
			return found
	return null


func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().process_frame


func _write(shot_name: String) -> void:
	for settle: int in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		_fail("no viewport image for '%s'" % shot_name)
		return
	var path: String = "%s/%s.png" % [OUT_DIR, shot_name]
	if image.save_png(path) != OK:
		_fail("could not write '%s'" % path)
		return
	_written += 1
	var spread: int = _pixel_spread(image)
	if spread < 8:
		_fail("'%s' looks blank (spread %d)" % [shot_name, spread])
	else:
		print("   ok   wrote %s (spread %d)" % [shot_name, spread])


func _pixel_spread(image: Image) -> int:
	var low: int = 255
	var high: int = 0
	var step_x: int = maxi(1, image.get_width() / 32)
	var step_y: int = maxi(1, image.get_height() / 18)
	for y: int in range(0, image.get_height(), step_y):
		for x: int in range(0, image.get_width(), step_x):
			var colour: Color = image.get_pixel(x, y)
			for channel: float in [colour.r, colour.g, colour.b]:
				var value: int = int(channel * 255.0)
				low = mini(low, value)
				high = maxi(high, value)
	return high - low


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
	else:
		_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)
