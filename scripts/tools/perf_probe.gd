extends Node
## Development-only performance probe.
##
## Loads one scene, measures resource load / instantiate / _ready time, walks the
## finished tree for geometry counts, then samples Godot's render monitors while
## the camera stands at the village's authored viewpoints.
##
## This scene is never the project's main scene and is not referenced by gameplay
## code. Run it directly:
##
##   Godot.exe --path <project> --resolution 1280x720 res://scenes/tools/perf_probe.tscn
##   Godot.exe --headless --path <project> res://scenes/tools/perf_probe.tscn -- --headless
##
## Pass `-- --target=res://scenes/ui/TitleScreen.tscn` to probe another scene.
## Pass `-- --views=0` to skip the village viewpoint sweep.

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const VILLAGE_VIEWS: Array[String] = [
	"home",
	"road",
	"church",
	"sari_sari_store",
	"farm",
	"gymnasium",
	"libuacan_cold_spring",
	"school",
]
const BATCH_ROOTS: Array[String] = [
	"Cottage",
	"Store",
	"Church",
	"Farm",
	"Gymnasium",
	"School",
]
const SAMPLE_FRAMES: int = 90
const WARMUP_FRAMES: int = 20

var _target_path: String = VILLAGE_SCENE
var _sample_views: bool = true
var _batch_static: bool = false
var _scene: Node


func _ready() -> void:
	_parse_args()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await get_tree().process_frame
	var result: Dictionary = await _probe()
	print("PERF_JSON=" + JSON.stringify(result))
	get_tree().quit(0)


func _parse_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--target="):
			_target_path = arg.trim_prefix("--target=")
		elif arg == "--views=0":
			_sample_views = false
		elif arg == "--batch=1":
			_batch_static = true


func _probe() -> Dictionary:
	var result: Dictionary = {
		"target": _target_path,
		"renderer": ProjectSettings.get_setting("rendering/renderer/rendering_method", ""),
		"display": DisplayServer.get_name(),
		"window": {
			"width": DisplayServer.window_get_size().x,
			"height": DisplayServer.window_get_size().y,
		},
	}
	var load_start: int = Time.get_ticks_usec()
	var packed: PackedScene = ResourceLoader.load(_target_path) as PackedScene
	result["load_ms"] = _ms_since(load_start)
	if packed == null:
		result["error"] = "target is not a PackedScene"
		return result

	var instantiate_start: int = Time.get_ticks_usec()
	_scene = packed.instantiate()
	result["instantiate_ms"] = _ms_since(instantiate_start)

	var ready_start: int = Time.get_ticks_usec()
	add_child(_scene)
	result["ready_ms"] = _ms_since(ready_start)
	result["total_build_ms"] = float(result["load_ms"]) + float(result["instantiate_ms"]) + float(result["ready_ms"])

	await get_tree().process_frame
	result["tree"] = _collect_tree(_scene)
	result["roots"] = _collect_roots(_scene)

	if _batch_static and _scene is Node3D and _scene.get_node_or_null(StaticMeshBatcher.BATCH_ROOT_NAME) == null:
		var batch_start: int = Time.get_ticks_usec()
		var batch_stats: Dictionary = StaticMeshBatcher.batch(_scene as Node3D, BATCH_ROOTS)
		batch_stats["elapsed_ms"] = _ms_since(batch_start)
		await get_tree().process_frame
		result["batched"] = {
			"stats": batch_stats,
			"tree": _collect_tree(_scene),
			"roots": _collect_roots(_scene),
		}
		if DisplayServer.get_name() != "headless":
			result["batched"]["spawn"] = await _sample("batched_spawn")

	if DisplayServer.get_name() != "headless":
		result["spawn"] = await _sample("spawn")
		if _sample_views and _target_path == VILLAGE_SCENE:
			result["views"] = {}
			for view_id: String in VILLAGE_VIEWS:
				if not await _stand_at(view_id):
					continue
				result["views"][view_id] = await _sample(view_id)
	return result


