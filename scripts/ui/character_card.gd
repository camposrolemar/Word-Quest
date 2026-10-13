class_name CharacterCard
extends Button
## One selectable character card: portrait, name and a selected state.
##
## Presentation only. It reports its own selection upward; it never touches progression.

var character_id: String = "ana"
var display_name: String = "Ana"
var selected: bool = false

@onready var _avatar: CharacterAvatar = null
@onready var _name_label: Label = null


func setup(id: String, label_text: String) -> void:
	character_id = id
	display_name = label_text
	if _avatar != null:
		_avatar.setup(character_id)
	if _name_label != null:
		_name_label.text = display_name
	_refresh()


func _ready() -> void:
	custom_minimum_size = Vector2(180, 210)
	focus_mode = Control.FOCUS_NONE
	clip_contents = true

	var column: VBoxContainer = VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 8.0
	column.offset_top = 8.0
	column.offset_right = -8.0
	column.offset_bottom = -8.0
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)

	_avatar = CharacterAvatar.new()
	_avatar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_avatar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_avatar)

	_name_label = Label.new()
	_name_label.text = display_name
	_name_label.add_theme_font_override("font", UIKit._font(UIKit.FONT_TITLE))
	_name_label.add_theme_font_size_override("font_size", 24)
	_name_label.add_theme_color_override("font_color", UITheme.COLOR_WOOD_DARK)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_name_label)

	_avatar.setup(character_id)
	_refresh()


func set_selected(value: bool) -> void:
	if selected == value:
		return
	selected = value
	_refresh()


func _refresh() -> void:
	var style: UITheme = UITheme.new()
	style._post_init()
	if selected:
		add_theme_stylebox_override("normal", style.stylebox_chunky_button_green_normal)
		add_theme_stylebox_override("hover", style.stylebox_chunky_button_green_hover)
		add_theme_stylebox_override("pressed", style.stylebox_chunky_button_green_pressed)
		self_modulate = Color(1, 1, 1, 1)
	else:
		add_theme_stylebox_override("normal", style.stylebox_chunky_button_normal)
		add_theme_stylebox_override("hover", style.stylebox_chunky_button_hover)
		add_theme_stylebox_override("pressed", style.stylebox_chunky_button_pressed)
		self_modulate = Color(0.92, 0.92, 0.92, 1)
