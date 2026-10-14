extends Node2D
## The interactive village map: the learner walks around and enters locations.
##
## Presentation layer. It never decides progression itself — every lock question is
## answered by ProgressionService through GameState, so the map and the session entry
## point can never disagree. Movement is keyboard (WASD / arrows) plus an on-screen
## joystick, both live at the same time, and move_and_slide() gives real collision
## against buildings, fences and the map edge.
##
## HUD layout note: everything is anchored and driven by containers rather than fixed
## pixel coordinates, and every size passes through UIKit's viewport scale. That is what
## stops the buttons clipping and the HUD eating the play area at 854x480 as well as at
## 1280x720.

const TITLE_SCENE: String = "res://scenes/ui/TitleScreen.tscn"
const PREVIEW_SCENE: String = "res://scenes/ui/LocationPreview.tscn"
const PROGRESS_SCENE: String = "res://scenes/ui/MyProgressScreen.tscn"
const SETTINGS_SCENE: String = "res://scenes/ui/SettingsScreen.tscn"

const WORLD_BOUNDS: Rect2 = Rect2(0, 0, 2600, 1800)
const INTERACT_RADIUS: float = 132.0
## The river is drawn across the whole map, so the spawn has to sit north of it. The old
## value (260, 1620) was inside the water: the river centreline is near y=1588 at x=260 and
## its sand bank is 122px wide, which is why the learner opened the game standing in the
## river. This point is on the road between Home and Road, clear of the house art (which
## spans x[-84, 84] and y[-80, 176] around its marker) and clear of the roadside obstacle
## at x=430. It sits just outside the 132px interact radius, so the opening toast tells the
## learner to walk to a glowing place rather than firing a prompt before they move.
const SPAWN: Vector2 = Vector2(395, 1395)

## Layout table. The road is built straight from these in array order, so the path on
## screen is guaranteed to match the approved progression order.
const LAYOUT: Dictionary = {
	"home": Vector2(260, 1470),
	"road": Vector2(620, 1230),
	"church": Vector2(1030, 1060),
	"sari_sari_store": Vector2(1510, 1310),
	"farm": Vector2(2060, 1000),
	"gymnasium": Vector2(1720, 520),
	"libuacan_cold_spring": Vector2(1050, 380),
	"school": Vector2(420, 640),
}

## Solid scenery placed between the locations so the road reads as a route rather than
## a decorative line. Positions are hand-picked to leave the road corridor clear.
const OBSTACLES: Array = [
	{"pos": Vector2(430, 1330), "size": Vector2(70, 40)},
	{"pos": Vector2(840, 1150), "size": Vector2(60, 120)},
	{"pos": Vector2(1270, 1180), "size": Vector2(70, 40)},
	{"pos": Vector2(1780, 1180), "size": Vector2(180, 40)},
	{"pos": Vector2(2320, 780), "size": Vector2(70, 40)},
	{"pos": Vector2(1880, 780), "size": Vector2(60, 40)},
	{"pos": Vector2(1400, 700), "size": Vector2(60, 40)},
	{"pos": Vector2(760, 900), "size": Vector2(70, 40)},
	{"pos": Vector2(330, 1010), "size": Vector2(60, 40)},
	{"pos": Vector2(760, 640), "size": Vector2(70, 40)},
	{"pos": Vector2(1290, 300), "size": Vector2(70, 40)},
	{"pos": Vector2(2300, 430), "size": Vector2(60, 40)},
	{"pos": Vector2(2400, 1400), "size": Vector2(70, 260)},
	{"pos": Vector2(120, 700), "size": Vector2(50, 400)},
]

var _progression: ProgressionService = null
var _player: PlayerCharacter = null
var _camera: Camera2D = null
var _joystick: TouchJoystick = null
var _markers: Dictionary = {}
var _nearby_id: String = ""
var _prompt_panel: PanelContainer = null
var _prompt_label: Label = null
var _mission_label: Label = null
var _progress_label: Label = null
var _star_row: HBoxContainer = null
var _toast: Label = null
var _toast_timer: float = 0.0


func _ready() -> void:
	GameInput.install()
	_progression = GameState.progression()
	if _progression == null or not _progression.is_ready():
		push_error("[VillageMap] Location bank unavailable; cannot build the map.")
		return

	UIKit.begin_for(self)
	_build_world()
	_build_ui()
	_refresh_states()
	_show_toast("Walk to a glowing place, then press SPACE.")


