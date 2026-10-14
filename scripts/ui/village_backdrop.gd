class_name VillageBackdrop
extends Control
## The three-layer illustrated village behind every full-screen menu: sky, distant ridge,
## near meadow. Replaces the flat procedurally painted sky, and adds slow parallax so the
## menus feel like a place rather than a colour wash.
##
## Geometry: the art is authored 1920x720. A 1280x720 viewport is 1.78:1 but the art is
## 2.67:1, so the layer is drawn at its own scale, anchored left, and simply overflows the
## right edge. The 1920-1280 = 640px of overflow is exactly the parallax travel, so the
## art never has to be stretched (which would distort the mountains), tiled (which would
## show a seam through non-periodic ridges) or scaled up (which made the ridge swallow the
## screen). Everything is multiplied by UIKit.scale so it behaves at 854x480 too.
##
## Deliberately no z_index here. In Godot 4 z_index orders items within the whole canvas
## rather than nesting with the parent, so a positive z on these layers made the opaque
## meadow paint over the menu's own controls. Tree order already puts them at the back:
## callers add this to the backdrop node, which is the first child of the screen root.

## Art size in design pixels.
const ART_SIZE: Vector2 = Vector2(1920, 720)
## Horizontal travel available before the right edge would show sky.
const TRAVEL: float = ART_SIZE.x - 1280.0

const DRIFT_FAR: float = 5.0
const DRIFT_NEAR: float = 11.0

var _far: TextureRect = null
var _near: TextureRect = null
var _offset_far: float = 0.0
var _offset_near: float = 0.0
## Turned off on small screens, where the extra motion is not worth the battery.
var animate: bool = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layer(ArtLibrary.BG_SKY))
	_far = _layer(ArtLibrary.BG_FAR)
	add_child(_far)
	_near = _layer(ArtLibrary.BG_NEAR)
	add_child(_near)
	resized.connect(_layout_layers)
	_layout_layers()
	set_process(animate)


func _layer(texture: Texture2D) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


## Draws every layer at the art's own aspect, sized to cover the control vertically and
## wide enough to cover horizontally with room to scroll.
func _layout_layers() -> void:
	var unit: float = UIKit.scale
	if size.y <= 1.0:
		unit = 1.0
	for rect: TextureRect in [_sky(), _far, _near]:
		if rect == null:
			continue
		rect.size = ART_SIZE * unit
	_apply_offset(_far, _offset_far)
	_apply_offset(_near, _offset_near)


func _sky() -> TextureRect:
	return get_child(0) as TextureRect


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	# Only the scrolling layers move; the sky is the anchor.
	_offset_far = fposmod(_offset_far + DRIFT_FAR * delta, TRAVEL)
	_offset_near = fposmod(_offset_near + DRIFT_NEAR * delta, TRAVEL)
	_apply_offset(_far, _offset_far)
	_apply_offset(_near, _offset_near)


func _apply_offset(rect: TextureRect, offset_x: float) -> void:
	if rect == null:
		return
	rect.position.x = -offset_x * UIKit.scale


## Convenience factory so screens do not have to know the class name.
static func create() -> VillageBackdrop:
	var backdrop: VillageBackdrop = VillageBackdrop.new()
	UIKit.full_rect(backdrop)
	return backdrop
