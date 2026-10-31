extends SceneTree
## Throwaway probe for the Stage 3 treeline: where do the instances actually land on screen?
##
##   Godot.exe --headless --path <project> --script res://scripts/tools/treeline_probe.gd
##
## Loads the production world, reads the treeline's build table, and projects every instance through
## the same overview camera `capture_world.gd` uses -- position (95, 105, 95) looking at (0, 0, -80),
## 62 degree vertical field. Prints the screen position of each tree and a coverage histogram, so the
## empty stretch in the middle of the overview can be explained by numbers instead of by squinting.

const EYE: Vector3 = Vector3(95.0, 105.0, 95.0)
const TARGET: Vector3 = Vector3(0.0, 0.0, -80.0)
const VERTICAL_FOV: float = 62.0
const SCREEN: Vector2 = Vector2(1280.0, 720.0)


func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/gameplay/VillageWorld.tscn") as PackedScene
	if packed == null:
		push_error("probe: cannot load VillageWorld.tscn")
		quit(1)
		return
	var world: Node = packed.instantiate()
	root.add_child(world)
	await process_frame
	await process_frame
	var placed: Array = world.call("treeline_instances")
	print("instances: %d" % placed.size())
	var camera: Transform3D = Transform3D(Basis.looking_at(TARGET - EYE, Vector3.UP), EYE)
	var tan_v: float = tan(deg_to_rad(VERTICAL_FOV) * 0.5)
	var tan_h: float = tan_v * SCREEN.x / SCREEN.y
	var bins: Dictionary = {}
	var on_screen: int = 0
	var rows: Array = []
	for value: Variant in placed:
		var xform: Transform3D = value as Transform3D
		var top: Vector3 = xform.origin + Vector3(0.0, 9.18 * xform.basis.get_scale().y, 0.0)
		var local: Vector3 = camera.affine_inverse() * top
		var depth: float = -local.z
		var screen: Vector2 = Vector2(
			SCREEN.x * 0.5 + (local.x / depth) / tan_h * SCREEN.x * 0.5,
			SCREEN.y * 0.5 - (local.y / depth) / tan_v * SCREEN.y * 0.5
		)
		var visible: bool = depth > 0.0 and screen.x >= 0.0 and screen.x < SCREEN.x \
			and screen.y >= 0.0 and screen.y < SCREEN.y
		if visible:
			on_screen += 1
		var bin: int = int(screen.x / 128.0) if depth > 0.0 else -1
		bins[bin] = int(bins.get(bin, 0)) + 1
		var heading: float = rad_to_deg(atan2(xform.origin.x - EYE.x, xform.origin.z - EYE.z))
		rows.append([heading, xform.origin, depth, screen, visible])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	for row: Array in rows:
		var origin: Vector3 = row[1]
		var screen: Vector2 = row[3]
		print("  heading %7.2f  world (%7.1f, %7.1f)  depth %6.1f  screen (%6.1f, %6.1f)  %s" % [
			float(row[0]), origin.x, origin.z, float(row[2]), screen.x, screen.y,
			"ON" if bool(row[4]) else "off",
		])
	print("on screen: %d of %d" % [on_screen, placed.size()])
	for bin: int in 10:
		print("  x %4d..%4d : %d" % [bin * 128, (bin + 1) * 128, int(bins.get(bin, 0))])
	quit()
