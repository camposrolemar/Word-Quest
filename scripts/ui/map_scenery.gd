class_name MapScenery
extends Node2D
## Static scenery for the village map, drawn procedurally.
##
## The repository ships no painted map artwork, so the terrain, road, river and planting
## are drawn here. Everything is generated from `bounds` and the shared waypoint list, so
## the road always links the eight locations in their approved order and decoration is
## pushed clear of the route and the walkable area.
##
## Two draw passes so depth reads correctly: GROUND paints the meadow, river and road;
## DECOR paints planting, fences, rocks and lamps on top.

enum Layer {
	GROUND,
	DECOR,
}

var layer: int = Layer.GROUND
var waypoints: PackedVector2Array = PackedVector2Array()
var bounds: Rect2 = Rect2(0, 0, 2600, 1800)

## Kept in one place so both passes agree. These are the same hues as the SVG art library
## (#5FBF4A meadow, #8E5522 road edge, #2A87A8 water) so the procedural map and the
## illustrated landmarks read as one world instead of two palettes.
const GRASS_DEEP: Color = Color(0.31, 0.66, 0.24)
const GRASS: Color = Color(0.37, 0.75, 0.29)
const GRASS_LIGHT: Color = Color(0.48, 0.85, 0.36)
const ROAD: Color = Color(0.90, 0.80, 0.58)
const ROAD_EDGE: Color = Color(0.58, 0.42, 0.22)
const WATER: Color = Color(0.36, 0.74, 0.88)
const WATER_DEEP: Color = Color(0.18, 0.55, 0.72)
const SAND: Color = Color(0.93, 0.86, 0.63)
const TRUNK: Color = Color(0.55, 0.37, 0.20)
const LEAF_DEEP: Color = Color(0.20, 0.47, 0.24)
const LEAF: Color = Color(0.30, 0.66, 0.30)
const LEAF_LIGHT: Color = Color(0.48, 0.84, 0.38)
const FENCE: Color = Color(0.86, 0.72, 0.50)
## Contour colour shared with the SVG art. Nothing on the map is drawn without one.
const CONTOUR: Color = Color(0.23, 0.14, 0.08)
const PETAL_COLOURS: Array[Color] = [
	Color(0.96, 0.48, 0.56),
	Color(0.99, 0.82, 0.32),
	Color(0.86, 0.58, 0.94),
	Color(0.99, 0.62, 0.42),
]
const STONE: Color = Color(0.68, 0.68, 0.70)


func _draw() -> void:
	if layer == Layer.GROUND:
		_draw_ground()
	else:
		_draw_decor()


# --- ground -------------------------------------------------------------------

func _draw_ground() -> void:
	# The meadow texture is tiled across the whole world. The map stays a live 2600x1800
	# 2D world: this is a repeating ground fill under the same polyline road, river,
	# colliders and player that were always there.
	draw_rect(bounds, GRASS, true)
	draw_texture_rect(ArtLibrary.MAP_GRASS, bounds, true, Color(1, 1, 1, 1))

	# Soft organic patches. Large and low-contrast, so the tiled grass keeps its own
	# fine texture while these supply the bigger variation.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261013
	for index: int in 90:
		var centre: Vector2 = Vector2(
			rng.randf_range(bounds.position.x, bounds.end.x),
			rng.randf_range(bounds.position.y, bounds.end.y)
		)
		var radius: float = rng.randf_range(90.0, 230.0)
		var tint: Color = (GRASS_LIGHT if index % 2 == 0 else GRASS_DEEP)
		tint.a = 0.13
		_blob(centre, radius, tint)

	_draw_river(rng)
	_draw_road(rng)


