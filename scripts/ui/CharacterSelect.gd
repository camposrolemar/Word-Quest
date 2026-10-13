extends Control
## Character selection and player-name entry.
##
## Writes the chosen name and character through GameState (never SaveSystem directly),
## which persists them, then continues into the village map. Re-entering the screen shows
## the saved choice rather than resetting it.

const TITLE_SCREEN_SCENE: String = "res://scenes/ui/TitleScreen.tscn"
const MAP_SCENE: String = "res://scenes/ui/VillageMap.tscn"

const ROSTER: Array = [
	{"id": "ana", "name": "Ana"},
	{"id": "bino", "name": "Bino"},
	{"id": "carlo", "name": "Carlo"},
	{"id": "daisy", "name": "Daisy"},
]

@onready var back_button: Button = $BackButton
@onready var name_input: LineEdit = $NameInput
@onready var start_button: Button = $StartButton
@onready var character_row: HBoxContainer = $CharacterRow

var _selected_id: String = "ana"
var _cards: Dictionary = {}


func _ready() -> void:
	back_button.pressed.connect(_on_back_pressed)
	name_input.text_changed.connect(_on_name_changed)
	start_button.pressed.connect(_on_start_pressed)

	# Restore a saved profile so returning here does not wipe the player's choices.
	_selected_id = GameState.character_id if GameState.character_id != "" else "ana"
	if GameState.player_name != "":
		name_input.text = GameState.player_name

	for entry: Dictionary in ROSTER:
		var card: CharacterCard = CharacterCard.new()
		card.setup(str(entry["id"]), str(entry["name"]))
		card.pressed.connect(_on_card_pressed.bind(str(entry["id"])))
		character_row.add_child(card)
		_cards[str(entry["id"])] = card

	_refresh_cards()
	_refresh_start()


func _on_card_pressed(character_id: String) -> void:
	_selected_id = character_id
	_refresh_cards()


func _refresh_cards() -> void:
	for key: String in _cards:
		(_cards[key] as CharacterCard).set_selected(key == _selected_id)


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
	SceneRouter.goto_scene(MAP_SCENE)
