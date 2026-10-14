extends Control
## Character selection and player-name entry.
##
## Two illustrated choices (a boy and a girl), a name field and START, laid out in
## landscape to match the reference illustration. Writes the chosen name and character
## through GameState (never SaveSystem directly), which persists them, then continues to
## the Player Hub. Re-entering the screen shows the saved choice rather than resetting it.

const TITLE_SCREEN_SCENE: String = "res://scenes/ui/TitleScreen.tscn"
## The hub is the landing screen after character creation, matching the reference flow:
## Title -> Choose your character -> Hub -> Map.
const HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"

## Exactly two choices, matching the reference: one boy and one girl.
const ROSTER: Array = [
	{"id": "boy", "name": "Boy"},
	{"id": "girl", "name": "Girl"},
]

@onready var back_button: Button = $BackButton
@onready var name_input: LineEdit = $NameInput
@onready var start_button: Button = $StartButton
@onready var boy_button: Button = $CharacterRow/BoyButton
@onready var girl_button: Button = $CharacterRow/GirlButton

var _selected_id: String = "boy"
var _selection_state: Dictionary = {"boy": false, "girl": false}
## PressFeedback overlay for each character card, kept so _refresh_cards() can drive the
## persistent selected ring. Dimming and lifting an invisible button changes nothing a
## learner can see, so the ring is what actually communicates the choice.
var _card_feedback: Dictionary = {}

func _is_selected(character_id: String) -> bool:
	return _selection_state.get(character_id, false)

func _set_selected(character_id: String, value: bool) -> void:
	_selection_state[character_id] = value


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	_install_background()
	_setup_transparent_controls()
	_style_buttons()

	back_button.pressed.connect(_on_back_pressed)
	name_input.text_changed.connect(_on_name_changed)
	start_button.pressed.connect(_on_start_pressed)
	boy_button.pressed.connect(_on_card_pressed.bind("boy"))
	girl_button.pressed.connect(_on_card_pressed.bind("girl"))

	# Restore a saved profile so returning here does not wipe the player's choices.
	_selected_id = GameState.character_id if GameState.character_id != "" else "boy"
	_selection_state["boy"] = (_selected_id == "boy")
	_selection_state["girl"] = (_selected_id == "girl")
	if GameState.player_name != "":
		name_input.text = GameState.player_name

	_refresh_cards()
	_refresh_start()


## Adds the complete reference illustration as the full-screen background.
##
## KEEP_ASPECT_COVERED: the reference is 1672x941 (1.777:1), within 0.001 of 16:9,
## so cover maps it onto the 1280x720 design viewport with a sub-pixel crop.
func _install_background() -> void:
	var backdrop: ColorRect = get_node_or_null("Backdrop") as ColorRect
	if backdrop == null:
		return
	var art: TextureRect = TextureRect.new()
	art.texture = preload("res://assets/art/backgrounds/character_select_reference.png")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(art)
	backdrop.add_child(art)


## Sets up transparent controls over the illustrated elements.
func _setup_transparent_controls() -> void:
	# Header and plaque are part of the reference image, no separate textures needed.
	# NameInput: transparent background so the illustration's field shows through.
	# Margins keep typed text inside the white field: the right margin clears the
	# painted pencil icon (reference X=1054..1091 of 1672).
	var field: StyleBoxFlat = StyleBoxFlat.new()
	field.bg_color = Color(1, 1, 1, 0)
	field.set_border_width_all(0)
	field.content_margin_left = 20
	field.content_margin_top = 2
	field.content_margin_bottom = 2
	field.content_margin_right = 48
	name_input.add_theme_stylebox_override("normal", field)
	name_input.add_theme_stylebox_override("focus", field.duplicate() as StyleBoxFlat)
	name_input.add_theme_font_override("font", UIKit.font_display_face())
	name_input.add_theme_color_override("font_color", Color(0.157, 0.090, 0.039))
	name_input.add_theme_color_override("caret_color", Color(0.106, 0.267, 0.129))
	name_input.add_theme_constant_override("caret_blink", true)
	# LineEdit's property is `alignment` (Label's is `horizontal_alignment`), and its text
	# is always vertically centred, so only the horizontal axis needs setting.
	name_input.alignment = HORIZONTAL_ALIGNMENT_CENTER