## The river gets a sand bank, a body and a highlight line so it reads as water rather
## than a blue smear across the grass.
func _draw_river(rng: RandomNumberGenerator) -> void:
	var line: PackedVector2Array = PackedVector2Array([
		Vector2(bounds.position.x - 40.0, 1610.0),
		Vector2(700.0, 1556.0),
		Vector2(1500.0, 1684.0),
		Vector2(bounds.end.x + 40.0, 1576.0),
	])
	# Contour first, then sand, then water. Every polyline on the map is outlined in the
	# shared ink colour so it matches the illustrated landmarks sitting on top of it.
	draw_polyline(line, CONTOUR, 140.0)
	draw_polyline(line, SAND, 122.0)
	draw_polyline(line, WATER_DEEP, 98.0)
	draw_polyline(line, WATER, 76.0)
	# Sparkles on the surface.
	for index: int in 26:
		var at: Vector2 = _along(line, rng.randf())
		var sparkle: Vector2 = at + Vector2(rng.randf_range(-28.0, 28.0), rng.randf_range(-22.0, 22.0))
		draw_line(sparkle, sparkle + Vector2(rng.randf_range(8.0, 18.0), 0.0), Color(1, 1, 1, 0.35), 2.0)


## The road is the spine of the map: dark kerb, sand body, paler worn centre.
func _draw_road(rng: RandomNumberGenerator) -> void:
	if waypoints.size() < 2:
		return
	draw_polyline(waypoints, CONTOUR, 132.0)
	draw_polyline(waypoints, ROAD_EDGE, 116.0)
	draw_polyline(waypoints, ROAD, 100.0)
	draw_polyline(waypoints, Color(0.95, 0.88, 0.70, 0.7), 44.0)

	# Cobbles and pebbles along the verge give the surface texture and scale.
	for index: int in waypoints.size() - 1:
		var from: Vector2 = waypoints[index]
		var to: Vector2 = waypoints[index + 1]
		var steps: int = maxi(2, int(from.distance_to(to) / 22.0))
		var normal: Vector2 = (to - from).orthogonal().normalized()
		for step: int in steps + 1:
			var base: Vector2 = from.lerp(to, float(step) / float(steps))
			for side: int in 2:
				var side_sign: float = 1.0 if side == 0 else -1.0
				var spot: Vector2 = base + normal * side_sign * rng.randf_range(44.0, 52.0)
				draw_circle(spot, rng.randf_range(3.0, 5.5), Color(0.55, 0.48, 0.36, 0.55))


# --- decor --------------------------------------------------------------------

func _draw_decor() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 424242

	_draw_trees(rng)
	_draw_bushes(rng)
	_draw_farm_fence()
	_draw_stones(rng)
	_draw_lamps()
	_draw_flowers(rng)


func _draw_trees(rng: RandomNumberGenerator) -> void:
	# Palm-like village trees: layered canopy blobs with a highlight and a cast shadow.
	var placed: int = 0
	var attempts: int = 0
	while placed < 62 and attempts < 1200:
		attempts += 1
		var point: Vector2 = Vector2(
			rng.randf_range(bounds.position.x + 70.0, bounds.end.x - 70.0),
			rng.randf_range(bounds.position.y + 70.0, bounds.end.y - 170.0)
		)
		if _near_road(point, 122.0) or _near_location(point, 165.0):
			continue
		_tree(point, rng.randf_range(0.85, 1.45))
		placed += 1


func _tree(base: Vector2, scale: float) -> void:
	var height: float = 92.0 * scale
	# shadow
	_blob(base + Vector2(8.0 * scale, 6.0 * scale), 26.0 * scale, Color(0, 0, 0, 0.16))
	# trunk with a slight lean
	var lean: Vector2 = Vector2(3.0 * scale, 0.0)
	draw_line(base, base + Vector2(lean.x, -height * 0.55), CONTOUR, 17.0 * scale)
	draw_line(base, base + Vector2(lean.x, -height * 0.55), TRUNK, 11.0 * scale)
	# canopy: three overlapping blobs, darkest at the base, each with a contour
	var crown: Vector2 = base + Vector2(lean.x, -height * 0.72)
	_ring(crown + Vector2(0.0, 10.0 * scale), 34.0 * scale, LEAF_DEEP, CONTOUR, 4.0 * scale)
	_ring(crown, 33.0 * scale, LEAF, CONTOUR, 4.0 * scale)
	_ring(crown + Vector2(-11.0 * scale, -8.0 * scale), 22.0 * scale, LEAF_LIGHT, CONTOUR, 3.5 * scale)
	_ring(crown + Vector2(13.0 * scale, -4.0 * scale), 18.0 * scale, LEAF_LIGHT, CONTOUR, 3.5 * scale)


