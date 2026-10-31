class_name Village3DPrototype
extends Node3D
## Throwaway Cartoon 3D village used to review the approved art-direction change.
##
## Scope: prove the pipeline, not ship a level. It builds a flat grass field with a dirt
## road, scatters a subset of the CC0 nature kit, places a cottage kit-bashed from the CC0
## Medieval Village modular kit, puts the Kenney learner avatar under player control, stands
## two KayKit characters in the village as NPCs, and opens the real 2D activity engine as an
## overlay from a world interaction.
##
## Everything here is additive. No existing 2D scene, script or resource is touched, and
## ActivitySession.tscn is instantiated unchanged rather than reimplemented.
##
## Command-line switches (via `--` user args):
##   --selfcheck   print rig/animation/scale diagnostics and quit
##   --verify      drive idle/run/jump/collision and print measured results, then quit
##   --capture     write review PNGs to res://docs/prototype_screens/ and quit

const SCREENSHOT_DIR: String = "res://docs/prototype_screens"
## The player-data file the capture pass snapshots and restores. Mirrors SaveSystem's path.
const SAVE_PATH: String = "user://word_quest_save.json"

# --- world -------------------------------------------------------------------
const GROUND_HALF: float = 45.0
const ROAD_HALF_WIDTH: float = 3.5
const ROAD_LENGTH: float = 70.0
const SCATTER_COUNT: int = 54

## Small ground cover, picked separately from the full nature list so the field does not
## turn into a forest of full-size trees.
const GROUND_COVER_KEYS: Array[String] = [
	"bush_common", "bush_flowering", "fern", "flower_group", "clover",
	"grass_short", "grass_tall", "mushroom", "plant", "pebble_round_1",
]

# --- learner avatar ----------------------------------------------------------
## Kenney's characterMedium is the approved primary learner avatar: an ordinary kid in
## everyday clothes, which is the right read for a Grade 3 classroom. Its free tier ships
## three clips only (idle, run, jump), which is enough for exploration and is reported as a
## limitation in docs/PROTOTYPE_REPORT.md.
const PLAYER_KEY: String = "kenney_medium"
const PLAYER_SKIN: String = "kenney_skater_male"
## Kenney's FBX imports at roughly twice human scale: its skeleton joints span 3.698 units.
## 0.45 puts the avatar at about 1.66 m, which matches the 1.7 m collision capsule and reads
## as a child standing next to the KayKit adult-scale NPCs (2.28 m as imported).
const PLAYER_SCALE: float = 0.45
const PLAYER_SPAWN: Vector3 = Vector3(0.0, 1.0, 2.0)

# --- NPCs --------------------------------------------------------------------
## KayKit's Ranger and Mage are approved as NPCs and supporting characters, never as the
## learner avatar. Both share the same 23-bone rig and its 25 free clips.
const NPC_KEYS: Array[String] = ["kaykit_ranger", "kaykit_mage"]
const NPC_LABELS: Dictionary = {
	"kaykit_ranger": "Ranger (NPC)",
	"kaykit_mage": "Mage (NPC)",
}
const NPC_LINE_Z: float = -11.0
const NPC_LINE_START_X: float = 0.0
const NPC_SPACING: float = 5.0

# --- cottage -----------------------------------------------------------------
## Kit-bashed from the Medieval Village modular kit. Every offset below comes from
## measure_models.gd rather than from guesswork: a floor tile is 2.0 x 2.0 m centred on its
## origin, and a wall is 2.0 wide x 3.123 tall with its outer face 0.314 from its origin.
const COTTAGE: Vector3 = Vector3(-12.0, 0.0, -2.0)
const WALL_HEIGHT: float = 3.123
const WALL_OUTER: float = 0.314
## The doorway cell on the south (road-facing) wall, and the marker the learner stands at.
const DOOR_CELL: Vector3 = Vector3(-1.0, 0.0, 2.0)
const INTERACT_RANGE: float = 3.6
const HOME_LOCATION_ID: String = "home"

## The window opening in `Wall_Plaster_Window_Wide_Flat`, measured with the same opening probe as
## the door: local x covers most of the wall and local y 1.13..2.34. The wall is a solid surface
## with a brick-surround opening rather than a hole in it, so these are where the shutters, the
## sill and the box have to land.
const WINDOW_HOLE_BASE_Y: float = 1.13
const WINDOW_HOLE_CENTRE_Y: float = 1.735

## The door wall's opening, measured -- not read off the piece's name -- with
## `measure_models.gd`'s opening probe. `Wall_Plaster_Door_Flat` genuinely has a door-shaped
## hole in it: rays fired straight through the panel report solid edge to solid edge except for
## local x -0.619..0.619 from the floor up to local y 2.082. The only thing blocking the
## doorway was this file's own AABB collider, which filled the hole in.
const DOOR_OPENING_HALF_WIDTH: float = 0.619
const DOOR_OPENING_HEIGHT: float = 2.082

## Gable infill, measured with `measure_models.gd`'s underside probe. The roof shell's
## underside above the door wall sits at nearly the wall head next to the eave (world y 3.16 at
## x +/-1.5) and climbs to y 5.37 on the centreline, crossing the wall head at x 1.478. Until
## now nothing filled that triangle, so the roof's underside showed straight through it. The
## infill sits on the straight line through the measured samples with 0.03-0.09 m of clearance
## everywhere, and its base is dropped to y 3.00 so it tucks behind the wall head rather than
## leaving a seam along the top of the wall.
const GABLE_BASE_Y: float = 3.00
const GABLE_HALF_WIDTH: float = 1.562
const GABLE_APEX_Y: float = 5.28
## Plaster albedo, taken from the wall piece itself so the infill cannot end up a different
## shade of cream from the wall it is filling in.
const PLASTER_TEXTURE: String = "T_Plaster_BaseColor.png"

## Purely cosmetic placement, measured bounds averaged from the tool output.
const YARD_FENCE: Array[Vector2] = [
	Vector2(-3.0, 6.0), Vector2(-1.0, 6.0), Vector2(1.0, 6.0), Vector2(3.0, 6.0),
]

# --- sari-sari store ----------------------------------------------------------
## Stage 1 of the environment expansion: one representative location built with the same
## measured workflow as the cottage, to prove the workflow repeats before it is used six more
## times. Chosen because it is the most recognisably Filipino civic building to a Grade 3
## learner and because it needs the workflow's *whole* range -- a rectangular footprint, a
## different roof piece with its own gable ends, a door, shop windows, a paved apron, a sign and
## its own activities.
##
## 2 tiles wide x 3 tiles deep = 4 m x 6 m, deliberately not square. The cottage is 4 x 4, so a
## square store would not have exercised the roof choice at all.
const STORE: Vector3 = Vector3(16.0, 0.0, -6.0)
const STORE_TILES: Vector2i = Vector2i(2, 3)
## Front apron, paved, runs from x = STORE.x - 2*tiles.x - 2 to the shop front. A paved apron is
## what makes a small shop read as a place people stop, rather than a shed in a field.
const STORE_APRON_TILES: Vector2i = Vector2i(2, 3)
const STORE_LOCATION_ID: String = "sari_sari_store"

## The roof piece the store's footprint needs, from the measurement:
##   Roof_RoundTiles_4x4  = 5.513 x 5.561 m -> fits the cottage's 4 x 4 m walls (0.75 m eaves)
##   Roof_RoundTiles_4x6  = 5.513 x 7.572 m -> fits this 4 m x 6 m building (0.75 m / 0.79 m)
## and its underside profile measured at the wall plane is the same line to within 5 mm at every
## probed point (see measure_models.gd's underside probe), so the cottage's gable infill
## geometry applies here unchanged -- which is the reuse this stage is meant to prove.
const STORE_ROOF_KEY: String = "roof_4x6"
## Measured Roof_RoundTiles_4x6 bounds centre: (0.000, 1.601, 0.000). Placing the piece by its
## bounds centre therefore lands its origin exactly on the wall head, as the cottage's does.
const STORE_ROOF_CENTRE_Y: float = 1.601
## Width of the shop board, in metres, used for both the wall sign and the interaction
## signpost. Measured from the piece list: a 4 m wide building needs a board that does not
## swallow the door.
const STORE_SIGN_WIDTH: float = 2.60

var _player: PrototypePlayer3D
var _camera_rig: PrototypeFollowCamera3D
var _overlay: PrototypeActivityOverlay
var _npcs: Array[PrototypePlayer3D] = []
var _pad_direction: Vector2 = Vector2.ZERO
var _pad_buttons: Dictionary = {}

var _hud: Control
var _title: Label
var _hint: Label
var _prompt: Label
var _open_button: Button
var _run_button: Button
var _marker_ring: MeshInstance3D
var _marker_prompt: Label3D

## Set while the prototype drives the avatar itself (capture and verification passes), so
## _process stops overwriting external_direction from the on-screen pad.
var _scripted: bool = false


## The learner avatar's pack settings must be assigned before PrototypePlayer3D's own
## _ready() builds its model, and Godot readies children before their parent -- so setting
## them in _ready() silently built the wrong character. _enter_tree runs top-down, which is
## the one hook where the parent still gets to speak first.
func _enter_tree() -> void:
	_configure_player()


func _configure_player() -> void:
	var avatar: PrototypePlayer3D = get_node_or_null("Player") as PrototypePlayer3D
	if avatar == null:
		return
	avatar.character_key = PLAYER_KEY
	avatar.skin_key = PLAYER_SKIN
	avatar.model_scale = PLAYER_SCALE


func _ready() -> void:
	PrototypeInput.install()
	GameInput.install()
	_setup_sun()
	_setup_player()
	_setup_camera()
	_setup_ground()
	_setup_road()
	_setup_props()
	_setup_cottage()
	_setup_store()
	_setup_npcs()
	_setup_markers()
	_setup_overlay()
	_setup_hud()
	_apply_ui_scale()
	get_viewport().size_changed.connect(_apply_ui_scale)

	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	if user_args.has("--selfcheck"):
		_run_selfcheck()
	elif user_args.has("--verify"):
		_run_verify()
	elif user_args.has("--capture"):
		_run_capture_session()


func _process(_delta: float) -> void:
	if _player == null:
		return
	if _overlay != null and _overlay.is_open():
		return
	if not _scripted:
		_player.external_direction = _pad_direction
	_update_interaction()


# --- scene construction -----------------------------------------------------

func _setup_sun() -> void:
	var sun: DirectionalLight3D = get_node_or_null("Sun") as DirectionalLight3D
	if sun == null:
		push_warning("Village3DPrototype: no Sun node; the village will be ambient-only.")
		return
	# Late-morning Philippine sun: high and slightly behind-screen, so the review figures
	# are lit from the front and faces stay readable. Energy is deliberately under 1.0 --
	# the sky-based ambient in the .tscn already supplies most of the fill, and the first
	# capture pass blew the grass and road out to near-white.
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 0.78
	sun.light_color = Color(1.0, 0.97, 0.9)


func _setup_player() -> void:
	_player = get_node_or_null("Player") as PrototypePlayer3D
	if _player == null:
		push_error("Village3DPrototype: Player node missing or wrong type.")
		return
	# character_key / skin_key / model_scale were already assigned in _enter_tree().
	#
	# The Kenney mesh's origin sits at the soles (mesh AABB local y = 0) while the CharacterBody
	# capsule is, by default, centred on the origin -- so the soles floated 0.85 m above the floor.
	# Move the capsule's centre up by its half-height: its bottom then coincides with the origin,
	# which is where the soles sit, so idle feet meet the terrain with no gap or sinking while
	# jumping/gravity still drive through the same capsule.
	var shape_node: CollisionShape3D = _player.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node != null:
		shape_node.position = Vector3(0.0, 0.85, 0.0)
	if shape_node != null and shape_node.shape == null:
		var capsule: CapsuleShape3D = CapsuleShape3D.new()
		capsule.radius = 0.35
		capsule.height = 1.7
		shape_node.shape = capsule
	_player.global_position = PLAYER_SPAWN


func _setup_camera() -> void:
	_camera_rig = get_node_or_null("CameraRig") as PrototypeFollowCamera3D
	if _camera_rig == null:
		push_error("Village3DPrototype: CameraRig node missing or wrong type.")
		return
	_camera_rig.target_path = NodePath("../Player")
	_camera_rig.offset = Vector3(0.0, 4.6, 6.6)
	_camera_rig.snap_to_target()


func _setup_ground() -> void:
	# Subdivided, vertex-coloured ground. The earlier build was a flat plane with one albedo, which
	# read as a green rectangle to the horizon; the variation below is computed from position so
	# there is no texture asset to ship and no repeat pattern to break.
	var ground: StaticBody3D = StaticBody3D.new()
	ground.name = "Ground"
	add_child(ground)

	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(GROUND_HALF * 2.0, 1.0, GROUND_HALF * 2.0)
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = box
	collider.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(collider)

	const SEGMENTS: int = 90
	var step: float = (GROUND_HALF * 2.0) / float(SEGMENTS)
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for z_index: int in (SEGMENTS + 1):
		for x_index: int in (SEGMENTS + 1):
			var x: float = -GROUND_HALF + float(x_index) * step
			var z: float = -GROUND_HALF + float(z_index) * step
			tool.set_color(_ground_colour(x, z))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(x, 0.0, z))
	for z_index: int in SEGMENTS:
		for x_index: int in SEGMENTS:
			var i0: int = z_index * (SEGMENTS + 1) + x_index
			var i1: int = i0 + (SEGMENTS + 1)
			var i2: int = i0 + 1
			var i3: int = i1 + 1
			tool.add_index(i0)
			tool.add_index(i2)
			tool.add_index(i1)
			tool.add_index(i1)
			tool.add_index(i2)
			tool.add_index(i3)
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.name = "GroundMesh"
	mesh_instance.mesh = tool.commit()
	# The colour comes from the vertex data, not from a material override, so this is unlit-
	# friendly: the sun still shades the surface through the per-vertex normal.
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.92
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mesh_instance.material_override = material
	ground.add_child(mesh_instance)


