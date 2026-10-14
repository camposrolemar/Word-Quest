extends Control
## Title screen: a single generated illustration with three transparent hit targets over it.
##
## The artwork (assets/art/backgrounds/title_reference_art.png, 1672x941) already contains
## the logo, the subtitle plaque, both children, the school and the PLAY / Settings / Credits
## boards with their lettering. This screen therefore draws no text and no button art of its
## own: overlaying live text on a painted board would double the lettering, and covering a
## painted board with a stylebox would hide the artwork the art direction depends on.
##
## PLAY requests res://scenes/ui/CharacterSelect.tscn through the SceneRouter autoload.
## The guard that previously skipped navigation when the autoload was missing has been
## removed on purpose: a missing autoload must fail loudly, not degrade into a button that
## silently does nothing.

@onready var play_button: Button = $ButtonContainer/PlayButton
@onready var settings_button: Button = $ButtonContainer/SmallButtons/SettingsButton
@onready var credits_button: Button = $ButtonContainer/SmallButtons/CreditsButton
@onready var backdrop: ColorRect = $SchoolBackdrop

const CHARACTER_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"
const SETTINGS_SCENE: String = "res://scenes/ui/SettingsScreen.tscn"
const CREDITS_SCENE: String = "res://scenes/ui/CreditsScreen.tscn"

## Corner radius of each painted board, used only by the hover/pressed highlight ring so the
## ring follows the art instead of drawing a rectangle over it.
const PLAY_RADIUS: int = 34
const CORNER_RADIUS: int = 28


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	_install_art()

	play_button.pressed.connect(_on_play_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	credits_button.pressed.connect(_on_credits_pressed)
	_style_hit_targets()
	refresh_continue_label()

	_animate_in()


## Adds the illustration as a full-screen layer.
##
## KEEP_ASPECT_COVERED, not SCALE: at 1672x941 the art is within 0.001 of 16:9, so cover
## costs a sub-pixel crop at 1280x720 and at 854x480, while SCALE would visibly stretch the
## school and the two children as the window aspect moved away from 16:9.
##
## MOUSE_FILTER_IGNORE is required, not cosmetic: this TextureRect covers the whole screen,
## so with the default STOP filter it would sit on top of all three hit targets and eat
## every click.
func _install_art() -> void:
	var art: TextureRect = TextureRect.new()
	art.texture = ArtLibrary.TITLE_ART
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(art)
	backdrop.add_child(art)


## Makes the hit targets invisible at rest and gives them feedback that does not hide the art.
##
## Every state -- normal, hover, pressed, focus and disabled -- is an empty stylebox, so
## the painted board is what the player sees: Godot still calls the empty stylebox's draw,
## which paints nothing over the illustration. The feedback itself is drawn by the shared
## PressFeedback overlay, which is the only mechanism that can show a state over art the
## button does not own.
##
## flat MUST stay false. Godot's Button only draws the normal/hover/pressed styleboxes when
## flat is false; with flat = true every one of those is skipped and only the focus ring
## still paints. It is kept false so the empty styleboxes behave exactly as they did when
## this screen authored its own gold rings by hand.
##
## PressFeedback supplies the gold focus ring, the hover ring, the darker pressed ring and
## the 0.97 press scale. Each board passes its own painted corner radius so the ring
## follows the art instead of drawing a rectangle over it.
func _style_hit_targets() -> void:
	for pair: Array in [
		[play_button, PLAY_RADIUS],
		[settings_button, CORNER_RADIUS],
		[credits_button, CORNER_RADIUS],
	]:
		var button: Button = pair[0] as Button
		var radius: int = int(pair[1])
		button.flat = false
		button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		# A held button is both hovered and pressed; Button prefers "hover_pressed" when
		# the theme defines it, so empty it too instead of letting the engine default paint
		# a grey box straight over the painted board.
		button.add_theme_stylebox_override("hover_pressed", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		# The boards carry their own lettering; any button text would print a second copy
		# straight over the painted one.
		button.text = ""
		button.icon = null
		PressFeedback.attach(button, radius)


## The artwork says PLAY, so this no longer rewrites the button text.
##
## It keeps the tooltip, which is the only place the saved profile can now be surfaced, and it
## keeps the method so existing callers do not break.
func refresh_continue_label() -> void:
	if GameState.has_profile():
		play_button.tooltip_text = "Continue as %s" % GameState.player_name
	else:
		play_button.tooltip_text = "Start the journey"
	settings_button.tooltip_text = "Settings"
	credits_button.tooltip_text = "Credits"


## The illustration settles in, then the three boards pop so the eye is led to PLAY.
##
## The scale tween is cosmetic only: Control scale does not change get_global_rect(), so
## hit-testing stays on the painted board while the button animates.
func _animate_in() -> void:
	var settle: Tween = create_tween()
	settle.tween_property(backdrop, "modulate:a", 1.0, 0.30).from(0.0)

	for button: Button in [settings_button, credits_button, play_button]:
		button.pivot_offset = button.size * 0.5
		var pop: Tween = create_tween()
		pop.tween_interval(0.24)
		pop.tween_property(button, "scale", Vector2.ONE, 0.30)\
			.from(Vector2(0.92, 0.92)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_play_pressed() -> void:
	SceneRouter.goto_scene(CHARACTER_SELECT_SCENE)


func _on_settings_pressed() -> void:
	SceneRouter.goto_scene(SETTINGS_SCENE)


func _on_credits_pressed() -> void:
	SceneRouter.goto_scene(CREDITS_SCENE)
