extends Node
## DIAGNOSTIC + EVIDENCE ONLY. Measures and photographs the production avatars standing on the
## white centre-line paint and on plain asphalt in the real `VillageWorld`.
##
## Prints the actual heights that decide whether the shoes are visible: the walking floor the player
## rests on, the road surface, the paint, and the lowest skinned shoe vertex. Then it shoots front,
## side and rear views of each character on both surfaces.
##
##   Godot.exe --path C:\Maglambing-Word-Quest --resolution 800x600 \
##       scenes/tools/road_marking_probe.tscn -- before
##
## The last argument is the folder name under `res://build/road_marking/`.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const MEASURE: GDScript = preload("res://scripts/tests/foot_alignment_measure.gd")
## `far` looks down the road at the stripes from a distance, where a paint layer only a few
## millimetres above the asphalt is most at risk of depth fighting.
const VIEWS: Array = ["front", "left", "rear", "far"]

var _world: VillageWorld = null
var _player: Player3D = null
var _camera: Camera3D = null
var _out_dir: String = ""
var _written: int = 0


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var label: String = args[0] if args.size() > 0 else "probe"
	_out_dir = "res://build/road_marking/%s" % label
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	_run()


func _run() -> void:
	await get_tree().process_frame
	for character_id: String in ["boy", "girl"]:
		await _probe_character(character_id)
	print("ROAD MARKING PROBE: wrote %d frame(s) to %s" % [_written, _out_dir])
	get_tree().quit(0 if _written > 0 else 1)


func _probe_character(character_id: String) -> void:
	GameState.set_profile("Review", character_id)
	_world = (load(WORLD_SCENE) as PackedScene).instantiate() as VillageWorld
	add_child(_world)
	for _frame: int in 240:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		if image != null:
			break
	var hud: CanvasLayer = _world.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = false
	_player = _world.get_node_or_null("Player") as Player3D
	if _player == null:
		push_error("road marking probe: no production Player3D")
		_world.queue_free()
		return
	_world.set_process(false)
	print("")
	print("== %s ==" % character_id.to_upper())
	_report_geometry()
	_camera = Camera3D.new()
	_camera.name = "InspectionCamera"
	_camera.fov = 32.0
	_camera.near = 0.03
	_camera.current = true
	add_child(_camera)
	# The dash nearest the spawn, and a spot in the gap beside it: same road, same camera, only the
	# paint differs.
	var spots: Array = [
		{"name": "asphalt", "at": Vector3(0.0, 1.2, 16.6)},
		{"name": "marking", "at": Vector3(0.0, 1.2, _nearest_dash(12.8))},
	]
	for spot: Dictionary in spots:
		await _place(Vector3(spot["at"]))
		var shoes: Dictionary = MEASURE.prepare(
			_player, _player.walk_clip(), _player._find_clip(Player3D.IDLE_CLIPS)
		)
		var lowest: float = INF
		if bool(shoes["ok"]):
			for shoe: Dictionary in shoes["shoes"]:
				lowest = minf(lowest, float(MEASURE.sample(shoe, _player._skeleton)["low"]))
		print("  %-8s x=%+.2f z=%+.2f  player.y=%.4f floor=%.4f road=%.4f paint=%.4f  shoe_low=%.4f  shoe_above_paint=%+.4f" % [
			str(spot["name"]), _player.global_position.x, _player.global_position.z,
			_player.global_position.y, _floor_height(), ROAD_Y, _paint_height(_player.global_position.z),
			lowest, lowest - _paint_height(_player.global_position.z),
		])
		DirAccess.make_dir_recursive_absolute(
			ProjectSettings.globalize_path("%s/%s" % [_out_dir, character_id])
		)
		for view: String in VIEWS:
			_place_camera(view)
			await _capture("%s/%s_%s_%s.png" % [character_id, str(spot["name"]), view, character_id])
	# Walk and run on the paint: a planted mid-stance stride is the moment a shoe is deepest in the
	# surface, so it is the one that shows a bad road height.
	for clip: String in [_player.walk_clip(), _player.run_clip()]:
		if clip == "":
			continue
		await _place(Vector3(0.0, 1.2, _nearest_dash(12.8)))
		var tag: String = "walking" if clip == _player.walk_clip() else "running"
		# Identify the shoe carriers from the standing pose first; the residual search is only
		# meaningful there, and seeking a stride before it would pick a bone that fits mid-stride.
		var shoes: Dictionary = MEASURE.prepare(
			_player, clip, _player._find_clip(Player3D.IDLE_CLIPS)
		)
		_player._animation_player.play(clip)
		_player._animation_player.seek(
			_player._animation_player.get_animation(clip).length * _planted_phase(clip), true
		)
		_player._skeleton.force_update_all_bone_transforms()
		var lowest: float = INF
		if bool(shoes["ok"]):
			for shoe: Dictionary in shoes["shoes"]:
				lowest = minf(lowest, float(MEASURE.sample(shoe, _player._skeleton)["low"]))
		print("  %-8s clip=%-9s shoe_low=%.4f  paint=%.4f  below_paint=%+.4f  measurable=%s" % [
			tag, clip, lowest, _paint_height(12.8), lowest - _paint_height(12.8),
			str(shoes["ok"]) if bool(shoes["ok"]) else str(shoes["reason"]),
		])
		for view: String in VIEWS:
			_place_camera(view)
			await _capture("%s/%s_%s_%s.png" % [character_id, tag, view, character_id])
	_player.set_physics_process(true)
	_world.queue_free()
	_world = null
	_player = null
	_camera = null
	await get_tree().process_frame


