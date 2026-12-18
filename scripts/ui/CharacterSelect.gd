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
var _name_prompt_default: String = ""
var _was_new_profile: bool = false
## Router destination progress (Phase 12D-A): fraction of _setup_3d_world()
## actually completed. SceneRouter polls get_loading_progress() and keeps
## the loading overlay up until this reaches 1.0, so the empty gray
## SubViewport is never revealed before the world and both previews exist.
## Phase 12E: it no longer waits for the hub village's full build; see
## _setup_3d_world().
var _loading_progress: float = 0.0

func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)

	# UI and interactions first: the name field and card buttons are usable
	# immediately, while the village backdrop and 3D previews (seconds of
	# synchronous build on low-end Android) assemble across following frames
	# in _setup_3d_world() instead of freezing the transition behind a card.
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
	print("[WQ-PERF] stage=character_select_ready t_ms=%d" % Time.get_ticks_msec())
	_setup_3d_world()

## Obtains the VillageWorld PackedScene without a synchronous load (Phase
## 12B): joins the title screen's threaded prewarm when one is running and
## waits yielded frames for it, so the loading overlay stays responsive.
## Falls back to a direct load only if prewarming failed or timed out.
func _obtain_village_scene() -> PackedScene:
	if SceneRouter.is_scene_prewarmed(VILLAGE_WORLD_SCENE):
		return ResourceLoader.load(VILLAGE_WORLD_SCENE) as PackedScene
	if not SceneRouter.is_prewarm_in_progress(VILLAGE_WORLD_SCENE):
		SceneRouter.prewarm_scene(VILLAGE_WORLD_SCENE)
	var waited: int = 0
	while waited < 480 \
			and not SceneRouter.is_scene_prewarmed(VILLAGE_WORLD_SCENE) \
			and SceneRouter.is_prewarm_in_progress(VILLAGE_WORLD_SCENE):
		await get_tree().process_frame
		waited += 1
		if not is_inside_tree():
			return null
	if SceneRouter.is_scene_prewarmed(VILLAGE_WORLD_SCENE):
		return ResourceLoader.load(VILLAGE_WORLD_SCENE) as PackedScene
	push_warning("CharacterSelect: VillageWorld prewarm not ready after wait; falling back to direct load.")
	return load(VILLAGE_WORLD_SCENE) as PackedScene


## SceneRouter destination-progress interface: monotonic fraction of this
## screen's 3D setup that has genuinely completed (0.15 village obtained,
## 0.30 instantiated, 0.70 boy preview, 0.90 girl preview, 1.0 painted).
## Failure exits report 1.0 so the overlay can never strand the learner
## behind a permanently black card.
func get_loading_progress() -> float:
	return _loading_progress


func _set_loading_progress(frac: float) -> void:
	_loading_progress = maxf(_loading_progress, clampf(frac, 0.0, 1.0))


