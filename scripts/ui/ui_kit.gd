class_name UIKit
extends RefCounted
## Small factory helpers for building WORD QUEST screens in code.
##
## Presentation only. Keeping the construction here means the hand-authored .tscn files
## stay minimal and reviewable, while every screen still ends up with the same chunky,
## high-contrast, Grade 3 friendly look. Nothing here mutates progression; screens call
## into GameState when they need to.

const MIN_TOUCH: Vector2 = Vector2(88, 88)
const FONT_TITLE: String = "res://assets/fonts/Fredoka-Variable.ttf"
const FONT_BODY: String = "res://assets/fonts/Nunito-Variable.ttf"


static func _font(path: String) -> Font:
	var font: Font = ThemeDB.get_fallback_font()
	if ResourceLoader.exists(path):
		var loaded: Resource = ResourceLoader.load(path)
		if loaded is Font:
			font = loaded
	return font


static func title_label(text: String, size: int = 48) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_override("font", _font(FONT_TITLE))
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_LIGHT)
	label.add_theme_color_override("font_outline_color", UITheme.COLOR_WOOD_DARK)
	label.add_theme_constant_override("outline_size", maxi(4, size / 8))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func body_label(text: String, size: int = 26, dark: bool = false) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_override("font", _font(FONT_BODY))
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", UITheme.COLOR_TEXT_DARK if dark else UITheme.COLOR_TEXT_LIGHT)
	label.add_theme_color_override("font_outline_color", UITheme.COLOR_WOOD_DARK)
	label.add_theme_constant_override("outline_size", 4 if not dark else 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


## Chunky button that always clears the 88x88 minimum touch target.
static func button(text: String, primary: bool = false, min_size: Vector2 = Vector2(240, 88)) -> Button:
	var style: UITheme = UITheme.new()
	style._post_init()
	var node: Button = Button.new()
	node.text = text
	node.custom_minimum_size = Vector2(maxf(min_size.x, MIN_TOUCH.x), maxf(min_size.y, MIN_TOUCH.y))
	node.add_theme_font_override("font", _font(FONT_TITLE))
	node.add_theme_font_size_override("font_size", 26)
	node.add_theme_color_override("font_color", UITheme.COLOR_WOOD_DARK)
	node.add_theme_color_override("font_hover_color", UITheme.COLOR_WOOD_DARK)
	node.add_theme_color_override("font_pressed_color", UITheme.COLOR_WOOD_DARK)
	node.add_theme_color_override("font_disabled_color", UITheme.COLOR_DISABLED)
	if primary:
		node.add_theme_stylebox_override("normal", style.stylebox_chunky_button_green_normal)
		node.add_theme_stylebox_override("hover", style.stylebox_chunky_button_green_hover)
		node.add_theme_stylebox_override("pressed", style.stylebox_chunky_button_green_pressed)
		node.add_theme_stylebox_override("focus", style.stylebox_chunky_button_green_hover)
		node.add_theme_stylebox_override("disabled", style.stylebox_chunky_button_normal)
	else:
		node.add_theme_stylebox_override("normal", style.stylebox_chunky_button_normal)
		node.add_theme_stylebox_override("hover", style.stylebox_chunky_button_hover)
		node.add_theme_stylebox_override("pressed", style.stylebox_chunky_button_pressed)
		node.add_theme_stylebox_override("focus", style.stylebox_chunky_button_hover)
		node.add_theme_stylebox_override("disabled", style.stylebox_chunky_button_normal)
	return node


static func panel(parchment: bool = true) -> PanelContainer:
	var style: UITheme = UITheme.new()
	style._post_init()
	var node: PanelContainer = PanelContainer.new()
	node.add_theme_stylebox_override("panel", style.stylebox_parchment_inset if parchment else style.stylebox_wooden_panel)
	return node


static func full_rect(node: Control) -> Control:
	node.set_anchors_preset(Control.PRESET_FULL_RECT)
	node.offset_left = 0.0
	node.offset_top = 0.0
	node.offset_right = 0.0
	node.offset_bottom = 0.0
	return node


static func spacer(height: float) -> Control:
	var node: Control = Control.new()
	node.custom_minimum_size = Vector2(0, height)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


## Simple filled rectangle used for backgrounds, bars and status chips.
static func rect(color: Color) -> ColorRect:
	var node: ColorRect = ColorRect.new()
	node.color = color
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func hsep() -> HSeparator:
	var node: HSeparator = HSeparator.new()
	var line: StyleBoxFlat = StyleBoxFlat.new()
	line.bg_color = UITheme.COLOR_WOOD_DARK
	line.content_margin_top = 2
	line.content_margin_bottom = 2
	node.add_theme_stylebox_override("separator", line)
	return node


## Star glyph row. `filled` counts earned stars.
static func star_row(filled: int, total: int = 3, size: int = 40) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	for index: int in maxi(total, 0):
		var star: Label = Label.new()
		star.text = "*" if index < filled else "-"
		star.add_theme_font_override("font", _font(FONT_TITLE))
		star.add_theme_font_size_override("font_size", size)
		star.add_theme_color_override("font_color", UITheme.COLOR_GOLD_STAR if index < filled else UITheme.COLOR_WOOD_LIGHT)
		star.add_theme_color_override("font_outline_color", UITheme.COLOR_WOOD_DARK)
		star.add_theme_constant_override("outline_size", 4)
		star.custom_minimum_size = Vector2(size, size)
		star.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(star)
	return row