func _ground_colour(x: float, z: float) -> Color:
	var base: Color = Color(0.22, 0.40, 0.18)
	var noise: float = (
		sin(x * 0.13 + z * 0.07) * sin(z * 0.11 - x * 0.03)
		+ sin(x * 0.31 - z * 0.27) * 0.4
	) * 0.5 + 0.5
	base = base.lerp(Color(0.27, 0.48, 0.22), noise * 0.40)
	# A dirt yard around the cottage.
	var c: Vector2 = Vector2(x - COTTAGE.x, z - COTTAGE.z)
	var d_cottage: float = c.length()
	if d_cottage < 8.0:
		var blend: float = 1.0 - (d_cottage / 8.0)
		base = base.lerp(Color(0.32, 0.25, 0.17), smoothstep(0.0, 1.0, blend) * 0.65)
	# A dirt yard around the store.
	var s: Vector2 = Vector2(x - STORE.x, z - STORE.z)
	var d_store: float = s.length()
	if d_store < 8.0:
		var blend2: float = 1.0 - (d_store / 8.0)
		base = base.lerp(Color(0.32, 0.25, 0.17), smoothstep(0.0, 1.0, blend2) * 0.65)
	# A dirt shoulder along the road, so the packed-earth strip does not end in a painted edge.
	var d_road: float = absf(z + 6.0)
	if d_road < 6.0 and x > -35.0 and x < 35.0:
		var shoulder: float = 1.0 - (d_road / 6.0)
		base = base.lerp(Color(0.30, 0.23, 0.16), shoulder * 0.55)
	return base


func _setup_road() -> void:
	# A dirt shoulder under the road: a wider, lower plane in a packed-earth colour, so the hard
	# strip no longer starts and ends mid-field. The road itself is the top, raised 2 cm, so it
	# still reads as a path.
	var shoulder: PlaneMesh = PlaneMesh.new()
	shoulder.size = Vector2(ROAD_HALF_WIDTH * 2.0 + 3.0, ROAD_LENGTH + 6.0)
	var shoulder_mesh: MeshInstance3D = MeshInstance3D.new()
	shoulder_mesh.name = "RoadShoulder"
	shoulder_mesh.mesh = shoulder
	shoulder_mesh.material_override = _flat_material(Color(0.30, 0.23, 0.16))
	shoulder_mesh.position = Vector3(0.0, 0.012, -6.0)
	add_child(shoulder_mesh)
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(ROAD_HALF_WIDTH * 2.0, ROAD_LENGTH)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.name = "Road"
	mesh.mesh = plane
	mesh.material_override = _flat_material(Color(0.42, 0.32, 0.20))
	mesh.position = Vector3(0.0, 0.02, -6.0)
	add_child(mesh)


func _setup_props() -> void:
	var props: Node3D = _node("Props")
	var kind_keys: Array = ModelLibrary.NATURE.keys()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	# Fixed seed so the review screenshots are reproducible.
	rng.seed = 20261015

	var placed: int = 0
	var attempts: int = 0
	while placed < SCATTER_COUNT and attempts < SCATTER_COUNT * 12:
		attempts += 1
		var x: float = rng.randf_range(-GROUND_HALF + 4.0, GROUND_HALF - 4.0)
		var z: float = rng.randf_range(-GROUND_HALF + 4.0, GROUND_HALF - 4.0)
		# Keep the road, the player's start, the NPC row, the cottage yard and the store's yard
		# and apron clear. The store's bounds are measured from its own footprint constants, so
		# this rule moves if the store moves rather than silently pinning itself to a location.
		if absf(x) < ROAD_HALF_WIDTH + 1.6:
			continue
		if z > COTTAGE.z - 8.0 and z < COTTAGE.z + 10.0 and x > COTTAGE.x - 7.0 and x < COTTAGE.x + 7.0:
			continue
		if Vector2(x - NPC_LINE_START_X, z - NPC_LINE_Z).length() < 6.0:
			continue
		if Vector2(x, z - PLAYER_SPAWN.z).length() < 4.0:
			continue
		if _store_clearing().has_point(Vector2(x, z)):
			continue

		# Weight the scatter toward small ground cover; a field of 54 trees reads as a forest.
		var key: String = String(kind_keys[rng.randi_range(0, kind_keys.size() - 1)])
		if key.begins_with("tree") and rng.randf() > 0.35:
			key = GROUND_COVER_KEYS[rng.randi_range(0, GROUND_COVER_KEYS.size() - 1)]

		var packed: PackedScene = ModelLibrary.nature(key)
		if packed == null:
			continue
		var instance: Node3D = packed.instantiate() as Node3D
		if instance == null:
			continue
		instance.position = Vector3(x, 0.0, z)
		instance.rotation.y = rng.randf_range(0.0, TAU)
		instance.scale = Vector3.ONE * rng.randf_range(0.85, 1.35)
		props.add_child(instance)
		placed += 1


## Builds one cottage out of the modular kit and gives the walls real collision, so the
## learner cannot walk through them. Colliders are derived from each piece's measured AABB
## rather than hand-typed, which is why the numbers in this file stay trustworthy.
func _setup_cottage() -> void:
	var root: Node3D = _node("Cottage")
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "CottageBody"
	root.add_child(body)

	# Floor: four 2 x 2 m tiles centred on the half-grid form the 4 x 4 m footprint.
	for cell: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_place_wall_or_floor(root, body, "floor_wood_light", COTTAGE + Vector3(cell.x, 0.0, cell.y), 0.0)

	# A small porch outside the door, so the threshold does not read as a hole in the grass.
	_place_wall_or_floor(root, body, "floor_wood_dark", COTTAGE + DOOR_CELL + Vector3(0.0, 0.0, 2.0), 0.0)
	_place_wall_or_floor(root, body, "floor_wood_dark", COTTAGE + DOOR_CELL + Vector3(0.0, 0.0, 4.0), 0.0)

	# Walls, placed with their origin on the floor edge. Measured wall bounds are
	# 2.0 x 3.123 x 0.406 with z running -0.314..+0.092, so yaw 0 puts the outer face
	# toward -z (north wall), PI toward +z (south), +PI/2 toward -x (west), -PI/2 east.
	#
	# Both windowed walls go through `window_unit`: the kit's window wall ships the opening but
	# nothing around it (no shutters, sill or box), which is what makes a cottage read as a
	# lived-in house rather than a shed. The north window is real but faces away from the road, so
	# before this the approach showed a house with no window at all.
	BuildingKit.window_unit(
		root, body, COTTAGE + Vector3(-1.0, 0.0, -2.0), 0.0,
		WINDOW_HOLE_BASE_Y, WINDOW_HOLE_CENTRE_Y
	)
	_place_wall_or_floor(root, body, "wall_straight", COTTAGE + Vector3(1.0, 0.0, -2.0), 0.0)
	# The door wall is the only one with a real hole in it, so it gets a cut-out collider.
	BuildingKit.doorway_colliders(
		body, _place_piece(root, "wall_door", COTTAGE + DOOR_CELL, PI),
		DOOR_OPENING_HALF_WIDTH, DOOR_OPENING_HEIGHT
	)
	_place_wall_or_floor(root, body, "wall_straight_base", COTTAGE + Vector3(1.0, 0.0, 2.0), PI)
	_place_wall_or_floor(root, body, "wall_woodgrid", COTTAGE + Vector3(-2.0, 0.0, -1.0), PI * 0.5)
	_place_wall_or_floor(root, body, "wall_straight", COTTAGE + Vector3(-2.0, 0.0, 1.0), PI * 0.5)
	_place_wall_or_floor(root, body, "wall_straight", COTTAGE + Vector3(2.0, 0.0, -1.0), -PI * 0.5)
	BuildingKit.window_unit(
		root, body, COTTAGE + Vector3(2.0, 0.0, 1.0), -PI * 0.5,
		WINDOW_HOLE_BASE_Y, WINDOW_HOLE_CENTRE_Y
	)

	# Corner pilasters.
	for corner: Vector2 in [Vector2(-2, -2), Vector2(2, -2), Vector2(-2, 2), Vector2(2, 2)]:
		_place_centred(root, "corner_wood", COTTAGE + Vector3(corner.x, 1.5, corner.y), 0.0)

	# Roof.
	_place_centred(root, "roof_tiles_4x4", COTTAGE + Vector3(0.0, WALL_HEIGHT + 1.11, 0.0), 0.0)

	# Both gable ends. The roof is a shell, so above the wall head the learner was looking
	# straight through the end of the building at the roof's underside; the infill closes the
	# triangle, and the trim + the loft window make the face read as part of the house rather
	# than as a blank cream patch.
	BuildingKit.gable_infill(
		root, "GableSouth", Vector3(COTTAGE.x, GABLE_BASE_Y, COTTAGE.z + 2.0), 0.0,
		GABLE_HALF_WIDTH, GABLE_BASE_Y, GABLE_APEX_Y, PLASTER_TEXTURE
	)
	BuildingKit.gable_infill(
		root, "GableNorth", Vector3(COTTAGE.x, GABLE_BASE_Y, COTTAGE.z - 2.0), PI,
		GABLE_HALF_WIDTH, GABLE_BASE_Y, GABLE_APEX_Y, PLASTER_TEXTURE
	)
	BuildingKit.gable_trim(
		root, "GableSouth", Vector3(COTTAGE.x, GABLE_BASE_Y, COTTAGE.z + 2.0), 0.0,
		GABLE_HALF_WIDTH, GABLE_BASE_Y, GABLE_APEX_Y, 0.16, 0.10
	)
	BuildingKit.gable_trim(
		root, "GableNorth", Vector3(COTTAGE.x, GABLE_BASE_Y, COTTAGE.z - 2.0), PI,
		GABLE_HALF_WIDTH, GABLE_BASE_Y, GABLE_APEX_Y, 0.16, 0.10
	)
	BuildingKit.loft_window(
		root,
		Vector3(COTTAGE.x, GABLE_BASE_Y + (GABLE_APEX_Y - GABLE_BASE_Y) * 0.42, COTTAGE.z + 2.0),
		0.0, 0.50, 0.58
	)

	# Door, frame and the open door leaf.
	var south_face: float = COTTAGE.z + 2.0 + WALL_OUTER
	var north_face: float = COTTAGE.z - 2.0 - WALL_OUTER
	_place_centred(root, "door_frame", Vector3(COTTAGE.x + DOOR_CELL.x, 1.16, south_face - 0.10), PI)
	_place_centred(
		root, "door_flat",
		Vector3(
			COTTAGE.x + DOOR_CELL.x + DOOR_OPENING_HALF_WIDTH,
			1.09, south_face + 0.55
		),
		PI * 1.5
	)
	_place_centred(root, "window_shutters", Vector3(COTTAGE.x - 1.0, 1.80, north_face - 0.30), PI)
	_place_centred(root, "prop_vine", Vector3(COTTAGE.x + 1.0, 1.6, north_face - 0.11), PI)
	# Chimney buried at the base and rising through the east slope near the ridge, so only a modest
	# stack is seen: the old placement (1.15, 4.5, 0.35) sat perched on the roof's edge instead.
	_place_centred(root, "prop_chimney", COTTAGE + Vector3(1.5, 3.4, 0.6), 0.0)

	# Plinth: a foundation course under the three walls the porch does not cover, with a gap at the
	# door axis so the learner can still step through.
	var plinth_half: float = 2.161
	BuildingKit.plinth_ring(
		root, body, COTTAGE, plinth_half, plinth_half, 0.14, 0.55,
		DOOR_CELL.x, 1.1
	)

	# Interior light, so the house reads as lit from outside and is never a black box.
	BuildingKit.interior_light(root, COTTAGE + Vector3(0.0, 2.3, 0.0), 7.0, 6.5)

	# Yard: a fence line with a gap for the path, plus the props that make the place read as
	# lived in. These carry collision, so the yard is real geometry rather than a backdrop.
	for slot_x: float in [-4.0, -2.0, 0.0, 2.0, 4.0]:
		if absf(slot_x - DOOR_CELL.x) < 1.5:
			continue
		var key: String = "prop_fence" if absf(slot_x) < 2.5 else "prop_fence_ext"
		_place_centred(root, key, COTTAGE + Vector3(slot_x, 0.4, 5.0), PI * 0.5, body)
	_place_centred(root, "prop_wagon", COTTAGE + Vector3(-4.6, 0.8, 2.4), 0.6, body)
	_place_centred(root, "prop_crate", COTTAGE + Vector3(2.6, 0.55, 3.4), 0.3, body)
	_place_centred(root, "prop_crate", COTTAGE + Vector3(3.5, 0.55, 2.6), 1.1, body)
	_place_centred(root, "prop_brick", COTTAGE + Vector3(3.4, 0.11, -1.6), 0.4, body)