func _build_world() -> void:
	var ground: MapScenery = MapScenery.new()
	ground.name = "Ground"
	ground.layer = MapScenery.Layer.GROUND
	ground.bounds = WORLD_BOUNDS
	ground.waypoints = _road_waypoints()
	ground.z_index = -20
	add_child(ground)

	var decor: MapScenery = MapScenery.new()
	decor.name = "Decor"
	decor.layer = MapScenery.Layer.DECOR
	decor.bounds = WORLD_BOUNDS
	decor.waypoints = ground.waypoints
	decor.z_index = -10
	add_child(decor)

	_build_boundaries()
	_build_obstacles()
	_build_markers()
	_build_player()


func _road_waypoints() -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for entry: Location in _progression.ordered_locations():
		var at: Vector2 = LAYOUT.get(entry.id, Vector2.ZERO)
		if at != Vector2.ZERO:
			points.append(at)
	return points


## Invisible walls around the map edge so the learner can never walk off the village.
func _build_boundaries() -> void:
	var walls: StaticBody2D = StaticBody2D.new()
	walls.name = "Boundaries"
	walls.collision_layer = 1
	walls.collision_mask = 1
	add_child(walls)
	var thickness: float = 80.0
	var edges: Array = [
		Rect2(WORLD_BOUNDS.position.x - thickness, WORLD_BOUNDS.position.y - thickness, WORLD_BOUNDS.size.x + thickness * 2.0, thickness),
		Rect2(WORLD_BOUNDS.position.x - thickness, WORLD_BOUNDS.end.y, WORLD_BOUNDS.size.x + thickness * 2.0, thickness),
		Rect2(WORLD_BOUNDS.position.x - thickness, WORLD_BOUNDS.position.y, thickness, WORLD_BOUNDS.size.y),
		Rect2(WORLD_BOUNDS.end.x, WORLD_BOUNDS.position.y, thickness, WORLD_BOUNDS.size.y),
	]
	for rect: Rect2 in edges:
		_add_box(walls, rect)


func _build_obstacles() -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.name = "SceneryColliders"
	body.collision_layer = 1
	body.collision_mask = 1
	add_child(body)
	for entry: Dictionary in OBSTACLES:
		_add_box(body, Rect2(entry["pos"], entry["size"]))


func _add_box(parent: StaticBody2D, rect: Rect2) -> void:
	var shape: CollisionShape2D = CollisionShape2D.new()
	var box: RectangleShape2D = RectangleShape2D.new()
	box.size = rect.size
	shape.shape = box
	shape.position = rect.position + rect.size * 0.5
	parent.add_child(shape)


func _build_markers() -> void:
	var holder: Node2D = Node2D.new()
	holder.name = "Markers"
	add_child(holder)
	for entry: Location in _progression.ordered_locations():
		var marker: LocationMarker = LocationMarker.new()
		marker.name = "Marker_" + entry.id
		marker.setup(entry)
		marker.position = LAYOUT.get(entry.id, Vector2.ZERO)
		holder.add_child(marker)
		_markers[entry.id] = marker


func _build_player() -> void:
	_player = PlayerCharacter.new()
	_player.name = "Player"
	_player.character_id = GameState.character_id if GameState.character_id != "" else "ana"
	_player.position = SPAWN
	_player.z_index = 10
	add_child(_player)

	_camera = Camera2D.new()
	_camera.name = "Camera"
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 7.0
	_camera.zoom = Vector2.ONE
	_camera.limit_left = int(WORLD_BOUNDS.position.x)
	_camera.limit_top = int(WORLD_BOUNDS.position.y)
	_camera.limit_right = int(WORLD_BOUNDS.end.x)
	_camera.limit_bottom = int(WORLD_BOUNDS.end.y)
	add_child(_camera)
	_camera.make_current()
	_camera.global_position = _player.global_position


# --- HUD ----------------------------------------------------------------------

