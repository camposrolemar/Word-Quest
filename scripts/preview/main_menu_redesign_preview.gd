extends Control
## Isolated redesign preview for PlayerHub. Production scripts and scenes are not changed.
## Reads the live profile/progression and points controls at the existing destinations.

const MAP_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const PROGRESS_SCENE: String = "res://scenes/ui/MyProgressScreen.tscn"
const TASK_SCENE: String = "res://scenes/ui/InProgressScreen.tscn"
const SETTINGS_SCENE: String = "res://scenes/ui/SettingsScreen.tscn"
const HOME_SCENE: String = "res://scenes/ui/TitleScreen.tscn"

var _name_label: Label
var _level_label: Label
var _stars_label: Label
var _hearts_label: Label
var _xp_label: Label
var _xp_fill: ColorRect
var _mission_label: Label
var _task_button: Button
var _rewards_overlay: Control
var _map_button: Button
var _header_map_button: Button
var _wide_body: HBoxContainer
var _compact_scroll: ScrollContainer
var _compact_summary: Label
var _compact_mission: Label
var _compact_character: TextureRect
var _compact: bool = false
## Preview-only harness state: --capture=<path> writes a PNG of this screen and --test
## drives the real controls. Never active in a normal run.
var _capture_path: String = ""
var _run_test: bool = false
var _navigation_log: Array[String] = []
var _test_failures: int = 0


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			_capture_path = argument.substr(10)
		elif argument == "--test":
			_run_test = true
	# Read a saved profile only when GameState has not already loaded one; this does not write.
	if not GameState.has_profile() and SaveSystem.has_save():
		GameState.apply_save(SaveSystem.read_save())
	if GameState.character_id.strip_edges().is_empty():
		_build_no_profile()
		if not _capture_path.is_empty() or _run_test:
			_preview_check()
		return
	_build_preview()
	_refresh_data()
	GameState.progression_changed.connect(_refresh_data)
	GameState.profile_changed.connect(_refresh_data)
	resized.connect(_on_resized)
	if not _capture_path.is_empty() or _run_test:
		_preview_check()


func _build_preview() -> void:
	var background: TextureRect = TextureRect.new()
	background.texture = ArtLibrary.BG_SCHOOL
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(background)
	add_child(background)
	var wash: ColorRect = ColorRect.new()
	wash.color = Color(0.94, 0.96, 0.84, 0.36)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(wash)
	add_child(wash)

	var margin: MarginContainer = MarginContainer.new()
	margin.name = "PageMargin"
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", int(UIKit.px(42.0)))
	margin.add_theme_constant_override("margin_right", int(UIKit.px(42.0)))
	margin.add_theme_constant_override("margin_top", int(UIKit.px(24.0)))
	margin.add_theme_constant_override("margin_bottom", int(UIKit.px(24.0)))
	add_child(margin)
	var page: VBoxContainer = VBoxContainer.new()
	page.name = "Page"
	page.add_theme_constant_override("separation", int(UIKit.px(14.0)))
	margin.add_child(page)
	page.add_child(_build_header())

	_wide_body = HBoxContainer.new()
	_wide_body.name = "WideBody"
	_wide_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_wide_body.add_theme_constant_override("separation", int(UIKit.px(22.0)))
	page.add_child(_wide_body)
	# The left column scrolls only when a short wide window cannot show it whole, so a
	# 1100x650 laptop never clips the quick links while 1280x720 shows everything at once.
	var left_scroll: ScrollContainer = ScrollContainer.new()
	left_scroll.name = "LeftScroll"
	left_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_scroll.size_flags_stretch_ratio = 1.08
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UIKit.style_scrollbar(left_scroll)
	_wide_body.add_child(left_scroll)
	var left: VBoxContainer = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", int(UIKit.px(14.0)))
	left_scroll.add_child(left)
	left.add_child(_build_profile())
	left.add_child(_build_actions())
	left.add_child(_build_quick_links())
	var right: Control = _build_character_stage()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 0.92
	_wide_body.add_child(right)
	_rewards_overlay = _build_rewards_overlay()
	add_child(_rewards_overlay)
	_build_compact_layout()
	_on_resized()


