extends Node2D
## The interactive village map: the learner walks around and enters locations.
##
## Presentation layer. It never decides progression itself — every lock question is
## answered by ProgressionService through GameState, so the map and the session entry
## point can never disagree. Movement is keyboard (WASD / arrows) plus an on-screen
## joystick, both live at the same time, and move_and_slide() gives real collision
## against buildings, fences and the map edge.

const TITLE_SCENE: String = "res://scenes/ui/TitleScreen.tscn"
const PREVIEW_SCENE: String = "res://scenes/ui/LocationPreview.tscn"
const PROGRESS_SCENE: String = "res://scenes/ui/MyProgressScreen.tscn"
const SETTINGS_SCENE: String = "res://scenes/ui/SettingsScreen.tscn"

const WORLD_BOUNDS: Rect2 = Rect2(0, 0, 2600, 1800)
const INTERACT_RADIUS: float = 132.0
const SPAWN: Vector2 = Vector2(260, 1620)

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
var _prompt_label: Label = null
var _prompt_panel: PanelContainer = null
var _progress_label: Label = null
var _mission_label: Label = null
var _toast: Label = null
var _toast_timer: float = 0.0


func _ready() -> void:
	GameInput.install()
	_progression = GameState.progression()
	if _progression == null or not _progression.is_ready():
		push_error("[VillageMap] Location bank unavailable; cannot build the map.")
		return

	_build_world()
	_build_ui()
	_refresh_states()
	_show_toast("Walk to a place and press SPACE to enter!")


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


func _build_ui() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "UI"
	add_child(layer)

	# --- top bar -----------------------------------------------------------
	var top: PanelContainer = UIKit.panel(false)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 16.0
	top.offset_right = -16.0
	top.offset_top = 12.0
	top.offset_bottom = 96.0
	layer.add_child(top)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 24)
	top.add_child(top_row)

	var who: VBoxContainer = VBoxContainer.new()
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(who)
	var player_name: String = GameState.player_name if GameState.player_name != "" else "Explorer"
	who.add_child(UIKit.body_label(player_name, 30))
	_mission_label = UIKit.body_label("", 22)
	who.add_child(_mission_label)

	_progress_label = UIKit.body_label("", 24)
	_progress_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_progress_label)

	var stars_label: VBoxContainer = VBoxContainer.new()
	top_row.add_child(stars_label)
	stars_label.add_child(UIKit.star_row(GameState.stars, 3, 26))

	# --- side buttons ------------------------------------------------------
	var side: VBoxContainer = VBoxContainer.new()
	side.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	side.offset_left = -190.0
	side.offset_right = -16.0
	side.offset_top = 110.0
	side.offset_bottom = 420.0
	side.add_theme_constant_override("separation", 10)
	layer.add_child(side)
	var progress_button: Button = UIKit.button("MY PROGRESS", false, Vector2(174, 88))
	progress_button.pressed.connect(func() -> void: SceneRouter.goto_scene(PROGRESS_SCENE))
	side.add_child(progress_button)
	var settings_button: Button = UIKit.button("SETTINGS", false, Vector2(174, 88))
	settings_button.pressed.connect(func() -> void: SceneRouter.goto_scene(SETTINGS_SCENE))
	side.add_child(settings_button)
	var title_button: Button = UIKit.button("TITLE", false, Vector2(174, 88))
	title_button.pressed.connect(func() -> void: SceneRouter.goto_scene(TITLE_SCENE))
	side.add_child(title_button)

	# --- touch joystick ----------------------------------------------------
	_joystick = TouchJoystick.new()
	_joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joystick.offset_left = 24.0
	_joystick.offset_top = -260.0
	_joystick.offset_right = 244.0
	_joystick.offset_bottom = -20.0
	layer.add_child(_joystick)
	# The stick is polled in _process rather than signal-connected: the map already runs a
	# per-frame update, and polling avoids a stale signal binding when the scene is re-entered.

	var hint: Label = UIKit.body_label("Move: WASD / Arrows  or drag the stick\nEnter: SPACE", 18)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_left = 250.0
	hint.offset_top = -110.0
	hint.offset_right = 620.0
	hint.offset_bottom = -20.0
	layer.add_child(hint)

	# --- interaction prompt ------------------------------------------------
	_prompt_panel = UIKit.panel(false)
	_prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.offset_left = -330.0
	_prompt_panel.offset_right = 330.0
	_prompt_panel.offset_top = -230.0
	_prompt_panel.offset_bottom = -110.0
	_prompt_panel.visible = false
	layer.add_child(_prompt_panel)
	_prompt_label = UIKit.body_label("", 26, true)
	_prompt_panel.add_child(_prompt_label)

	# --- transient toast ---------------------------------------------------
	_toast = UIKit.body_label("", 24)
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_left = -400.0
	_toast.offset_right = 400.0
	_toast.offset_top = 104.0
	_toast.offset_bottom = 150.0
	_toast.modulate.a = 0.0
	layer.add_child(_toast)


func _refresh_states() -> void:
	var unlocked: Array[String] = GameState.unlocked_locations
	for key: String in _markers:
		var marker: LocationMarker = _markers[key]
		marker.set_state(unlocked.has(key), GameState.is_mission_completed(key))

	var mission: String = GameState.current_mission_id()
	if mission.is_empty():
		_mission_label.text = "Journey complete! Every location is finished."
	else:
		var entry: Location = _progression.find(mission)
		_mission_label.text = "Next mission: %s (Day %d)" % [entry.display_name, entry.day_index]
	_progress_label.text = "Progress: %d%%   Done: %d of %d" % [
		GameState.overall_progress_percent(),
		GameState.completed_count(),
		maxi(GameState.location_count(), 1),
	]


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
		var suffix: String = "  (replay)" if GameState.is_mission_completed(_nearby_id) else ""
		_prompt_label.text = "%s\nPress SPACE to play%s" % [entry.display_name, suffix]
	else:
		# Locked locations must still explain themselves in child-friendly words.
		var required: Location = _progression.find(entry.unlock_requires)
		_prompt_label.text = "%s is LOCKED\nFinish %s first, then it will open!" % [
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
		_show_toast("%s is locked! Finish %s first." % [entry.display_name, required.display_name if required != null else "the previous session"])
		return
	GameState.active_session_id = location_id
	SceneRouter.goto_scene(PREVIEW_SCENE)


func _show_toast(message: String) -> void:
	_toast.text = message
	_toast.modulate.a = 1.0
	_toast_timer = 3.0
