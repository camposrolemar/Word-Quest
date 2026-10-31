extends SceneTree
## Prints the bounds of kit pieces, so a prop is placed from measured numbers instead of by eye.
##
##   Godot.exe --headless --path <project> --script res://scripts/tools/measure_village_kit.gd
##   Godot.exe --headless --path <project> --script res://scripts/tools/measure_village_kit.gd -- prop_support roof_tiles_4x4
##
## `ModelLibrary` tells callers to use `measure_village_kit.gd` for exactly this, and the file did not
## exist any more: the numbers behind several placements were re-derived by hand each time. It reads
## every key through `ModelLibrary`, so a re-import moves the result rather than invalidating it.
##
## Reported per piece: the union AABB of every `VisualInstance3D` in the packed scene, in scene-root
## space. That is what `_place_centred()` offsets by, so "origin lands N below the centre" is the line
## that says where a piece's base ends up once it is placed by its centre.

const DEFAULT_KEYS: Array[String] = [
	"prop_support",
	"prop_fence",
	"floor_brick",
	"floor_wood_light",
	"roof_tiles_4x4",
	"rock_medium_1",
	"rock_medium_2",
]


func _initialize() -> void:
	var keys: Array[String] = []
	for argument: String in OS.get_cmdline_user_args():
		if not argument.strip_edges().is_empty():
			keys.append(argument.strip_edges())
	if keys.is_empty():
		keys = DEFAULT_KEYS
	for key: String in keys:
		_report(key)
	quit(0)


func _report(key: String) -> void:
	var packed: PackedScene = ModelLibrary.piece_any(key)
	print("")
	print("=== %s ===" % key)
	if packed == null:
		print("  NOT IN ModelLibrary (no such nature or village key)")
		return
	var box: AABB = ModelLibrary.bounds_of(packed)
	if box.size == Vector3.ZERO:
		print("  loaded, but the scene holds no geometry")
		return
	var centre: Vector3 = box.get_center()
	print("  size   = (%.3f, %.3f, %.3f)" % [box.size.x, box.size.y, box.size.z])
	print("  min    = (%.3f, %.3f, %.3f)" % [box.position.x, box.position.y, box.position.z])
	print("  max    = (%.3f, %.3f, %.3f)" % [box.end.x, box.end.y, box.end.z])
	print("  centre = (%.3f, %.3f, %.3f)" % [centre.x, centre.y, centre.z])
	print("  placed by centre -> origin lands %.3f below it; a base placed at y=0 puts the centre at y=%.3f" % [
		-centre.y, -box.position.y,
	])
	print("  footprint radius (half the wider of x/z) = %.3f" % (maxf(box.size.x, box.size.z) * 0.5))