func _build_header() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "Header"
	row.custom_minimum_size = Vector2(0.0, UIKit.px(74.0))
	row.add_theme_constant_override("separation", int(UIKit.px(12.0)))
	var home: Button = Button.new()
	home.name = "HomeButton"
	home.tooltip_text = "Back to the title screen"
	home.custom_minimum_size = Vector2(maxf(UIKit.px(88.0), 56.0), maxf(UIKit.px(88.0), 56.0))
	home.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	home.icon = ArtLibrary.UI_ICON_HOME
	home.add_theme_constant_override("icon_max_width", int(UIKit.px(44.0)))
	home.focus_mode = Control.FOCUS_ALL
	home.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_styles(home, "secondary")
	home.pressed.connect(_navigate.bind(HOME_SCENE))
	PressFeedback.attach(home)
	row.add_child(home)
	var title_stack: VBoxContainer = VBoxContainer.new()
	title_stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_stack.add_theme_constant_override("separation", 0)
	row.add_child(title_stack)
	var title: Label = UIKit.display_label("WORD QUEST", 31, UITheme.COLOR_TEXT_DARK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_stack.add_child(title)
	var subtitle: Label = UIKit.body_medium_label("Secret Sentence Mission", 18, true)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_stack.add_child(subtitle)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_header_map_button = _small_button("ADVENTURE MAP", ArtLibrary.UI_ICON_MAP, MAP_SCENE, false)
	_header_map_button.name = "AdventureMapButton"
	_header_map_button.custom_minimum_size = Vector2(maxf(UIKit.px(230.0), 150.0), maxf(UIKit.px(88.0), 56.0))
	row.add_child(_header_map_button)
	return row


func _build_profile() -> Control:
	var panel: PanelContainer = _card(Color(0.99, 0.97, 0.88))
	panel.name = "ProfileCard"
	panel.custom_minimum_size = Vector2(0.0, UIKit.px(138.0))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(15.0)))
	panel.add_child(row)
	var avatar: TextureRect = ArtLibrary.sprite(ArtLibrary.portrait(GameState.character_id), Vector2(UIKit.px(88.0), UIKit.px(88.0)))
	avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(avatar)
	var details: VBoxContainer = VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details.add_theme_constant_override("separation", int(UIKit.px(5.0)))
	row.add_child(details)
	_name_label = UIKit.display_label("", 25, UITheme.COLOR_TEXT_DARK)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	details.add_child(_name_label)
	var stats: HBoxContainer = HBoxContainer.new()
	stats.add_theme_constant_override("separation", int(UIKit.px(17.0)))
	details.add_child(stats)
	_level_label = UIKit.body_medium_label("", 17, true)
	stats.add_child(_level_label)
	_stars_label = UIKit.body_medium_label("", 17, true)
	stats.add_child(_stats_item(ArtLibrary.UI_STAR, _stars_label))
	_hearts_label = UIKit.body_medium_label("", 17, true)
	stats.add_child(_stats_item(ArtLibrary.UI_HEART, _hearts_label))
	var xp_row: HBoxContainer = HBoxContainer.new()
	xp_row.add_theme_constant_override("separation", int(UIKit.px(9.0)))
	details.add_child(xp_row)
	var track: Panel = Panel.new()
	track.custom_minimum_size = Vector2(0.0, UIKit.px(15.0))
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track_style: StyleBoxFlat = StyleBoxFlat.new()
	track_style.bg_color = Color(0.87, 0.81, 0.67)
	track_style.set_corner_radius_all(8)
	track.add_theme_stylebox_override("panel", track_style)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_row.add_child(track)
	_xp_fill = ColorRect.new()
	_xp_fill.color = UITheme.COLOR_GREEN_PRIMARY
	_xp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_fill.anchor_right = 0.0
	_xp_fill.anchor_bottom = 1.0
	_xp_fill.offset_left = 2.0
	_xp_fill.offset_top = 2.0
	_xp_fill.offset_bottom = -2.0
	track.add_child(_xp_fill)
	_xp_label = UIKit.body_medium_label("", 15, true)
	xp_row.add_child(_xp_label)
	return panel


