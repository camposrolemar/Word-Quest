extends Resource
## Central theme for WORD QUEST.
## Provides colors, fonts, and styleboxes used by all UI components.
## Placeholder values only — replace with approved assets when approved.

class_name UITheme

## Colors
const COLOR_WOOD_DARK: Color = Color(0.20, 0.12, 0.06, 1.0)      # Dark brown for wood edges
const COLOR_WOOD_MEDIUM: Color = Color(0.45, 0.30, 0.18, 1.0)     # Medium brown for wood panels
const COLOR_WOOD_LIGHT: Color = Color(0.65, 0.45, 0.28, 1.0)      # Light brown for highlights
const COLOR_PARCHMENT: Color = Color(0.95, 0.90, 0.78, 1.0)       # Cream parchment inset
const COLOR_PARCHMENT_DARK: Color = Color(0.85, 0.78, 0.65, 1.0)  # Darker parchment for borders
const COLOR_GREEN_PRIMARY: Color = Color(0.18, 0.55, 0.18, 1.0)   # Green for primary actions
const COLOR_GREEN_HOVER: Color = Color(0.25, 0.65, 0.25, 1.0)
const COLOR_GREEN_PRESSED: Color = Color(0.12, 0.40, 0.12, 1.0)
const COLOR_TAN_SECONDARY: Color = Color(0.78, 0.70, 0.55, 1.0)   # Tan for secondary buttons
const COLOR_TAN_HOVER: Color = Color(0.85, 0.78, 0.62, 1.0)
const COLOR_TAN_PRESSED: Color = Color(0.70, 0.62, 0.48, 1.0)
const COLOR_GOLD_STAR: Color = Color(1.0, 0.82, 0.12, 1.0)        # Gold for stars/rewards
const COLOR_TEXT_DARK: Color = Color(0.15, 0.10, 0.05, 1.0)       # Dark text on parchment
const COLOR_TEXT_LIGHT: Color = Color(0.98, 0.95, 0.90, 1.0)      # Light text on wood
const COLOR_DISABLED: Color = Color(0.5, 0.5, 0.5, 0.5)           # Disabled state

## Fonts (placeholder — replace with approved fonts when approved)
var font_title: Font = null
var font_body: Font = null

func _init() -> void:
	font_title = ThemeDB.get_fallback_font()
	font_body = ThemeDB.get_fallback_font()

## Styleboxes
var stylebox_wooden_panel: StyleBoxFlat
var stylebox_parchment_inset: StyleBoxFlat
var stylebox_chunky_button_normal: StyleBoxFlat
var stylebox_chunky_button_hover: StyleBoxFlat
var stylebox_chunky_button_pressed: StyleBoxFlat
var stylebox_chunky_button_green_normal: StyleBoxFlat
var stylebox_chunky_button_green_hover: StyleBoxFlat
var stylebox_chunky_button_green_pressed: StyleBoxFlat

