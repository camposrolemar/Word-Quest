class_name UtilityWire
extends RefCounted
## Overhead conductor spans: a sagging, faceted tube between two attachment points.
##
## The curve is the parabola that a uniformly loaded catenary approximates closely
## at these spans, which is all a 26 mm cable needs to read as gravity rather than
## as a straight stick. Geometry is built once, at line-construction time, and
## never regenerated: the wire is a static mesh on the phone.

## Vertices along each span. Ten is enough for a smooth 18 m sag at this radius.
const SEGMENTS: int = 10
const SIDES: int = 6


## Sag for one span, scaled from the reference span the base value was measured on.
## A loaded conductor's sag grows with the square of its span, so an 18 m span keeps the
## shipped 0.55 m and a 24 m span hangs about 0.98 m. Deterministic, no state.
static func sag_for_span(span: float, base_sag: float, reference: float = 18.0) -> float:
	var ratio: float = maxf(span, 0.01) / reference
	return base_sag * ratio * ratio


## The sagging centre line, from `from` to `to`, both exactly on the curve.
static func sag_curve(from: Vector3, to: Vector3, sag: float) -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()
	for index: int in SEGMENTS + 1:
		var t: float = float(index) / float(SEGMENTS)
		var point: Vector3 = from.lerp(to, t)
		point.y -= sag * 4.0 * t * (1.0 - t)
		points.append(point)
	return points


## Appends one span to `tool` and returns the next free vertex index.
##
## The two ends are the caller's own attachment points, unmodified, so a span can
## never start beside its insulator or finish past it.
static func append_span(
	tool: SurfaceTool, base: int,
	from: Vector3, to: Vector3, sag: float, radius: float, colour: Color
) -> int:
	var points: PackedVector3Array = sag_curve(from, to, sag)
	var rings: Array[PackedVector3Array] = []
	for index: int in points.size():
		rings.append(_ring(points, index, radius))
	for index: int in points.size() - 1:
		for side: int in SIDES:
			var next_side: int = (side + 1) % SIDES
			base = ElectricalGeometry.quad(
				tool, base,
				rings[index][side], rings[index + 1][side],
				rings[index + 1][next_side], rings[index][next_side],
				colour
			)
	return base


## One cross-section. The frame is rebuilt from the local tangent, which stays
## effectively constant along a span, so the facets run down the cable without twist.
static func _ring(points: PackedVector3Array, index: int, radius: float) -> PackedVector3Array:
	var tangent: Vector3 = _tangent(points, index)
	var reference: Vector3 = Vector3.UP
	if absf(tangent.dot(reference)) > 0.95:
		reference = Vector3.RIGHT
	var u: Vector3 = tangent.cross(reference).normalized()
	var v: Vector3 = u.cross(tangent).normalized()
	var ring: PackedVector3Array = PackedVector3Array()
	for side: int in SIDES:
		var angle: float = TAU * float(side) / float(SIDES)
		ring.append(points[index] + (u * cos(angle) + v * sin(angle)) * radius)
	return ring


static func _tangent(points: PackedVector3Array, index: int) -> Vector3:
	var before: Vector3 = points[maxi(index - 1, 0)]
	var after: Vector3 = points[mini(index + 1, points.size() - 1)]
	var tangent: Vector3 = after - before
	if tangent.length_squared() < 0.0000000001:
		return Vector3.FORWARD
	return tangent.normalized()