## Every placement rule lives in `BuildingKit` so the cottage, the store and the locations that
## follow are assembled by one set of measured rules rather than one per building. These wrappers
## keep the build code below readable.
func _place_wall_or_floor(parent: Node3D, body: StaticBody3D, key: String, position: Vector3, yaw: float) -> Node3D:
	return BuildingKit.place_wall_or_floor(parent, body, key, position, yaw)


func _place_centred(parent: Node3D, key: String, centre: Vector3, yaw: float, body: StaticBody3D = null) -> Node3D:
	return BuildingKit.place_centred(parent, key, centre, yaw, body)


func _place_piece(parent: Node3D, key: String, position: Vector3, yaw: float) -> Node3D:
	return BuildingKit.place_piece(parent, key, position, yaw)


func _add_box_collider(body: StaticBody3D, instance: Node3D, bounds: AABB) -> void:
	BuildingKit.box_collider(body, instance, bounds)


# --- sari-sari store ----------------------------------------------------------

## Stage 1 of the environment expansion: the representative location that has to prove the
## building workflow repeats. Everything here is assembled by the same `BuildingKit` rules as the
## cottage, with one deliberate difference -- this building is 4 m x 6 m, not the cottage's 4 x 4,
## so it needs a different roof piece and exercises the wall loop on a non-square perimeter.
##
## It also adds three things the cottage never needed, and each is a workflow step the next
## location will reuse: a **paved apron** (`floor_brick`), a **shopfront with closed shutters**
## (`shutters_closed`), and a **shop sign on the wall** rather than a free-standing signpost.
func _setup_store() -> void:
	var root: Node3D = _node("Store")
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "StoreBody"
	root.add_child(body)

	var wide: float = float(STORE_TILES.x) * 2.0
	var deep: float = float(STORE_TILES.y) * 2.0
	var north_face: float = STORE.z - deep * 0.5 - WALL_OUTER
	var south_face: float = STORE.z + deep * 0.5 + WALL_OUTER
	var west_face: float = STORE.x - wide * 0.5 - WALL_OUTER

	# Floor: six 2 x 2 m tiles, two across by three deep.
	for cell_x: int in STORE_TILES.x:
		for cell_z: int in STORE_TILES.y:
			_place_wall_or_floor(
				root, body, "floor_wood_light",
				STORE + Vector3(cell_x * 2.0 - 1.0, 0.0, cell_z * 2.0 - 1.0), 0.0
			)

	# Walls. Same placement rule as the cottage: the piece's origin sits on the floor edge, and
	# yaw 0 / PI / +PI/2 / -PI/2 face north / south / west / east. The front is the west wall,
	# because the road runs along x = 0 and the learner walks east to get here.
	var wall_x: Array = [-1.0, 1.0]
	for offset_x: float in wall_x:
		_place_wall_or_floor(root, body, "wall_straight", STORE + Vector3(offset_x, 0.0, -deep * 0.5), 0.0)
		_place_wall_or_floor(root, body, "wall_straight_base", STORE + Vector3(offset_x, 0.0, deep * 0.5), PI)
	for offset_z: float in [-deep * 0.5 + 1.0, 0.0, deep * 0.5 - 1.0]:
		var is_front: bool = absf(offset_z) < 0.01
		var key: String = "wall_door" if is_front else "wall_window"
		var wall: Node3D = _place_piece(
			root, key, STORE + Vector3(-wide * 0.5, 0.0, offset_z), PI * 0.5
		)
		if is_front:
			# Same measured aperture as the cottage's door wall, because it is the same mesh:
			# Wall_Plaster_Door_Flat is a genuinely open doorway in every building.
			BuildingKit.doorway_colliders(body, wall, DOOR_OPENING_HALF_WIDTH, DOOR_OPENING_HEIGHT)
		else:
			BuildingKit.box_collider(body, wall, ModelLibrary.bounds_of(ModelLibrary.village(key)))
	for offset_z: float in [-deep * 0.5 + 1.0, 0.0, deep * 0.5 - 1.0]:
		_place_wall_or_floor(
			root, body, "wall_straight", STORE + Vector3(wide * 0.5, 0.0, offset_z), -PI * 0.5
		)

	# Corner pilasters, one per corner.
	for corner_x: float in [-wide * 0.5, wide * 0.5]:
		for corner_z: float in [-deep * 0.5, deep * 0.5]:
			_place_centred(
				root, "corner_wood",
				STORE + Vector3(corner_x, 1.5, corner_z), 0.0
			)

	# Roof. `roof_4x6` is measured to fit a 4 m x 6 m footprint with the same eave overhang the
	# cottage's 4 x 4 roof has, and its underside profile is within 5 mm of the cottage's at every
	# probed point -- so the gable infill below is the cottage's geometry, unchanged.
	_place_centred(root, STORE_ROOF_KEY, STORE + Vector3(0.0, WALL_HEIGHT + STORE_ROOF_CENTRE_Y, 0.0), 0.0)

	# Both gable ends. The ridge runs along local Z, so the gable walls face north and south.
	BuildingKit.gable_infill(
		root, "StoreGableNorth", Vector3(STORE.x, GABLE_BASE_Y, STORE.z - deep * 0.5), 0.0,
		GABLE_HALF_WIDTH, GABLE_BASE_Y, GABLE_APEX_Y, PLASTER_TEXTURE
	)
	BuildingKit.gable_infill(
		root, "StoreGableSouth", Vector3(STORE.x, GABLE_BASE_Y, STORE.z + deep * 0.5), PI,
		GABLE_HALF_WIDTH, GABLE_BASE_Y, GABLE_APEX_Y, PLASTER_TEXTURE
	)

	# Shopfront. Door frame and leaf, both outside the wall, with the leaf swung open on the
	# hinge side exactly as the cottage's is -- the collider and the picture have to agree.
	_place_centred(root, "door_frame", Vector3(STORE.x - wide * 0.5, 1.16, west_face - 0.10), PI * 0.5)
	_place_centred(
		root, "door_flat",
		Vector3(STORE.x - wide * 0.5 + DOOR_OPENING_HALF_WIDTH, 1.09, west_face + 0.55),
		PI * 1.5
	)
	# Closed shutters above the two shop windows: the cottage shows the open variant, so the two
	# buildings together cover both shutters states without a second material hack.
	for offset_z: float in [-deep * 0.5 + 1.0, deep * 0.5 - 1.0]:
		_place_centred(root, "shutters_closed", Vector3(STORE.x - wide * 0.5, 1.80, offset_z), PI * 0.5)
	_place_centred(root, "prop_vine", Vector3(STORE.x + wide * 0.5, 1.6, STORE.z), -PI * 0.5)
	_place_centred(root, "prop_vine", Vector3(STORE.x - wide * 0.5, 1.6, STORE.z + deep * 0.5 + 1.0), PI * 0.5)

	# The shop sign, mounted on the wall above the door. Different from the free-standing
	# interaction signpost on purpose: this one names the *building*, the other one marks the
	# place you can enter.
	var dark_wood: StandardMaterial3D = _flat_material(Color(0.30, 0.18, 0.09))
	var tan_wood: StandardMaterial3D = _flat_material(Color(0.66, 0.47, 0.26))
	_build_shop_sign(root, Vector3(STORE.x - wide * 0.5, 2.62, STORE.z), -PI * 0.5, dark_wood, tan_wood)

	# Paved apron. A different ground treatment in front of the shop -- a packed-dirt-and-stone
	# apron, which is what makes a small shop read as a place to stop rather than a shed in a
	# field. Flush with the grass, because a kerb tall enough to see is tall enough to stop a
	# CharacterBody3D that has no step-up logic.
	for cell_x: int in STORE_APRON_TILES.x:
		for cell_z: int in STORE_APRON_TILES.y:
			var tile_x: float = -wide * 0.5 - 2.0 - float(cell_x) * 2.0
			var tile_z: float = -deep * 0.5 + 1.0 + float(cell_z) * 2.0
			_place_piece(root, "floor_brick", STORE + Vector3(tile_x, 0.02, tile_z), 0.0)

	# Produce counter: an original in-engine piece, because the Medieval Village MegaKit ships no
	# shop furniture, and the store needs *something* to sell. The nature kit's mushrooms and
	# flowers read well as market produce at counter height, which is a free way to dress a prop.
	# Beside the doorway, not in front of it -- the walk-up has to stay clear.
	var counter: Node3D = _build_produce_counter(
		root, STORE + Vector3(-wide * 0.5 - 2.6, 0.0, deep * 0.5 - 1.2), dark_wood, tan_wood
	)
	BuildingKit.box_collider(body, counter, ModelLibrary.bounds_of(ModelLibrary.piece_any("prop_crate")))
	_place_centred(root, "prop_crate", STORE + Vector3(-wide * 0.5 - 2.9, 0.9, deep * 0.5 - 1.4), 0.2, body)
	_place_centred(root, "prop_crate", STORE + Vector3(-wide * 0.5 - 2.3, 0.9, deep * 0.5 - 1.0), -0.4, body)
	_place_centred(root, "prop_brick", STORE + Vector3(-wide * 0.5 - 2.7, 0.9, deep * 0.5 - 0.7), 0.9, body)
	_place_centred(root, "prop_brick", STORE + Vector3(-wide * 0.5 - 2.3, 0.9, deep * 0.5 - 1.6), -0.3, body)
	_place_centred(root, "mushroom", STORE + Vector3(-wide * 0.5 - 2.55, 0.9, deep * 0.5 - 1.5), 0.7, body)
	_place_centred(root, "flower_group", STORE + Vector3(-wide * 0.5 - 2.4, 0.9, deep * 0.5 - 0.9), -0.2, body)

	# Fence lines running along the two long sides of the apron, leaving the west approach clear.
	# They carry collision: without it the yard is a backdrop the learner walks through.
	for side: float in [-1.0, 1.0]:
		for step: int in 2:
			var fence_x: float = -wide * 0.5 - 2.0 - float(step) * 2.064
			_place_centred(
				root, "prop_fence",
				STORE + Vector3(fence_x, 0.34, side * (deep * 0.5 + 1.04)), 0.0, body
			)

	# Polish consistent with the cottage: a foundation course, the gable ends read timber rather
	# than flat cream, and the interior reads as lit from outside. Nothing here moves an existing
	# prop or changes the layout -- the shelves, door and apron are untouched.
	var store_half_x: float = wide * 0.5 + 0.0 + 0.161
	var store_half_z: float = deep * 0.5 + 0.161
	BuildingKit.plinth_ring(
		root, body, STORE, store_half_x, store_half_z, 0.14, 0.55,
		-wide * 0.5, 1.1
	)
	BuildingKit.gable_trim(
		root, "StoreGableNorth",
		Vector3(STORE.x, GABLE_BASE_Y, STORE.z - deep * 0.5), 0.0,
		GABLE_HALF_WIDTH, GABLE_BASE_Y, GABLE_APEX_Y, 0.16, 0.10
	)
	BuildingKit.gable_trim(
		root, "StoreGableSouth",
		Vector3(STORE.x, GABLE_BASE_Y, STORE.z + deep * 0.5), PI,
		GABLE_HALF_WIDTH, GABLE_BASE_Y, GABLE_APEX_Y, 0.16, 0.10
	)
	BuildingKit.interior_light(root, STORE + Vector3(0.0, 2.3, 0.0), 6.0, 7.5)

## The store's name board, hung on the shop wall. Wooden plank with a carved-rim look, the same
## construction the interaction signpost uses -- there is no CC0 shop sign in any free pack, and
## the reference design language is explicit that signage is a wooden plank.
func _build_shop_sign(
	parent: Node3D, centre: Vector3, yaw: float,
	dark_wood: StandardMaterial3D, tan_wood: StandardMaterial3D
) -> void:
	var backing: MeshInstance3D = MeshInstance3D.new()
	backing.name = "ShopSignBacking"
	var backing_mesh: BoxMesh = BoxMesh.new()
	backing_mesh.size = Vector3(2.74, 0.92, 0.07)
	backing.mesh = backing_mesh
	backing.material_override = dark_wood
	backing.position = centre
	parent.add_child(backing)

	var face: MeshInstance3D = MeshInstance3D.new()
	face.name = "ShopSignFace"
	var face_mesh: BoxMesh = BoxMesh.new()
	face_mesh.size = Vector3(2.60, 0.78, 0.09)
	face.mesh = face_mesh
	face.material_override = tan_wood
	face.position = centre
	face.rotation.y = yaw
	# Painted slightly proud of the backing so the rim reads from an angle.
	face.translate(Vector3(0.0, 0.0, 0.02))
	parent.add_child(face)

	var label: Label3D = Label3D.new()
	label.name = "ShopSignLabel"
	label.text = "SARI-SARI\nSTORE"
	label.font_size = 40
	label.pixel_size = 0.004
	label.outline_size = 16
	label.modulate = Color(1, 1, 1)
	label.outline_modulate = Color(0.15, 0.1, 0.06)
	label.rotation.y = yaw
	label.position = face.position + Vector3(0.0, 0.0, 0.065)
	parent.add_child(label)