func _stats_item(icon: Texture2D, value: Label) -> Control:
	var item: HBoxContainer = HBoxContainer.new()
	item.add_theme_constant_override("separation", int(UIKit.px(4.0)))
	item.add_child(ArtLibrary.sprite(icon, Vector2(UIKit.px(22.0), UIKit.px(22.0))))
	item.add_child(value)
	return item


func _build_actions() -> Control:
	var panel: PanelContainer = _card(Color(1.0, 0.98, 0.91))
	panel.name = "ActionCard"
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(9.0)))
	panel.add_child(column)
	var heading: Label = UIKit.display_label("READY FOR YOUR NEXT QUEST?", 22, UITheme.COLOR_TEXT_DARK)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(heading)
	_map_button = Button.new()
	_map_button.name = "ContinueAdventureButton"
	_map_button.text = "CONTINUE ADVENTURE"
	_map_button.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(96.0), 64.0))
	_map_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_button.focus_mode = Control.FOCUS_ALL
	_map_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_map_button.add_theme_font_override("font", UIKit.font_display_face())
	_map_button.add_theme_font_size_override("font_size", UIKit.sfont(24))
	_map_button.add_theme_color_override("font_color", Color.WHITE)
	_map_button.add_theme_color_override("font_hover_color", Color.WHITE)
	_map_button.add_theme_color_override("font_pressed_color", Color.WHITE)
	_apply_styles(_map_button, "primary")
	_map_button.pressed.connect(_continue_adventure)
	PressFeedback.attach(_map_button)
	column.add_child(_map_button)
	_mission_label = UIKit.body_medium_label("", 20, true)
	_mission_label.name = "MissionLabel"
	_mission_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(_mission_label)
	var taskrow: HBoxContainer = HBoxContainer.new()
	taskrow.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	column.add_child(taskrow)
	var task_icon: TextureRect = ArtLibrary.sprite(ArtLibrary.UI_ICON_TASK, Vector2(UIKit.px(30.0), UIKit.px(30.0)))
	task_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	taskrow.add_child(task_icon)
	var task_text: VBoxContainer = VBoxContainer.new()
	task_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	task_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	task_text.add_theme_constant_override("separation", 0)
	taskrow.add_child(task_text)
	var task_title: Label = UIKit.display_label("DAILY TASK", 17, UITheme.COLOR_TEXT_DARK)
	task_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	task_text.add_child(task_title)
	var task_desc: Label = UIKit.body_medium_label("Your next learning mission", 15, true)
	task_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	task_text.add_child(task_desc)
	_task_button = _small_button("OPEN", ArtLibrary.UI_ICON_TASK, TASK_SCENE, false)
	_task_button.name = "DailyTaskButton"
	_task_button.custom_minimum_size = Vector2(maxf(UIKit.px(130.0), 92.0), maxf(UIKit.px(88.0), 56.0))
	taskrow.add_child(_task_button)
	return panel


func _build_quick_links() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "QuickLinks"
	row.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var progress: Button = _quick_link("MY PROGRESS", ArtLibrary.UI_ICON_PROGRESS, PROGRESS_SCENE)
	progress.name = "ProgressButton"
	row.add_child(progress)
	var rewards: Button = _quick_link("MY REWARDS", ArtLibrary.UI_ICON_REWARD, "")
	rewards.name = "RewardsButton"
	rewards.pressed.connect(_toggle_rewards)
	row.add_child(rewards)
	var settings: Button = _quick_link("SETTINGS", ArtLibrary.UI_ICON_SETTINGS, SETTINGS_SCENE)
	settings.name = "SettingsButton"
	row.add_child(settings)
	return row


