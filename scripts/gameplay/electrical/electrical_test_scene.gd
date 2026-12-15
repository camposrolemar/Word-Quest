class_name ElectricalTestScene
extends Node3D
## Isolated QA stage for the roadside electrical system.
##
## Deliberately NOT the village: a flat grass plate, one straight road and the real
## production network built by the real `ElectricalLineManager`, so pole proportions,
## crossarm height, insulator spacing, sag, cable thickness and the service drops can be
## judged without a village, a learner or a HUD in the way. The service drops end on
## neutral grey anchor posts (stand-ins for the real walls the village anchors them to),
## so a drop that misses its anchor is visible here without a building to blame.

const GROUND_SIZE: Vector3 = Vector3(70.0, 0.2, 240.0)
const GROUND_CENTRE_Z: float = -84.0
const ROAD_SIZE: Vector3 = Vector3(7.0, 0.06, 240.0)
const SHOULDER_WIDTH: float = 0.20
const ANCHOR_POST_RADIUS: float = 0.10
const ANCHOR_CAP_SIZE: Vector3 = Vector3(0.42, 0.42, 0.42)

var line: ElectricalLineManager = null


func _ready() -> void:
	_build_ground()
	_build_line()
	_build_service_anchors()
	_frame_camera()


func _build_ground() -> void:
	var grass: MeshInstance3D = MeshInstance3D.new()
	grass.name = "TestGrass"
	var grass_mesh: BoxMesh = BoxMesh.new()
	grass_mesh.size = GROUND_SIZE
	grass.mesh = grass_mesh
	grass.material_override = WorldBuildingKit.flat_material(Color(0.37, 0.57, 0.26))
	grass.position = Vector3(0.0, -GROUND_SIZE.y * 0.5, GROUND_CENTRE_Z)
	add_child(grass)

	var asphalt: MeshInstance3D = MeshInstance3D.new()
	asphalt.name = "TestRoad"
	var asphalt_mesh: BoxMesh = BoxMesh.new()
	asphalt_mesh.size = ROAD_SIZE
	asphalt.mesh = asphalt_mesh
	asphalt.material_override = WorldBuildingKit.flat_material(Color(0.300, 0.280, 0.250))
	asphalt.position = Vector3(0.0, 0.0, GROUND_CENTRE_Z)
	add_child(asphalt)

	# The pale concrete edge strips, at the same width the village uses.
	for side: float in [-1.0, 1.0]:
		var shoulder: MeshInstance3D = MeshInstance3D.new()
		shoulder.name = "TestShoulder%s" % ("East" if side > 0.0 else "West")
		var shoulder_mesh: BoxMesh = BoxMesh.new()
		shoulder_mesh.size = Vector3(SHOULDER_WIDTH, 0.062, ROAD_SIZE.z)
		shoulder.mesh = shoulder_mesh
		shoulder.material_override = WorldBuildingKit.flat_material(
			Color(0.563, 0.543, 0.470))
		shoulder.position = Vector3(
			side * (ROAD_SIZE.x * 0.5 + SHOULDER_WIDTH * 0.5), 0.001, GROUND_CENTRE_Z)
		add_child(shoulder)


func _build_line() -> void:
	line = ElectricalLineManager.new()
	line.name = "ElectricalLine"
	add_child(line)
	line.build(
		ElectricalLineManager.village_road_section(),
		ElectricalLineManager.village_service_drops()
	)


## A neutral post at every service anchor, so each drop visibly terminates on something
## instead of hanging in the air. These are QA stand-ins, not buildings.
func _build_service_anchors() -> void:
	var root: Node3D = Node3D.new()
	root.name = "ServiceAnchorPosts"
	add_child(root)
	var post_material: StandardMaterial3D = WorldBuildingKit.flat_material(
		Color(0.62, 0.60, 0.55))
	var cap_material: StandardMaterial3D = WorldBuildingKit.flat_material(
		Color(0.42, 0.40, 0.37))
	for drop: Dictionary in ElectricalLineManager.village_service_drops():
		for anchor: Vector3 in drop["anchors"] as PackedVector3Array:
			var post: MeshInstance3D = MeshInstance3D.new()
			post.name = "AnchorPost_%s" % str(drop["label"])
			var post_mesh: CylinderMesh = CylinderMesh.new()
			post_mesh.top_radius = ANCHOR_POST_RADIUS
			post_mesh.bottom_radius = ANCHOR_POST_RADIUS
			post_mesh.height = anchor.y
			post_mesh.radial_segments = 6
			post_mesh.rings = 1
			post.mesh = post_mesh
			post.material_override = post_material
			post.position = Vector3(anchor.x, anchor.y * 0.5, anchor.z)
			root.add_child(post)
			var cap: MeshInstance3D = MeshInstance3D.new()
			cap.name = "AnchorCap_%s" % str(drop["label"])
			var cap_mesh: BoxMesh = BoxMesh.new()
			cap_mesh.size = ANCHOR_CAP_SIZE
			cap.mesh = cap_mesh
			cap.material_override = cap_material
			cap.position = anchor
			root.add_child(cap)


## A road-level view from the south end, looking north along the line: the same eye
## height and framing the learner's follow camera produces in the village.
func _frame_camera() -> void:
	var camera: Camera3D = Camera3D.new()
	camera.name = "QACamera"
	camera.fov = 62.0
	add_child(camera)
	camera.look_at_from_position(
		Vector3(1.2, 2.0, 9.0), Vector3(4.8, 5.2, -30.0))
	camera.make_current()