## Repaints the buttons with transparent styles so the illustration shows through.
func _style_buttons() -> void:
	# Named ui_theme, not theme: a local `theme` shadows Control.theme.
	var ui_theme: UITheme = UITheme.new()
	ui_theme._post_init()
	var display: Font = UIKit.font_display_face()

	# BACK button: transparent, text hidden (illustration has the text)
	back_button.flat = true
	back_button.custom_minimum_size = UIKit.svec(Vector2(132.0, 92.0))
	var back_style: StyleBoxFlat = StyleBoxFlat.new()
	back_style.bg_color = Color(0, 0, 0, 0)
	back_style.set_border_width_all(0)
	back_style.set_corner_radius_all(0)
	back_button.add_theme_stylebox_override("normal", back_style.duplicate())
	back_button.add_theme_stylebox_override("hover", back_style.duplicate())
	back_button.add_theme_stylebox_override("pressed", back_style.duplicate())
	back_button.add_theme_stylebox_override("hover_pressed", back_style.duplicate())
	back_button.add_theme_stylebox_override("disabled", back_style.duplicate())
	back_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	back_button.add_theme_font_override("font", display)
	back_button.add_theme_font_size_override("font_size", 0)
	PressFeedback.attach(back_button)

	# START button: transparent, text hidden (illustration has the text)
	start_button.flat = true
	start_button.custom_minimum_size = UIKit.svec(Vector2(300.0, 96.0))
	var start_style: StyleBoxFlat = StyleBoxFlat.new()
	start_style.bg_color = Color(0, 0, 0, 0)
	start_button.add_theme_stylebox_override("normal", start_style.duplicate())
	start_button.add_theme_stylebox_override("hover", start_style.duplicate())
	start_button.add_theme_stylebox_override("pressed", start_style.duplicate())
	start_button.add_theme_stylebox_override("hover_pressed", start_style.duplicate())
	start_button.add_theme_stylebox_override("disabled", start_style.duplicate())
	start_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	start_button.add_theme_font_override("font", display)
	start_button.add_theme_font_size_override("font_size", 0)
	PressFeedback.attach(start_button)

	# Character selection buttons: flat transparent. The chosen card is marked by the
	# shared PressFeedback selected ring rather than by a dim-and-lift, which a learner
	# cannot see on a button that draws nothing of its own.
	for pair: Array in [[boy_button, "boy"], [girl_button, "girl"]]:
		var btn: Button = pair[0] as Button
		var id: String = str(pair[1])
		btn.flat = true
		var btn_style: StyleBoxFlat = StyleBoxFlat.new()
		btn_style.bg_color = Color(0, 0, 0, 0)
		btn.add_theme_stylebox_override("normal", btn_style.duplicate())
		btn.add_theme_stylebox_override("hover", btn_style.duplicate())
		btn.add_theme_stylebox_override("pressed", btn_style.duplicate())
		btn.add_theme_stylebox_override("hover_pressed", btn_style.duplicate())
		btn.add_theme_stylebox_override("disabled", btn_style.duplicate())
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		_card_feedback[id] = PressFeedback.attach(btn)


func _on_card_pressed(character_id: String) -> void:
	_selected_id = character_id
	_refresh_cards()


func _refresh_cards() -> void:
	# Visual feedback for selection.
	#
	# The old dim-and-lift (modulate + a 1.02 scale) changed nothing a learner could see,
	# because both cards are transparent hit targets that draw nothing of their own. The
	# scale has been removed outright rather than kept as dead code: it also made the
	# selected card grow from a centred pivot, which pushed its top edge above the other
	# card's and broke the side-by-side alignment the reference illustration shows.
	# The visible signal is now the PressFeedback selected ring, so both cards stay at
	# full brightness: dimming an invisible button only ever dimmed the overlay rings,
	# which made the unselected card's hover state read as weaker for no reason.
	for key: String in ["boy", "girl"]:
		var btn: Button = get_node("CharacterRow/%sButton" % key.capitalize())
		if btn == null:
			continue
		var is_selected: bool = (key == _selected_id)
		_set_selected(key, is_selected)
		btn.scale = Vector2.ONE
		btn.modulate = Color.WHITE
		var feedback: PressFeedback = _card_feedback.get(key, null) as PressFeedback
		if feedback != null:
			feedback.set_selected(is_selected)


func _refresh_start() -> void:
	start_button.disabled = name_input.text.strip_edges().is_empty() or _selected_id.is_empty()


func _on_back_pressed() -> void:
	SceneRouter.goto_scene(TITLE_SCREEN_SCENE)


func _on_name_changed(_text: String) -> void:
	_refresh_start()


func _on_start_pressed() -> void:
	if not GameState.set_profile(name_input.text, _selected_id):
		return
	# set_profile already autosaves through the progression funnel.
	SceneRouter.goto_scene(HUB_SCENE)