func _quick_link(label_text: String, icon: Texture2D, path: String) -> Button:
	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(88.0), 56.0))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_styles(button, "secondary")
	var row: HBoxContainer = HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = UIKit.px(8.0)
	row.offset_right = -UIKit.px(8.0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(UIKit.px(5.0)))
	button.add_child(row)
	var glyph: TextureRect = ArtLibrary.sprite(icon, Vector2(UIKit.px(28.0), UIKit.px(28.0)))
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(glyph)
	var label: Label = UIKit.display_label(label_text, 14, UITheme.COLOR_TEXT_DARK)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A wrapping Label reports a near-zero minimum width to its container, so left alone the
	# HBox hands it one character and the text stacks vertically. EXPAND_FILL claims the
	# row's leftover space, which keeps the caption on one line at every supported width.
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(label)
	if not path.is_empty():
		button.pressed.connect(_navigate.bind(path))
	PressFeedback.attach(button)
	return button


func _small_button(caption: String, icon: Texture2D, path: String, primary: bool) -> Button:
	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(0.0, maxf(UIKit.px(88.0), 56.0))
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_styles(button, "primary" if primary else "secondary")
	var row: HBoxContainer = HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = UIKit.px(10.0)
	row.offset_right = -UIKit.px(10.0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(UIKit.px(6.0)))
	button.add_child(row)
	row.add_child(ArtLibrary.sprite(icon, Vector2(UIKit.px(30.0), UIKit.px(30.0))))
	row.add_child(UIKit.display_label(caption, 15, UITheme.COLOR_TEXT_DARK))
	button.pressed.connect(_navigate.bind(path))
	PressFeedback.attach(button)
	return button


func _build_character_stage() -> Control:
	# Deliberately cardless: the figure stands in the scene itself so it reads as part of the
	# menu rather than as a second framed panel competing with the primary action.
	var stage: Control = Control.new()
	stage.name = "CharacterStage"
	stage.custom_minimum_size = Vector2(0.0, UIKit.px(360.0))
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stack: VBoxContainer = VBoxContainer.new()
	UIKit.full_rect(stack)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", int(UIKit.px(8.0)))
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(stack)
	var figure: TextureRect = TextureRect.new()
	figure.name = "SelectedCharacter"
	figure.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	figure.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	figure.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	figure.size_flags_vertical = Control.SIZE_EXPAND_FILL
	figure.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(figure)
	_build_character_viewport(figure)
	var hint: Label = UIKit.body_medium_label("Explore the village and find new words!", 19)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(hint)
	return stage


func _build_character_viewport(figure: TextureRect) -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.name = "SelectedCharacterViewport"
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.size = Vector2i(360, 520)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	figure.texture = viewport.get_texture()
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.82, 0.88, 0.94)
	environment.ambient_light_energy = 0.7
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = environment
	viewport.add_child(world_environment)
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	light.light_energy = 0.9
	light.shadow_enabled = true
	viewport.add_child(light)
	var camera: Camera3D = Camera3D.new()
	camera.fov = 40.0
	camera.position = Vector3(0.0, 1.0, 3.15)
	camera.current = true
	viewport.add_child(camera)
	var ground: MeshInstance3D = MeshInstance3D.new()
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = 1.8
	disc.bottom_radius = 1.8
	disc.height = 0.08
	disc.radial_segments = 32
	ground.mesh = disc
	var grass: StandardMaterial3D = StandardMaterial3D.new()
	grass.albedo_color = UITheme.COLOR_GRASS
	grass.roughness = 0.95
	ground.material_override = grass
	ground.position.y = -0.04
	viewport.add_child(ground)
	var avatar: Player3D = Player3D.new()
	VillageWorld.configure_avatar(avatar, GameState.character_id)
	avatar.control_enabled = false
	avatar.face_movement = false
	avatar.simulate_physics = false
	avatar.analyze_gait = false
	viewport.add_child(avatar)


func _card(fill: Color) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = fill
	style.set_border_width_all(2)
	style.border_color = Color(0.43, 0.33, 0.20, 0.82)
	style.set_corner_radius_all(int(UIKit.px(22.0)))
	style.content_margin_left = UIKit.px(22.0)
	style.content_margin_right = UIKit.px(22.0)
	style.content_margin_top = UIKit.px(16.0)
	style.content_margin_bottom = UIKit.px(16.0)
	style.shadow_color = Color(0.12, 0.10, 0.06, 0.15)
	style.shadow_size = int(UIKit.px(4.0))
	style.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	card.add_theme_stylebox_override("panel", style)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return card


