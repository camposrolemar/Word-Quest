class_name FarmStorybookBackdrop
extends Control
## Colourful storybook Philippine farm environment for the FARM LEARN screen.
##
## Painted entirely with _draw(): sky, sun, clouds, layered hills, a vegetable field
## with furrows, a wooden fence, the production Farm landmark art and rows of crops.
## It is scenery, not content: every colour stays softer than the cream learning
## panels so no vocabulary text is ever asked to compete with the background.
##
## GL Compatibility safe -- no shaders, no textures beyond the existing Farm SVG.
## Drawn rather than a baked image so it scales to every supported window without
## a crop and adds no import weight to the APK.

const SKY_TOP: Color = Color(0.42, 0.76, 0.97)
const SKY_HORIZON: Color = Color(0.85, 0.94, 1.0)
const SUN_CORE: Color = Color(1.0, 0.93, 0.55)
const SUN_HALO: Color = Color(1.0, 0.95, 0.68, 0.30)
const CLOUD: Color = Color(1.0, 1.0, 1.0, 0.88)
const HILL_FAR: Color = Color(0.62, 0.83, 0.51)
const HILL_NEAR: Color = Color(0.46, 0.73, 0.34)
const GRASS: Color = Color(0.42, 0.69, 0.31)
const GRASS_DARK: Color = Color(0.32, 0.56, 0.22)
const FIELD_SOIL: Color = Color(0.57, 0.39, 0.21)
const FIELD_SOIL_DARK: Color = Color(0.46, 0.30, 0.15)
const FIELD_SOIL_LIGHT: Color = Color(0.66, 0.47, 0.27)
const FENCE_WOOD: Color = Color(0.82, 0.60, 0.31)
const FENCE_LIGHT: Color = Color(0.94, 0.75, 0.44)
const FENCE_DARK: Color = Color(0.36, 0.22, 0.09)
const LEAF: Color = Color(0.24, 0.62, 0.24)
const LEAF_LIGHT: Color = Color(0.45, 0.80, 0.36)
const TOMATO: Color = Color(0.91, 0.25, 0.20)
const CARROT: Color = Color(0.96, 0.56, 0.15)
const EGGPLANT: Color = Color(0.55, 0.29, 0.66)

const TEX_BARN: Texture2D = preload("res://assets/art/locations/farm.svg")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(queue_redraw)
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 1.0 or h <= 1.0:
		return
	_draw_sky(w, h)
	_draw_sun(w, h)
	_draw_clouds(w, h)
	_draw_hills(w, h)
	_draw_horizon_haze(w, h)
	_draw_treeline(w, h)
	_draw_field(w, h)
	_draw_barn(w, h)
	_draw_fence(w, h)
	_draw_crops(w, h)
	_draw_props(w, h)
	_draw_grass_tufts(w, h)


# -----------------------------------------------------------------------------
# Sky and weather
# -----------------------------------------------------------------------------

func _draw_sky(w: float, h: float) -> void:
	var horizon: float = h * 0.62
	var bands: int = 28
	var band_h: float = horizon / float(bands)
	for index: int in bands:
		var t: float = float(index) / float(bands - 1)
		draw_rect(Rect2(0.0, band_h * float(index), w, band_h + 1.0),
			SKY_TOP.lerp(SKY_HORIZON, t), true)
	draw_rect(Rect2(0.0, horizon, w, h - horizon), SKY_HORIZON, true)


func _draw_sun(w: float, h: float) -> void:
	var centre: Vector2 = Vector2(w * 0.86, h * 0.13)
	draw_circle(centre, h * 0.13, SUN_HALO)
	draw_circle(centre, h * 0.085, Color(SUN_CORE, 0.55))
	draw_circle(centre, h * 0.060, SUN_CORE)


func _draw_clouds(w: float, h: float) -> void:
	_cloud(Vector2(w * 0.13, h * 0.11), h * 0.038)
	_cloud(Vector2(w * 0.45, h * 0.06), h * 0.030)
	_cloud(Vector2(w * 0.67, h * 0.17), h * 0.034)


func _cloud(centre: Vector2, radius: float) -> void:
	draw_circle(centre, radius, CLOUD)
	draw_circle(centre + Vector2(radius * 0.95, radius * 0.16), radius * 0.72, CLOUD)
	draw_circle(centre + Vector2(-radius * 0.92, radius * 0.20), radius * 0.64, CLOUD)
	draw_circle(centre + Vector2(radius * 0.10, -radius * 0.46), radius * 0.62, CLOUD)


# -----------------------------------------------------------------------------
# Land
# -----------------------------------------------------------------------------

## Warm haze along the horizon so the hills and field meet softly.
func _draw_horizon_haze(w: float, h: float) -> void:
	var bands: int = 6
	for index: int in bands:
		var t: float = float(index) / float(bands)
		var alpha: float = 0.10 * (1.0 - t)
		draw_rect(Rect2(0.0, h * (0.545 + t * 0.045), w, h * 0.018),
			Color(1.0, 0.97, 0.84, alpha), true)