## The produce counter: a slab top on two legs, plus the ledge the crates stand on. Original
## in-engine geometry, and the one place in this build where the *design* rather than the kit
## decides what is in the world.
func _build_produce_counter(
	parent: Node3D, origin: Vector3,
	dark_wood: StandardMaterial3D, tan_wood: StandardMaterial3D
) -> Node3D:
	var counter: Node3D = Node3D.new()
	counter.name = "ProduceCounter"
	counter.position = origin
	parent.add_child(counter)

	var top: MeshInstance3D = MeshInstance3D.new()
	var top_mesh: BoxMesh = BoxMesh.new()
	top_mesh.size = Vector3(1.40, 0.10, 1.20)
	top.mesh = top_mesh
	top.material_override = tan_wood
	top.position = Vector3(0.0, 0.85, 0.0)
	counter.add_child(top)

	for side_z: float in [-0.45, 0.45]:
		var leg: MeshInstance3D = MeshInstance3D.new()
		var leg_mesh: BoxMesh = BoxMesh.new()
		leg_mesh.size = Vector3(1.20, 0.80, 0.12)
		leg.mesh = leg_mesh
		leg.material_override = dark_wood
		leg.position = Vector3(0.0, 0.40, side_z)
		counter.add_child(leg)

	# A low shelf, so there is something below the counter to hide the counter's "back".
	var shelf: MeshInstance3D = MeshInstance3D.new()
	var shelf_mesh: BoxMesh = BoxMesh.new()
	shelf_mesh.size = Vector3(1.30, 0.08, 1.10)
	shelf.mesh = shelf_mesh
	shelf.material_override = dark_wood
	shelf.position = Vector3(0.0, 0.20, 0.0)
	counter.add_child(shelf)
	return counter
## KayKit's Ranger and Mage stand in the village and idle. They are deliberately *not* the
## learner avatar, and they carry a small static blocker so the learner cannot walk through
## them: a CharacterBody3D that never calls move_and_slide pushes nothing.
func _setup_npcs() -> void:
	var root: Node3D = _node("NPCs")
	for index: int in NPC_KEYS.size():
		var key: String = NPC_KEYS[index]
		var position: Vector3 = Vector3(NPC_LINE_START_X + NPC_SPACING * float(index), 0.0, NPC_LINE_Z)

		var blocker: StaticBody3D = StaticBody3D.new()
		blocker.name = "Blocker_%s" % key
		blocker.position = position
		var capsule: CapsuleShape3D = CapsuleShape3D.new()
		capsule.radius = 0.45
		capsule.height = 1.9
		var collider: CollisionShape3D = CollisionShape3D.new()
		collider.shape = capsule
		collider.position = Vector3(0.0, 0.95, 0.0)
		blocker.add_child(collider)
		root.add_child(blocker)

		var npc: PrototypePlayer3D = PrototypePlayer3D.new()
		npc.name = "NPC_%s" % key
		npc.character_key = key
		# Kinematic figures: they idle in place and must not walk, rotate or fall.
		npc.control_enabled = false
		npc.face_movement = false
		npc.simulate_physics = false
		root.add_child(npc)
		npc.global_position = position
		# Look down the road toward the learner's spawn rather than off into the field.
		npc.rotation.y = PI * 0.5
		_npcs.append(npc)

		var plate: Label3D = Label3D.new()
		plate.text = String(NPC_LABELS.get(key, key))
		plate.font_size = 46
		plate.pixel_size = 0.005
		plate.outline_size = 16
		plate.modulate = Color(1, 1, 1)
		plate.outline_modulate = Color(0.15, 0.1, 0.06)
		plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		plate.position = position + Vector3(0.0, 3.1, 0.0)
		root.add_child(plate)


## The world interaction points. One per location, built from the same original in-engine
## signpost -- and there was no alternative: none of the four free packs on disk ships a
## signpost. The Medieval Village MegaKit has 176 free pieces and none is a signpost; the
## Stylized Nature MegaKit has none either. So this is an original low-poly signpost in the
## approved design language -- an eight-sided tapered post with a chamfered cap, a framed plank
## in warm tan over a dark-brown backing, carried by two braces -- parameterised by the marker
## table so a location with a longer name gets a wider board rather than a clipped one.
##
## The repeating signpost is deliberate: it is the prototype's single "you can enter this place"
## cue, the same way the reference art repeats the wooden signpost across the adventure map.
func _setup_markers() -> void:
	var root: Node3D = _node("Markers")
	var dark_wood: StandardMaterial3D = _flat_material(Color(0.30, 0.18, 0.09))
	var tan_wood: StandardMaterial3D = _flat_material(Color(0.66, 0.47, 0.26))
	for spec: Dictionary in LOCATION_MARKERS:
		var anchor: Vector3 = spec.get("anchor", Vector3.ZERO) as Vector3
		var board_width: float = spec.get("width", 1.70) as float
		var board_height: float = spec.get("height", 0.64) as float
		var post_height: float = spec.get("post_height", 2.25) as float
		var node: Node3D = Node3D.new()
		node.name = "Marker_%s" % str(spec.get("id", ""))
		root.add_child(node)
		_build_signpost(
			node, anchor, dark_wood, tan_wood,
			str(spec.get("title", "")), str(spec.get("subtitle", "")),
			board_width, board_height, post_height
		)
		var entry: Dictionary = spec.duplicate()
		entry["node"] = node
		entry["ring"] = _find_child_named(node, "MarkerRing")
		entry["prompt"] = _find_child_named(node, "MarkerPrompt")
		_markers.append(entry)

	# The shared "the learner is standing at something" nodes. `_update_interaction()` points
	# them at whichever marker is active, so there is exactly one prompt and one ring in play
	# no matter how many markers the village has.
	if not _markers.is_empty():
		var first: Dictionary = _markers[0]
		_marker_prompt = first.get("prompt", null) as Label3D
		_marker_ring = first.get("ring", null) as MeshInstance3D


func _build_signpost(
	parent: Node3D,
	anchor: Vector3,
	dark_wood: StandardMaterial3D,
	tan_wood: StandardMaterial3D,
	title: String,
	subtitle: String,
	board_width: float,
	board_height: float,
	post_height: float
) -> void:
	var post: MeshInstance3D = MeshInstance3D.new()
	post.name = "MarkerPost"
	var post_mesh: CylinderMesh = CylinderMesh.new()
	post_mesh.top_radius = 0.075
	post_mesh.bottom_radius = 0.105
	post_mesh.height = post_height
	post_mesh.radial_segments = 8
	post_mesh.rings = 1
	post.mesh = post_mesh
	post.material_override = dark_wood
	# Sat back from the board: with the post centred on the anchor its front face landed
	# ahead of the plank and cut the lettering in half.
	post.position = anchor + Vector3(0.0, post_height * 0.5, -post_height * 0.0533)
	parent.add_child(post)

	# Four-sided cap, which reads as the chamfered top of a hand-cut post.
	var cap: MeshInstance3D = MeshInstance3D.new()
	var cap_mesh: CylinderMesh = CylinderMesh.new()
	cap_mesh.top_radius = 0.0
	cap_mesh.bottom_radius = 0.135
	cap_mesh.height = 0.16
	cap_mesh.radial_segments = 4
	cap.mesh = cap_mesh
	cap.material_override = dark_wood
	cap.position = post.position + Vector3(0.0, 1.205, 0.0)
	cap.rotation.y = PI * 0.25
	parent.add_child(cap)

	# Framed plank: a wider, thinner dark board behind a warm tan face. That is how the
	# reference art gets a carved rim and visible plank edge without a nine-patch.
	var backing: MeshInstance3D = MeshInstance3D.new()
	backing.name = "MarkerBacking"
	var backing_mesh: BoxMesh = BoxMesh.new()
	backing_mesh.size = Vector3(board_width + 0.14, board_height + 0.14, 0.07)
	backing.mesh = backing_mesh
	backing.material_override = dark_wood
	backing.position = anchor + Vector3(0.0, post_height + 0.12, -0.045)
	parent.add_child(backing)

	var face: MeshInstance3D = MeshInstance3D.new()
	face.name = "MarkerFace"
	var face_mesh: BoxMesh = BoxMesh.new()
	face_mesh.size = Vector3(board_width, board_height, 0.09)
	face.mesh = face_mesh
	face.material_override = tan_wood
	face.position = anchor + Vector3(0.0, post_height + 0.12, 0.02)
	parent.add_child(face)

	# Two braces, so the plank is carried rather than floating on the post.
	for side: float in [-1.0, 1.0]:
		var brace: MeshInstance3D = MeshInstance3D.new()
		brace.name = "MarkerBrace%s" % ("A" if side < 0.0 else "B")
		var brace_mesh: BoxMesh = BoxMesh.new()
		brace_mesh.size = Vector3(0.065, 0.50, 0.065)
		brace.mesh = brace_mesh
		brace.material_override = dark_wood
		brace.position = anchor + Vector3(side * 0.19, post_height - 0.47, -0.02)
		# Leans outward from the post up to the underside of the plank.
		brace.rotation.z = -side * 0.62
		parent.add_child(brace)

	# Glowing gold ring: the same "active destination" cue the reference art uses on the
	# map's destination strip, here marking the place the learner can enter.
	_marker_ring = MeshInstance3D.new()
	_marker_ring.name = "MarkerRing"
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 1.15
	torus.outer_radius = 1.34
	torus.rings = 24
	_marker_ring.mesh = torus
	var ring_material: StandardMaterial3D = StandardMaterial3D.new()
	ring_material.albedo_color = Color(1.0, 0.82, 0.25)
	ring_material.emission_enabled = true
	ring_material.emission = Color(1.0, 0.75, 0.2)
	ring_material.emission_energy_multiplier = 1.4
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_ring.material_override = ring_material
	_marker_ring.position = anchor + Vector3(0.0, 0.06, 0.0)
	parent.add_child(_marker_ring)

	var plate: Label3D = Label3D.new()
	plate.name = "MarkerPlate"
	plate.text = "%s\n%s" % [title, subtitle]
	plate.font_size = 44
	plate.pixel_size = 0.004
	plate.outline_size = 16
	plate.modulate = Color(1, 1, 1)
	plate.outline_modulate = Color(0.15, 0.1, 0.06)
	# Deliberately NOT billboarded. A billboarded label turns to face the camera, which tilted
	# its quad back through the plank and clipped the last letters whenever the camera moved
	# off-axis. Painted flat on the board's front face, it reads as sign lettering from the
	# road and the building front, which are the only angles the learner approaches from.
	plate.position = anchor + Vector3(0.0, post_height + 0.12, 0.075)
	parent.add_child(plate)

	var prompt: Label3D = Label3D.new()
	prompt.name = "MarkerPrompt"
	prompt.text = "PRESS E"
	prompt.font_size = 40
	prompt.pixel_size = 0.004
	prompt.outline_size = 16
	prompt.modulate = Color(1.0, 0.92, 0.55)
	prompt.outline_modulate = Color(0.15, 0.1, 0.06)
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.position = anchor + Vector3(0.0, post_height + 1.05, 0.0)
	prompt.visible = false
	parent.add_child(prompt)


func _setup_overlay() -> void:
	_overlay = PrototypeActivityOverlay.new()
	_overlay.name = "ActivityOverlay"
	_overlay.closed.connect(_on_overlay_closed)
	add_child(_overlay)


## The other half of the round trip. The learner is standing exactly where they were, because
## the village was never unloaded; all that is left is to give them the avatar back. Control is
## re-enabled here rather than inside the overlay so ownership of the avatar stays with the
## scene that owns it.
func _on_overlay_closed() -> void:
	if _player == null:
		return
	_player.control_enabled = true
	_player.simulate_physics = true
	_player.external_direction = Vector2.ZERO
	_player.external_jump = false
	# The frozen frames left whatever velocity the learner had at the moment they opened the
	# activity. Handing that back would make them lurch on the first frame after the activity.
	_player.velocity = Vector3.ZERO
	print("Village3DPrototype: activity overlay closed; village restored, player at %s" % str(
		_player.global_position
	))


# --- interaction ------------------------------------------------------------

## Every interaction point in the prototype world, and the location id each one opens.
##
## This is the whole list. A new location costs a row here plus its activity file -- the overlay,
## the router return-host hook and the progression gate are all the ones the shipped 2D flow
## uses, so there is no second navigation or progression system to keep in sync.
const BuildingKit = preload("res://scripts/gameplay/prototype/building_kit.gd")

const LOCATION_MARKERS: Array[Dictionary] = [

	{
		"id": HOME_LOCATION_ID,
		"title": "HOME",
		"subtitle": "Day 1",
		"anchor": COTTAGE + DOOR_CELL + Vector3(-2.4, 0.0, 4.6),
		"width": 1.70,
		"height": 0.64,
		"post_height": 2.25,
	},
	{
		"id": STORE_LOCATION_ID,
		"title": "SARI-SARI STORE",
		"subtitle": "Day 4",
		"anchor": Vector3(STORE.x - 6.0, 0.0, STORE.z),
		"width": STORE_SIGN_WIDTH,
		"height": 0.78,
		"post_height": 2.60,
	},
]

var _markers: Array[Dictionary] = []
var _active_marker: Dictionary = {}


## The marker the learner is standing at right now, or an empty dictionary when they are not
## at one. The village is the only owner of this; the overlay is told an id and nothing else.
func active_marker_id() -> String:
	return str(_active_marker.get("id", ""))


func marker_anchor(location_id: String) -> Vector3:
	for entry: Dictionary in _markers:
		if str(entry.get("id", "")) == location_id:
			return entry.get("anchor", Vector3.ZERO) as Vector3
	return Vector3.ZERO


