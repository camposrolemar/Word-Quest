extends Node
## TEST-ONLY. Phase 11E HUD camera toggle: TP/FP switching via the HUD button.
##
## WHAT THIS PROVES
##   * Exactly one CameraToggleButton exists; default mode is third-person.
##   * One tap activates first-person (only camera current, rig paused),
##     a second restores third-person (orbit preserved, follow resumed).
##   * Player position, velocity, and movement gear survive switching.
##   * Label always names the NEXT mode and matches actual camera state.
##   * Toggle rect overlaps neither HOME nor RESET; it is registered in the
##     camera-control blocked list so look drags never start from it.
##   * Rapid double-press ends where it started (one change per tap).
##   * Same behavior for boy and girl avatars.
##
## Run (isolated):
##   Godot --headless --path <proj> --quit-after 3600 \
##       res://scenes/ui/test_camera_toggle_harness.tscn \
##       -- --test-save-dir=user://__test_saves__/camera_toggle/local

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"

var _checks: int = 0
var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	Engine.max_fps = 60
	_save = TestSaveGuard.new("test_camera_toggle")
	print("== camera toggle: HUD TP/FP switching ==")
	await get_tree().process_frame
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	GameState.reset_progress()
	await _run_for("boy")
	await _run_for("girl")
	_report()


func _run_for(character_id: String) -> void:
	GameState.set_profile("TEST_PLAYER_ONLY", character_id)
	GameState.clear_player_position()
	var packed: PackedScene = load(VILLAGE_SCENE) as PackedScene
	_check(packed != null, "%s: village scene loads" % character_id)
	if packed == null:
		return
	var world: Node3D = packed.instantiate() as Node3D
	get_tree().root.add_child(world)
	var poll: int = 0
	while poll < 7200 and float(world.get("last_ready_ms")) <= 0.0:
		await get_tree().process_frame
		poll += 1
	_check(float(world.get("last_ready_ms")) > 0.0, "%s: village ready" % character_id)
	await get_tree().physics_frame
	await get_tree().physics_frame

	var player: Node3D = world.get_node_or_null("Player") as Node3D
	var rig: Node = world.get_node_or_null("CameraRig")
	var tp_cam: Camera3D = world.get_node_or_null("CameraRig/Camera3D") as Camera3D
	var fp_cam: Camera3D = player.get_node_or_null("HeadPivot/FirstPersonCamera") as Camera3D \
		if player != null else null
	var toggle: Button = world.find_child("CameraToggleButton", true, false) as Button
	_check(_count_named(world, "CameraToggleButton") == 1,
		"%s: exactly one camera toggle button" % character_id)
	_check(toggle != null, "%s: toggle found" % character_id)
	if toggle == null or player == null or rig == null or tp_cam == null or fp_cam == null:
		_check(false, "%s: required nodes present (player/rig/cameras)" % character_id)
		world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
		return

	_check(not bool(player.get("first_person_active")),
		"%s: default mode is third-person" % character_id)
	_check(get_viewport().get_camera_3d() == tp_cam,
		"%s: TP camera current by default" % character_id)
	_check(toggle.text == "1ST\nPERSON",
		"%s: label names next mode (1ST PERSON), got %s" % [character_id, toggle.text.replace("\n", "/")])
	_check(toggle.get_global_rect().size.x >= 64.0 and toggle.get_global_rect().size.y >= 64.0,
		"%s: toggle at least 64x64 (got %s)" % [character_id, str(toggle.get_global_rect().size)])
	var home_b: Button = world.find_child("HomeButton", true, false) as Button
	var reset_b: Button = world.find_child("ResetCameraButton", true, false) as Button
	var t_rect: Rect2 = toggle.get_global_rect()
	_check(home_b != null and not t_rect.intersects(home_b.get_global_rect()),
		"%s: toggle does not overlap HOME" % character_id)
	_check(reset_b != null and not t_rect.intersects(reset_b.get_global_rect()),
		"%s: toggle does not overlap RESET" % character_id)
	var cam_control: Node = world.find_child("CameraLook", true, false)
	var blocked: Array = cam_control.get("blocked_controls") as Array if cam_control != null else []
	_check(toggle in blocked, "%s: toggle registered in look blocked-controls" % character_id)

	# State that must survive switching untouched.
	rig.set("orbit_yaw", 0.7)
	player.set("external_sprint", true)
	var pos_before: Vector3 = player.global_position
	await get_tree().physics_frame

	toggle.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(bool(player.get("first_person_active")), "%s: first tap activates FP" % character_id)
	_check(get_viewport().get_camera_3d() == fp_cam,
		"%s: FP camera is the only current camera" % character_id)
	_check(fp_cam.current and not tp_cam.current, "%s: TP camera deactivated" % character_id)
	_check(bool(rig.get("follow_paused")), "%s: rig follow paused in FP" % character_id)
	_check(toggle.text == "3RD\nPERSON",
		"%s: label now names 3RD PERSON, got %s" % [character_id, toggle.text.replace("\n", "/")])
	_check(absf(player.global_position.x - pos_before.x) < 0.001
		and absf(player.global_position.z - pos_before.z) < 0.001,
		"%s: player position preserved across switch" % character_id)
	var vel: Vector3 = player.get("velocity") as Vector3
	_check(Vector2(vel.x, vel.z).length() < 0.05, "%s: velocity unchanged (no input)" % character_id)
	_check(bool(player.get("external_sprint")), "%s: movement gear preserved" % character_id)
	_check(absf(float(rig.get("orbit_yaw")) - 0.7) < 0.001,
		"%s: TP orbit yaw preserved while in FP" % character_id)
	_check(_count_named(player, "FirstPersonCamera") == 1
		and _count_named(world, "Camera3D") >= 1,
		"%s: no duplicate cameras created" % character_id)

	toggle.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not bool(player.get("first_person_active")), "%s: second tap restores TP" % character_id)
	_check(get_viewport().get_camera_3d() == tp_cam, "%s: TP camera current again" % character_id)
	_check(not bool(rig.get("follow_paused")), "%s: rig follow resumed" % character_id)
	_check(toggle.text == "1ST\nPERSON", "%s: label back to 1ST PERSON" % character_id)
	_check(absf(float(rig.get("orbit_yaw")) - 0.7) < 0.001,
		"%s: orbit yaw still preserved after round-trip" % character_id)

	# Rapid double press: two taps, ends where it started, synced.
	toggle.pressed.emit()
	toggle.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not bool(player.get("first_person_active")),
		"%s: rapid double tap returns to TP (one change per tap)" % character_id)
	_check(toggle.text == "1ST\nPERSON", "%s: label synced after rapid taps" % character_id)

	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().physics_frame


func _count_named(root: Node, target: String) -> int:
	var n: int = 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur.name == target:
			n += 1
		for child: Node in cur.get_children():
			stack.append(child)
	return n


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  ok   %s" % message)
		return
	_failures += 1
	print("  FAIL %s" % message)


func _report() -> void:
	if _save != null and not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - %d camera toggle checks." % _checks)
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d of %d checks failed." % [_failures, _checks])
	get_tree().quit(1)
