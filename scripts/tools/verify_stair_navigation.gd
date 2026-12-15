extends SceneTree
## Verifies the complete stair route on BOTH mirrored bays with the real player:
## F1 ascent, landing crossing, F2 ascent, F2 descent, crossing back and F1 exit.
## The crossing legs run along local X, which is mirrored between the bays, so
## each bay gets its own direction. Run headless:
##   Godot.exe --headless --path <project> --script res://scripts/tools/verify_stair_navigation.gd -- --test-save-dir=user://__test_saves__/<suite>/<run>

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"


func _initialize() -> void:
	var world: Node3D = (load(WORLD_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(world)
	_run(world)


func _run(world: Node3D) -> void:
	for _i: int in 8:
		await physics_frame
	var a: Node3D = (world.get_node_or_null("SchoolCampus") as Node3D).get_node_or_null("A_Building") as Node3D
	var player: CharacterBody3D = world.get_node_or_null("Player") as CharacterBody3D
	player.camera_yaw = 0.0
	var failures: int = 0
	for bay_name: String in ["Stair2_Staircase", "Stair_Staircase"]:
		var stair: Node3D = a.get_node_or_null(bay_name) as Node3D
		var xf: Transform3D = stair.global_transform
		var inv: Transform3D = xf.affine_inverse()
		var s: float = 1.0 if bay_name.begins_with("Stair2") else -1.0
		# Crossing legs run along local X: from the outer flight to the inner one
		# is -X on the south bay and +X on the mirrored north bay.
		var cross: String = "move_up" if s > 0.0 else "move_down"
		var cross_back: String = "move_down" if s > 0.0 else "move_up"
		print("BAY %s (s=%.0f) cross=%s cross_back=%s" % [bay_name, s, cross, cross_back])
		player.global_position = xf * Vector3(s * 12.7, 0.30, 5.60)
		player.velocity = Vector3.ZERO
		var p1: Vector3 = await _leg(player, inv, "F1_up", "move_right", 260,
			func(): return (inv * player.global_position).z < 1.60 and (inv * player.global_position).y > 1.55)
		await _leg(player, inv, "land_deep", "move_right", 40, Callable())
		await _leg(player, inv, "cross_to_F2", cross, 80, Callable())
		var p2: Vector3 = await _leg(player, inv, "F2_up", "move_left", 300,
			func(): return (inv * player.global_position).z > 4.60 and (inv * player.global_position).y > 3.55)
		var p3: Vector3 = await _leg(player, inv, "F2_down", "move_right", 300,
			func(): return (inv * player.global_position).z < 1.60 and (inv * player.global_position).y < 1.95)
		await _leg(player, inv, "land_deep_back", "move_right", 40, Callable())
		await _leg(player, inv, "cross_to_F1", cross_back, 80, Callable())
		var p4: Vector3 = await _leg(player, inv, "F1_down", "move_left", 320,
			func(): return (inv * player.global_position).z > 5.20 and (inv * player.global_position).y < 0.30)
		var ok: bool = p1.y > 1.55 and p2.y > 3.55 and p3.y < 1.95 and p4.z > 5.2 and p4.y < 0.30
		print("BAY RESULT %s: %s" % [bay_name, "PASS" if ok else "FAIL"])
		if not ok:
			failures += 1
	print("NAV RESULT: %s (%d failed)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)


func _leg(player: CharacterBody3D, inv: Transform3D, name: String, action: String,
		frames: int, done: Callable) -> Vector3:
	Input.action_press(action)
	for _i: int in frames:
		await physics_frame
		if done.is_valid() and done.call():
			break
	Input.action_release(action)
	var p: Vector3 = inv * player.global_position
	print("  %-14s %-11s -> local=(%.2f, %.2f, %.2f) floor=%s vel=(%.2f, %.2f, %.2f)" % [
		name, action, p.x, p.y, p.z, player.is_on_floor(),
		player.velocity.x, player.velocity.y, player.velocity.z])
	return p
