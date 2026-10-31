extends Node3D
## ISOLATED GAMEPLAY-CONTEXT CAPTURE (not wired into production).
##
## Loads the REAL VillageWorld scene and lets it spawn the player through the production
## path (GameState profile -> CharacterProfiles.appearance() -> VillageWorld.configure_avatar)
## with the production FollowCamera3D rig at its shipped offset (0, 4.6, 6.6), fov 62 -
## i.e. the exact framing and lighting the learner sees in the actual game.
##
## Capture order:
##   1. `village_current_production_skirt` - the CURRENT production skirt at true
##      gameplay distance (the problem reference; no rig change by this script),
##   2. swap the skirt node for the proposed FinalSchoolSkirt on the SAME Hips
##      BoneAttachment3D (live-measured fit; no production file is modified),
##   3. `village_final_default` / `village_final_quarter` - the proposal at the same
##      framing (front, then a quarter angle showing straw hat + pink backpack),
##   4. `village_final_run` - running away from the camera at gameplay distance,
##   5. `village_final_close` - a closer inspection in the real village lighting
##      (inspection distance only, the same concession the sanctioned
##      capture_girl_appearance tool documents).
##
## Save data is isolated through TestSaveGuard (GameState.reset_progress /
## set_profile write memory only; SaveSystem points at a disposable file that is
## verified byte-identical on exit). The HUD is hidden during captures, like the
## sanctioned capture tool does.
##
## Run windowed (the blank-frame check rejects a headless buffer):
##   Godot.exe --path <project> --resolution 1280x720 \
##       res://scenes/preview/school_skirt_final/VillageGameplayCapture.tscn

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/school_skirt_final_preview"

const WORLD_READY_MAX_FRAMES: int = 900
const WORLD_READY_SPREAD: int = 24
const SETTLE_FRAMES: int = 28
const SHOT_SETTLE_FRAMES: int = 5

const FINAL_SKIRT_SCRIPT: GDScript = preload("res://scripts/preview/school_skirt_final/final_school_skirt.gd")
const MEASURE_SCRIPT: GDScript = preload("res://scripts/preview/school_skirt_final/skirt_fit_measure.gd")

## The shipped production framing, verified (not changed) by this capture.
const PRODUCTION_OFFSET: Vector3 = Vector3(0.0, 4.6, 6.6)

var _failures: int = 0
var _written: int = 0
var _save: TestSaveGuard = null
var _world: VillageWorld = null
var _player: Player3D = null
var _rig: FollowCamera3D = null


func _ready() -> void:
	_save = TestSaveGuard.new("school_skirt_final_village_capture")
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	print("village_capture: writing to %s" % OUT_DIR)
	await get_tree().process_frame
	await _run()
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("VILLAGE GAMEPLAY CAPTURE RESULT: PASS (%d shots)." % _written)
		get_tree().quit(0)
	else:
		print("VILLAGE GAMEPLAY CAPTURE RESULT: FAIL - %d issue(s), %d shots." % [_failures, _written])
		get_tree().quit(1)


func _run() -> void:
	# Same profile sequence the sanctioned capture tool uses: deterministic state,
	# Girl profile through the real GameState (guarded, never persisted by this run).
	GameState.reset_progress()
	GameState.set_profile("Ana", "girl")

	_world = (load(VILLAGE_SCENE) as PackedScene).instantiate() as VillageWorld
	if _world == null:
		_fail("cannot load VillageWorld.tscn")
		return
	add_child(_world)
	await _wait_for_world()
	await _frames(SETTLE_FRAMES)

	_player = _world.get_node_or_null("Player") as Player3D
	_rig = _world.get_node_or_null("CameraRig") as FollowCamera3D
	if _player == null or _rig == null:
		_fail("world is missing Player or CameraRig")
		return
	_set_hud_visible(false)

	_check(_player.wear_skirt == true, "spawned Girl has wear_skirt=true (real profile path)")
	_check(
		_rig.offset.distance_to(PRODUCTION_OFFSET) < 0.001,
		"production camera rig at its shipped offset (0, 4.6, 6.6) - untouched"
	)

	# --- 1. CURRENT production skirt at true gameplay distance -------------------
	await _frames(6)
	await _write("village_current_production_skirt")

	# --- 2. Swap in the proposed skirt on the same Hips attachment ---------------
	var meas: Dictionary = MEASURE_SCRIPT.measure(_player)
	if meas.is_empty():
		_fail("SkirtFitMeasure returned nothing on the spawned player")
		return
	_report_measurements(meas)
	var final_skirt: Node3D = _install_final(_player, meas)
	_check(final_skirt != null, "FINAL skirt installed on the spawned Girl's Hips attachment")
	if final_skirt == null:
		return
	await _frames(4)

	# --- 3. The proposal at the same framing -------------------------------------
	await _write("village_final_default")
	_rig.orbit_yaw = deg_to_rad(40.0)
	await _frames(4)
	await _write("village_final_quarter")

	# --- 4. Running away from the camera, gameplay distance ----------------------
	_rig.reset_behind()
	await _frames(22)  # reset swing is 0.22 s
	Input.action_press("move_up")
	_player.external_sprint = true
	await _frames(18)
	await _write("village_final_run")
	Input.action_release("move_up")
	_player.external_sprint = false
	await _frames(30)

	# --- 5. Closer inspection in the real village lighting ------------------------
	# Inspection distance only (same concession as capture_girl_appearance.gd);
	# the production script and scene files are not modified.
	_rig.offset = Vector3(0.0, 1.7, 2.3)
	_rig.refresh_default_pose()
	_rig.snap_to_target()
	await _frames(5)
	await _write("village_final_close")

	_set_hud_visible(true)
	_world.queue_free()
	_world = null
	await _frames(3)


# --- helpers ---------------------------------------------------------------------

func _install_final(player: Player3D, meas: Dictionary) -> Node3D:
	var prod_skirt: Node3D = _find_named(player, "Skirt") as Node3D
	if prod_skirt == null:
		_fail("spawned Girl has no production Skirt to replace")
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


func _report_measurements(meas: Dictionary) -> void:
	print(
		"   info measured: bone_scale=%.2f up_dot=%.3f waist_h=%+.3f r=%.3f | hip_r=%.3f | mid_h=%+.3f r=%.3f | hem_h=%+.3f r=%.3f (knee %+.3f)" % [
			float(meas["bone_scale"]), float(meas["up_dot"]),
			float(meas["waist_h"]), float(meas["waist_r"]),
			float(meas["hip_r"]),
			float(meas["mid_h"]), float(meas["mid_r"]),
			float(meas["hem_h"]), float(meas["hem_r"]),
			float(meas["knee_h"]),
		]
	)


func _find_named(node: Node, target: String) -> Node:
	if String(node.name).to_lower() == target.to_lower():
		return node
	for child: Node in node.get_children():
		var found: Node = _find_named(child, target)
		if found != null:
			return found
	return null


func _wait_for_world() -> void:
	var frames: int = 0
	while frames < WORLD_READY_MAX_FRAMES:
		_set_hud_visible(false)
		await get_tree().process_frame
		frames += 1
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		if image != null and _pixel_spread(image) > WORLD_READY_SPREAD:
			print("village_capture: world on screen after %d frames." % frames)
			return
	_fail("village never rendered within %d frames" % WORLD_READY_MAX_FRAMES)


func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().process_frame


func _set_hud_visible(shown: bool) -> void:
	if _world == null:
		return
	var hud: CanvasLayer = _world.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = shown


func _write(shot_name: String) -> void:
	for settle: int in SHOT_SETTLE_FRAMES:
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