## Returns true while the learner is standing in a marker's ring. Also drives that marker's
## prompt and pulse, and the shared ENTER button.
func _update_interaction() -> bool:
	var closest: Dictionary = {}
	var closest_distance: float = INTERACT_RANGE
	for entry: Dictionary in _markers:
		var anchor: Vector3 = entry.get("anchor", Vector3.ZERO) as Vector3
		var distance: float = _player.global_position.distance_to(anchor)
		if distance > closest_distance:
			continue
		closest_distance = distance
		closest = entry

	var near: bool = not closest.is_empty()
	var previous: Dictionary = _active_marker
	_active_marker = closest
	# Also the current home of the shared prompt and ring nodes, so opening an activity can
	# take the prompt down without knowing which marker it came from.
	_marker_prompt = closest.get("prompt", null) as Label3D
	_marker_ring = closest.get("ring", null) as MeshInstance3D
	# Every marker's prompt follows its own ring, so two destinations in range cannot leave two
	# "PRESS E" labels floating in the village.
	for entry: Dictionary in _markers:
		var ring: Variant = entry.get("ring", null)
		if ring is MeshInstance3D:
			var pulse: float = 1.0 + 0.08 * sin(Time.get_ticks_msec() * 0.004)
			(ring as MeshInstance3D).scale = Vector3(pulse, 1.0, pulse)
		var prompt: Variant = entry.get("prompt", null)
		if prompt is Label3D:
			(prompt as Label3D).visible = entry == closest
	if _open_button != null:
		_open_button.visible = near
	if _prompt != null:
		_prompt.visible = near
	if near and not (_overlay != null and _overlay.is_open()):
		if Input.is_action_just_pressed("prototype_interact"):
			_open_active_marker()
	return near


func _open_active_marker() -> void:
	if _overlay == null or _active_marker.is_empty():
		return
	var location_id: String = str(_active_marker.get("id", ""))
	if not GameState.progression().can_start_session(location_id, GameState.unlocked_locations):
		push_warning("Village3DPrototype: '%s' is locked on this profile." % location_id)
		return
	if _overlay.open(location_id):
		# Stop driving the avatar while the activity owns the screen, and stop simulating it.
		# Two flags rather than one: `control_enabled` is what stops the learner steering, and
		# `simulate_physics` is what stops gravity from finishing a jump that was already in the
		# air when they pressed E. The point of the round trip is that the village is exactly as
		# they left it, and "exactly" has to include the learner's own position.
		_player.control_enabled = false
		_player.simulate_physics = false
		_player.external_direction = Vector2.ZERO
		_player.external_jump = false
		_player.external_sprint = false
		_pad_direction = Vector2.ZERO
		for key: Vector2 in _pad_buttons:
			_pad_buttons[key] = false
		if _run_button != null:
			_run_button.set_pressed_no_signal(false)
		# `_process` already stands the world's prompt down while the overlay is open, so this
		# only settles the frame it was opened on rather than letting it flash once behind an
		# opaque screen.
		if _marker_prompt != null:
			_marker_prompt.visible = false
		if _open_button != null:
			_open_button.visible = false
		if _prompt != null:
			_prompt.visible = false
		print("Village3DPrototype: opened activity overlay for '%s' at %s" % [
			location_id, str(_player.global_position),
		])


func _open_button_pressed() -> void:
	_open_active_marker()


func _on_run_toggled(pressed: bool) -> void:
	if _player != null:
		_player.external_sprint = pressed


# --- HUD --------------------------------------------------------------------

func _setup_hud() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)

	_hud = Control.new()
	_hud.name = "HUDRoot"
	UIKit.full_rect(_hud)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hud)
	# Picks up the project's shared theme and its viewport-derived scale factor, so the
	# prototype's chrome matches the 2D screens instead of inventing a second scale rule.
	UIKit.begin_for(_hud)

	_title = Label.new()
	_title.text = "WORD QUEST — CARTOON 3D PROTOTYPE"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_title.add_theme_color_override("font_color", Color(1, 1, 1))
	_title.add_theme_color_override("font_outline_color", Color(0.2, 0.12, 0.06))
	_title.add_theme_constant_override("outline_size", 8)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_title)

	_prompt = Label.new()
	_prompt.text = "PRESS E OR TAP ENTER"
	_prompt.visible = false
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_prompt.add_theme_color_override("font_color", Color(1.0, 0.93, 0.6))
	_prompt.add_theme_color_override("font_outline_color", Color(0.2, 0.12, 0.06))
	_prompt.add_theme_constant_override("outline_size", 8)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_prompt)

	_hint = Label.new()
	_hint.text = "WASD / arrows to move  ·  SHIFT or RUN to sprint  ·  SPACE to jump  ·  E to enter a place"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_hint.add_theme_color_override("font_color", Color(1, 1, 1))
	_hint.add_theme_color_override("font_outline_color", Color(0.2, 0.12, 0.06))
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_hint)

	_hud.add_child(_build_touch_pad())

	# Touch has no SHIFT key, so RUN is a toggle rather than a hold: easier for a Grade 3
	# learner, and it drives the same sprint path the keyboard does.
	_run_button = Button.new()
	_run_button.text = "RUN"
	_run_button.toggle_mode = true
	_run_button.focus_mode = Control.FOCUS_NONE
	_run_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_run_button.toggled.connect(_on_run_toggled)
	_hud.add_child(_run_button)

	# Touch equivalent of the E key. Hidden until the learner is actually in the ring, so it
	# never competes with the movement pad for attention.
	_open_button = Button.new()
	_open_button.text = "ENTER"
	_open_button.visible = false
	_open_button.focus_mode = Control.FOCUS_NONE
	_open_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_open_button.pressed.connect(_open_button_pressed)
	_hud.add_child(_open_button)


## 88 x 88 targets are the AGENTS.md floor for a Grade 3 learner; the pad is the touch
## equivalent of WASD so the prototype exercises the same movement path on a tablet.
func _build_touch_pad() -> Control:
	var holder: Control = Control.new()
	holder.name = "TouchPad"
	holder.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)

	var grid: GridContainer = GridContainer.new()
	grid.name = "Grid"
	grid.columns = 3
	holder.add_child(grid)

	var slots: Array = [
		null, Vector2(0, -1), null,
		Vector2(-1, 0), null, Vector2(1, 0),
		null, Vector2(0, 1), null,
	]
	for slot: Variant in slots:
		if slot == null:
			var spacer: Control = Control.new()
			spacer.name = "Spacer"
			spacer.custom_minimum_size = Vector2(88, 88)
			spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			grid.add_child(spacer)
			continue
		grid.add_child(_make_pad_button(slot as Vector2))
	return holder


func _make_pad_button(direction: Vector2) -> Button:
	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(88, 88)
	button.focus_mode = Control.FOCUS_NONE
	button.modulate = Color(1, 1, 1, 0.72)
	if direction.y < 0.0:
		button.text = "▲"
	elif direction.y > 0.0:
		button.text = "▼"
	elif direction.x < 0.0:
		button.text = "◀"
	else:
		button.text = "▶"
	_pad_buttons[direction] = false
	button.button_down.connect(_on_pad_changed.bind(direction, true))
	button.button_up.connect(_on_pad_changed.bind(direction, false))
	return button


func _on_pad_changed(direction: Vector2, pressed: bool) -> void:
	_pad_buttons[direction] = pressed
	var combined: Vector2 = Vector2.ZERO
	for key: Vector2 in _pad_buttons:
		if _pad_buttons[key]:
			combined += key
	_pad_direction = combined.limit_length(1.0)


## Every HUD size is re-applied from one call site so a window resize cannot leave half the
## controls at the old size.
##
## TOUCH SIZING, prototype-only. AGENTS.md sets the floor at 88 x 88 px for the 1280x720 base, but
## under this project's `canvas_items` + `expand` stretch the logical canvas is always 720 tall
## and merely widens, so one logical pixel is worth `window_height / 720` *physical* pixels --
## 0.667 on an 854x480 screen. A target laid out at 88 logical px therefore presents a Grade 3
## learner with a ~59 physical px button on a 480p display: below the rule's own intent. The
## conversion, the 16 px clearance and the 5% safe inset all live in `PrototypeUI`, and only this
## prototype's controls are sized by them. Project stretch settings and every shipped 2D control
## are untouched.
##
## The text bands: the legend is under the title and the contextual prompt stays on the bottom
## edge, which is what stops the pad's bottom row from sitting on top of the legend on a short
## window.
func _apply_ui_scale() -> void:
	if _hud == null:
		return
	UIKit.begin_for(_hud)

	if _title != null:
		_title.add_theme_font_size_override("font_size", UIKit.sfont(40))
		_title.offset_top = UIKit.px(16.0)
	# The control legend sits under the title, where the whole sentence reads without being
	# clipped. Pinned to the bottom edge it collided with the touch pad: at a 480p window the
	# pad reaches two thirds of the way up the screen, and squeezing the legend into the gap
	# between the pad and the action buttons shortens it past the point of being a legend. The
	# bottom edge belongs to the controls the learner actually has to hit.
	if _hint != null:
		_hint.add_theme_font_size_override("font_size", UIKit.sfont(24))
		_hint.offset_top = UIKit.px(74.0)
		_hint.offset_bottom = UIKit.px(106.0)
	# The contextual prompt stays on the bottom edge. It is short, centred, and the pad's own
	# buttons do not reach the centre column, so the two cannot overlap at any of the sizes.
	if _prompt != null:
		_prompt.add_theme_font_size_override("font_size", UIKit.sfont(30))
		_prompt.offset_top = -UIKit.px(128.0)
		_prompt.offset_bottom = -UIKit.px(84.0)

	var target: float = _touch_logical_size()
	var gap: float = roundf(maxf(PrototypeUI.MIN_CLEARANCE, target * 0.18))
	# The inset is computed per axis from the canvas the controls actually live in rather than
	# from the window, because `canvas_items` + `expand` widens the canvas with the aspect.
	var canvas: Vector2 = get_viewport().get_visible_rect().size
	var margin_x: float = PrototypeUI.safe_inset(canvas.x)
	var margin_y: float = PrototypeUI.safe_inset(canvas.y)
	var pad_extent: float = target * 3.0 + gap * 2.0
	if _open_button != null:
		_open_button.custom_minimum_size = Vector2(target, target)
		_open_button.add_theme_font_size_override("font_size", int(roundf(target * 0.26)))
		_open_button.offset_left = -(target + margin_x)
		_open_button.offset_top = -(target + margin_y)
		_open_button.offset_right = -margin_x
		_open_button.offset_bottom = -margin_y
	if _run_button != null:
		_run_button.custom_minimum_size = Vector2(target, target)
		_run_button.add_theme_font_size_override("font_size", int(roundf(target * 0.26)))
		_run_button.offset_left = -(target + margin_x)
		_run_button.offset_top = -(target * 2.0 + margin_y + gap)
		_run_button.offset_right = -margin_x
		_run_button.offset_bottom = -(target + margin_y + gap)

	var pad: Control = _find_child_named(_hud, "TouchPad")
	if pad != null:
		pad.offset_left = margin_x
		pad.offset_top = -(pad_extent + margin_y)
		pad.offset_right = pad_extent + margin_x
		pad.offset_bottom = margin_y
	var grid: GridContainer = _find_child_named(_hud, "Grid") as GridContainer
	if grid != null:
		grid.add_theme_constant_override("h_separation", int(gap))
		grid.add_theme_constant_override("v_separation", int(gap))
		for child: Node in grid.get_children():
			if child is Button:
				(child as Button).custom_minimum_size = Vector2(target, target)
				(child as Button).add_theme_font_size_override("font_size", int(roundf(target * 0.39)))
			elif child is Control:
				(child as Control).custom_minimum_size = Vector2(target, target)


## Delegates to `PrototypeUI` so the HUD and the overlay's own scaffolding cannot drift apart on
## what "big enough" means. See `prototype_ui.gd` for the reasoning behind the conversion.
func _touch_logical_size() -> float:
	return PrototypeUI.touch_size()


func _flat_material(colour: Color) -> StandardMaterial3D:
	return BuildingKit.flat_material(colour)


# --- helpers ----------------------------------------------------------------

## The store's cleared ground: the building, its paved apron, its yard and the approach the
## learner walks up. The nature scatter must not grow a tree in the middle of it, and everything
## is derived from `STORE` / `STORE_TILES`, so moving the store moves its clearing.
func _store_clearing() -> Rect2:
	var wide: float = STORE_TILES.x * 2.0
	var deep: float = STORE_TILES.y * 2.0
	return Rect2(
		Vector2(STORE.x - wide - 8.0, STORE.z - deep - 4.0),
		Vector2(wide + 16.0, deep * 2.0 + 8.0)
	)


func _node(node_name: String) -> Node3D:
	var existing: Node3D = get_node_or_null(node_name) as Node3D
	if existing != null:
		return existing
	var created: Node3D = Node3D.new()
	created.name = node_name
	add_child(created)
	return created


func _find_child_named(root: Node, node_name: String) -> Node:
	for child: Node in root.get_children():
		if child.name == node_name:
			return child
		var deeper: Node = _find_child_named(child, node_name)
		if deeper != null:
			return deeper
	return null


# --- verification -----------------------------------------------------------

