class_name UtilityPole
extends RefCounted
## One provincial distribution pole, built as vertex-colour geometry.
##
## Proportions follow the concrete poles that line barangay roads: a 9 m tapered
## shaft on a short footing collar, one timber crossarm carrying three ceramic
## insulators, a lower bracket for the secondary (household) pair, and an optional
## pole-mounted transformer.
##
## Nothing here is a scene node. `append()` folds the pole into the caller's
## SurfaceTool so a whole line can reach the renderer as one mesh; see
## `ElectricalLineManager`. `attachments()` is the contract with `UtilityWire`: a
## span starts and ends exactly on these points, so its ends stay seated in the
## insulator heads instead of floating beside them.

const HEIGHT: float = 9.0
const SHAFT_SIDES: int = 8
const SHAFT_BOTTOM_RADIUS: float = 0.205
const SHAFT_MID_RADIUS: float = 0.158
const SHAFT_TOP_RADIUS: float = 0.112
const SHAFT_MID_Y: float = 5.4
const COLLAR_RADIUS: float = 0.255
const COLLAR_TOP_Y: float = 0.30
## The collar is sunk 2 cm into the meadow so no seam shows at its foot.
const COLLAR_BOTTOM_Y: float = -0.02

const CROSSARM_Y: float = 8.0
const CROSSARM_LENGTH: float = 2.30
const CROSSARM_HEIGHT: float = 0.13
const CROSSARM_DEPTH: float = 0.11
## Three conductors on the arm, at the arm's centre and 0.95 m each side.
const PRIMARY_OFFSETS: Array[float] = [-0.95, 0.0, 0.95]
const PRIMARY_ATTACH_Y: float = 8.37

const SECONDARY_BRACKET_Y: float = 6.25
const SECONDARY_OFFSETS: Array[float] = [-0.30, 0.30]
const SECONDARY_ATTACH_Y: float = 6.43

## Transformer hangs on the road side of the shaft, below the crossarm and above
## the secondary bracket, exactly where a barangay pole carries one.
const TRANSFORMER_X: float = -0.44
const TRANSFORMER_BOTTOM_Y: float = 6.42
const TRANSFORMER_RADIUS: float = 0.30
const TRANSFORMER_TOP_Y: float = 7.28

## Weathered provincial concrete: cool grey-brown, not the near-white a bare albedo of
## 0.6 renders as under this village's sun and ambient.
const CONCRETE: Color = Color(0.495, 0.487, 0.462)
const CONCRETE_FOOTING: Color = Color(0.392, 0.385, 0.360)
const ARM_WOOD: Color = Color(0.315, 0.235, 0.160)
const METAL: Color = Color(0.225, 0.225, 0.215)
const CERAMIC: Color = Color(0.835, 0.815, 0.745)
const CERAMIC_SHADE: Color = Color(0.705, 0.688, 0.628)
const TRANSFORMER_CAN: Color = Color(0.455, 0.475, 0.443)


## World-space points the conductors hang from, in the order the wires are built.
static func attachments(origin: Vector3, yaw: float) -> Dictionary:
	var xform: Transform3D = Transform3D(Basis(Vector3.UP, yaw), origin)
	var primary: PackedVector3Array = PackedVector3Array()
	for offset: float in PRIMARY_OFFSETS:
		primary.append(xform * Vector3(offset, PRIMARY_ATTACH_Y, 0.0))
	var secondary: PackedVector3Array = PackedVector3Array()
	for offset: float in SECONDARY_OFFSETS:
		secondary.append(xform * Vector3(offset, SECONDARY_ATTACH_Y, 0.0))
	return {"primary": primary, "secondary": secondary}


## Appends one pole to `tool` and returns the next free index plus its attachment
## points. `base` is the running index the caller tracks across poles and cables.
static func append(
	tool: SurfaceTool, base: int, origin: Vector3, yaw: float, transformer: bool
) -> Dictionary:
	var xform: Transform3D = Transform3D(Basis(Vector3.UP, yaw), origin)
	base = _shaft(tool, base, xform)
	base = _crossarm(tool, base, xform)
	base = _secondary_bracket(tool, base, xform)
	if transformer:
		base = _transformer(tool, base, xform)
	return {"base": base, "attachments": attachments(origin, yaw)}


static func _shaft(tool: SurfaceTool, base: int, xform: Transform3D) -> int:
	base = ElectricalGeometry.prism(
		tool, base, xform,
		Vector3.ZERO, Vector3(0.0, SHAFT_MID_Y, 0.0),
		SHAFT_BOTTOM_RADIUS, SHAFT_MID_RADIUS, SHAFT_SIDES,
		CONCRETE, false, 0.30
	)
	base = ElectricalGeometry.prism(
		tool, base, xform,
		Vector3(0.0, SHAFT_MID_Y, 0.0), Vector3(0.0, HEIGHT, 0.0),
		SHAFT_MID_RADIUS, SHAFT_TOP_RADIUS, SHAFT_SIDES,
		CONCRETE, true, 0.24
	)
	return ElectricalGeometry.prism(
		tool, base, xform,
		Vector3(0.0, COLLAR_BOTTOM_Y, 0.0), Vector3(0.0, COLLAR_TOP_Y, 0.0),
		COLLAR_RADIUS, COLLAR_RADIUS, SHAFT_SIDES,
		CONCRETE_FOOTING, true, 0.18
	)


