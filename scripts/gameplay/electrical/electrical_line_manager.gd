class_name ElectricalLineManager
extends Node3D
## Builds the village's roadside distribution line as a single merged mesh.
##
## Poles and cables are generated once, at construction, and folded into one
## vertex-colour ArrayMesh with one material: the whole network is one draw call,
## adds no collision bodies, no lights and no per-frame work. The node tree this
## manager owns is deliberately tiny (one MeshInstance3D) because the village is
## already a large scene on a low-end phone.
##
## Deterministic by design: the same pole specs always produce the same mesh, so a
## screenshot, a test and a learner's device all see the same line.

const MESH_NAME: String = "ElectricalMesh"

const WIRE_COLOUR: Color = Color(0.155, 0.155, 0.160)
## Sag of a primary conductor over one reference span, and of the lighter secondary pair.
const PRIMARY_SAG: float = 0.55
const SECONDARY_SAG: float = 0.42
## Sag scales with the square of the span, like a real loaded conductor. The constants
## above are the values measured on an 18 m span, so every 18 m span keeps the sag the
## first section shipped with and longer spans hang proportionally deeper.
const SAG_REFERENCE_SPAN: float = 18.0
const PRIMARY_RADIUS: float = 0.026
const SECONDARY_RADIUS: float = 0.019
## Service drops are the thinnest conductor in the village: a household connection, not a
## distribution circuit.
const SERVICE_RADIUS: float = 0.013
const SERVICE_COLOUR: Color = Color(0.180, 0.180, 0.185)
## Wall fitting the drop terminates in, centred on each anchor.
const SERVICE_HEAD_SIZE: Vector3 = Vector3(0.16, 0.22, 0.16)

## The east verge of the street, from the Home compound to the far end of the School
## frontage. The east verge is the roadside stretch that stays clear of buildings,
## fences, signposts, landscaping and the fallen-tree roadblock for the whole run.
##
## Spacing is a nominal 18 m with three deliberate exceptions, all measured against the
## built scene (see docs/ELECTRICAL_INFRASTRUCTURE.md):
##   * z = -87 and z = -111 skip over the Gymnasium: its arched roof reaches x = 4.4,
##     so a 9 m shaft at x = 5.2 would grow through the roof; the 24 m span crosses
##     above the ridge instead.
##   * z = -122 sits 4.7 m south of the School's front building so the School service
##     drop can pass under its roof eave.
## x = 5.2 m puts each shaft 1.52 m outside the asphalt and 0.93 m outside the pale
## shoulder, on grass the learner can already walk on.
const ROAD_POLE_X: float = 5.2
const ROAD_POLE_Z: Array[float] = [
	-8.0, -26.0, -44.0, -62.0, -78.0, -87.0,
	-111.0, -122.0, -140.0, -158.0, -176.0, -186.0,
]
## Pole-mounted transformers. The first serves the Home/Church/Store half of the street,
## the second the Gymnasium/School half: the line is now ~180 m long and the School is a
## large load at the far end, so one can at the south end would leave it at the end of a
## long low-voltage run. Two cans on twelve poles is still one transformer per ~90 m.
const TRANSFORMER_POLE_INDICES: Array[int] = [1, 9]

var _stats: Dictionary = {}
var _attachments: Array[Dictionary] = []
var _drops: Array[Dictionary] = []


## The production mainline, in build order (south to north).
static func village_road_section() -> Array[Dictionary]:
	var specs: Array[Dictionary] = []
	for index: int in ROAD_POLE_Z.size():
		specs.append({
			"position": Vector3(ROAD_POLE_X, 0.0, ROAD_POLE_Z[index]),
			"yaw": 0.0,
			"transformer": index in TRANSFORMER_POLE_INDICES,
		})
	return specs


## The production service connections, each a two-wire drop from one pole's secondary
## pair to two anchors on a building. Every anchor was measured against the built scene:
## it sits on a real wall/eave under the roof overhang, and the whole sampled span stays
## clear of roofs, fences and the road surface (verified by the placement probe and the
## close-up QA captures).
##
## `pole` indexes `ROAD_POLE_Z`.
static func village_service_drops() -> Array[Dictionary]:
	return [
		# HOME: north (rear) wall of the FilipinoHouse at (9, 4); the wall spans x 5..13
		# at z = 1, the roof eave overhangs to z = 0.3 at y = 3.05.
		{
			"pole": 0,
			"label": "Home",
			"anchors": PackedVector3Array([
				Vector3(8.85, 2.55, 1.00), Vector3(8.85, 2.25, 1.00),
			]),
		},
		# CHURCH: east nave wall at x = -7, under the 5.12 m eave (overhang to x = -6.5).
		# This drop crosses the street, which is how the west-side stops are served.
		{
			"pole": 1,
			"label": "Church",
			"anchors": PackedVector3Array([
				Vector3(-7.00, 4.45, -34.00), Vector3(-7.00, 4.15, -34.00),
			]),
		},
		# SARI-SARI STORE: west (road-facing) wall at x = 10.686, on the south side of the
		# tin serving awning (awning x 8.41..10.59, z -55.86..-54.94), under the 2.61 m eave.
		{
			"pole": 3,
			"label": "Sari-Sari Store",
			"anchors": PackedVector3Array([
				Vector3(10.686, 2.05, -56.50), Vector3(10.686, 1.75, -56.50),
			]),
		},
		# GYMNASIUM: an open covered court has no wall, so the drop lands on the south eave
		# fascia (y = 4.70, z = -91.4), the roof's own attachment surface.
		{
			"pole": 5,
			"label": "Gymnasium",
			"anchors": PackedVector3Array([
				Vector3(5.15, 4.70, -91.40), Vector3(5.45, 4.70, -91.40),
			]),
		},
		# SCHOOL: south end wall of building D at z = -127.25 (wall spans x 6.4..14.6),
		# under the 3.55 m eave that overhangs to z = -126.7.
		{
			"pole": 7,
			"label": "School",
			"anchors": PackedVector3Array([
				Vector3(12.50, 2.95, -127.25), Vector3(12.50, 2.65, -127.25),
			]),
		},
	]


