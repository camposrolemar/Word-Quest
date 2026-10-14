class_name CharacterCard
extends Button
## One of the two Character Select choices: a complete illustrated card face that reports
## its own selection upward.
##
## Presentation only. It reports selection through set_selected(); it never touches
## progression.
##
## The card face is a cropped illustration (the boy on his blue card, the girl on her pink
## one) drawn as a TextureRect, never redrawn with primitive shapes. Selection is carried
## by a green carved border that appears around the chosen card plus a gold star badge in
## its top-right corner, so both cards keep identical geometry and only the highlight
## changes shape.

## The cropped card art's width/height ratio. The cards are sized from the row height using
## this so the illustration is never stretched.
const CARD_ASPECT: float = 0.615
const BORDER_WIDTH: float = 12.0
const RIM_WIDTH: float = 5.0
const STAR_SIZE: Vector2 = Vector2(56.0, 56.0)

const COLOR_BORDER_SELECTED: Color = Color(0.16, 0.55, 0.24)
const COLOR_RIM_IDLE: Color = Color(0.38, 0.24, 0.12, 0.55)

var character_id: String = "boy"
var display_name: String = "Boy"
var selected: bool = false

var _art: TextureRect = null
var _star: TextureRect = null


func setup(id: String, label_text: String, art: Texture2D) -> void:
	character_id = id
	display_name = label_text
	if _art != null:
		_art.texture = art
	_refresh()


func _ready() -> void:
	custom_minimum_size = Vector2(UIKit.px(200.0), UIKit.px(320.0))
	# Expand on the vertical axis so the row hands the card the full row height, but only
	# shrink-centre horizontally: the card's width comes from CARD_ASPECT, never from the
	# row width, which would make a portrait card absorb the whole row.
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_NONE
	clip_contents = false
	mouse_filter = Control.MOUSE_FILTER_STOP

	_art = TextureRect.new()
	_art.texture = ArtLibrary.CHARACTERS.get(character_id, ArtLibrary.CHAR_CARD_BOY)
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art)

	_refresh()
	resized.connect(_apply_insets)
	_apply_insets()


## Insets the art by the border width so the selection ring shows around it instead of
## being hidden behind the illustration.
func _apply_insets() -> void:
	if _art == null:
		return
	var b: float = UIKit.px(BORDER_WIDTH if selected else RIM_WIDTH)
	_art.offset_left = b
	_art.offset_top = b
	_art.offset_right = -b
	_art.offset_bottom = -b


func set_selected(value: bool) -> void:
	if selected == value:
		return
	selected = value
	_refresh()
	_apply_insets()
	queue_redraw()


func _refresh() -> void:
	var ring: float = UIKit.px(BORDER_WIDTH if selected else RIM_WIDTH)
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0)
	box.set_border_width_all(ring)
	box.border_color = COLOR_BORDER_SELECTED if selected else COLOR_RIM_IDLE
	box.set_corner_radius_all(UIKit.px(30.0))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		add_theme_stylebox_override(state, box)
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	# The card face is the illustration; the button's own text would print over it.
	text = ""
	icon = null
	add_theme_font_override("font", UIKit.font_display_face())
	add_theme_color_override("font_color", UITheme.COLOR_WOOD_DARKEST)
	add_theme_color_override("font_hover_color", UITheme.COLOR_WOOD_DARKEST)
	add_theme_color_override("font_pressed_color", UITheme.COLOR_WOOD_DARKEST)
	add_theme_color_override("font_disabled_color", UITheme.COLOR_WOOD_DARKEST)

	# Gold star badge, only on the chosen card. It sits over the card's own top-right corner
	# and takes no input, so it cannot swallow the click that selects the card.
	if _star == null and is_inside_tree():
		_star = ArtLibrary.sprite(ArtLibrary.UI_STAR, STAR_SIZE)
		_star.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_star.offset_left = -UIKit.px(46.0)
		_star.offset_top = UIKit.px(-10.0)
		_star.offset_right = UIKit.px(10.0)
		_star.offset_bottom = UIKit.px(46.0)
		_star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_star)
	if _star != null:
		_star.visible = selected