func _run_selfcheck() -> void:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("PROTOTYPE SELFCHECK")
	lines.append("  renderer=%s" % ProjectSettings.get_setting("rendering/renderer/rendering_method", "?"))
	lines.append("  display=%s adapter=%s" % [DisplayServer.get_name(), RenderingServer.get_video_adapter_name()])
	lines.append("  logical_viewport=%s window=%s ui_scale=%.3f" % [
		str(get_viewport().get_visible_rect().size), str(DisplayServer.window_get_size()), UIKit.scale,
	])
	lines.append("  scatter_props=%d meshes=%d (props=%d cottage=%d store=%d markers=%d)" % [
		_child_count_of("Props"), _count_nodes_of_class(self, "MeshInstance3D"),
		_count_nodes_of_class(_node("Props"), "MeshInstance3D"),
		_count_nodes_of_class(_node("Cottage"), "MeshInstance3D"),
		_count_nodes_of_class(_node("Store"), "MeshInstance3D"),
		_count_nodes_of_class(_node("Markers"), "MeshInstance3D"),
	])
	lines.append("  cottage_pieces=%d colliders=%d" % [
		_child_count_of("Cottage"), _count_nodes_of_class(_node("Cottage"), "CollisionShape3D"),
	])
	lines.append("  store_pieces=%d colliders=%d" % [
		_child_count_of("Store"), _count_nodes_of_class(_node("Store"), "CollisionShape3D"),
	])
	lines.append("  markers=%d interact_range=%.1f" % [_markers.size(), INTERACT_RANGE])
	# Every marker, not just Home: naming one anchor while reporting a count of two is how a
	# stub creeps back in. Each row is the anchor the interaction range is measured from.
	for entry: Dictionary in _markers:
		lines.append("    %-16s anchor=%s" % [
			str(entry.get("id", "?")), str(entry.get("anchor", Vector3.ZERO)),
		])
	lines.append("  overlay_layers: hud=1 activity=20")
	if _player == null:
		lines.append("  player: MISSING (script failed to load?)")
	else:
		lines.append("  scale: player model_scale=%.2f, KayKit NPCs unscaled" % PLAYER_SCALE)
		lines.append("  PLAYER %s" % _player.animation_report())
	for npc: PrototypePlayer3D in _npcs:
		lines.append("  NPC    %s" % npc.animation_report())
	print("\n".join(lines))
	get_tree().quit(0)


func _child_count_of(node_name: String) -> int:
	var node: Node = get_node_or_null(node_name)
	return node.get_child_count() if node != null else 0


func _count_nodes_of_class(root: Node, type_name: String) -> int:
	var total: int = 1 if root.is_class(type_name) else 0
	for child: Node in root.get_children():
		total += _count_nodes_of_class(child, type_name)
	return total


## Drives the avatar through the states the review asked about and prints what was actually
## measured, so "movement and animation are synchronised" is a number rather than a claim.
func _run_verify() -> void:
	_scripted = true
	var lines: PackedStringArray = PackedStringArray()
	lines.append("PROTOTYPE VERIFY")
	lines.append("  renderer=%s window=%s" % [
		ProjectSettings.get_setting("rendering/renderer/rendering_method", "?"),
		str(DisplayServer.window_get_size()),
	])
	lines.append("  clip resolution: idle=%s walk=%s run=%s jump=%s" % [
		_player.clip_resolution()["idle"], _player.clip_resolution()["walk"],
		_player.clip_resolution()["run"], _player.clip_resolution()["jump"],
	])

	# A determinstic obstacle in front of the spawn, used only by this pass.
	var probe: StaticBody3D = StaticBody3D.new()
	probe.name = "CollisionProbe"
	var probe_box: BoxShape3D = BoxShape3D.new()
	probe_box.size = Vector3(6.0, 2.0, 0.4)
	var probe_shape: CollisionShape3D = CollisionShape3D.new()
	probe_shape.shape = probe_box
	probe.add_child(probe_shape)
	probe.position = Vector3(0.0, 1.0, -3.0)
	add_child(probe)

	await _settle(0.8)
	lines.append("  1 settle    grounded=%s y=%.3f clip=%s" % [
		str(_player.is_on_floor()), _player.global_position.y, _player.current_clip(),
	])

	# idle
	_player.external_direction = Vector2.ZERO
	await _settle(0.6)
	lines.append("  2 idle      speed=%.3f clip=%s y=%.3f" % [
		_player.planar_speed(), _player.current_clip(), _player.global_position.y,
	])

	# walk: the state the learner spends the most time in. The clip named here is the pack's own
	# walk where it has one, and the synthesized `Walk` where it does not; `cadence=[...]` says
	# which clip is playing, at what playback scale, against what measured authored speed.
	_player.external_direction = Vector2.ZERO
	_player.global_position = Vector3(0.0, 1.0, 18.0)
	_player.velocity = Vector3.ZERO
	await _settle(0.4)
	_player.external_direction = Vector2(0.0, -1.0)
	var run_start: Vector3 = _player.global_position
	await _settle(1.4)
	var run_speed: float = _player.planar_speed()
	var run_clip: String = _player.current_clip()
	var run_distance: float = Vector2(run_start.x, run_start.z).distance_to(
		Vector2(_player.global_position.x, _player.global_position.z)
	)
	lines.append(
		"  3 walk      speed=%.2f m/s clip=%s travelled=%.2f m grounded=%s cadence=[%s]" % [
			run_speed, run_clip, run_distance, str(_player.is_on_floor()),
			_player.cadence_report(),
		]
	)

	# Does the planted foot stand still? This is the same quantity the play-through harness checks
	# frame by frame through real key presses; measured here on a straight line, where turning or
	# key handling cannot account for a mismatch. `fk=` is this file's own forward kinematics
	# cross-checked against the engine's cached bone globals, so the numbers above are read off the
	# pose the renderer actually draws.
	var slide: Dictionary = await _probe_foot_slide(90, 0.04)
	lines.append(
		"  3c planted   clip=%s ground=%.2f m/s skate=%.2f m/s over %d planted frame(s) of a %.2f s cycle fk=%.4f m" % [
			_player.current_clip(),
			float(slide["speed"]), float(slide["skate"]),
			int(slide["frames"]), float(slide["cycle"]),
			_player.forward_kinematics_error(),
		]
	)

	# sprint, driven the way the on-screen RUN toggle drives it, since touch has no SHIFT.
	# Measured from open road: the collision probe is only 1.8 m further on, and at sprint
	# speed the avatar would reach it before the sample window closed.
	_player.external_direction = Vector2.ZERO
	_player.global_position = Vector3(0.0, 1.0, 18.0)
	_player.velocity = Vector3.ZERO
	await _settle(0.4)
	_player.external_sprint = true
	_player.external_direction = Vector2(0.0, -1.0)
	await _settle(0.9)
	lines.append("  3b sprint   speed=%.2f m/s clip=%s (RUN toggle path) cadence=[%s]" % [
		_player.planar_speed(), _player.current_clip(), _player.cadence_report(),
	])
	# The control for the probe above: the same measurement on the clip the walk was derived from.
	# If the pack's own run does not read near zero here, the walk's number says nothing about the
	# walk, and the comparison of the two is the honest reading either way.
	var sprint_slide: Dictionary = await _probe_foot_slide(90, 0.04)
	lines.append(
		"  3d planted   clip=%s ground=%.2f m/s skate=%.2f m/s over %d planted frame(s) of a %.2f s cycle (pack's own run, the reference)" % [
			_player.current_clip(),
			float(sprint_slide["speed"]), float(sprint_slide["skate"]),
			int(sprint_slide["frames"]), float(sprint_slide["cycle"]),
		]
	)
	# The verdict is a comparison, not an absolute limit: neither clip is contact-accurate, and the
	# honest claim about a walk derived from this pack is that it is no worse than the clip it came
	# from. The play-through harness holds both numbers to that comparison.
	lines.append(
		"  3e verdict   walk %.2f m/s against the pack's own run %.2f m/s: %s" % [
			float(slide["skate"]), float(sprint_slide["skate"]),
			"the walk is closer to contact-clean than its source"
			if float(slide["skate"]) <= float(sprint_slide["skate"])
			else "the walk is worse than its source",
		]
	)
	_player.external_sprint = false

	# Back to a known line before the collision test, so the distance covered before stopping
	# is measured from a fixed start rather than from wherever the sprint happened to end.
	_player.external_direction = Vector2.ZERO
	_player.global_position = PLAYER_SPAWN
	_player.velocity = Vector3.ZERO
	await _settle(0.5)

	# keep running into the probe until movement stops, and prove the wall held
	var blocked_start: Vector3 = _player.global_position
	_player.external_direction = Vector2(0.0, -1.0)
	await _settle(1.6)
	var blocked_distance: float = Vector2(blocked_start.x, blocked_start.z).distance_to(
		Vector2(_player.global_position.x, _player.global_position.z)
	)
	lines.append("  4 collision blocked_after=%.2f m z=%.2f (probe front face z=%.2f) still_grounded=%s" % [
		blocked_distance, _player.global_position.z, probe.position.z + probe_box.size.z * 0.5,
		str(_player.is_on_floor()),
	])

	# stop
	_player.external_direction = Vector2.ZERO
	await _settle(0.8)
	lines.append("  5 stop      speed=%.3f clip=%s" % [_player.planar_speed(), _player.current_clip()])

	# jump: hold the flag, then sample until the avatar is back on the floor
	_player.external_direction = Vector2(0.0, -1.0)
	_player.reset_apex()
	var ground_y: float = _player.global_position.y
	var jumps_before: int = _player.jump_count()
	_player.external_jump = true
	var air_clip: String = ""
	var airborne_frames: int = 0
	var elapsed: float = 0.0
	var apex: float = ground_y
	while elapsed < 2.5:
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()
		apex = maxf(apex, _player.global_position.y)
		if _player.is_airborne():
			airborne_frames += 1
			if air_clip == "":
				air_clip = _player.current_clip()
		elif airborne_frames > 0:
			break
	_player.external_jump = false
	lines.append("  6 jump      triggered=%s apex=%.2f m (rise %.2f m) airborne_frames=%d apex_clip=%s landed_y=%.3f grounded=%s" % [
		str(_player.jump_count() > jumps_before), apex, apex - ground_y,
		airborne_frames, air_clip, _player.global_position.y, str(_player.is_on_floor()),
	])

	_player.external_direction = Vector2.ZERO
	await _settle(0.5)
	# hold-jump must not re-trigger while still airborne
	var before_hold: int = _player.jump_count()
	_player.external_jump = true
	await _settle(1.5)
	lines.append("  7 hold      extra_jumps_while_held=%d (0 expected)" % (_player.jump_count() - before_hold))
	_player.external_jump = false

	# The doorway. `Wall_Plaster_Door_Flat` has a real opening -- see DOOR_OPENING_HALF_WIDTH --
	# so the only open question was whether the learner can actually walk through it. Walk
	# straight at the door and prove they end up inside the footprint.
	_player.external_direction = Vector2.ZERO
	_player.global_position = Vector3(COTTAGE.x + DOOR_CELL.x, 1.0, COTTAGE.z + 6.0)
	_player.velocity = Vector3.ZERO
	await _settle(0.5)
	_player.external_direction = Vector2(0.0, -1.0)
	await _settle(2.4)
	_player.external_direction = Vector2.ZERO
	await _settle(0.4)
	var inside: bool = (
		_player.global_position.z < COTTAGE.z + 2.0 - WALL_OUTER
		and absf(_player.global_position.x - (COTTAGE.x + DOOR_CELL.x)) < 1.5
	)
	lines.append("  8 doorway   opening=%.3f m wide x %.3f m tall  ended=(%.2f, %.2f, %.2f) inside=%s" % [
		DOOR_OPENING_HALF_WIDTH * 2.0, DOOR_OPENING_HEIGHT,
		_player.global_position.x, _player.global_position.y, _player.global_position.z,
		str(inside),
	])

	# The store. Two measurements, both about the workflow rather than the art: can the learner
	# walk the store's own doorway, and is the store's activity gated by the same call the 2D flow
	# uses. The store is 4 m wide x 6 m deep with its ridge along Z, so its door is in a different
	# wall from the cottage's and is approached from a different direction -- which is the point.
	var store_wide: float = STORE_TILES.x * 2.0
	var store_deep: float = STORE_TILES.y * 2.0
	# The door is in the WEST wall, so the approach is along +x from the road, not along z.
	_player.global_position = STORE + Vector3(-store_wide * 0.5 - WALL_OUTER - 4.6, 1.0, 0.0)
	_player.velocity = Vector3.ZERO
	await _settle(0.5)
	_player.external_direction = Vector2(1.0, 0.0)
	await _settle(1.5)
	_player.external_direction = Vector2.ZERO
	await _settle(0.4)
	var in_store: bool = (
		_player.global_position.x > STORE.x - store_wide * 0.5
		and absf(_player.global_position.z - STORE.z) < store_deep * 0.5
		and _player.global_position.y < 1.2
	)
	lines.append("  12 store    door in the west wall: ended=(%.2f, %.2f, %.2f) inside=%s" % [
		_player.global_position.x, _player.global_position.y, _player.global_position.z,
		str(in_store),
	])
	# Home is unlocked on every profile and the store is not, so the fresh-save row is the locked
	# one. The gate below is the same `can_start_session()` call the 2D flow makes, so a wrong
	# answer here is a real defect, not a prototype shortcut.
	var fresh_unlocked: Array[String] = GameState.progression().fresh_unlocked_ids()
	lines.append("  13 gating   home_can_start=%s store_can_start=%s (fresh=%d unlocked)" % [
		str(GameState.progression().can_start_session(HOME_LOCATION_ID, fresh_unlocked)),
		str(GameState.progression().can_start_session(STORE_LOCATION_ID, fresh_unlocked)),
		fresh_unlocked.size(),
	])

	# Touch sizing: the logical size the prototype lays out against the physical pixels the
	# learner actually gets, at this window and at the three review sizes.
	var window: Vector2i = DisplayServer.window_get_size()
	var target: float = _touch_logical_size()
	if window.y > 0:
		lines.append("  9 touch     window=%dx%d  target=%.0f logical = %.0f physical px (floor %.0f)" % [
			window.x, window.y, target, target * float(window.y) / 720.0,
			PrototypeUI.MIN_TOUCH_PHYSICAL,
		])
	else:
		# A headless run has no window to convert from, so the per-size rows below are the
		# measurement. Saying "0 physical px" here would be noise, not evidence.
		lines.append("  9 touch     no window (headless run); see the per-size rows below")
	for probe_size: Vector2i in [Vector2i(1280, 720), Vector2i(854, 480), Vector2i(1280, 576)]:
		var scale: float = float(probe_size.y) / 720.0
		var logical: float = PrototypeUI.touch_size_for_window_height(float(probe_size.y))
		lines.append("              %dx%d -> %.0f logical = %.0f physical px" % [
			probe_size.x, probe_size.y, logical, logical * scale,
		])

	# The activity round trip: open the real 2D activity over the world, confirm the router
	# handed navigation back to the overlay rather than replacing the scene, then close and
	# confirm the village is the same node and the learner has not moved.
	_player.global_position = marker_anchor(HOME_LOCATION_ID) + Vector3(0.0, 0.2, 1.4)
	_player.velocity = Vector3.ZERO
	await _settle(0.6)
	var open_position: Vector3 = _player.global_position
	var world_instance: int = get_instance_id()
	_open_active_marker()
	await _settle(0.8)
	var hosted: String = _overlay.hosted_screen()
	var redirected: bool = (
		SceneRouter.has_return_host()
		and SceneRouter.return_host_name() == _overlay.name
		and hosted == "res://scenes/gameplay/ActivitySession.tscn"
	)
	var frozen: bool = not _player.control_enabled and not _player.simulate_physics
	_overlay.close()
	await _settle(0.8)
	lines.append("  10 roundtrip router_redirected=%s avatar_frozen=%s world_is_same_node=%s player_moved=%.3f m" % [
		str(redirected), str(frozen), str(get_instance_id() == world_instance),
		open_position.distance_to(_player.global_position),
	])

	lines.append("  11 notes     Kenney ships no walk clip, so walk falls back to run")
	lines.append("              jump fires on a rising edge only; holding SPACE does not re-trigger")
	lines.append("              the hosted screens are covered by the activity-return test suite")
	print("\n".join(lines))
	probe.queue_free()
	get_tree().quit(0)


