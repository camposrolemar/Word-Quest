extends Button
## Chunky rounded button with four visual states, matching the reference: cream for
## secondary actions, green for the primary one.
##
## The shapes are now the hand-authored 9-sliced button textures from assets/art/ui rather
## than StyleBoxFlat, so buttons carry the same thick carved contour as every other surface.
## `is_primary` keeps its original meaning, and callers that assign their own stylebox
## overrides still win.
##
## Button centres its text by default, so no alignment override is set: assigning a raw
## int to Button's typed HorizontalAlignment/VerticalAlignment property is a compile-time
## error in Godot 4.

@export var is_primary: bool = false

const MIN_BUTTON_SIZE: Vector2 = Vector2(200, 64)


func _ready() -> void:
	# Named ui_theme, not theme: a local `theme` shadows Button's inherited theme property.
	var ui_theme: UITheme = UITheme.new()
	ui_theme._post_init()

	var kind: String = "primary" if is_primary else ""
	var styles: Dictionary = ArtLibrary.button_styles(kind)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		if styles.has(state):
			add_theme_stylebox_override(state, styles[state])
		elif is_primary and state == "disabled":
			# Special light-mint disabled style for primary (green) buttons.
			add_theme_stylebox_override(state, ui_theme.stylebox_chunky_button_green_disabled)
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	# Green is a dark-on-light surface too, so both variants take dark ink rather than
	# the cream the old flat green needed.
	add_theme_color_override("font_color", ui_theme.COLOR_TEXT_DARK)
	add_theme_color_override("font_hover_color", ui_theme.COLOR_TEXT_DARK)
	add_theme_color_override("font_pressed_color", ui_theme.COLOR_TEXT_DARK)
	add_theme_color_override("font_focus_color", ui_theme.COLOR_TEXT_DARK)
	# High-contrast dark ink for the disabled state to ensure readability for children.
	# We use COLOR_TEXT_DARK directly to bypass any muted disabled overrides.
	add_theme_color_override("font_disabled_color", ui_theme.COLOR_TEXT_DARK)
	# Ensure the normal font color is also consistent.
	add_theme_color_override("font_color", ui_theme.COLOR_TEXT_DARK)

	add_theme_font_override("font", ui_theme.font_title)
	# Only fall back to MIN_BUTTON_SIZE. Overriding an authored size here silently resized
	# every button in a hand-laid-out screen back to 200x64, which is what pushed the
	# title screen's corner buttons out of their row.
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = MIN_BUTTON_SIZE

	# Shared press scale, hover ring and keyboard focus ring, so this component matches
	# every other button in the game rather than being the one that feels different.
	PressFeedback.attach(self)