func _stand_at(view_id: String) -> bool:
	if _scene == null or not _scene.has_method("marker_anchor"):
		return false
	var anchor: Vector3 = _scene.call("marker_anchor", view_id) as Vector3
	if anchor == Vector3.ZERO:
		return false
	var player: Node3D = _scene.get_node_or_null("Player") as Node3D
	if player != null:
		player.global_position = anchor + Vector3(0.0, 0.15, 0.0)
	_scene.call("apply_camera_framing", view_id)
	var rig: Node = _scene.get_node_or_null("CameraRig")
	if rig != null and rig.has_method("snap_to_target"):
		rig.call("snap_to_target")
	for frame: int in 4:
		await get_tree().process_frame
	return true


func _sample(label: String) -> Dictionary:
	for frame: int in WARMUP_FRAMES:
		await get_tree().process_frame
	var fps_sum: float = 0.0
	var process_sum: float = 0.0
	var physics_sum: float = 0.0
	var draw_sum: float = 0.0
	var primitives_sum: float = 0.0
	var objects_sum: float = 0.0
	var frame_us_sum: int = 0
	var frame_us_max: int = 0
	var last_us: int = Time.get_ticks_usec()
	for frame: int in SAMPLE_FRAMES:
		await get_tree().process_frame
		var now_us: int = Time.get_ticks_usec()
		var frame_us: int = now_us - last_us
		last_us = now_us
		frame_us_sum += frame_us
		frame_us_max = maxi(frame_us_max, frame_us)
		fps_sum += Performance.get_monitor(Performance.TIME_FPS)
		process_sum += Performance.get_monitor(Performance.TIME_PROCESS)
		physics_sum += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		draw_sum += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives_sum += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		objects_sum += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	var count: float = float(SAMPLE_FRAMES)
	return {
		"label": label,
		"avg_fps": fps_sum / count,
		"avg_process_ms": process_sum / count * 1000.0,
		"avg_physics_ms": physics_sum / count * 1000.0,
		"avg_frame_ms": float(frame_us_sum) / count / 1000.0,
		"max_frame_ms": float(frame_us_max) / 1000.0,
		"avg_draw_calls": draw_sum / count,
		"avg_primitives": primitives_sum / count,
		"avg_objects": objects_sum / count,
		"video_mem_mb": float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0,
		"texture_mem_mb": float(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)) / 1048576.0,
	}


func _collect_roots(root: Node) -> Dictionary:
	var roots: Dictionary = {}
	for child: Node in root.get_children():
		var stats: Dictionary = _new_stats()
		_walk(child, stats)
		roots[child.name] = _finish_stats(stats)
	return roots


func _new_stats() -> Dictionary:
	return {
		"nodes": 0,
		"mesh_instances": 0,
		"multimesh_instances": 0,
		"multimesh_total": 0,
		"label3d": 0,
		"lights": 0,
		"shadow_lights": 0,
		"shadow_meshes": 0,
		"collision_shapes": 0,
		"static_bodies": 0,
		"character_bodies": 0,
		"skeletons": 0,
		"animation_players": 0,
		"canvas_items": 0,
		"surfaces": 0,
		"triangles": 0,
		"unique_meshes": {},
		"unique_materials": {},
		"textures": {},
	}


func _finish_stats(stats: Dictionary) -> Dictionary:
	stats["unique_meshes"] = (stats["unique_meshes"] as Dictionary).size()
	stats["unique_materials"] = (stats["unique_materials"] as Dictionary).size()
	stats["texture_info"] = (stats["textures"] as Dictionary).values()
	stats["textures"] = (stats["textures"] as Dictionary).size()
	return stats


func _collect_tree(root: Node) -> Dictionary:
	var stats: Dictionary = _new_stats()
	_walk(root, stats)
	return _finish_stats(stats)