func _settle(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


## Walks for `frames` physics frames and measures how far the foot that is on the ground moves
## beyond what the avatar's own motion accounts for.
##
## A foot in stance must be carried by the body -- translating with it, turning with it -- and do
## nothing else, because the clip is supposed to drive it backwards at exactly the speed the body
## carries it forwards. Whatever it does beyond that is a skate: the foot dragged over the ground.
##
## It is measured in six-frame windows rather than frame by frame. This pass runs at 60 Hz while the
## animation's pose updates arrive on the idle frame, so a one-frame difference is dominated by that
## jitter: the pack's own run clip measures zero skate across one frame and half the walking speed
## across the next, from sampling alone. Across a tenth of a second the jitter averages out and what
## is left is the foot's real travel. Read the result against the ground speed printed beside it: ~0
## is a planted foot, and the ground speed itself would be a foot moving along with the body.
func _probe_foot_slide(frames: int, plant: float) -> Dictionary:
	# The window is a fraction of the clip's own cycle rather than a fixed time. A tenth of a second
	# covers most of a run's stance and only a third of a walk's, so a fixed window would measure the
	# two clips by different standards and a slower cadence would look worse for being slower. An
	# eighth of the cycle is a comparable slice of each.
	var cycle: float = _player.cycle_seconds()
	var window: int = clampi(
		int(round(cycle / 8.0 * float(Engine.physics_ticks_per_second))), 3, 12
	)
	var positions: Array = []
	var bodies: Array[Vector3] = []
	var yaws: Array[float] = []
	var speeds: Array[float] = []
	for _frame: int in frames:
		await get_tree().physics_frame
		positions.append(_player.foot_world_positions())
		bodies.append(_player.global_position)
		yaws.append(_player.rotation.y)
		speeds.append(_player.planar_speed())
	var lowest: Array[float] = [INF, INF]
	for sample: int in positions.size():
		var feet: Array[Vector3] = positions[sample]
		for foot: int in 2:
			lowest[foot] = minf(lowest[foot], feet[foot].y)
	var rates: Array[float] = []
	var seconds: float = float(window) / float(Engine.physics_ticks_per_second)
	for sample: int in frames - window:
		for foot: int in 2:
			var first: Vector3 = positions[sample][foot]
			var last: Vector3 = positions[sample + window][foot]
			if first.y > lowest[foot] + plant or last.y > lowest[foot] + plant:
				continue
			var planted: int = 0
			for step: int in window + 1:
				if (positions[sample + step][foot] as Vector3).y <= lowest[foot] + plant:
					planted += 1
			if planted * 2 < window:
				continue
			var turned: float = wrapf(yaws[sample + window] - yaws[sample], -PI, PI)
			var carried: Vector3 = (first - bodies[sample]).rotated(Vector3.UP, turned)
			var residual: Vector3 = last - (bodies[sample + window] + carried)
			rates.append(Vector2(residual.x, residual.z).length() / seconds)
	rates.sort()
	var skate: float = 0.0
	if not rates.is_empty():
		skate = rates[rates.size() / 2]
	var speed: float = 0.0
	for value: float in speeds:
		speed += value
	if not speeds.is_empty():
		speed /= float(speeds.size())
	return {"speed": speed, "skate": skate, "frames": rates.size(), "window": window, "cycle": cycle}


# --- capture ----------------------------------------------------------------

func _run_capture_session() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Village3DPrototype: --capture needs a real window, not --headless.")
		get_tree().quit(1)
		return
	_scripted = true
	# The round trip at the end of this pass plays the real Day 1 activity to the end, which
	# records a real attempt -- the same write the game makes when a learner finishes. A capture
	# tool must not silently change the developer's profile, so the save file is snapshotted
	# here and put back at the end of the pass.
	var save_snapshot: PackedByteArray = _snapshot_save()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SCREENSHOT_DIR))
	# Let the imported meshes and the first animation frames settle before shooting.
	await _settle(1.6)
	# Measured before the first shot, so the numbers below describe the layout the PNGs show.
	_report_touch_layout("HUD")

	await _shoot("01_player_idle")

	_player.external_direction = Vector2(0.0, -1.0)
	await _settle(0.9)
	await _shoot("02_player_run")
	_player.external_direction = Vector2.ZERO

	await _settle(0.6)
	_player.external_jump = true
	await _settle(0.05)
	_player.external_jump = false
	# Shoot near the top of the arc rather than at an arbitrary time.
	var waited: float = 0.0
	while waited < 1.0 and _player.velocity.y > 0.6:
		await get_tree().physics_frame
		waited += get_physics_process_delta_time()
	await _shoot("03_player_jump")
	await _settle(1.0)

	await _shoot_scale_comparison("04_scale_player_vs_npcs")

	await _shoot_cottage("05_cottage")
	await _shoot_static(
		"06_village_overview",
		Vector3(6.0, 16.0, 20.0),
		Vector3(-2.0, 0.0, 0.0),
	)

	# Stage 1 of the environment expansion: the Sari-Sari Store, and the frames that prove the
	# building workflow repeats -- a rectangular building, a different roof, its own doorway, and
	# both locations visible together.
	await _shoot_store("13_store_from_the_road")
	await _shoot_store_door("14_store_doorway")
	await _shoot_village_with_store("15_village_with_store")

	await _shoot_interaction("07_interaction_prompt")
	await _shoot_activity("08_activity_overlay")
	await _shoot_gable("09_gable")
	await _shoot_doorway("10_doorway")
	await _shoot_activity_round_trip("11_rewards_overlay", "12_back_in_the_village")

	_restore_save(save_snapshot)
	await _settle(0.4)
	get_tree().quit(0)


## Prints what each prototype control actually measured at, in logical and physical pixels.
##
## This is the only way "the touch targets are big enough" can be checked without a device in
## hand: `custom_minimum_size` is a request, and the theme's own padding or a container's
## stretching can hand back a different rect. It also reports anything that lands outside the
## viewport, inside the outer 5%, or within 16 px of a neighbour -- the failures a screenshot
## shows only if you happen to look at the right corner.
func _report_touch_layout(tag: String) -> void:
	var window: Vector2i = DisplayServer.window_get_size()
	var scale: float = float(window.y) / 720.0 if window.y > 0 else 1.0
	var canvas: Vector2 = get_viewport().get_visible_rect().size
	print("TOUCH LAYOUT [%s] window=%dx%d canvas=%.0fx%.0f physical_scale=%.3f" % [
		tag, window.x, window.y, canvas.x, canvas.y, scale,
	])

	var measured: Dictionary = {}
	if _open_button != null:
		measured["ENTER"] = _open_button
	if _run_button != null:
		measured["RUN"] = _run_button
	var pad: Control = _find_child_named(_hud, "TouchPad")
	if pad != null:
		var index: int = 0
		for node: Node in ModelLibrary.collect_nodes_of_class(pad, "Button"):
			index += 1
			measured["pad%d" % index] = node as Control
	# The prototype close strip only exists while a screen is hosted.
	var chrome: Node = null if _overlay == null else _overlay.get_node_or_null("PrototypeChrome")
	if chrome != null and (chrome as CanvasItem).visible:
		var close_button: Button = _button_labelled(chrome, "CLOSE")
		if close_button != null:
			measured["CLOSE"] = close_button

	var undersized: int = 0
	var outside: int = 0
	var unsafe: int = 0
	var safe_x: float = canvas.x * PrototypeUI.SAFE_FRACTION
	var safe_y: float = canvas.y * PrototypeUI.SAFE_FRACTION
	for key: String in measured:
		var control: Control = measured[key] as Control
		if control == null:
			continue
		var rect: Rect2 = control.get_global_rect()
		var physical: Vector2 = rect.size * scale
		var notes: String = ""
		if physical.x < PrototypeUI.MIN_TOUCH_PHYSICAL or physical.y < PrototypeUI.MIN_TOUCH_PHYSICAL:
			notes += "  UNDER FLOOR"
			undersized += 1
		if rect.position.x < 0.0 or rect.position.y < 0.0 \
				or rect.end.x > canvas.x + 0.5 or rect.end.y > canvas.y + 0.5:
			notes += "  OUTSIDE VIEWPORT"
			outside += 1
		# A physical pixel is not the same size on every window, so the 5% band is converted too.
		# One logical pixel of slack absorbs the rounding the inset itself introduces.
		if rect.position.x < safe_x - 1.0 or rect.position.y < safe_y - 1.0 \
				or rect.end.x > canvas.x - safe_x + 1.0 or rect.end.y > canvas.y - safe_y + 1.0:
			notes += "  IN THE OUTER 5%%"
			unsafe += 1
		print("  %-6s %.0f x %.0f logical = %.0f x %.0f physical px  at (%.0f, %.0f)%s" % [
			key, rect.size.x, rect.size.y, physical.x, physical.y,
			rect.position.x, rect.position.y, notes,
		])

	# AGENTS.md asks for 16 px of clearance between adjacent targets. The pad's own cells are the
	# only pair close enough for that to be worth checking, and they are laid out by the same gap
	# value, so this measures the result rather than restating the request.
	var keys: Array = measured.keys()
	var tight: int = 0
	var overlapping: int = 0
	for i: int in keys.size():
		for j: int in range(i + 1, keys.size()):
			var a: Control = measured[keys[i]] as Control
			var b: Control = measured[keys[j]] as Control
			if a == null or b == null:
				continue
			var gap: float = _rect_gap(a.get_global_rect(), b.get_global_rect())
			if gap < 0.0:
				overlapping += 1
			elif gap < PrototypeUI.MIN_CLEARANCE:
				tight += 1
	print("  %d control(s) below %.0f physical px, %d outside the viewport, %d in the outer 5%%, %d overlapping, %d pair(s) closer than 16 px" % [
		undersized, PrototypeUI.MIN_TOUCH_PHYSICAL, outside, unsafe, overlapping, tight,
	])


## Distance between two rects: negative when they overlap on both axes, otherwise the smallest
## gap along either axis.
func _rect_gap(a: Rect2, b: Rect2) -> float:
	var dx: float = maxf(a.position.x - b.end.x, b.position.x - a.end.x)
	var dy: float = maxf(a.position.y - b.end.y, b.position.y - a.end.y)
	return maxf(dx, dy)