func _draw_bushes(rng: RandomNumberGenerator) -> void:
	var placed: int = 0
	var attempts: int = 0
	while placed < 40 and attempts < 700:
		attempts += 1
		var point: Vector2 = Vector2(
			rng.randf_range(bounds.position.x + 50.0, bounds.end.x - 50.0),
			rng.randf_range(bounds.position.y + 50.0, bounds.end.y - 120.0)
		)
		if _near_road(point, 96.0) or _near_location(point, 140.0):
			continue
		var scale: float = rng.randf_range(0.7, 1.15)
		_blob(point, 20.0 * scale, Color(0, 0, 0, 0.14))
		_ring(point + Vector2(0, -8.0 * scale), 19.0 * scale, LEAF_DEEP, CONTOUR, 3.5 * scale)
		_ring(point + Vector2(-8.0 * scale, -13.0 * scale), 14.0 * scale, LEAF, CONTOUR, 3.0 * scale)
		_ring(point + Vector2(9.0 * scale, -11.0 * scale), 12.0 * scale, LEAF_LIGHT, CONTOUR, 3.0 * scale)
		placed += 1


func _draw_farm_fence() -> void:
	# Post-and-rail run marking the farm paddock.
	var y: float = 1206.0
	var start_x: float = 1790.0
	var posts: int = 15
	for index: int in posts:
		var x: float = start_x + index * 34.0
		_blob(Vector2(x, y + 4.0), 9.0, Color(0, 0, 0, 0.14))
		draw_rect(Rect2(x - 5.0, y - 40.0, 10.0, 74.0), FENCE, true)
		draw_rect(Rect2(x - 5.0, y - 40.0, 10.0, 74.0), UITheme.COLOR_WOOD_DARK, false, 2.0)
		if index < posts - 1:
			draw_rect(Rect2(x - 5.0, y - 30.0, 44.0, 9.0), FENCE, true)
			draw_rect(Rect2(x - 5.0, y - 30.0, 44.0, 9.0), UITheme.COLOR_WOOD_DARK, false, 2.0)
			draw_rect(Rect2(x - 5.0, y - 8.0, 44.0, 9.0), FENCE, true)
			draw_rect(Rect2(x - 5.0, y - 8.0, 44.0, 9.0), UITheme.COLOR_WOOD_DARK, false, 2.0)


func _draw_stones(rng: RandomNumberGenerator) -> void:
	# A few rocks by the river bank for silhouette variety.
	var spots: Array[Vector2] = [
		Vector2(230, 1520), Vector2(300, 1555), Vector2(1210, 1700),
		Vector2(1285, 1735), Vector2(2170, 1620), Vector2(2235, 1645),
	]
	for point: Vector2 in spots:
		_blob(point + Vector2(4, 5), 18.0, Color(0, 0, 0, 0.15))
		_ring(point, 17.0, STONE, CONTOUR, 4.0)
		_blob(point + Vector2(-5, -5), 10.0, STONE.lightened(0.20))


func _draw_lamps() -> void:
	# Wooden lamp posts along the route. They double as a soft landmark cue.
	for point: Vector2 in waypoints:
		var base: Vector2 = point + Vector2(70.0, -58.0)
		if _near_location(base, 120.0):
			continue
		_blob(base + Vector2(3, 3), 8.0, Color(0, 0, 0, 0.16))
		draw_rect(Rect2(base.x - 3.0, base.y - 46.0, 6.0, 48.0), UITheme.COLOR_WOOD_DARK, true)
		draw_circle(base + Vector2(0, -52.0), 9.0, Color(1.0, 0.90, 0.60, 0.95))
		draw_circle(base + Vector2(0, -52.0), 15.0, Color(1.0, 0.88, 0.55, 0.20))