## Distant tree crowns on the horizon: one more depth layer behind the field.
func _draw_treeline(w: float, h: float) -> void:
	var count: int = 30
	for index: int in count:
		var x: float = w * (float(index) + 0.5) / float(count)
		var r: float = h * (0.012 + 0.006 * float(index % 3))
		var y: float = h * 0.572 - r * 0.35 + sin(float(index) * 1.7) * h * 0.004
		draw_circle(Vector2(x, y), r, Color(0.36, 0.62, 0.30, 0.55))
		draw_circle(Vector2(x + r * 0.8, y + r * 0.25), r * 0.70,
			Color(0.32, 0.56, 0.27, 0.45))


func _draw_hills(w: float, h: float) -> void:
	var far: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, h * 0.56),
		Vector2(w * 0.10, h * 0.48),
		Vector2(w * 0.22, h * 0.53),
		Vector2(w * 0.36, h * 0.45),
		Vector2(w * 0.52, h * 0.54),
		Vector2(w * 0.66, h * 0.47),
		Vector2(w * 0.80, h * 0.53),
		Vector2(w * 0.92, h * 0.46),
		Vector2(w, h * 0.52),
		Vector2(w, h * 0.66),
		Vector2(0.0, h * 0.66),
	])
	draw_colored_polygon(far, HILL_FAR)

	var near: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, h * 0.62),
		Vector2(w * 0.14, h * 0.56),
		Vector2(w * 0.30, h * 0.61),
		Vector2(w * 0.46, h * 0.55),
		Vector2(w * 0.62, h * 0.62),
		Vector2(w * 0.78, h * 0.56),
		Vector2(w * 0.92, h * 0.61),
		Vector2(w, h * 0.57),
		Vector2(w, h * 0.72),
		Vector2(0.0, h * 0.72),
	])
	draw_colored_polygon(near, HILL_NEAR)


func _draw_field(w: float, h: float) -> void:
	# Meadow band, then the tilled plot the crops grow in.
	draw_rect(Rect2(0.0, h * 0.62, w, h * 0.38), GRASS, true)
	var soil_top: float = h * 0.74
	var soil: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, soil_top + h * 0.02),
		Vector2(w * 0.18, soil_top - h * 0.015),
		Vector2(w * 0.40, soil_top + h * 0.01),
		Vector2(w * 0.62, soil_top - h * 0.02),
		Vector2(w * 0.82, soil_top + h * 0.005),
		Vector2(w, soil_top - h * 0.01),
		Vector2(w, h),
		Vector2(0.0, h),
	])
	draw_colored_polygon(soil, FIELD_SOIL)

	# Furrows: gently curved rows so the plot reads as worked soil, not a flat slab.
	var rows: int = 6
	for row: int in rows:
		var t: float = float(row) / float(rows - 1)
		var y: float = lerpf(soil_top + h * 0.03, h * 0.97, t)
		var colour: Color = FIELD_SOIL_DARK if row % 2 == 0 else FIELD_SOIL_LIGHT
		var points: PackedVector2Array = PackedVector2Array()
		for step: int in 9:
			var x: float = w * float(step) / 8.0
			var wobble: float = sin(float(step) * 1.3 + float(row) * 0.9) * h * 0.004
			points.append(Vector2(x, y + wobble))
		draw_polyline(points, colour, maxf(1.5, h * 0.005), true)


func _draw_barn(w: float, h: float) -> void:
	var side: float = clampf(h * 0.24, 96.0, 230.0)
	var rect: Rect2 = Rect2(w - side * 0.92, h * 0.36, side, side)
	if TEX_BARN != null:
		draw_texture_rect(TEX_BARN, rect, false, Color(1.0, 1.0, 1.0, 0.96))


func _draw_fence(w: float, h: float) -> void:
	var base_y: float = h * 0.685
	var post_h: float = h * 0.075
	var posts: int = 14
	for index: int in posts:
		var x: float = w * (float(index) / float(posts - 1))
		var top: Vector2 = Vector2(x, base_y - post_h)
		var bottom: Vector2 = Vector2(x, base_y + h * 0.012)
		draw_line(top, bottom, FENCE_DARK, maxf(4.0, h * 0.008), true)
		draw_line(top + Vector2(0.0, 1.0), bottom - Vector2(0.0, 1.0),
			FENCE_WOOD, maxf(2.0, h * 0.005), true)
	# Two rails between the posts.
	for rail: int in 2:
		var y: float = base_y - post_h * (0.70 - float(rail) * 0.36)
		draw_line(Vector2(0.0, y), Vector2(w, y - h * 0.006),
			FENCE_DARK, maxf(5.0, h * 0.010), true)
		draw_line(Vector2(0.0, y - 1.0), Vector2(w, y - h * 0.006 - 1.0),
			FENCE_LIGHT, maxf(2.0, h * 0.004), true)


