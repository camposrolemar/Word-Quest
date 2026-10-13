class_name MapScenery
extends Node2D
## Static scenery for the village map, drawn procedurally.
##
## Placeholder art: the repository contains no map artwork, so the terrain, winding
## road, river and vegetation are drawn in code. Everything is data-driven from
## `MAP_BOUNDS` and the shared waypoint list so the road always connects the eight
## locations in their approved order, and obstacles always sit clear of the road.

enum Layer {
	GROUND,
	DECOR,
}

var layer: int = Layer.GROUND
var waypoints: PackedVector2Array = PackedVector2Array()
var bounds: Rect2 = Rect2(0, 0, 2600, 1800)

const GRASS_A: Color = Color(0.36, 0.58, 0.31)
const GRASS_B: Color = Color(0.40, 0.63, 0.34)
const ROAD: Color = Color(0.80, 0.72, 0.55)
const ROAD_EDGE: Color = Color(0.62, 0.53, 0.38)
const WATER: Color = Color(0.35, 0.66, 0.78)
const WATER_EDGE: Color = Color(0.24, 0.50, 0.62)
const TRUNK: Color = Color(0.45, 0.31, 0.18)
const LEAF: Color = Color(0.20, 0.47, 0.24)
const LEAF_LIGHT: Color = Color(0.29, 0.60, 0.30)
const FENCE: Color = Color(0.72, 0.60, 0.44)


func _draw() -> void:
	if layer == Layer.GROUND:
		_draw_ground()
	else:
		_draw_decor()


func _draw_ground() -> void:
	# base meadow with soft patches so the field is not a flat slab
	draw_rect(bounds, GRASS_A, true)
	var patch: int = 0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20261013
	while patch < 190:
		var centre: Vector2 = Vector2(
			rng.randf_range(bounds.position.x, bounds.end.x),
			rng.randf_range(bounds.position.y, bounds.end.y)
		)
		draw_circle(centre, rng.randf_range(26.0, 96.0), Color(GRASS_B.r, GRASS_B.g, GRASS_B.b, 0.42))
		patch += 1

	# river across the lower village
	var river: PackedVector2Array = PackedVector2Array([
		Vector2(bounds.position.x, 1610), Vector2(700, 1560),
		Vector2(1500, 1680), Vector2(2600, 1580),
	])
	draw_polyline(river, WATER, 96.0)
	draw_polyline(river, WATER_EDGE, 108.0)

	# the winding road that links all eight locations in order
	if waypoints.size() >= 2:
		draw_polyline(waypoints, ROAD_EDGE, 104.0)
		draw_polyline(waypoints, ROAD, 88.0)
		# stone speckles keep the road from reading as a flat ribbon
		var rng2: RandomNumberGenerator = RandomNumberGenerator.new()
		rng2.seed = 771
		for index: int in waypoints.size() - 1:
			var from: Vector2 = waypoints[index]
			var to: Vector2 = waypoints[index + 1]
			var steps: int = maxi(2, int(from.distance_to(to) / 26.0))
			for step: int in steps + 1:
				var point: Vector2 = from.lerp(to, float(step) / float(steps))
				point += Vector2(rng2.randf_range(-26.0, 26.0), rng2.randf_range(-26.0, 26.0))
				draw_circle(point, rng2.randf_range(2.0, 5.0), Color(ROAD_EDGE.r, ROAD_EDGE.g, ROAD_EDGE.b, 0.5))


func _draw_decor() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 424242

	# trees, kept out of a generous corridor around the road
	var placed: int = 0
	var attempts: int = 0
	while placed < 70 and attempts < 900:
		attempts += 1
		var point: Vector2 = Vector2(
			rng.randf_range(bounds.position.x + 60.0, bounds.end.x - 60.0),
			rng.randf_range(bounds.position.y + 60.0, bounds.end.y - 140.0)
		)
		if _near_road(point, 110.0):
			continue
		_tree(point, rng.randf_range(0.8, 1.35))
		placed += 1

	# fence runs beside the farm
	for index: int in 14:
		var post: Vector2 = Vector2(1810.0 + index * 34.0, 1190.0)
		draw_rect(Rect2(post.x - 5.0, post.y - 34.0, 10.0, 68.0), FENCE, true)
		draw_rect(Rect2(post.x - 5.0, post.y - 34.0, 10.0, 68.0), UITheme.COLOR_WOOD_DARK, false, 2.0)
		if index < 13:
			draw_rect(Rect2(post.x - 5.0, post.y - 26.0, 44.0, 9.0), FENCE, true)
			draw_rect(Rect2(post.x - 5.0, post.y - 4.0, 44.0, 9.0), FENCE, true)

	# flower patches
	for index: int in 90:
		var spot: Vector2 = Vector2(
			rng.randf_range(bounds.position.x + 40.0, bounds.end.x - 40.0),
			rng.randf_range(bounds.position.y + 40.0, bounds.end.y - 40.0)
		)
		if _near_road(spot, 78.0):
			continue
		var petal: Color = [Color(0.95, 0.45, 0.55), Color(0.98, 0.82, 0.30), Color(0.85, 0.55, 0.90)][index % 3]
		draw_circle(spot, 4.0, petal)


func _tree(base: Vector2, scale: float) -> void:
	var height: float = 86.0 * scale
	draw_rect(Rect2(base.x - 7.0 * scale, base.y - height * 0.45, 14.0 * scale, height * 0.45), TRUNK, true)
	draw_circle(base + Vector2(0, -height * 0.66), 34.0 * scale, LEAF)
	draw_circle(base + Vector2(-20.0 * scale, -height * 0.52), 24.0 * scale, LEAF_LIGHT)
	draw_circle(base + Vector2(20.0 * scale, -height * 0.54), 26.0 * scale, LEAF)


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