## Flowers are drawn as real flowers: a stem, two leaves and a petal head. The previous
## version scattered bare coloured dots, which read as stray confetti rather than scenery.
func _draw_flowers(rng: RandomNumberGenerator) -> void:
	var placed: int = 0
	var attempts: int = 0
	while placed < 70 and attempts < 900:
		attempts += 1
		var point: Vector2 = Vector2(
			rng.randf_range(bounds.position.x + 40.0, bounds.end.x - 40.0),
			rng.randf_range(bounds.position.y + 40.0, bounds.end.y - 40.0)
		)
		if _near_road(point, 84.0) or _near_location(point, 130.0):
			continue
		_flower(point, PETAL_COLOURS[placed % PETAL_COLOURS.size()], rng.randf_range(0.85, 1.25))
		placed += 1


func _flower(base: Vector2, petal: Color, scale: float) -> void:
	var stem: float = 13.0 * scale
	draw_line(base, base + Vector2(0, -stem), LEAF_DEEP, 2.0 * scale)
	draw_line(base + Vector2(0, -stem * 0.5), base + Vector2(-5.0 * scale, -stem * 0.8), LEAF, 2.0 * scale)
	draw_line(base + Vector2(0, -stem * 0.5), base + Vector2(5.0 * scale, -stem * 0.8), LEAF, 2.0 * scale)
	var head: Vector2 = base + Vector2(0, -stem - 2.0 * scale)
	draw_circle(head, 4.6 * scale, petal)
	draw_circle(head + Vector2(-2.4 * scale, -1.4 * scale), 2.8 * scale, petal.lightened(0.25))
	draw_circle(head, 1.9 * scale, Color(1.0, 0.86, 0.35))


# --- helpers ------------------------------------------------------------------

## Irregular soft blob: a circle with a few wobble lobes, used for canopy and terrain
## variation so nothing reads as a perfect geometric circle.
func _blob(centre: Vector2, radius: float, colour: Color) -> void:
	draw_circle(centre, radius, colour)
	draw_circle(centre + Vector2(radius * 0.42, -radius * 0.18), radius * 0.78, colour)
	draw_circle(centre + Vector2(-radius * 0.40, radius * 0.16), radius * 0.72, colour)


## Contoured blob: the contour ring is drawn slightly larger, underneath, so every planted
## shape carries the same ink line as the SVG landmarks standing among them.
func _ring(centre: Vector2, radius: float, colour: Color, contour: Color, width: float) -> void:
	draw_circle(centre, radius + width * 0.5, contour)
	draw_circle(centre, radius, colour)


func _near_road(point: Vector2, radius: float) -> bool:
	if waypoints.size() < 2:
		return false
	for index: int in waypoints.size() - 1:
		var from: Vector2 = waypoints[index]
		var to: Vector2 = waypoints[index + 1]
		var segment: Vector2 = to - from
		var length_squared: float = segment.length_squared()
		if length_squared <= 0.001:
			continue
		var t: float = clampf((point - from).dot(segment) / length_squared, 0.0, 1.0)
		if point.distance_to(from + segment * t) < radius:
			return true
	return false


## Keeps planting off the location plots so buildings never sit in a hedge.
func _near_location(point: Vector2, radius: float) -> bool:
	for waypoint: Vector2 in waypoints:
		if point.distance_to(waypoint) < radius:
			return true
	return false


func _along(line: PackedVector2Array, t: float) -> Vector2:
	if line.size() < 2:
		return line[0] if not line.is_empty() else Vector2.ZERO
	var scaled: float = clampf(t, 0.0, 1.0) * float(line.size() - 1)
	var index: int = clampi(int(scaled), 0, line.size() - 2)
	return line[index].lerp(line[index + 1], scaled - float(index))