func _setup_3d_world() -> void:
	# Runs as a coroutine: yields so the already-painted UI (and the router's
	# loading card, while it is still up) stays responsive between the heavy
	# synchronous steps below. VillageWorld hub_mode additionally slices its
	# own scenery build across frames in windowed play.
	await get_tree().process_frame
	if not is_inside_tree():
		_set_loading_progress(1.0)
		return
	var viewport = $ViewportContainer/SubViewport

	# 1. Instantiate the world explicitly. The PackedScene comes from the
	# title screen's threaded prewarm when ready (Phase 12B); obtaining it
	# waits yielded frames instead of blocking on a synchronous load().
	var world_scene: PackedScene = await _obtain_village_scene()
	if world_scene == null or not is_inside_tree():
		_set_loading_progress(1.0)
		return
	_set_loading_progress(0.15)
	# Warm the hub PackedScene while the learner picks a character. Requested here,
	# not in _ready(): the router holds one prewarm slot and the title screen chains
	# the village prewarm into it, so an earlier hub request was refused and START
	# MY JOURNEY paid the whole hub load (measured 2.3 s). The village is in hand now.
	# Windowed only (headless tests drive transitions themselves).
	if DisplayServer.get_name() != "headless" and not Engine.is_editor_hint():
		SceneRouter.prewarm_scene(HUB_SCENE)
	village = world_scene.instantiate()
	# Free the default gameplay player before entering the tree, so hub_mode is
	# already true when _enter_tree runs (mirrors PlayerHub._build_village_backdrop).
	var default_player = village.get_node_or_null("Player")
	if default_player != null:
		default_player.free()
	village.hub_mode = true
	viewport.add_child(village)

	# 2. Setup Selection Camera (before previews, so sliced village frames
	# already render from the selection viewpoint)
	var cam = Camera3D.new()
	cam.name = "SelectionCamera"
	cam.position = Vector3(0.0, 1.0, 4.6)
	cam.rotation_degrees = Vector3(-6, 0, 0)
	cam.fov = 50.0
	cam.current = true
	village.add_child(cam)
	_set_loading_progress(0.30)

	# 3. Create Previews on separate frames (each _build_model is synchronous;
	# the first also pays the one-time animation-library synthesis).
	boy_preview = _create_preview("boy", Vector3(-1.7, PREVIEW_FOOT_LIFT, 0.0))
	_set_loading_progress(0.70)
	await get_tree().process_frame
	if not is_inside_tree():
		_set_loading_progress(1.0)
		return
	girl_preview = _create_preview("girl", Vector3(1.7, PREVIEW_FOOT_LIFT, 0.0))
	_set_loading_progress(0.90)
	# Final readiness (Phase 12E). Waiting for the hub village's whole 39-step
	# build (Phase 12D-A) kept the loading card up for about six seconds on the
	# measured desktop run. The village keeps building behind the cards at
	# BUILD_FRAME_BUDGET_MS per frame, so only the one thing 12D-A actually
	# protected is waited for here: two yielded frames, after which the
	# SubViewport has painted its sky, ground and both previews. Waiting on a
	# build flag instead would either stall the screen or reveal it before the
	# first paint -- the empty gray viewport 12D-A fixed.
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		_set_loading_progress(1.0)
		return
	_set_loading_progress(1.0)
	print("[WQ-PERF] stage=character_select_world_ready t_ms=%d" % Time.get_ticks_msec())

func _create_preview(id: String, pos: Vector3) -> Player3D:
	var player_script = load(PLAYER_3D_SCRIPT)
	var player = CharacterBody3D.new()
	player.set_script(player_script)
	player.name = "Preview" + id.capitalize()
	player.position = pos
	
	# Configure before adding so _ready() builds the correct model/skin/scale.
	# Called through the loaded script resource (Phase 12B): naming the
	# VillageWorld class here would drag its whole compile graph into this
	# scene's threaded load; the script is compiled by the time previews run.
	var village_script: GDScript = load("res://scripts/gameplay/village_world.gd") as GDScript
	village_script.configure_avatar(player, id)
	player.model_scale = 0.45
	player.simulate_physics = false
	player.analyze_gait = false

	village.add_child(player)
	
	_play_idle(player)
	return player

func _play_idle(player: Player3D) -> void:
	# Wait a frame to ensure _build_model() has finished
	await get_tree().process_frame
	if player == null or not is_instance_valid(player):
		return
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
	var prompt: Label = $UI_Layer/NamePrompt
	if prompt != null:
		_name_prompt_default = prompt.text
	SceneRouter.scene_change_failed.connect(_on_scene_change_failed)