## One horizontal bar carrying the compact HUD. Using an HBox means the expanding left
## group absorbs the spare width, so the right-hand plate can never be pushed off-screen
## or squeeze its buttons.
func _build_ui() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "UI"
	add_child(layer)

	var hud: HBoxContainer = HBoxContainer.new()
	hud.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hud.offset_left = UIKit.px(14.0)
	hud.offset_right = -UIKit.px(14.0)
	hud.offset_top = UIKit.px(12.0)
	hud.offset_bottom = UIKit.px(300.0)
	hud.add_theme_constant_override("separation", UIKit.px(10.0))
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)

	# --- left: player plaque ----------------------------------------------
	var left: VBoxContainer = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	left.add_theme_constant_override("separation", UIKit.px(6.0))
	hud.add_child(left)

	var plaque: PanelContainer = UIKit.plaque()
	plaque.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(plaque)
	var plaque_box: VBoxContainer = VBoxContainer.new()
	plaque_box.add_theme_constant_override("separation", 0)
	plaque.add_child(plaque_box)

	var player_name: String = GameState.player_name if GameState.player_name != "" else "Explorer"
	var who: Label = UIKit.title_label(player_name, 22)
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	who.clip_text = true
	plaque_box.add_child(who)

	_mission_label = UIKit.body_label("", 17)
	_mission_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_mission_label.custom_minimum_size = Vector2(UIKit.px(190.0), 0)
	plaque_box.add_child(_mission_label)

	# --- right: progress chip and menu plate -------------------------------
	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_SHRINK_END
	right.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	right.add_theme_constant_override("separation", UIKit.px(8.0))
	hud.add_child(right)

	var chip: PanelContainer = UIKit.chip()
	right.add_child(chip)
	var chip_row: HBoxContainer = HBoxContainer.new()
	chip_row.add_theme_constant_override("separation", UIKit.px(12.0))
	chip.add_child(chip_row)
	_progress_label = UIKit.body_label("", 17)
	chip_row.add_child(_progress_label)
	_star_row = UIKit.star_row(0, 3, 22)
	chip_row.add_child(_star_row)

	var plate: PanelContainer = UIKit.menu_plate()
	plate.size_flags_horizontal = Control.SIZE_SHRINK_END
	right.add_child(plate)
	var menu: VBoxContainer = VBoxContainer.new()
	menu.add_theme_constant_override("separation", UIKit.px(6.0))
	plate.add_child(menu)

	var button_width: float = 168.0
	for entry: Array in [
		["MY PROGRESS", func() -> void: SceneRouter.goto_scene(PROGRESS_SCENE)],
		["SETTINGS", func() -> void: SceneRouter.goto_scene(SETTINGS_SCENE)],
		["TITLE", func() -> void: SceneRouter.goto_scene(TITLE_SCENE)],
	]:
		var action: Callable = entry[1]
		var button: Button = UIKit.button(str(entry[0]), false, Vector2(button_width, 74.0), 19)
		button.pressed.connect(action)
		menu.add_child(button)

	# --- touch stick, tucked into the bottom-left corner -------------------
	_joystick = TouchJoystick.new()
	_joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joystick.offset_left = UIKit.px(16.0)
	_joystick.offset_top = -UIKit.px(196.0)
	_joystick.offset_right = UIKit.px(186.0)
	_joystick.offset_bottom = -UIKit.px(20.0)
	layer.add_child(_joystick)

	var hint: Label = UIKit.body_label("WASD / arrows  or  drag the stick\nSPACE to enter a place", 15)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_left = UIKit.px(198.0)
	hint.offset_top = -UIKit.px(120.0)
	hint.offset_right = UIKit.px(430.0)
	hint.offset_bottom = -UIKit.px(20.0)
	layer.add_child(hint)

	# --- proximity prompt, centred and capped so it never reaches the stick -
	_prompt_panel = PanelContainer.new()
	# Decorative prompt background added last in the HUD layer; default STOP would
	# swallow taps for anything placed under it. Children hit-test first, so IGNORE
	# keeps the label inside working while the panel stays transparent to input.
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme: UITheme = UITheme.new()
	_prompt_panel.add_theme_stylebox_override("panel", theme.stylebox_prompt)
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -UIKit.px(250.0)
	_prompt_panel.offset_right = UIKit.px(250.0)
	_prompt_panel.offset_top = -UIKit.px(196.0)
	_prompt_panel.offset_bottom = -UIKit.px(96.0)
	_prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_panel.visible = false
	layer.add_child(_prompt_panel)
	_prompt_label = UIKit.body_label("", 19, true)
	_prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt_panel.add_child(_prompt_label)

	# --- transient toast ---------------------------------------------------
	_toast = UIKit.body_label("", 18)
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_left = -UIKit.px(280.0)
	_toast.offset_right = UIKit.px(280.0)
	_toast.offset_top = UIKit.px(318.0)
	_toast.offset_bottom = UIKit.px(356.0)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# This label sits directly on the map with no panel behind it, and pale cream on
	# grass/road was hard to read. A dark outline makes it legible on any scenery.
	_toast.add_theme_color_override("font_outline_color", UITheme.COLOR_WOOD_DARKEST)
	_toast.add_theme_constant_override("outline_size", int(UIKit.px(5.0)))
	_toast.modulate.a = 0.0
	layer.add_child(_toast)