## First Button under `root` whose label matches. Scaffolding builds its buttons in code, so they
## have no names to look up.
func _button_labelled(root: Node, label: String) -> Button:
	for node: Node in ModelLibrary.collect_nodes_of_class(root, "Button"):
		var button: Button = node as Button
		if button.text.strip_edges() == label:
			return button
	return null


## Snapshots the player-data file so the capture pass can complete a real activity without
## leaving the developer's profile changed. Returns an empty array when there was no file.
func _snapshot_save() -> PackedByteArray:
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return PackedByteArray()
	return file.get_buffer(file.get_length())


func _restore_save(snapshot: PackedByteArray) -> void:
	if snapshot.is_empty():
		# There was no save before the pass, so leaving one behind would itself be a new side
		# effect. Remove it instead of writing an empty one.
		if FileAccess.file_exists(SAVE_PATH):
			var error: Error = DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
			print("capture: removed the save file the pass created (%d)" % error)
		return
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Village3DPrototype: could not restore '%s'." % SAVE_PATH)
		return
	file.store_buffer(snapshot)
	print("capture: restored the save file (%d bytes)" % snapshot.size())


func _shoot(file_name: String) -> void:
	if _camera_rig != null:
		_camera_rig.follow_paused = false
		_camera_rig.snap_to_target()
	await _write_frame(file_name)


func _shoot_static(file_name: String, position: Vector3, look_at_target: Vector3) -> void:
	if _camera_rig != null:
		_camera_rig.follow_paused = true
		_camera_rig.global_position = position
		_camera_rig.look_at(look_at_target, Vector3.UP)
	await _write_frame(file_name)


## Parks the avatar beside the two NPCs at the same depth, so the scale decision is visible
## in one frame instead of inferred from two screenshots. Restores the spawn afterwards.
func _shoot_scale_comparison(file_name: String) -> void:
	var saved: Vector3 = _player.global_position
	_player.global_position = Vector3(NPC_LINE_START_X - NPC_SPACING, 1.0, NPC_LINE_Z)
	_player.external_direction = Vector2.ZERO
	await _settle(0.9)
	await _shoot_static(
		file_name,
		Vector3(NPC_LINE_START_X + NPC_SPACING * 0.5, 2.2, NPC_LINE_Z + 6.2),
		Vector3(NPC_LINE_START_X + NPC_SPACING * 0.5, 1.15, NPC_LINE_Z),
	)
	_player.global_position = saved
	await _settle(0.4)


func _shoot_cottage(file_name: String) -> void:
	await _shoot_static(
		file_name,
		COTTAGE + Vector3(1.0, 4.4, 13.0),
		COTTAGE + Vector3(0.0, 2.6, 0.0),
	)


## Walks the avatar onto the marker so the on-screen prompt and the world ring are both
## visible in the same frame.
func _shoot_interaction(file_name: String) -> void:
	var saved: Vector3 = _player.global_position
	_player.global_position = marker_anchor(HOME_LOCATION_ID) + Vector3(0.0, 0.2, 1.4)
	await _settle(0.9)
	if _camera_rig != null:
		_camera_rig.follow_paused = true
		_camera_rig.global_position = marker_anchor(HOME_LOCATION_ID) + Vector3(3.6, 3.0, 4.6)
		_camera_rig.look_at(marker_anchor(HOME_LOCATION_ID) + Vector3(0.0, 1.3, 0.0), Vector3.UP)
	await _write_frame(file_name)
	_player.global_position = saved
	await _settle(0.3)


## Opens the real 2D activity as an overlay and shoots it with the prototype chrome hidden,
## so the capture shows the shipping activity rather than the prototype's scaffolding.
## The store, from the road the learner walks up. Framed so the shopfront sign, the produce
## counter and the interaction signpost are all in one frame, because that is the frame a reviewer
## judges "does this read as a sari-sari store?".
func _shoot_store(file_name: String) -> void:
	# The lens goes east of the NPC line on purpose. The Mage and Ranger stand at x = 3.4 and
	# 6.2, and for any camera west of ~6.6 they sit between the lens and the shopfront -- the
	# first version of this frame had the Mage's 3 m-tall billboard label lying across the bottom
	# of it. From here both NPCs are behind the camera and the shopfront is unobstructed.
	await _shoot_static(
		file_name,
		STORE + Vector3(-7.5, 3.2, 4.0),
		STORE + Vector3(-2.6, 2.2, 0.0),
	)


## The store's own doorway, the same test as the cottage's: the learner walks in, and the only
## camera angle that proves it is the one looking straight down the doorway.
func _shoot_store_door(file_name: String) -> void:
	if _player == null:
		return
	_player.external_direction = Vector2.ZERO
	var store_wide: float = STORE_TILES.x * 2.0
	# The door is in the west wall, so the approach is along +x from the road.
	_player.global_position = STORE + Vector3(-store_wide * 0.5 - WALL_OUTER - 4.6, 1.0, 0.0)
	_player.velocity = Vector3.ZERO
	await _settle(0.7)
	if _camera_rig != null:
		_camera_rig.follow_paused = true
		# Stand off along the apron and look down the doorway, so the produce counter -- which
		# sits beside the door -- reads as part of the shop rather than filling the foreground.
		_camera_rig.global_position = STORE + Vector3(-store_wide * 0.5 - 5.2, 2.2, -1.8)
		_camera_rig.look_at(STORE + Vector3(-1.2, 1.2, 0.2), Vector3.UP)
	_player.external_direction = Vector2(1.0, 0.0)
	await _settle(1.5)
	_player.external_direction = Vector2.ZERO
	await _settle(0.4)
	await _write_frame(file_name)
	if _camera_rig != null:
		_camera_rig.follow_paused = false
	print("capture: store doorway, learner ended at %s (store footprint %.0f x %.0f m)" % [
		str(_player.global_position), STORE_TILES.x * 2.0, STORE_TILES.y * 2.0,
	])


## The whole village from the north end of the road, so both locations can be seen in one frame
## and compared. This is the shot that answers "does the addition hold up as a village, not as a
## second prototype bolted onto the side?"
func _shoot_village_with_store(file_name: String) -> void:
	await _shoot_static(
		file_name,
		Vector3(STORE.x + 2.0, 9.0, STORE.z - 26.0),
		Vector3(STORE.x - 2.0, 1.6, STORE.z - 6.0),
	)


func _shoot_activity(file_name: String) -> void:
	if _overlay == null:
		return
	_player.global_position = marker_anchor(HOME_LOCATION_ID) + Vector3(0.0, 0.2, 1.4)
	await _settle(0.4)
	_open_active_marker()
	await _settle(1.6)
	_overlay.set_chrome_visible(false)
	await _write_frame(file_name)
	# Second frame with the close strip visible, to document the escape hatch. The strip is
	# measured here too, because it only exists while a screen is hosted.
	_overlay.set_chrome_visible(true)
	_report_touch_layout("ACTIVITY OVERLAY + CHROME")
	await _write_frame("%s_with_chrome" % file_name)
	_overlay.close()
	await _settle(0.4)


## The gable end, framed on the triangle that used to be open. `05_cottage` shows the same wall
## from the road, but at that distance a 0.15 m seam is invisible, so this is the close-up.
func _shoot_gable(file_name: String) -> void:
	await _shoot_static(
		file_name,
		COTTAGE + Vector3(2.4, 4.6, 11.0),
		COTTAGE + Vector3(0.0, 4.3, 2.0),
	)


## Walks the learner in through the door and shoots the opening from directly outside it, which
## is the only angle that shows a collider with a doorway cut out of it actually working.
func _shoot_doorway(file_name: String) -> void:
	if _player == null:
		return
	_player.external_direction = Vector2.ZERO
	_player.global_position = Vector3(COTTAGE.x + DOOR_CELL.x, 1.0, COTTAGE.z + 5.0)
	_player.velocity = Vector3.ZERO
	await _settle(0.6)
	_player.external_direction = Vector2(0.0, -1.0)
	await _settle(2.4)
	_player.external_direction = Vector2.ZERO
	await _settle(0.5)
	await _shoot_static(
		file_name,
		COTTAGE + Vector3(DOOR_CELL.x, 1.9, 4.4),
		Vector3(COTTAGE.x + DOOR_CELL.x, 1.1, COTTAGE.z - 1.4),
	)
	print("capture: doorway, learner ended inside at %s" % str(_player.global_position))


## The whole round trip in one pass: open the real activity from the world, play all five Day 1
## questions through the hosted `ActivitySession`, shoot the real rewards screen the engine
## navigates to, then take that screen's own way back and shoot the village.
##
## The return frame deliberately does not reposition the avatar. It is only evidence if the
## learner is standing where the activity left them, which is the thing being checked.
func _shoot_activity_round_trip(rewards_name: String, return_name: String) -> void:
	if _overlay == null:
		return
	_player.global_position = marker_anchor(HOME_LOCATION_ID) + Vector3(0.0, 0.2, 1.4)
	_player.velocity = Vector3.ZERO
	await _settle(0.5)
	var open_position: Vector3 = _player.global_position
	var world_instance: int = get_instance_id()
	_open_active_marker()
	await _settle(1.0)
	var answered: int = await _complete_home_activity()
	# The swap to the rewards screen lands one frame after the activity asks for it.
	await _settle(0.9)
	_overlay.set_chrome_visible(false)
	await _write_frame(rewards_name)
	print("capture: rewards screen after %d answered questions, hosted=%s, overlay_open=%s" % [
		answered, _overlay.hosted_screen().get_file(), str(_overlay.is_open()),
	])

	var back: Button = _find_button_by_text(_overlay, "BACK TO MAP")
	if back == null:
		push_error("capture: the rewards screen offered no BACK TO MAP button.")
		_overlay.close()
		await _settle(0.6)
		return
	back.pressed.emit()
	await _settle(1.2)
	if _camera_rig != null:
		_camera_rig.follow_paused = true
		_camera_rig.global_position = marker_anchor(HOME_LOCATION_ID) + Vector3(3.6, 3.0, 4.6)
		_camera_rig.look_at(marker_anchor(HOME_LOCATION_ID) + Vector3(0.0, 1.3, 0.0), Vector3.UP)
	await _write_frame(return_name)
	print("capture: back in the village  overlay_open=%s  router_host='%s'  same_world=%s  player_moved=%.3f m  at=%s" % [
		str(_overlay.is_open()), SceneRouter.return_host_name(),
		str(get_instance_id() == world_instance), open_position.distance_to(_player.global_position),
		str(_player.global_position),
	])


## Answers all five Day 1 questions the way a learner does -- tap the word, press CHECK, press
## NEXT -- so the capture can photograph the real rewards screen rather than a mock-up of one.
## Returns how many questions were answered before the activity navigated away.
func _complete_home_activity() -> int:
	var screen: Control = _hosted_activity_screen()
	if screen == null:
		push_error("capture: no hosted activity screen to play.")
		return 0
	var session: ChallengeSession = ChallengeSession.load_session(
		"res://data/challenges/session_1_home.json"
	)
	if not session.is_valid():
		push_error("capture: the Day 1 session file did not validate.")
		return 0
	var answered: int = 0
	for item: Dictionary in session.items:
		var card: Button = _find_answer_card(screen, str(item.get("correct_answer", "")))
		if card == null:
			break
		card.pressed.emit()
		await get_tree().process_frame
		var check_button: Button = _find_button_by_text(screen, "CHECK")
		if check_button == null:
			break
		check_button.pressed.emit()
		await get_tree().process_frame
		var next_button: Button = _find_button_by_text(screen, "NEXT")
		if next_button == null:
			break
		next_button.pressed.emit()
		await get_tree().process_frame
		answered += 1
	return answered


## The `ActivitySession` the overlay is hosting, or null when it is not hosting one.
func _hosted_activity_screen() -> Control:
	if _overlay == null:
		return null
	for child: Node in _overlay.get_children():
		var screen: Control = child as Control
		if screen != null and screen.scene_file_path == PrototypeActivityOverlay.ACTIVITY_SCENE and screen.visible:
			return screen
	return null


## Scoped to the answer row rather than matched by button size: the footer controls are
## legitimately large too, and matching by size sweeps HINT and CHECK into the results.
func _find_answer_card(root: Node, answer: String) -> Button:
	for node: Node in ModelLibrary.collect_nodes_of_class(root, "HBoxContainer"):
		var row: HBoxContainer = node as HBoxContainer
		if row.name != "AnswerRow":
			continue
		for child: Node in row.get_children():
			var card: Button = child as Button
			if card != null and card.text.strip_edges() == answer:
				return card
	return null


func _find_button_by_text(root: Node, label: String) -> Button:
	for node: Node in ModelLibrary.collect_nodes_of_class(root, "Button"):
		var button: Button = node as Button
		if button.visible and button.text.strip_edges() == label:
			return button
	return null


func _write_frame(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		push_error("Village3DPrototype: no framebuffer image for '%s'." % file_name)
		return
	# Name the file after the pixels actually written. Under canvas_items stretching the
	# logical canvas stays 720 tall, so the logical size would mislabel an 854x480 capture.
	var path: String = "%s/%s_%dx%d.png" % [
		SCREENSHOT_DIR, file_name, image.get_width(), image.get_height(),
	]
	var error: Error = image.save_png(path)
	if error != OK:
		push_error("Village3DPrototype: saving '%s' failed (%d)." % [path, error])
	else:
		print("captured %s (%dx%d)" % [path, image.get_width(), image.get_height()])
