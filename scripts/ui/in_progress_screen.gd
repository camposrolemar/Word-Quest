extends Control
## IN PROGRESS: the single mission a learner should tackle next.
##
## Derived from ProgressionService.current_mission_id(), so it always names a location
## that is genuinely unlocked and genuinely unfinished, and it says so when the journey
## is complete rather than pointing at a locked place.

const MAP_SCENE: String = "res://scenes/ui/VillageMap.tscn"
const PREVIEW_SCENE: String = "res://scenes/ui/LocationPreview.tscn"
const PROGRESS_SCENE: String = "res://scenes/ui/MyProgressScreen.tscn"


func _ready() -> void:
	var progression: ProgressionService = GameState.progression()

	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UIKit.rect(Color(0.24, 0.42, 0.30)))
	add_child(UIKit.rect(Color(0.16, 0.24, 0.34, 0.35)))

	var margin: MarginContainer = MarginContainer.new()
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", 56)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	margin.add_child(column)

	column.add_child(UIKit.title_label("IN PROGRESS", 54))
	column.add_child(UIKit.hsep())

	var mission_id: String = GameState.current_mission_id()
	var entry: Location = progression.find(mission_id) if mission_id != "" else null

	var card: PanelContainer = UIKit.panel(true)
	column.add_child(card)
	var body: VBoxContainer = VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	card.add_child(body)

	if entry == null:
		body.add_child(UIKit.body_label("You finished every session.", 30, true))
		body.add_child(UIKit.body_label("The School was your last mission. Visit the village map to replay any place you like.", 24, true))
	else:
		body.add_child(UIKit.body_label("Day %d of 8" % entry.day_index, 24, true))
		body.add_child(UIKit.body_label(entry.display_name, 40, true))
		body.add_child(UIKit.body_label(entry.instruction, 24, true))
		body.add_child(UIKit.hsep())
		body.add_child(UIKit.body_label("Journey progress: %d%%" % GameState.overall_progress_percent(), 24, true))
		body.add_child(UIKit.body_label("Locations finished: %d of %d" % [GameState.completed_count(), maxi(GameState.location_count(), 1)], 22, true))

	# --- the whole journey, with real lock state ----------------------------
	var list_card: PanelContainer = UIKit.panel(true)
	column.add_child(list_card)
	var list: VBoxContainer = VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	list_card.add_child(list)
	for place: Location in progression.ordered_locations():
		var completed: bool = GameState.is_mission_completed(place.id)
		var unlocked: bool = GameState.is_location_unlocked(place.id)
		var state: String = "DONE" if completed else ("OPEN" if unlocked else "LOCKED")
		list.add_child(UIKit.body_label("Day %d  %-24s  %s" % [place.day_index, place.display_name, state], 22, true))

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 24)
	column.add_child(buttons)
	var progress_button: Button = UIKit.button("MY PROGRESS", false, Vector2(240, 88))
	progress_button.pressed.connect(func() -> void: SceneRouter.goto_scene(PROGRESS_SCENE))
	buttons.add_child(progress_button)
	var map_button: Button = UIKit.button("BACK TO MAP", false, Vector2(240, 88))
	map_button.pressed.connect(func() -> void: SceneRouter.goto_scene(MAP_SCENE))
	buttons.add_child(map_button)
	if entry != null:
		var play: Button = UIKit.button("OPEN MISSION", true, Vector2(280, 88))
		play.pressed.connect(_on_play)
		buttons.add_child(play)


func _on_play() -> void:
	GameState.active_session_id = GameState.current_mission_id()
	SceneRouter.goto_scene(PREVIEW_SCENE)
