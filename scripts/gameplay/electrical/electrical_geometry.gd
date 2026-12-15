class_name ElectricalGeometry
extends RefCounted
## Low-poly vertex-colour geometry used by the roadside electrical system.
##
## The whole distribution line -- every pole and every cable -- is appended to ONE
## SurfaceTool, so it reaches the renderer as a single ArrayMesh with a single
## vertex-colour material: one draw call instead of dozens of MeshInstance3D nodes
## on a low-end Android phone.
##
## Winding: Godot draws a triangle as a front face when it is clockwise as seen from
## the visible side. `quad()` and `tri()` derive their normal from the winding as
## `-(p1 - p0) x (p2 - p0)`, so a face is always lit from the side it can be seen
## from, and every caller only has to order its corners clockwise from outside.

## Flat quad. Corners p0..p3 must run clockwise as seen from the outside.
static func quad(
	tool: SurfaceTool, base: int,
	p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, colour: Color
) -> int:
	var normal: Vector3 = _face_normal(p0, p1, p2)
	if normal == Vector3.ZERO:
		return base
	tool.set_color(colour)
	tool.set_normal(normal)
	tool.add_vertex(p0)
	tool.add_vertex(p1)
	tool.add_vertex(p2)
	tool.add_vertex(p3)
	tool.add_index(base)
	tool.add_index(base + 1)
	tool.add_index(base + 2)
	tool.add_index(base)
	tool.add_index(base + 2)
	tool.add_index(base + 3)
	return base + 4


## Flat triangle. Corners p0..p2 must run clockwise as seen from the outside.
static func tri(
	tool: SurfaceTool, base: int, p0: Vector3, p1: Vector3, p2: Vector3, colour: Color
) -> int:
	var normal: Vector3 = _face_normal(p0, p1, p2)
	if normal == Vector3.ZERO:
		return base
	tool.set_color(colour)
	tool.set_normal(normal)
	tool.add_vertex(p0)
	tool.add_vertex(p1)
	tool.add_vertex(p2)
	tool.add_index(base)
	tool.add_index(base + 1)
	tool.add_index(base + 2)
	return base + 3


## Inward-facing winding normal flipped to the outward direction the renderer wants.
static func _face_normal(p0: Vector3, p1: Vector3, p2: Vector3) -> Vector3:
	var cross: Vector3 = (p1 - p0).cross(p2 - p0)
	if cross.length_squared() < 0.0000000001:
		return Vector3.ZERO
	return -cross.normalized()


## Axis-aligned (in `xform` space) box, six quads, one colour.
static func box(
	tool: SurfaceTool, base: int, xform: Transform3D,
	centre: Vector3, size: Vector3, colour: Color
) -> int:
	var half: Vector3 = size * 0.5
	var ox: Vector3 = xform.basis.x.normalized() * half.x
	var oy: Vector3 = xform.basis.y.normalized() * half.y
	var oz: Vector3 = xform.basis.z.normalized() * half.z
	var c: Vector3 = xform * centre
	# u x v points out of each face; see `face()`.
	base = face(tool, base, c + ox, oy, oz, colour)
	base = face(tool, base, c - ox, oz, oy, colour)
	base = face(tool, base, c + oy, oz, ox, colour)
	base = face(tool, base, c - oy, ox, oz, colour)
	base = face(tool, base, c + oz, ox, oy, colour)
	base = face(tool, base, c - oz, oy, ox, colour)
	return base


## Rectangle centred on `centre`, spanning +/-u and +/-v, facing along u x v.
static func face(
	tool: SurfaceTool, base: int, centre: Vector3, u: Vector3, v: Vector3, colour: Color
) -> int:
	return quad(
		tool, base,
		centre - u + v, centre + u + v, centre + u - v, centre - u - v, colour
	)


## Tapered n-sided column from `bottom` to `top` (local to `xform`), flat-shaded.
## `shade_variation` adds a deterministic three-tone banding down the sides, which
## reads as weathered concrete without a texture.
static func prism(
	tool: SurfaceTool, base: int, xform: Transform3D,
	bottom: Vector3, top: Vector3,
	radius_bottom: float, radius_top: float, sides: int,
	colour: Color, cap_top: bool = true, shade_variation: float = 0.0
) -> int:
	var ring_bottom: Array[Vector3] = []
	var ring_top: Array[Vector3] = []
	for index: int in sides:
		var angle: float = TAU * float(index) / float(sides)
		var direction: Vector3 = Vector3(cos(angle), 0.0, sin(angle))
		ring_bottom.append(xform * (bottom + direction * radius_bottom))
		ring_top.append(xform * (top + direction * radius_top))
	for index: int in sides:
		var next: int = (index + 1) % sides
		var face_colour: Color = colour
		if shade_variation > 0.0:
			face_colour = colour.lerp(
				colour.darkened(0.24), shade_variation * float(index % 3) * 0.5)
		base = quad(
			tool, base,
			ring_bottom[index], ring_bottom[next], ring_top[next], ring_top[index],
			face_colour
		)
	if cap_top and radius_top > 0.0:
		var centre: Vector3 = xform * top
		for index: int in sides:
			var next: int = (index + 1) % sides
			base = tri(
				tool, base, centre, ring_top[index], ring_top[next], colour.darkened(0.12))
	return base