func _refresh_states() -> void:
	var unlocked: Array[String] = GameState.unlocked_locations
	var active: String = GameState.current_mission_id()
	for key: String in _markers:
		var marker: LocationMarker = _markers[key]
		marker.set_state(unlocked.has(key), GameState.is_mission_completed(key), key == active)

	var total: int = maxi(GameState.location_count(), 1)
	_progress_label.text = "%d%%   (%d/%d)" % [GameState.overall_progress_percent(), GameState.completed_count(), total]

	_clear_stars(_star_row)
	var earned: int = GameState.stars
	for index: int in 3:
		var star: Label = Label.new()
		star.text = "*"
		star.add_theme_font_override("font", UIKit.font_title_face())
		star.add_theme_font_size_override("font_size", UIKit.sfont(22))
		star.add_theme_color_override("font_color", UITheme.COLOR_GOLD_STAR if index < earned else Color(0.62, 0.58, 0.50))
		star.add_theme_color_override("font_outline_color", UITheme.COLOR_WOOD_DARKEST)
		star.add_theme_constant_override("outline_size", 2)
		star.custom_minimum_size = Vector2(UIKit.px(22.0), UIKit.px(22.0))
		star.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_star_row.add_child(star)

	if active.is_empty():
		_mission_label.text = "All eight sessions finished!"
	else:
		var entry: Location = _progression.find(active)
		_mission_label.text = "Next: %s  (Day %d)" % [entry.display_name, entry.day_index]


func _clear_stars(row: HBoxContainer) -> void:
	for child: Node in row.get_children():
		row.remove_child(child)
		child.queue_free()


func _process(delta: float) -> void:
	if _player == null:
		return
	_camera.global_position = _player.global_position
	_player.joystick_vector = _joystick.value()
	_update_nearby()

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast.modulate.a = 0.0

	if _nearby_id != "" and (Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("ui_accept")):
		_try_enter(_nearby_id)


func _update_nearby() -> void:
	var closest_id: String = ""
	var closest_distance: float = INTERACT_RADIUS
	for key: String in _markers:
		var marker: LocationMarker = _markers[key]
		var distance: float = _player.global_position.distance_to(marker.global_position)
		if distance < closest_distance:
			closest_distance = distance
			closest_id = key

	if closest_id == _nearby_id:
		return
	_nearby_id = closest_id

	if _nearby_id == "":
		_prompt_panel.visible = false
		return

	var entry: Location = _progression.find(_nearby_id)
	var unlocked: bool = GameState.is_location_unlocked(_nearby_id)
	_prompt_panel.visible = true
	if unlocked:
		var suffix: String = "   (replay)" if GameState.is_mission_completed(_nearby_id) else ""
		_prompt_label.text = "%s\nPress SPACE to play%s" % [entry.display_name, suffix]
	else:
		# Locked locations must still explain themselves in child-friendly words.
		var required: Location = _progression.find(entry.unlock_requires)
		_prompt_label.text = "%s is LOCKED\nFinish %s first, then it opens!" % [
			entry.display_name,
			required.display_name if required != null else "the previous session",
		]
	var marker: LocationMarker = _markers[_nearby_id]
	marker.pulse()


func _try_enter(location_id: String) -> void:
	# The authoritative gate. Tapping the marker, pressing the key, or any other route
	# all land here, so a locked location cannot be entered by any of them.
	var unlocked: Array[String] = GameState.unlocked_locations
	if not _progression.can_start_session(location_id, unlocked):
		var entry: Location = _progression.find(location_id)
		var required: Location = _progression.find(entry.unlock_requires)
		_show_toast("%s is locked! Finish %s first." % [
			entry.display_name,
			required.display_name if required != null else "the previous session",
		])
		return
	GameState.active_session_id = location_id
	SceneRouter.goto_scene(PREVIEW_SCENE)


func _show_toast(message: String) -> void:
	_toast.text = message
	_toast.modulate.a = 1.0
	_toast_timer = 3.2
