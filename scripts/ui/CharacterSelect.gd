extends Control
## Character Select STUB — minimal scene for the Step 1 navigation test.
## Step 2 replaces this with the full character-selection implementation.
##
## BACK requests res://scenes/ui/TitleScreen.tscn through the SceneRouter
## autoload, with no silent-skip guard.

@onready var back_button: Button = $BackButton
@onready var name_input: LineEdit = $NameInput
@onready var start_button: Button = $StartButton

const TITLE_SCREEN_SCENE: String = "res://scenes/ui/TitleScreen.tscn"


func _ready() -> void:
	back_button.pressed.connect(_on_back_pressed)
	name_input.text_changed.connect(_on_name_changed)
	start_button.pressed.connect(_on_start_pressed)


func _on_back_pressed() -> void:
	SceneRouter.goto_scene(TITLE_SCREEN_SCENE)


func _on_name_changed(text: String) -> void:
	start_button.disabled = text.strip_edges().is_empty()


func _on_start_pressed() -> void:
	print("[CharacterSelect STUB] START MY JOURNEY pressed, name: '%s'." % name_input.text.strip_edges())
	# Step 2 will save player_name / character_id and continue to the Hub.