# -----------------------------------------------------------------------------
# Crops
# -----------------------------------------------------------------------------

func _draw_crops(w: float, h: float) -> void:
	# Three perspective rows of vegetables. Deterministic offsets keep the scene
	# identical every time it is drawn instead of shimmering between frames.
	var rows: int = 3
	for row: int in rows:
		var y: float = h * (0.79 + float(row) * 0.075)
		var plant_scale: float = 0.7 + float(row) * 0.25
		var count: int = 16 + row * 2
		for index: int in count:
			var x: float = w * (float(index) + 0.5) / float(count)
			var wobble: float = sin(float(index) * 2.1 + float(row)) * h * 0.006
			_plant(Vector2(x, y + wobble), h * 0.014 * plant_scale, index % 3)


func _plant(centre: Vector2, leaf: float, kind: int) -> void:
	draw_circle(centre + Vector2(0.0, leaf * 0.6), leaf * 0.85, LEAF)
	draw_circle(centre + Vector2(-leaf * 0.7, leaf * 0.4), leaf * 0.66, LEAF_LIGHT)
	draw_circle(centre + Vector2(leaf * 0.7, leaf * 0.4), leaf * 0.66, LEAF_LIGHT)
	match kind:
		0:
			draw_circle(centre + Vector2(0.0, -leaf * 0.35), leaf * 0.40, TOMATO)
		1:
			draw_colored_polygon(PackedVector2Array([
				centre + Vector2(-leaf * 0.30, leaf * 0.15),
				centre + Vector2(leaf * 0.30, leaf * 0.15),
				centre + Vector2(0.0, leaf * 1.15),
			]), CARROT)
		_:
			draw_circle(centre + Vector2(0.0, -leaf * 0.30), leaf * 0.34, EGGPLANT)


# -----------------------------------------------------------------------------
# Farm dressing
# -----------------------------------------------------------------------------

func _draw_props(w: float, h: float) -> void:
	# Harvest baskets at the field edge and a farm worker between the rows.
	_basket(Vector2(w * 0.055, h * 0.925), h * 0.028)
	_basket(Vector2(w * 0.945, h * 0.885), h * 0.024)
	_worker(Vector2(w * 0.90, h * 0.745), h * 0.017)


func _basket(centre: Vector2, unit: float) -> void:
	draw_arc(centre + Vector2(0.0, -unit * 0.35), unit * 0.85, PI, TAU, 12,
		FENCE_DARK, unit * 0.16, true)
	draw_colored_polygon(PackedVector2Array([
		centre + Vector2(-unit, 0.0),
		centre + Vector2(unit, 0.0),
		centre + Vector2(unit * 0.78, unit * 1.05),
		centre + Vector2(-unit * 0.78, unit * 1.05),
	]), FENCE_WOOD)
	draw_line(centre + Vector2(-unit * 0.95, unit * 0.35), centre + Vector2(unit * 0.95, unit * 0.35),
		FENCE_DARK, unit * 0.12, true)
	draw_circle(centre + Vector2(-unit * 0.35, -unit * 0.16), unit * 0.28, TOMATO)
	draw_circle(centre + Vector2(unit * 0.30, -unit * 0.20), unit * 0.24, CARROT)


func _worker(centre: Vector2, unit: float) -> void:
	# Shoulders, head and a straw hat -- a readable farm worker at tiny sizes.
	draw_colored_polygon(PackedVector2Array([
		centre + Vector2(-unit * 1.25, unit * 2.2),
		centre + Vector2(-unit * 0.80, unit * 0.55),
		centre + Vector2(unit * 0.80, unit * 0.55),
		centre + Vector2(unit * 1.25, unit * 2.2),
	]), Color(0.30, 0.56, 0.32))
	draw_circle(centre, unit * 0.62, Color(0.95, 0.75, 0.53))
	draw_colored_polygon(PackedVector2Array([
		centre + Vector2(-unit * 1.15, -unit * 0.30),
		centre + Vector2(unit * 1.15, -unit * 0.30),
		centre + Vector2(unit * 0.55, -unit * 0.95),
		centre + Vector2(-unit * 0.55, -unit * 0.95),
	]), Color(0.93, 0.79, 0.42))


func _draw_grass_tufts(w: float, h: float) -> void:
	var count: int = 34
	for index: int in count:
		var x: float = w * (float(index) + 0.5) / float(count)
		var y: float = h - h * 0.006
		var blade: float = h * (0.014 + 0.012 * float(index % 3))
		draw_line(Vector2(x, y), Vector2(x - blade * 0.5, y - blade), GRASS_DARK, 3.0, true)
		draw_line(Vector2(x, y), Vector2(x + blade * 0.35, y - blade * 0.8), GRASS_DARK, 2.5, true)