func _apply_styles(button: Button, kind: String) -> void:
	var theme: UITheme = UITheme.new()
	var normal: StyleBoxFlat = theme.stylebox_chunky_button_green_normal if kind == "primary" else theme.stylebox_chunky_button_normal
	var hover: StyleBoxFlat = theme.stylebox_chunky_button_green_hover if kind == "primary" else theme.stylebox_chunky_button_hover
	var pressed: StyleBoxFlat = theme.stylebox_chunky_button_green_pressed if kind == "primary" else theme.stylebox_chunky_button_pressed
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_stylebox_override("disabled", normal)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _refresh_data() -> void:
	if not is_instance_valid(_name_label):
		return
	var stored_name: String = GameState.player_name.strip_edges()
	_name_label.text = stored_name if not stored_name.is_empty() else "Young Explorer"
	_level_label.text = "Level %d" % GameState.level
	_stars_label.text = str(GameState.stars)
	_hearts_label.text = str(GameState.hearts)
	var needed: int = maxi(GameState.experience_to_next_level, 1)
	_xp_label.text = "%d / %d XP" % [GameState.experience, needed]
	_xp_fill.anchor_right = clampf(float(GameState.experience) / float(needed), 0.0, 1.0)
	var mission_id: String = GameState.current_mission_id()
	var entry: Location = GameState.progression().find(mission_id) if not mission_id.is_empty() else null
	if entry == null:
		_mission_label.text = "Your village journey is complete!"
		_map_button.disabled = true
		_task_button.disabled = true
	else:
		_mission_label.text = "Day %d: %s" % [entry.day_index, entry.display_name]
		_map_button.disabled = false
		_task_button.disabled = false
	var earned: Label = _rewards_overlay.find_child("EarnedStars", true, false) as Label
	if earned != null:
		earned.text = "%d stars earned" % GameState.stars
	_refresh_compact_labels()


func _continue_adventure() -> void:
	if GameState.current_mission_id().is_empty():
		return
	_navigate(MAP_SCENE)


func _navigate(path: String) -> void:
	if path == MAP_SCENE:
		SceneRouter.goto_scene_async(MAP_SCENE)
		return
	if path == TASK_SCENE:
		GameState.active_session_id = GameState.current_mission_id()
	SceneRouter.goto_scene(path)


func _toggle_rewards() -> void:
	if _rewards_overlay != null:
		_rewards_overlay.visible = not _rewards_overlay.visible


func _on_rewards_scrim_input(event: InputEvent) -> void:
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if (mouse != null and not mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT) or (touch != null and not touch.pressed):
		_toggle_rewards()


func _build_rewards_overlay() -> Control:
	var overlay: Control = Control.new()
	overlay.name = "RewardsOverlay"
	overlay.visible = false
	UIKit.full_rect(overlay)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.05, 0.04, 0.03, 0.52)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.gui_input.connect(_on_rewards_scrim_input)
	UIKit.full_rect(shade)
	overlay.add_child(shade)
	var center: CenterContainer = CenterContainer.new()
	UIKit.full_rect(center)
	overlay.add_child(center)
	var card: PanelContainer = _card(Color(1.0, 0.98, 0.91))
	card.custom_minimum_size = Vector2(UIKit.px(430.0), UIKit.px(190.0))
	center.add_child(card)
	var content: VBoxContainer = VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", int(UIKit.px(12.0)))
	card.add_child(content)
	content.add_child(UIKit.display_label("MY REWARDS", 25, UITheme.COLOR_TEXT_DARK))
	var stars: Label = UIKit.body_medium_label("", 21, true)
	stars.name = "EarnedStars"
	content.add_child(stars)
	for entry: Location in GameState.progression().ordered_locations():
		var result: HBoxContainer = HBoxContainer.new()
		result.add_theme_constant_override("separation", int(UIKit.px(8.0)))
		content.add_child(result)
		var location_name: Label = UIKit.body_medium_label(entry.display_name, 16, true)
		location_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		result.add_child(location_name)
		result.add_child(UIKit.star_row(GameState.best_stars(entry.id), 3, 14))
	var close: Button = UIKit.button("CLOSE", false, Vector2(150.0, 68.0), 18)
	close.name = "RewardsCloseButton"
	close.pressed.connect(_toggle_rewards)
	content.add_child(close)
	return overlay