## Builds the line from `specs` (each: position, yaw, transformer) and, optionally, the
## service drops in `drops` (each: pole index, label, two anchors). Replaces whatever this
## manager built before and returns the stats dictionary.
func build(specs: Array[Dictionary], drops: Array[Dictionary] = []) -> Dictionary:
	for child: Node in get_children():
		child.free()
	_attachments.clear()
	_drops.clear()
	_stats = {}
	if specs.is_empty():
		push_warning("ElectricalLineManager: no pole specs; nothing was built.")
		return _stats

	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_material(_line_material())
	var base: int = 0
	for spec: Dictionary in specs:
		var position: Vector3 = spec.get("position", Vector3.ZERO) as Vector3
		var yaw: float = spec.get("yaw", 0.0) as float
		var transformer: bool = spec.get("transformer", false) as bool
		var pole: Dictionary = UtilityPole.append(tool, base, position, yaw, transformer)
		base = int(pole["base"])
		_attachments.append(pole["attachments"] as Dictionary)

	var cables: int = 0
	for index: int in range(1, _attachments.size()):
		base = _append_mains(tool, base, index - 1, index)
		# Three primary + two secondary conductors per span.
		cables += 5

	for drop: Dictionary in drops:
		var pole_index: int = int(drop.get("pole", -1))
		if pole_index < 0 or pole_index >= _attachments.size():
			push_error("ElectricalLineManager: service drop '%s' names pole %d of %d." % [
				str(drop.get("label", "?")), pole_index, _attachments.size()])
			continue
		var anchors: PackedVector3Array = drop.get("anchors", PackedVector3Array())
		var seats: PackedVector3Array = _attachments[pole_index]["secondary"]
		if anchors.size() != seats.size():
			push_error("ElectricalLineManager: service drop '%s' needs %d anchors, got %d." % [
				str(drop.get("label", "?")), seats.size(), anchors.size()])
			continue
		for cable: int in seats.size():
			base = UtilityWire.append_span(
				tool, base, seats[cable], anchors[cable],
				UtilityWire.sag_for_span(seats[cable].distance_to(anchors[cable]), SECONDARY_SAG),
				SERVICE_RADIUS, SERVICE_COLOUR
			)
			cables += 1
		# A small service head on the wall, so the drop ends in a fitting instead of a
		# bare wire tip lying on the plaster.
		for anchor: Vector3 in anchors:
			base = ElectricalGeometry.box(
				tool, base, Transform3D(Basis.IDENTITY, anchor), Vector3.ZERO,
				SERVICE_HEAD_SIZE, UtilityPole.METAL
			)
		_drops.append({
			"label": str(drop.get("label", "")),
			"pole": pole_index,
			"from": seats,
			"to": anchors,
		})

	var mesh: ArrayMesh = tool.commit()
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = MESH_NAME
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

	_stats = {
		"poles": specs.size(),
		"pole_spans": maxi(_attachments.size() - 1, 0),
		"cables": cables,
		"service_drops": _drops.size(),
		"nodes": get_child_count(),
		"surfaces": mesh.get_surface_count(),
		"vertices": mesh.surface_get_array_len(0),
		"triangles": mesh.surface_get_array_index_len(0) / 3,
	}
	return _stats


## One pole-to-pole span: three primary and two secondary conductors, each sagging by the
## amount its own span length calls for.
func _append_mains(tool: SurfaceTool, base: int, upstream: int, downstream: int) -> int:
	var up: Dictionary = _attachments[upstream]
	var down: Dictionary = _attachments[downstream]
	var primary_up: PackedVector3Array = up["primary"]
	var primary_down: PackedVector3Array = down["primary"]
	for cable: int in primary_up.size():
		base = UtilityWire.append_span(
			tool, base, primary_up[cable], primary_down[cable],
			UtilityWire.sag_for_span(primary_up[cable].distance_to(primary_down[cable]), PRIMARY_SAG),
			PRIMARY_RADIUS, WIRE_COLOUR
		)
	var secondary_up: PackedVector3Array = up["secondary"]
	var secondary_down: PackedVector3Array = down["secondary"]
	for cable: int in secondary_up.size():
		base = UtilityWire.append_span(
			tool, base, secondary_up[cable], secondary_down[cable],
			UtilityWire.sag_for_span(
				secondary_up[cable].distance_to(secondary_down[cable]), SECONDARY_SAG),
			SECONDARY_RADIUS, WIRE_COLOUR
		)
	return base



## Attachment points per pole, in build order. Read by the tests that prove a span's
## two ends are exactly the conductors' insulator seats.
func attachment_points() -> Array[Dictionary]:
	return _attachments


## Service drops as built, in spec order: label, pole index, the two pole seats and the
## two building anchors. Read by the tests that prove each drop ends on its anchor.
func service_drops() -> Array[Dictionary]:
	return _drops


func stats() -> Dictionary:
	return _stats


## One shared material for every electrical line in the session: vertex colours are
## the whole palette, so pole concrete, timber, ceramic and cable all shade from one
## opaque, textureless, GL-Compatibility-safe material.
static var _shared_material: StandardMaterial3D = null
static func _line_material() -> StandardMaterial3D:
	if _shared_material != null:
		return _shared_material
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.9
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	material.resource_name = "ElectricalLineMaterial"
	_shared_material = material
	return material
