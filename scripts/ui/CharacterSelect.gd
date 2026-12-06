extends Control
## Character selection and player-name entry.
##
## Uses a 3D village backdrop with real-time previews of the Boy and Girl characters.
## Writes the chosen name and character through GameState, then continues to the Player Hub,
## which is the way into the 3D village. Day 1 HOME is entered from the village itself.

const TITLE_SCREEN_SCENE: String = "res://scenes/ui/TitleScreen.tscn"
const HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"
const VILLAGE_WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const PLAYER_3D_SCRIPT: String = "res://scripts/gameplay/player/player_3d.gd"
## Preview-only lift. The visible road surface sits at y = 0.030, while the Kenney shoe sole
## bottoms out at y = 0.0003 when the preview root is at 0. Lifting by 0.018 keeps the soles
## slightly embedded in the asphalt (no floating gap) instead of sinking ~3 cm into it.
const PREVIEW_FOOT_LIFT: float = 0.018

@onready var back_button: Button = $UI_Layer/BackButton
@onready var name_input: LineEdit = $UI_Layer/NameInput
@onready var start_button: Button = $UI_Layer/StartButton
@onready var boy_button: Button = $UI_Layer/BoyButton
@onready var girl_button: Button = $UI_Layer/GirlButton

var village: Node3D = null
var boy_preview: Player3D = null
var girl_preview: Player3D = null

var _selected_id: String = ""
var _selection_state: Dictionary = {"boy": false, "girl": false}
var _saved_name: String = ""
var _saved_char: String = ""
var _was_new_profile: bool = false

func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	
	_setup_3d_world()
	_setup_interactions()
	_style_ui()

	# Restore saved profile
	var has_valid_name: bool = not GameState.player_name.strip_edges().is_empty()
	var has_valid_char: bool = not GameState.character_id.strip_edges().is_empty()

	if has_valid_name and has_valid_char:
		# Full profile restoration
		_selected_id = CharacterProfiles.normalize_id(GameState.character_id)
		name_input.text = GameState.player_name
		_saved_name = GameState.player_name
		_saved_char = GameState.character_id
	else:
		# Incomplete or new profile: start fresh
		_selected_id = ""
		name_input.text = ""
		_was_new_profile = true
		_saved_name = ""
		_saved_char = ""

	_selection_state["boy"] = (_selected_id == "boy")
	_selection_state["girl"] = (_selected_id == "girl")
	
	_refresh_selection_visuals()
	_refresh_start_button()

func _setup_3d_world() -> void:
	var viewport = $ViewportContainer/SubViewport
	
	# 1. Instantiate the world explicitly
	var world_scene = load(VILLAGE_WORLD_SCENE)
	village = world_scene.instantiate()
	# Free the default gameplay player before entering the tree, so hub_mode is
	# already true when _enter_tree runs (mirrors PlayerHub._build_village_backdrop).
	var default_player = village.get_node_or_null("Player")
	if default_player != null:
		default_player.free()
	village.hub_mode = true
	viewport.add_child(village)
	
	# 2. Create Previews
	boy_preview = _create_preview("boy", Vector3(-1.7, PREVIEW_FOOT_LIFT, 0.0))
	girl_preview = _create_preview("girl", Vector3(1.7, PREVIEW_FOOT_LIFT, 0.0))
	
	# 3. Setup Selection Camera
	var cam = Camera3D.new()
	cam.name = "SelectionCamera"
	cam.position = Vector3(0.0, 1.0, 4.6)
	cam.rotation_degrees = Vector3(-6, 0, 0)
	cam.fov = 50.0
	cam.current = true
	village.add_child(cam)

func _create_preview(id: String, pos: Vector3) -> Player3D:
	var player_script = load(PLAYER_3D_SCRIPT)
	var player = CharacterBody3D.new()
	player.set_script(player_script)
	player.name = "Preview" + id.capitalize()
	player.position = pos
	
	# Configure before adding so _ready() builds the correct model/skin/scale.
	VillageWorld.configure_avatar(player, id)
	player.model_scale = 0.45
	player.simulate_physics = false

	village.add_child(player)
	
	_play_idle(player)
	return player

func _play_idle(player: Player3D) -> void:
	# Wait a frame to ensure _build_model() has finished
	await get_tree().process_frame
	var anim_player: AnimationPlayer = player.get_node_or_null("Model/PrototypeAnimPlayer")
	if anim_player == null:
		return
	var idle_clip: String = _find_idle_clip(anim_player)
	if idle_clip.is_empty():
		return
	# The walk synthesis poses the Kenney foot-roll and toe controls, and the Idle clip has
	# no tracks for them. Without clearing those poses first, the preview keeps the synthesis
	# values and both characters look frozen mid-step. Reset the animated poses so every bone
	# Idle does not drive sits at rest, then apply the idle pose immediately (no T-pose flash).
	var skeleton: Skeleton3D = _find_skeleton(player)
	anim_player.stop()
	if skeleton != null:
		skeleton.reset_bone_poses()
	anim_player.play(idle_clip)
	anim_player.seek(0.0, true)