func _place(at: Vector3) -> void:
	_player.set_physics_process(true)
	_player.global_position = at
	_player.rotation.y = PI
	_player.velocity = Vector3.ZERO
	# `is_on_floor()` still reports the previous spot's contact for a frame after the teleport, and
	# its cached state would end the settle loop before the character has fallen anywhere.
	var settled: int = 0
	for frame: int in 240:
		await get_tree().physics_frame
		if frame < 12:
			continue
		if _player.is_on_floor() and absf(_player.velocity.y) < 0.01:
			settled += 1
			if settled >= 8:
				break
		else:
			settled = 0
	_player.set_physics_process(false)


func _report_geometry() -> void:
	var road: MeshInstance3D = _world.get_node_or_null("Road") as MeshInstance3D
	var markings: Node = _world.get_node_or_null("Road/RoadMarkings")
	var dashes: Array = _dash_centres()
	print("  road node: %s  paint stripes: %d  first=%s" % [
		"present" if road != null else "MISSING", dashes.size(),
		str(dashes[0]) if not dashes.is_empty() else "-",
	])
	if markings is MeshInstance3D:
		var box: AABB = (markings as MeshInstance3D).mesh.get_aabb()
		print("  paint mesh AABB y: %.4f..%.4f (materials: %d)" % [
			box.position.y, box.end.y,
			(markings as MeshInstance3D).mesh.get_surface_count(),
		])
	# Where the player is allowed to stand: the highest physics floor under a point on the road.
	print("  floor under road x=0,z=12.8: %.4f   paint top there: %.4f" % [
		_floor_at(Vector3(0.0, 3.0, 12.8)), _paint_height(12.8),
	])


const ROAD_Y: float = VillageWorld.ROAD_SURFACE_Y


## The white paint's own top height at a z, read from the marking mesh's vertices.
func _paint_height(z: float) -> float:
	var markings: MeshInstance3D = _world.get_node_or_null("Road/RoadMarkings") as MeshInstance3D
	if markings == null:
		return NAN
	var highest: float = NAN
	var arrays: Array = markings.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for vertex: Vector3 in vertices:
		var world: Vector3 = markings.global_transform * vertex
		if absf(world.z - z) <= 1.4 and absf(world.x) < 0.3:
			highest = world.y if is_nan(highest) else maxf(highest, world.y)
	return highest


## The paint's stripes as z ranges, so a shot can be aimed at a stripe's centre instead of a gap.
func _dash_centres() -> Array:
	var markings: MeshInstance3D = _world.get_node_or_null("Road/RoadMarkings") as MeshInstance3D
	var out: Array = []
	if markings == null:
		return out
	var arrays: Array = markings.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var seen: Dictionary = {}
	for vertex: Vector3 in vertices:
		var key: int = int(round(markings.global_transform * vertex).z * 100.0)
		seen[key] = seen.get(key, 0) + 1
	var zs: Array = seen.keys()
	zs.sort()
	var low: float = NAN
	for key: int in zs:
		var z: float = float(key) / 100.0
		if is_nan(low):
			low = z
			continue
		out.append({"low": low, "high": z, "centre": (low + z) * 0.5})
		low = z
	return out


## The phase of `clip` where the lower foot is at its lowest: the planted part of the stride.
func _planted_phase(clip: String) -> float:
	const SAMPLES: int = 60
	var animation: Animation = _player._animation_player.get_animation(clip)
	var best: float = 0.0
	var lowest: float = INF
	for sample: int in SAMPLES:
		_player._animation_player.seek(animation.length * float(sample) / float(SAMPLES), true)
		_player._skeleton.force_update_all_bone_transforms()
		for side: String in ["Left", "Right"]:
			var foot: int = _player._skeleton.find_bone(side + "Foot")
			if foot < 0:
				continue
			var y: float = (
				_player._skeleton.global_transform
				* _player._skeleton.get_bone_global_pose(foot).origin
			).y
			if y < lowest:
				lowest = y
				best = float(sample) / float(SAMPLES)
	return best


## Centre of the paint stripe closest to a z, or that z itself when there is no stripe.
func _nearest_dash(z: float) -> float:
	var best: float = z
	var best_distance: float = INF
	for dash: Dictionary in _dash_centres():
		var distance: float = absf(float(dash["centre"]) - z)
		if distance < best_distance:
			best_distance = distance
			best = float(dash["centre"])
	return best


func _floor_height() -> float:
	return _floor_at(_player.global_position + Vector3.UP * 1.0)


func _floor_at(from: Vector3) -> float:
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * 8.0
	)
	query.exclude = [_player.get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	return float(hit.get("position", Vector3.ZERO).y) if not hit.is_empty() else NAN


func _place_camera(view: String) -> void:
	var base: Vector3 = _player.global_position
	var offset: Vector3
	match view:
		"front":
			offset = Vector3(0.0, 0.55, -1.75)
		"left":
			offset = Vector3(1.75, 0.55, 0.0)
		"far":
			offset = Vector3(0.0, 2.60, 14.0)
		_:
			offset = Vector3(0.0, 0.55, 1.75)
	_camera.global_position = base + offset
	_camera.look_at(
		base + (Vector3(0.0, 0.0, -18.0) if view == "far" else Vector3(0.0, 0.20, 0.0)),
		Vector3.UP
	)


func _capture(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		push_error("road marking probe: no viewport image")
		return
	if image.save_png("%s/%s" % [_out_dir, path]) != OK:
		push_error("road marking probe: cannot write %s" % path)
		return
	_written += 1