func _on_resized() -> void:
	if _compact_scroll == null:
		return
	var window_size: Vector2 = Vector2(DisplayServer.window_get_size())
	if window_size.length_squared() <= 1.0:
		window_size = get_viewport_rect().size
	_compact = window_size.x < 1100.0 or window_size.y < 650.0
	_wide_body.visible = not _compact
	_compact_scroll.visible = _compact
	_header_map_button.visible = not _compact
	_refresh_compact_labels()


func _build_compact_layout() -> void:
	var margin: MarginContainer = get_node_or_null("PageMargin") as MarginContainer
	var page: VBoxContainer = margin.get_node_or_null("Page") as VBoxContainer if margin != null else null
	if page == null:
		return
	_compact_scroll = ScrollContainer.new()
	_compact_scroll.name = "CompactScroll"
	_compact_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_compact_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UIKit.style_scrollbar(_compact_scroll)
	var stack: VBoxContainer = VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", int(UIKit.px(8.0)))
	_compact_scroll.add_child(stack)
	_compact_summary = UIKit.body_medium_label("", 18, true)
	_compact_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(_compact_summary)
	var next: Button = _text_button("CONTINUE ADVENTURE", true, _continue_adventure)
	next.name = "CompactContinueAdventureButton"
	# Never shrink below UIKit.button's 88-design-pixel floor: the primary action is the
	# one control a Grade 3 learner must hit reliably.
	next.custom_minimum_size.y = maxf(UIKit.px(88.0), 64.0)
	stack.add_child(next)
	_compact_mission = UIKit.body_medium_label("", 17, true)
	stack.add_child(_compact_mission)
	stack.add_child(_compact_shortcuts())
	_compact_character = TextureRect.new()
	_compact_character.texture = ArtLibrary.portrait(GameState.character_id)
	_compact_character.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_compact_character.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_compact_character.custom_minimum_size = Vector2(0.0, UIKit.px(150.0))
	_compact_character.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(_compact_character)
	page.add_child(_compact_scroll)


func _refresh_compact_labels() -> void:
	if _compact_summary == null or _compact_mission == null:
		return
	var name_text: String = GameState.player_name.strip_edges()
	if name_text.is_empty():
		name_text = "Young Explorer"
	_compact_summary.text = "%s   •   Level %d   •   ★ %d   •   ♥ %d   •   %d / %d XP" % [name_text, GameState.level, GameState.stars, GameState.hearts, GameState.experience, maxi(GameState.experience_to_next_level, 1)]
	var mission_id: String = GameState.current_mission_id()
	var entry: Location = GameState.progression().find(mission_id) if not mission_id.is_empty() else null
	_compact_mission.text = "Day %d: %s" % [entry.day_index, entry.display_name] if entry != null else "Journey complete!"


func _compact_shortcuts() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(8.0)))
	var map: Button = _text_button("ADVENTURE MAP", false, _navigate.bind(MAP_SCENE))
	map.name = "CompactMapButton"
	column.add_child(map)
	var task: Button = _text_button("DAILY TASK", false, _navigate.bind(TASK_SCENE))
	task.name = "CompactTaskButton"
	column.add_child(task)
	var progress: Button = _text_button("MY PROGRESS", false, _navigate.bind(PROGRESS_SCENE))
	progress.name = "CompactProgressButton"
	column.add_child(progress)
	var rewards: Button = _text_button("MY REWARDS", false, _toggle_rewards)
	rewards.name = "CompactRewardsButton"
	column.add_child(rewards)
	var settings: Button = _text_button("SETTINGS", false, _navigate.bind(SETTINGS_SCENE))
	settings.name = "CompactSettingsButton"
	column.add_child(settings)
	return column


func _text_button(caption: String, primary: bool, action: Callable) -> Button:
	var button: Button = UIKit.button(caption, primary, Vector2(260.0, 82.0), 20)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	PressFeedback.attach(button)
	return button