static func _crossarm(tool: SurfaceTool, base: int, xform: Transform3D) -> int:
	var arm_y: float = CROSSARM_Y
	base = ElectricalGeometry.box(
		tool, base, xform, Vector3(0.0, arm_y, 0.0),
		Vector3(CROSSARM_LENGTH, CROSSARM_HEIGHT, CROSSARM_DEPTH), ARM_WOOD
	)
	# Bolt plate where the arm crosses the shaft.
	base = ElectricalGeometry.box(
		tool, base, xform, Vector3(0.0, arm_y - 0.02, 0.0),
		Vector3(0.17, 0.21, CROSSARM_DEPTH + 0.06), METAL
	)
	# Two raked braces carry the arm instead of leaving it cantilevered.
	for side: float in [-1.0, 1.0]:
		var angle: float = side * 0.62
		var brace: Transform3D = xform * Transform3D(
			Basis(Vector3(0.0, 0.0, 1.0), angle),
			Vector3(side * 0.36, arm_y - 0.26, 0.0)
		)
		base = ElectricalGeometry.box(
			tool, base, brace, Vector3.ZERO, Vector3(0.86, 0.055, 0.055), ARM_WOOD)
	# Three ceramic insulators, each a pin plus a two-skirt stack under a cap.
	for offset: float in PRIMARY_OFFSETS:
		base = _insulator(
			tool, base, xform, offset,
			arm_y + CROSSARM_HEIGHT * 0.5, PRIMARY_ATTACH_Y
		)
	return base


## Pin (metal) + two ceramic skirts + head, topping out just above `attach_y`.
static func _insulator(
	tool: SurfaceTool, base: int, xform: Transform3D,
	offset_x: float, arm_top_y: float, attach_y: float
) -> int:
	base = ElectricalGeometry.box(
		tool, base, xform,
		Vector3(offset_x, arm_top_y + 0.05, 0.0), Vector3(0.07, 0.10, 0.07), METAL)
	base = ElectricalGeometry.prism(
		tool, base, xform,
		Vector3(offset_x, arm_top_y + 0.10, 0.0), Vector3(offset_x, arm_top_y + 0.19, 0.0),
		0.085, 0.070, 6, CERAMIC, false
	)
	base = ElectricalGeometry.prism(
		tool, base, xform,
		Vector3(offset_x, arm_top_y + 0.19, 0.0), Vector3(offset_x, attach_y - 0.045, 0.0),
		0.070, 0.048, 6, CERAMIC_SHADE, false
	)
	return ElectricalGeometry.prism(
		tool, base, xform,
		Vector3(offset_x, attach_y - 0.045, 0.0), Vector3(offset_x, attach_y + 0.015, 0.0),
		0.048, 0.048, 6, CERAMIC, true
	)


static func _secondary_bracket(tool: SurfaceTool, base: int, xform: Transform3D) -> int:
	base = ElectricalGeometry.box(
		tool, base, xform,
		Vector3(0.0, SECONDARY_BRACKET_Y, 0.0), Vector3(0.85, 0.07, 0.07), METAL)
	for offset: float in SECONDARY_OFFSETS:
		base = ElectricalGeometry.box(
			tool, base, xform,
			Vector3(offset, SECONDARY_BRACKET_Y + 0.06, 0.0),
			Vector3(0.05, 0.08, 0.05), METAL)
		base = ElectricalGeometry.prism(
			tool, base, xform,
			Vector3(offset, SECONDARY_BRACKET_Y + 0.10, 0.0),
			Vector3(offset, SECONDARY_ATTACH_Y - 0.005, 0.0),
			0.055, 0.040, 6, CERAMIC, true
		)
	return base


## Weathered galvanised can on two brackets, with two bushings on the lid.
static func _transformer(tool: SurfaceTool, base: int, xform: Transform3D) -> int:
	base = ElectricalGeometry.prism(
		tool, base, xform,
		Vector3(TRANSFORMER_X, TRANSFORMER_BOTTOM_Y, 0.0),
		Vector3(TRANSFORMER_X, TRANSFORMER_TOP_Y, 0.0),
		TRANSFORMER_RADIUS, TRANSFORMER_RADIUS, 10,
		TRANSFORMER_CAN, false, 0.28
	)
	base = ElectricalGeometry.prism(
		tool, base, xform,
		Vector3(TRANSFORMER_X, TRANSFORMER_TOP_Y - 0.02, 0.0),
		Vector3(TRANSFORMER_X, TRANSFORMER_TOP_Y + 0.05, 0.0),
		TRANSFORMER_RADIUS + 0.015, TRANSFORMER_RADIUS, 10,
		TRANSFORMER_CAN, true
	)
	for offset: float in [-0.12, 0.12]:
		base = ElectricalGeometry.prism(
			tool, base, xform,
			Vector3(TRANSFORMER_X + offset, TRANSFORMER_TOP_Y + 0.05, 0.0),
			Vector3(TRANSFORMER_X + offset, TRANSFORMER_TOP_Y + 0.19, 0.0),
			0.035, 0.028, 6, CERAMIC, true
		)
	# Strap from the shaft into the can, and a bracket under it.
	base = ElectricalGeometry.box(
		tool, base, xform,
		Vector3(TRANSFORMER_X * 0.5, TRANSFORMER_TOP_Y - 0.55, 0.0),
		Vector3(0.44, 0.07, 0.10), METAL)
	return ElectricalGeometry.box(
		tool, base, xform,
		Vector3(TRANSFORMER_X * 0.5, TRANSFORMER_BOTTOM_Y + 0.10, 0.0),
		Vector3(0.42, 0.09, 0.16), METAL)
