extends SceneTree
## Verifies the as-built Gymnasium is an OPEN-SIDED covered court.
##
##   Godot.exe --headless --path <project> --script res://scripts/tools/verify_gymnasium.gd
##
## The former entrance check measured wall tiles and doorways from the building's enclosed
## phase. The court now has no perimeter walls, so that check no longer describes the scene;
## this one measures the open structure that replaced it.

const SCENE_PATH: String = "res://scenes/gameplay/VillageWorld.tscn"

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		print("VERIFY: cannot load %s" % SCENE_PATH)
		quit(1)
		return
	var world: Node = packed.instantiate()
	root.add_child(world)
	var frames: int = 0
	while frames < 12:
		await process_frame
		frames += 1
	var gym: Node = world.get_node_or_null("Gymnasium")
	_check(gym != null, "the Gymnasium node exists")
	if gym == null:
		_finish()
		return
	var nodes: Array[Node] = []
	_gather(gym, nodes)
	var walls: int = 0
	var posts: int = 0
	var roof: int = 0
	for node: Node in nodes:
		var name: String = String(node.name)
		if name.begins_with("Wall_"):
			walls += 1
		if name.begins_with("CourtPost"):
			posts += 1
		if name.begins_with("ArchedRoofSurface"):
			roof += 1
	_check(walls == 0, "no enclosing wall meshes remain (%d)" % walls)
	_check(roof >= 1, "the covered court roof is retained (%d)" % roof)
	_check(posts >= 10, "at least ten structural posts are built (%d)" % posts)
	var interior: Node = gym.get_node_or_null("GymInterior")
	_check(interior != null, "the basketball interior is built")
	if interior != null:
		_check(interior.get_node_or_null("CourtMarkings") != null, "court markings exist")
		_check(interior.get_node_or_null("BasketballGoalWest") != null
			and interior.get_node_or_null("BasketballGoalEast") != null,
			"two basketball goals exist")
		_check(interior.get_node_or_null("Bleachers") != null, "bleachers exist")
		_check(interior.get_node_or_null("Basketball") != null, "one basketball exists")
		_check(interior.get_node_or_null("BallRack") == null, "the ball rack is gone")
		_verify_court(interior)
	var body: StaticBody3D = gym.get_node_or_null("GymnasiumBody") as StaticBody3D
	_check(body != null, "the GymnasiumBody exists")
	if body != null:
		var post_colliders: int = 0
		var bleacher_colliders: int = 0
		for child: Node in body.get_children():
			var name: String = String(child.name)
			if name.begins_with("GymCourtPost"):
				post_colliders += 1
			if name.begins_with("GymBleacher"):
				bleacher_colliders += 1
		_check(post_colliders >= 10, "posts carry collision (%d)" % post_colliders)
		_check(bleacher_colliders == 9,
			"nine straight bleacher tiers carry collision (%d)" % bleacher_colliders)
		_check(body.get_node_or_null("GymBallRackCollider") == null,
			"the ball rack collider is gone")
	_check((world.call("marker_anchor", "gymnasium") as Vector3) != Vector3.ZERO,
		"the Gymnasium marker anchor still resolves")
	_finish()


## The compact FIBA-proportional court, measured from the built meshes.
func _verify_court(interior: Node) -> void:
	var court: Node = interior.get_node_or_null("CourtMarkings")
	_check(court != null, "the court markings node exists")
	if court == null:
		return
	var west: Vector2 = _strip_span(court, "BoundaryWest", true)
	var east: Vector2 = _strip_span(court, "BoundaryEast", true)
	var north: Vector2 = _strip_span(court, "BoundaryNorth", false)
	var south: Vector2 = _strip_span(court, "BoundarySouth", false)
	_check(absf(west.x - 5.72) < 0.001 and absf(east.x - 20.28) < 0.001
		and absf(north.x + 101.90) < 0.001 and absf(south.x + 94.10) < 0.001,
		"court is 14.56 x 7.80 m centred on (13, -98) [x %.2f..%.2f, z %.2f..%.2f]" % [
			west.x, east.x, north.x, south.x])
	var circle: Array[float] = []
	for child: Node in court.get_children():
		if not String(child.name).begins_with("CentreCircle_"):
			continue
		for point: Vector3 in _strip_points(child):
			circle.append(Vector2(point.x - 13.0, point.z + 98.0).length())
	var circle_ok: bool = circle.size() >= 48
	for radius: float in circle:
		if absf(radius - 0.936) > 0.002:
			circle_ok = false
	_check(circle_ok, "centre circle is circular at r = 0.936 m (%d samples)" % circle.size())
	for side: float in [-1.0, 1.0]:
		var tag: String = "East" if side > 0.0 else "West"
		var paint: MeshInstance3D = court.get_node_or_null("KeyPaint%s" % tag) as MeshInstance3D
		var box: BoxMesh = paint.mesh as BoxMesh if paint != null else null
		_check(box != null and absf(box.size.x - 3.016) < 0.001 and absf(box.size.z - 2.548) < 0.001,
			"%s key is 2.548 x 3.016 m" % tag)
		var free_throw: Vector2 = _strip_span(court, "FreeThrow_%s" % tag, true)
		_check(absf(absf(free_throw.x - 13.0) - 4.264) < 0.001,
			"%s free-throw line is 3.016 m from the endline (x=%.3f)" % [tag, free_throw.x])
		var goal: Node = interior.get_node_or_null("BasketballGoal%s" % tag)
		var rim: Node3D = goal.get_node_or_null("Rim") as Node3D if goal != null else null
		_check(rim != null and absf(absf(rim.global_position.x - 13.0) - 6.461) < 0.001,
			"%s ring centre is 0.819 m in from the endline (x=%.3f)" % [
				tag, rim.global_position.x if rim != null else 0.0])


## The constant coordinate and the extent of one straight marking strip.
## `along_x` reports the strip's x (for a line running along z) and vice versa.
func _strip_span(court: Node, name: String, along_x: bool) -> Vector2:
	var points: Array[Vector3] = _strip_points(court.get_node_or_null(name))
	if points.is_empty():
		return Vector2(INF, INF)
	var a: Vector3 = points[0]
	var b: Vector3 = points[1]
	if along_x:
		return Vector2(a.x, absf(b.z - a.z))
	return Vector2(a.z, absf(b.x - a.x))


func _strip_points(node: Node) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var mesh: MeshInstance3D = node as MeshInstance3D
	if mesh == null or not (mesh.mesh is BoxMesh):
		return out
	var box: BoxMesh = mesh.mesh as BoxMesh
	var half: float = box.size.x * 0.5
	var axis: Vector3 = mesh.global_transform.basis.x.normalized()
	out.append(mesh.global_position - axis * half)
	out.append(mesh.global_position + axis * half)
	return out


func _gather(root: Node, out: Array[Node]) -> void:
	out.append(root)
	for child: Node in root.get_children():
		_gather(child, out)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % message)
		return
	_failures += 1
	print("  FAIL  %s" % message)


func _finish() -> void:
	print("")
	print("GYMNASIUM RESULT: %s (%d checks, %d failed)" % [
		"PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)