func _build_no_profile() -> void:
	add_child(UIKit.scene_backdrop())
	var center: CenterContainer = CenterContainer.new()
	UIKit.full_rect(center)
	add_child(center)
	var panel: PanelContainer = _card(Color(0.99, 0.97, 0.88))
	center.add_child(panel)
	panel.add_child(UIKit.display_label("No saved player profile is available.", 24, UITheme.COLOR_TEXT_DARK))


# =============================================================================
# Preview-only capture and interaction harness (--capture=<path>, --test)
# =============================================================================

## Drives the isolated preview: settles the layout, optionally presses the real controls,
## optionally writes a PNG, then exits. Only runs when a harness flag was passed, so a
## normal launch of this scene behaves like any other screen.
func _preview_check() -> void:
	# Preview-only return host: SceneRouter hands navigation requests to this scene instead
	# of replacing it, so the real buttons can be pressed without leaving the preview. No
	# production scene registers a host, so shipped navigation is untouched.
	SceneRouter.set_return_host(self, _on_preview_navigation)
	# Long enough for the 3D showcase viewport and the first layout pass to settle.
	for frame: int in 45:
		await get_tree().process_frame
	var mission_id: String = GameState.current_mission_id()
	var entry: Location = GameState.progression().find(mission_id) if not mission_id.is_empty() else null
	print("PREVIEW PROFILE name='%s' character='%s' level=%d stars=%d hearts=%d xp=%d/%d mission='%s' layout=%s" % [
		GameState.player_name, GameState.character_id, GameState.level, GameState.stars,
		GameState.hearts, GameState.experience, maxi(GameState.experience_to_next_level, 1),
		"%d: %s" % [entry.day_index, entry.display_name] if entry != null else "(complete)",
		"compact" if _compact else "wide"])
	if _run_test and is_instance_valid(_name_label):
		await _exercise_controls()
		# Let PressFeedback's press-scale tween settle before the screenshot is taken.
		for frame: int in 40:
			await get_tree().process_frame
	elif _run_test:
		_check(false, "the preview built the full menu (a saved profile was required)")
	if not _capture_path.is_empty():
		_capture_now()
	SceneRouter.clear_return_host(self)
	print("PREVIEW RESULT %s (%d failed check(s))" % ["PASS" if _test_failures == 0 else "FAIL", _test_failures])
	get_tree().quit(1 if _test_failures > 0 else 0)


func _on_preview_navigation(path: String) -> void:
	_navigation_log.append(path)
	print("PREVIEW NAV -> %s" % path)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PREVIEW TEST PASS: %s" % label)
	else:
		_test_failures += 1
		print("PREVIEW TEST FAIL: %s" % label)


## Presses a named control by its real `pressed` signal and returns whether it was found.
func _press_named(button_name: String) -> bool:
	var button: Button = find_child(button_name, true, false) as Button
	if button == null:
		_check(false, "control '%s' exists" % button_name)
		return false
	if button.disabled:
		_check(false, "control '%s' is enabled" % button_name)
		return false
	button.pressed.emit()
	await get_tree().process_frame
	return true


