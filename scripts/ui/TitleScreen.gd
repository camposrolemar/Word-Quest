extends Control
## Title screen with PLAY, SETTINGS, CREDITS buttons.
##
## PLAY requests res://scenes/ui/CharacterSelect.tscn through the SceneRouter
## autoload. The guard that previously skipped navigation when the autoload was
## missing has been removed on purpose: a missing autoload must fail loudly, not
## degrade into a button that silently does nothing.

@onready var play_button: Button = $ButtonContainer/PlayButton
@onready var settings_button: Button = $ButtonContainer/SettingsButton
@onready var credits_button: Button = $ButtonContainer/CreditsButton

const CHARACTER_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"
const SETTINGS_SCENE: String = "res://scenes/ui/SettingsScreen.tscn"
const CREDITS_SCENE: String = "res://scenes/ui/CreditsScreen.tscn"


func _ready() -> void:
	play_button.pressed.connect(_on_play_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	credits_button.pressed.connect(_on_credits_pressed)
	# Restore a previous profile so CONTINUE is honest rather than decorative.
	refresh_continue_label()


func refresh_continue_label() -> void:
	if GameState.has_profile():
		play_button.text = "CONTINUE"
		play_button.tooltip_text = "Continue as %s" % GameState.player_name


func _on_play_pressed() -> void:
	SceneRouter.goto_scene(CHARACTER_SELECT_SCENE)


func _on_settings_pressed() -> void:
	SceneRouter.goto_scene(SETTINGS_SCENE)


func _on_credits_pressed() -> void:
	SceneRouter.goto_scene(CREDITS_SCENE)