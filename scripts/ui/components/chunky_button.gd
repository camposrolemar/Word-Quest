extends Button
## Chunky rounded button with three visual states.
## Supports tan (secondary) and green (primary) variants.
##
## Button already centres its text by default, so no alignment override is set:
## assigning a raw int to Button's typed HorizontalAlignment/VerticalAlignment
## property is a compile-time error in Godot 4.

@export var is_primary: bool = false

const MIN_BUTTON_SIZE: Vector2 = Vector2(200, 64)


func _ready() -> void:
	var theme: UITheme = UITheme.new()
	theme._post_init()

	if is_primary:
		add_theme_stylebox_override("normal", theme.stylebox_chunky_button_green_normal)
		add_theme_stylebox_override("hover", theme.stylebox_chunky_button_green_hover)
		add_theme_stylebox_override("pressed", theme.stylebox_chunky_button_green_pressed)
		add_theme_color_override("font_color", theme.COLOR_TEXT_LIGHT)
	else:
		add_theme_stylebox_override("normal", theme.stylebox_chunky_button_normal)
		add_theme_stylebox_override("hover", theme.stylebox_chunky_button_hover)
		add_theme_stylebox_override("pressed", theme.stylebox_chunky_button_pressed)
		add_theme_color_override("font_color", theme.COLOR_TEXT_DARK)

	add_theme_font_override("font", theme.font_title)
	custom_minimum_size = MIN_BUTTON_SIZE