func _exercise_controls() -> void:
	_navigation_log.clear()
	print("PREVIEW TEST layout=%s" % ("compact" if _compact else "wide"))

	await _press_named("HomeButton")
	_check(_navigation_log.has(HOME_SCENE), "HOME requests the title screen")

	if _compact:
		_navigation_log.clear()
		await _press_named("CompactContinueAdventureButton")
		_check(_navigation_log.has(MAP_SCENE), "CONTINUE ADVENTURE requests the village map")
		_navigation_log.clear()
		await _press_named("CompactMapButton")
		_check(_navigation_log.has(MAP_SCENE), "ADVENTURE MAP requests the village map")
		_navigation_log.clear()
		await _press_named("CompactTaskButton")
		_check(_navigation_log.has(TASK_SCENE) and GameState.active_session_id == GameState.current_mission_id(),
			"DAILY TASK opens InProgress with the current mission as the active session")
		_navigation_log.clear()
		await _press_named("CompactProgressButton")
		_check(_navigation_log.has(PROGRESS_SCENE), "MY PROGRESS requests MyProgressScreen")
		_navigation_log.clear()
		await _press_named("CompactSettingsButton")
		_check(_navigation_log.has(SETTINGS_SCENE), "SETTINGS requests SettingsScreen")
		_navigation_log.clear()
		await _press_named("CompactRewardsButton")
	else:
		_navigation_log.clear()
		await _press_named("ContinueAdventureButton")
		_check(_navigation_log.has(MAP_SCENE), "CONTINUE ADVENTURE requests the village map")
		_navigation_log.clear()
		await _press_named("AdventureMapButton")
		_check(_navigation_log.has(MAP_SCENE), "ADVENTURE MAP requests the village map")
		_navigation_log.clear()
		await _press_named("DailyTaskButton")
		_check(_navigation_log.has(TASK_SCENE) and GameState.active_session_id == GameState.current_mission_id(),
			"DAILY TASK opens InProgress with the current mission as the active session")
		_navigation_log.clear()
		await _press_named("ProgressButton")
		_check(_navigation_log.has(PROGRESS_SCENE), "MY PROGRESS requests MyProgressScreen")
		_navigation_log.clear()
		await _press_named("SettingsButton")
		_check(_navigation_log.has(SETTINGS_SCENE), "SETTINGS requests SettingsScreen")
		_navigation_log.clear()
		await _press_named("RewardsButton")
	_check(_rewards_overlay != null and _rewards_overlay.visible, "MY REWARDS opens the rewards overlay")
	if _rewards_overlay != null and _rewards_overlay.visible:
		await _press_named("RewardsCloseButton")
		_check(not _rewards_overlay.visible, "CLOSE hides the rewards overlay")
	_audit_controls()


## Geometry audit: every visible button must sit inside the viewport (horizontally always;
## vertically too in the wide layout, where nothing is allowed to fall below the fold) and
## meet the 88-design-pixel touch floor the project uses at 1280x720.
func _audit_controls() -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	var floor_size: float = maxf(UIKit.px(88.0), 56.0)
	var checked: int = 0
	for raw: Variant in find_children("", "Button", true, false):
		var button: Button = raw as Button
		if button == null or not button.is_visible_in_tree():
			continue
		checked += 1
		var rect: Rect2 = button.get_global_rect()
		print("PREVIEW GEO   %s %dx%d at (%d,%d)" % [button.name, int(rect.size.x), int(rect.size.y), int(rect.position.x), int(rect.position.y)])
		for label_raw: Variant in button.find_children("", "Label", true, false):
			var caption: Label = label_raw as Label
			if caption != null:
				print("PREVIEW GEO     label '%s' %dx%d" % [caption.text, int(caption.size.x), int(caption.size.y)])
		_check(rect.size.y >= floor_size - 0.5,
			"%s meets the touch floor (%d px tall, need %d)" % [button.name, int(rect.size.y), int(floor_size)])
		_check(rect.position.x >= -0.5 and rect.end.x <= viewport_size.x + 0.5,
			"%s stays inside the viewport horizontally" % button.name)
		if not _compact:
			_check(rect.position.y >= -0.5 and rect.end.y <= viewport_size.y + 0.5,
				"%s stays inside the viewport vertically" % button.name)
	print("PREVIEW TEST audited %d visible buttons at %dx%d" % [checked, int(viewport_size.x), int(viewport_size.y)])


func _capture_now() -> void:
	DirAccess.make_dir_recursive_absolute(_capture_path.get_base_dir())
	var image: Image = get_tree().root.get_texture().get_image()
	if image == null:
		_test_failures += 1
		print("PREVIEW CAPTURE FAIL: no image for %s" % _capture_path)
		return
	var error: int = image.save_png(_capture_path)
	if error == OK:
		print("PREVIEW CAPTURE OK %s (%dx%d)" % [_capture_path, image.get_width(), image.get_height()])
	else:
		_test_failures += 1
		print("PREVIEW CAPTURE FAIL %s (error %d)" % [_capture_path, error])