func _post_init() -> void:
	# Wooden panel (outer wood frame)
	stylebox_wooden_panel = StyleBoxFlat.new()
	stylebox_wooden_panel.bg_color = COLOR_WOOD_MEDIUM
	stylebox_wooden_panel.border_width_top = 6
	stylebox_wooden_panel.border_width_bottom = 6
	stylebox_wooden_panel.border_width_left = 6
	stylebox_wooden_panel.border_width_right = 6
	stylebox_wooden_panel.border_color = COLOR_WOOD_DARK
	stylebox_wooden_panel.corner_radius_top_left = 12
	stylebox_wooden_panel.corner_radius_top_right = 12
	stylebox_wooden_panel.corner_radius_bottom_left = 12
	stylebox_wooden_panel.corner_radius_bottom_right = 12
	stylebox_wooden_panel.shadow_color = Color(0, 0, 0, 0.3)
	stylebox_wooden_panel.shadow_offset = Vector2(3, 3)
	stylebox_wooden_panel.shadow_size = 6

	# Parchment inset (inner content area)
	stylebox_parchment_inset = StyleBoxFlat.new()
	stylebox_parchment_inset.bg_color = COLOR_PARCHMENT
	stylebox_parchment_inset.border_width_top = 3
	stylebox_parchment_inset.border_width_bottom = 3
	stylebox_parchment_inset.border_width_left = 3
	stylebox_parchment_inset.border_width_right = 3
	stylebox_parchment_inset.border_color = COLOR_PARCHMENT_DARK
	stylebox_parchment_inset.corner_radius_top_left = 8
	stylebox_parchment_inset.corner_radius_top_right = 8
	stylebox_parchment_inset.corner_radius_bottom_left = 8
	stylebox_parchment_inset.corner_radius_bottom_right = 8
	stylebox_parchment_inset.content_margin_top = 8
	stylebox_parchment_inset.content_margin_bottom = 8
	stylebox_parchment_inset.content_margin_left = 12
	stylebox_parchment_inset.content_margin_right = 12

	# Chunky button — tan secondary (normal)
	stylebox_chunky_button_normal = StyleBoxFlat.new()
	stylebox_chunky_button_normal.bg_color = COLOR_TAN_SECONDARY
	stylebox_chunky_button_normal.border_width_top = 4
	stylebox_chunky_button_normal.border_width_bottom = 4
	stylebox_chunky_button_normal.border_width_left = 4
	stylebox_chunky_button_normal.border_width_right = 4
	stylebox_chunky_button_normal.border_color = COLOR_WOOD_DARK
	stylebox_chunky_button_normal.corner_radius_top_left = 16
	stylebox_chunky_button_normal.corner_radius_top_right = 16
	stylebox_chunky_button_normal.corner_radius_bottom_left = 16
	stylebox_chunky_button_normal.corner_radius_bottom_right = 16
	stylebox_chunky_button_normal.shadow_color = Color(0, 0, 0, 0.25)
	stylebox_chunky_button_normal.shadow_offset = Vector2(2, 3)
	stylebox_chunky_button_normal.shadow_size = 4
	stylebox_chunky_button_normal.content_margin_top = 12
	stylebox_chunky_button_normal.content_margin_bottom = 12
	stylebox_chunky_button_normal.content_margin_left = 24
	stylebox_chunky_button_normal.content_margin_right = 24

	# Chunky button — tan secondary (hover)
	stylebox_chunky_button_hover = stylebox_chunky_button_normal.duplicate() as StyleBoxFlat
	stylebox_chunky_button_hover.bg_color = COLOR_TAN_HOVER

	# Chunky button — tan secondary (pressed)
	stylebox_chunky_button_pressed = stylebox_chunky_button_normal.duplicate() as StyleBoxFlat
	stylebox_chunky_button_pressed.bg_color = COLOR_TAN_PRESSED
	stylebox_chunky_button_pressed.shadow_offset = Vector2(1, 1)
	stylebox_chunky_button_pressed.shadow_size = 2

	# Chunky button — green primary (normal)
	stylebox_chunky_button_green_normal = stylebox_chunky_button_normal.duplicate() as StyleBoxFlat
	stylebox_chunky_button_green_normal.bg_color = COLOR_GREEN_PRIMARY

	# Chunky button — green primary (hover)
	stylebox_chunky_button_green_hover = stylebox_chunky_button_green_normal.duplicate() as StyleBoxFlat
	stylebox_chunky_button_green_hover.bg_color = COLOR_GREEN_HOVER

	# Chunky button — green primary (pressed)
	stylebox_chunky_button_green_pressed = stylebox_chunky_button_green_normal.duplicate() as StyleBoxFlat
	stylebox_chunky_button_green_pressed.bg_color = COLOR_GREEN_PRESSED
	stylebox_chunky_button_green_pressed.shadow_offset = Vector2(1, 1)
	stylebox_chunky_button_green_pressed.shadow_size = 2

