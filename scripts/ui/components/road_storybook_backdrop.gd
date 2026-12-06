class_name RoadStorybookBackdrop
extends Control
## Illustrated storybook village-road environment for Session 2 ROAD.
##
## Four locally authored SVG layers (sky, distant hills, village midground, winding trail)
## plus a very light cream wash that keeps cream UI panels contrasty. The lower three layers
## share one aspect-preserving scale and sit on the viewport bottom, so 16:9, 4:3 and tall
## portrait windows all show the same continuous scene with sky above instead of stretched
## hills or blank bands. _draw()-free and GL Compatibility safe.

const ART_SIZE: Vector2 = Vector2(1280, 720)
const SKY_TOP: Color = Color(0.56, 0.83, 0.97)

const TEX_SKY: Texture2D = preload("res://assets/art/environment/road_sky_storybook.svg")
const TEX_HILLS: Texture2D = preload("res://assets/art/environment/road_hills_far.svg")
const TEX_VILLAGE: Texture2D = preload("res://assets/art/environment/road_village_mid.svg")
const TEX_TRAIL: Texture2D = preload("res://assets/art/environment/road_trail_foreground.svg")

var _sky: TextureRect = null
var _hills: TextureRect = null
var _village: TextureRect = null
var _trail: TextureRect = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill: ColorRect = ColorRect.new()
	fill.name = "SkyFill"
	fill.color = SKY_TOP
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(fill)
	add_child(fill)

	_sky = _layer(TEX_SKY, "SkyLayer", true)
	_hills = _layer(TEX_HILLS, "HillsLayer", false)
	_village = _layer(TEX_VILLAGE, "VillageLayer", false)
	_trail = _layer(TEX_TRAIL, "TrailLayer", false)

	var wash: ColorRect = ColorRect.new()
	wash.name = "StorybookWash"
	wash.color = Color(1.0, 0.98, 0.93, 0.10)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(wash)
	add_child(wash)

	resized.connect(_layout)
	_layout()


func _layer(texture: Texture2D, node_name: String, cover: bool) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.name = node_name
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = (TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover
		else TextureRect.STRETCH_SCALE)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect


func _layout() -> void:
	if size.x <= 1.0 or size.y <= 1.0:
		return
	UIKit.full_rect(_sky)
	# One shared scale keeps every scenery layer aligned. Bottom alignment makes the
	# composition deliberate on tall portrait windows instead of centring a landscape crop.
	var scale: float = size.x / ART_SIZE.x
	var art_h: float = ART_SIZE.y * scale
	var top: float = maxf(0.0, size.y - art_h)
	for rect: TextureRect in [_hills, _village, _trail]:
		if rect == null:
			continue
		rect.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		rect.offset_left = 0.0
		rect.offset_right = size.x
		rect.offset_top = top
		rect.offset_bottom = top + art_h


static func create() -> RoadStorybookBackdrop:
	var backdrop: RoadStorybookBackdrop = RoadStorybookBackdrop.new()
	UIKit.full_rect(backdrop)
	return backdrop