func _style_ui() -> void:
	var display_font = UIKit.font_display_face()
	# Instruction banner: solid golden-cream panel, dark-brown text, thick border + soft shadow.
	var header = $UI_Layer/Header
	var banner_box: StyleBoxFlat = StyleBoxFlat.new()
	banner_box.bg_color = UITheme.COLOR_TAN_SECONDARY
	banner_box.border_color = UITheme.COLOR_WOOD_DARK
	banner_box.set_border_width_all(5)
	banner_box.set_corner_radius_all(20)
	banner_box.shadow_color = Color(0.12, 0.08, 0.04, 0.28)
	banner_box.shadow_size = 8
	banner_box.shadow_offset = Vector2(0.0, 4.0)
	banner_box.content_margin_left = 36.0
	banner_box.content_margin_right = 36.0
	banner_box.content_margin_top = 16.0
	banner_box.content_margin_bottom = 14.0
	header.add_theme_stylebox_override("panel", banner_box)
	var banner_text = $UI_Layer/Header/BannerText
	banner_text.add_theme_constant_override("separation", int(UIKit.px(6.0)))
	var main_text: Label = $UI_Layer/Header/BannerText/MainText
	main_text.add_theme_font_override("font", display_font)
	main_text.add_theme_font_size_override("font_size", UIKit.sfont(48))
	main_text.add_theme_color_override("font_color", UITheme.COLOR_WOOD_DARKEST)
	var instruction_text: Label = $UI_Layer/Header/BannerText/InstructionText
	instruction_text.add_theme_font_override("font", display_font)
	instruction_text.add_theme_font_size_override("font_size", UIKit.sfont(28))
	instruction_text.add_theme_color_override("font_color", UITheme.COLOR_WOOD_DARKEST)
	var name_prompt: Label = $UI_Layer/NamePrompt
	name_prompt.add_theme_font_override("font", display_font)
	name_prompt.add_theme_font_size_override("font_size", 24)
	name_prompt.add_theme_color_override("font_color", Color(0.18, 0.12, 0.07))
	var prompt_bg: StyleBoxFlat = StyleBoxFlat.new()
	prompt_bg.bg_color = Color(0.914, 0.875, 0.784)
	prompt_bg.border_color = Color(0.286, 0.239, 0.188)
	prompt_bg.set_border_width_all(2)
	prompt_bg.set_corner_radius_all(10)
	prompt_bg.content_margin_left = 16.0
	prompt_bg.content_margin_right = 16.0
	prompt_bg.content_margin_top = 6.0
	prompt_bg.content_margin_bottom = 6.0
	name_prompt.add_theme_stylebox_override("normal", prompt_bg)
	name_prompt.offset_top -= 8.0
	name_prompt.offset_bottom -= 8.0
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
	# Selecting a character completes one of START's two requirements. Without
	# this refresh, entering the name first and then tapping a card leaves START
	# disabled, so every subsequent tap is silently ignored on desktop and Android.
	_refresh_start_button()

func _refresh_selection_visuals() -> void:
	_selection_state["boy"] = (_selected_id == "boy")
	_selection_state["girl"] = (_selected_id == "girl")
	boy_button.text = "BOY ✓" if _selected_id == "boy" else "BOY"
	girl_button.text = "GIRL ✓" if _selected_id == "girl" else "GIRL"
	boy_button.modulate = Color.WHITE if _selected_id == "boy" else Color(0.92, 0.92, 0.92)
	girl_button.modulate = Color.WHITE if _selected_id == "girl" else Color(0.92, 0.92, 0.92)

func _refresh_start_button() -> void:
	var name_valid: bool = not name_input.text.strip_edges().is_empty()
	var char_valid: bool = not _selected_id.is_empty()
	start_button.disabled = not (name_valid and char_valid)

func _on_name_changed(_text: String) -> void:
	var prompt: Label = $UI_Layer/NamePrompt
	if prompt != null and not _name_prompt_default.is_empty():
		prompt.text = _name_prompt_default
	_refresh_start_button()


func _on_scene_change_failed(path: String) -> void:
	if path != HUB_SCENE:
		return
	SceneRouter.clear_detach_candidate(village)
	start_button.disabled = false
	_show_start_feedback()


func _show_start_feedback() -> void:
	var prompt: Label = $UI_Layer/NamePrompt
	if prompt != null:
		prompt.text = "Could not continue — please tap START again."

func _on_back_pressed() -> void:
	SceneRouter.goto_scene(TITLE_SCREEN_SCENE)

func _on_start_pressed() -> void:
	var name_text: String = name_input.text.strip_edges()
	if name_text.is_empty():
		# This is a fallback; the button should be disabled.
		return
	start_button.disabled = true
	# A genuinely new player is one whose name or character differs from the saved
	# profile (or where no saved profile existed). Reset progress in that case so a
	# new character never inherits a previous player's stars, XP or completed sessions.
	var is_new_player: bool = _was_new_profile \
		or name_text != _saved_name \
		or CharacterProfiles.normalize_id(_selected_id) != CharacterProfiles.normalize_id(_saved_char)
	if is_new_player:
		GameState.reset_progress()
	var character: String = CharacterProfiles.normalize_id(_selected_id)
	print("[WQ-START] CharacterSelect START id=%s new=%s" % [character, str(is_new_player)])
	if not GameState.set_profile(name_text, character):
		push_warning("[CharacterSelect] Profile updated in memory but could not be saved.")
		start_button.disabled = false
		return
	if not GameState.save_progress():
		push_warning("[CharacterSelect] Profile updated in memory but could not be saved.")
	if village != null and is_instance_valid(village):
		SceneRouter.register_detach_candidate(village)
	if not SceneRouter.goto_scene_faded(HUB_SCENE):
		SceneRouter.clear_detach_candidate(village)
		start_button.disabled = false
		_show_start_feedback()