func _walk(node: Node, stats: Dictionary) -> void:
	stats["nodes"] = int(stats["nodes"]) + 1
	if node is MeshInstance3D:
		stats["mesh_instances"] = int(stats["mesh_instances"]) + 1
		_collect_mesh((node as MeshInstance3D).mesh, node as MeshInstance3D, 1, stats)
		if (node as MeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			stats["shadow_meshes"] = int(stats["shadow_meshes"]) + 1
	elif node is MultiMeshInstance3D:
		stats["multimesh_instances"] = int(stats["multimesh_instances"]) + 1
		var multimesh: MultiMesh = (node as MultiMeshInstance3D).multimesh
		if multimesh != null:
			stats["multimesh_total"] = int(stats["multimesh_total"]) + multimesh.instance_count
			_collect_mesh(multimesh.mesh, node as GeometryInstance3D, multimesh.instance_count, stats)
		if (node as MultiMeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			stats["shadow_meshes"] = int(stats["shadow_meshes"]) + 1
	elif node is Label3D:
		stats["label3d"] = int(stats["label3d"]) + 1
	if node is Light3D:
		stats["lights"] = int(stats["lights"]) + 1
		if (node as Light3D).shadow_enabled:
			stats["shadow_lights"] = int(stats["shadow_lights"]) + 1
	if node is CollisionShape3D:
		stats["collision_shapes"] = int(stats["collision_shapes"]) + 1
	if node is StaticBody3D:
		stats["static_bodies"] = int(stats["static_bodies"]) + 1
	if node is CharacterBody3D:
		stats["character_bodies"] = int(stats["character_bodies"]) + 1
	if node is Skeleton3D:
		stats["skeletons"] = int(stats["skeletons"]) + 1
	if node is AnimationPlayer:
		stats["animation_players"] = int(stats["animation_players"]) + 1
	if node is CanvasItem:
		stats["canvas_items"] = int(stats["canvas_items"]) + 1
	for child: Node in node.get_children():
		_walk(child, stats)


func _collect_mesh(mesh: Mesh, instance: GeometryInstance3D, instances: int, stats: Dictionary) -> void:
	if mesh == null:
		return
	var meshes: Dictionary = stats["unique_meshes"]
	meshes[mesh.get_instance_id()] = true
	stats["unique_meshes"] = meshes
	var surface_count: int = mesh.get_surface_count()
	stats["surfaces"] = int(stats["surfaces"]) + surface_count * instances
	for surface: int in surface_count:
		var material: Material = null
		if instance is MeshInstance3D:
			material = (instance as MeshInstance3D).get_active_material(surface)
		if material == null:
			material = mesh.surface_get_material(surface)
		if material != null:
			var materials: Dictionary = stats["unique_materials"]
			materials[material.get_instance_id()] = true
			stats["unique_materials"] = materials
			_collect_textures(material, stats)
		var triangles: int = _surface_triangles(mesh, surface)
		stats["triangles"] = int(stats["triangles"]) + triangles * instances


func _collect_textures(material: Material, stats: Dictionary) -> void:
	if not (material is BaseMaterial3D):
		return
	var base: BaseMaterial3D = material as BaseMaterial3D
	for param: int in BaseMaterial3D.TEXTURE_MAX:
		var texture: Texture2D = base.get_texture(param as BaseMaterial3D.TextureParam)
		if texture == null:
			continue
		var textures: Dictionary = stats["textures"]
		if textures.has(texture.get_instance_id()):
			continue
		textures[texture.get_instance_id()] = {
			"path": texture.resource_path,
			"width": texture.get_width(),
			"height": texture.get_height(),
		}
		stats["textures"] = textures


func _surface_triangles(mesh: Mesh, surface: int) -> int:
	if mesh is ArrayMesh:
		if mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
			return 0
		var arrays: Array = mesh.surface_get_arrays(surface)
		if arrays.is_empty():
			return 0
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		if indices is PackedInt32Array and (indices as PackedInt32Array).size() > 0:
			return (indices as PackedInt32Array).size() / 3
		var vertices: Variant = arrays[Mesh.ARRAY_VERTEX]
		if vertices is PackedVector3Array:
			return (vertices as PackedVector3Array).size() / 3
		return 0
	# PrimitiveMesh (BoxMesh, CylinderMesh, PlaneMesh, TorusMesh...) exposes no
	# surface array API. get_faces() evaluates its generated triangles.
	var faces: PackedVector3Array = mesh.get_faces()
	return faces.size() / 3



func _ms_since(start_us: int) -> float:
	return float(Time.get_ticks_usec() - start_us) / 1000.0