## Packs prefix imported clip names ("Root|Idle"), so match on the last segment like Player3D.
func _find_idle_clip(anim_player: AnimationPlayer) -> String:
	var library: AnimationLibrary = anim_player.get_animation_library("")
	if library == null:
		return ""
	for clip_id: String in library.get_animation_list():
		var short: String = clip_id
		var separator: int = clip_id.rfind("|")
		if separator >= 0:
			short = clip_id.substr(separator + 1)
		if Player3D.IDLE_CLIPS.has(short):
			return clip_id
	return ""


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton(child)
		if found != null:
			return found
	return null


func _setup_interactions() -> void:
	back_button.pressed.connect(_on_back_pressed)
	name_input.text_changed.connect(_on_name_changed)
	start_button.pressed.connect(_on_start_pressed)
	boy_button.pressed.connect(_on_card_pressed.bind("boy"))
	girl_button.pressed.connect(_on_card_pressed.bind("girl"))

func _style_ui() -> void:
	var display_font = UIKit.font_display_face()
	var header = $UI_Layer/Header
	header.add_theme_font_override("font", display_font)
	header.add_theme_font_size_override("font_size", 34)
	var name_prompt: Label = $UI_Layer/NamePrompt
	name_prompt.add_theme_font_override("font", display_font)
	name_prompt.add_theme_font_size_override("font_size", 22)
	name_prompt.add_theme_color_override("font_color", Color(0.18, 0.12, 0.07))
	name_input.add_theme_font_override("font", display_font)
	name_input.add_theme_color_override("font_color", Color(0.12, 0.07, 0.02))
	name_input.add_theme_font_size_override("font_size", 22)
	start_button.text = "START MY JOURNEY"
	start_button.add_theme_font_override("font", display_font)
	start_button.add_theme_font_size_override("font_size", 24)
	# Overriding the disabled color here as well to guarantee it hits the target.
	start_button.add_theme_color_override("font_disabled_color", Color(0.18, 0.12, 0.06))
	for btn in [boy_button, girl_button]:
		btn.add_theme_font_override("font", display_font)
		btn.add_theme_font_size_override("font_size", 24)

func _on_card_pressed(character_id: String) -> void:
	_selected_id = character_id
	_refresh_selection_visuals()

func _refresh_selection_visuals() -> void:
	_selection_state["boy"] = (_selected_id == "boy")
	_selection_state["girl"] = (_selected_id == "girl")
	boy_button.text = "BOY ✓" if _selected_id == "boy" else "BOY"
	girl_button.text = "GIRL ✓" if _selected_id == "girl" else "GIRL"
	boy_button.modulate = Color.WHITE if _selected_id == "boy" else Color(0.7, 0.7, 0.7)
	girl_button.modulate = Color.WHITE if _selected_id == "girl" else Color(0.7, 0.7, 0.7)

func _refresh_start_button() -> void:
	var name_valid: bool = not name_input.text.strip_edges().is_empty()
	var char_valid: bool = not _selected_id.is_empty()
	start_button.disabled = not (name_valid and char_valid)

func _on_name_changed(_text: String) -> void:
	_refresh_start_button()

func _on_back_pressed() -> void:
	SceneRouter.goto_scene(TITLE_SCREEN_SCENE)

func _on_start_pressed() -> void:
	var name_text: String = name_input.text.strip_edges()
	if name_text.is_empty():
		# This is a fallback; the button should be disabled.
		return
	# A genuinely new player is one whose name or character differs from the saved
	# profile (or where no saved profile existed). Reset progress in that case so a
	# new character never inherits a previous player's stars, XP or completed sessions.
	var is_new_player: bool = _was_new_profile \
		or name_text != _saved_name \
		or CharacterProfiles.normalize_id(_selected_id) != CharacterProfiles.normalize_id(_saved_char)
	if is_new_player:
		GameState.reset_progress()
	var character: String = CharacterProfiles.normalize_id(_selected_id)
	if not GameState.set_profile(name_text, character):
		push_warning("[CharacterSelect] Profile updated in memory but could not be saved.")
		return
	if not GameState.save_progress():
		push_warning("[CharacterSelect] Profile updated in memory but could not be saved.")
	SceneRouter.goto_scene_faded(HUB_SCENE)
