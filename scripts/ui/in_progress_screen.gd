extends Control
## IN PROGRESS: the single mission a learner should tackle next.
##
## Derived from ProgressionService.current_mission_id(), so it always names a location
## that is genuinely unlocked and genuinely unfinished, and it says the journey is done
## rather than pointing at a locked place.

const MAP_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const PREVIEW_SCENE: String = "res://scenes/ui/LocationPreview.tscn"
const PROGRESS_SCENE: String = "res://scenes/ui/MyProgressScreen.tscn"


func _ready() -> void:
	var progression: ProgressionService = GameState.progression()

	UIKit.fill(self)
	UIKit.begin_for(self)
	add_child(UIKit.calm_backdrop())

	var margin: MarginContainer = MarginContainer.new()
	UIKit.full_rect(margin)
	margin.add_theme_constant_override("margin_left", int(UIKit.px(34)))
	margin.add_theme_constant_override("margin_right", int(UIKit.px(34)))
	margin.add_theme_constant_override("margin_top", int(UIKit.px(2)))
	margin.add_theme_constant_override("margin_bottom", int(UIKit.px(2)))
	add_child(margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(2)))
	margin.add_child(column)

	column.add_child(UIKit.display_label("IN PROGRESS", 34, UITheme.COLOR_TEXT_DARK))

	var mission_id: String = GameState.current_mission_id()
	var entry: Location = progression.find(mission_id) if mission_id != "" else null

	# --- the active mission, as a cream sign panel --------------------------
	var sign_board: PanelContainer = PanelContainer.new()
	# The shared cream panel. Its content margins are the real padding now -- there is no
	# carved rim left to stay clear of -- so these are pure breathing room: 40 horizontal
	# and 16 vertical, comfortably past the 14px the layout test requires (2px border plus
	# the ink allowance). The wooden build shipped 12px vertical, so the extra 4px a side is
	# funded by the journey bar below, whose 44px was contour clearance no longer needed.
	var sign_style: StyleBoxFlat = ArtLibrary.sign_box()
	sign_style.content_margin_left = UIKit.px(40.0)
	sign_style.content_margin_right = UIKit.px(40.0)
	sign_style.content_margin_top = UIKit.px(16.0)
	sign_style.content_margin_bottom = UIKit.px(16.0)
	sign_board.add_theme_stylebox_override("panel", sign_style)
	column.add_child(sign_board)
	var sign_box: VBoxContainer = VBoxContainer.new()
	sign_box.add_theme_constant_override("separation", int(UIKit.px(4)))
	sign_board.add_child(sign_box)

	if entry == null:
		sign_box.add_child(UIKit.display_label("ALL SESSIONS FINISHED", 34, UITheme.COLOR_TEXT_DARK))
		var finished: Label = UIKit.body_label("The School was your last mission. Visit the village map to replay any place you like.", 19, true)
		finished.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		sign_box.add_child(finished)
	else:
		var day_line: Label = UIKit.body_label("DAY %d OF 8" % entry.day_index, 18, true)
		day_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		sign_box.add_child(day_line)
		var name_line: Label = UIKit.display_label(entry.display_name, 34, UITheme.COLOR_TEXT_DARK)
		name_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		sign_box.add_child(name_line)
		var instruction: Label = UIKit.body_label(entry.instruction, 18, true)
		instruction.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sign_box.add_child(instruction)
		sign_box.add_child(UIKit.star_row(GameState.best_stars(entry.id), 3, 24))

	# --- journey bar --------------------------------------------------------
	# padded_card keeps the roomier box these figures were measured with horizontally;
	# vertically it drops from 44 to 32 because the 44 existed to stand off the painted
	# parchment contour that the flat surface no longer has. That 12px a side is what pays
	# for the sign panel's extra breathing room above, so the column's minimum stays inside
	# an 800x360 window.
	var progress_card: PanelContainer = UIKit.padded_card(40.0, 32.0)
	column.add_child(progress_card)
	var progress_box: VBoxContainer = VBoxContainer.new()
	progress_box.add_theme_constant_override("separation", int(UIKit.px(6)))
	progress_card.add_child(progress_box)
	progress_box.add_child(UIKit.progress_bar(GameState.overall_progress_percent(), "Journey progress"))
	progress_box.add_child(UIKit.body_label("Locations finished: %d of %d" % [
		GameState.completed_count(), maxi(GameState.location_count(), 1)], 17, true))

	# --- the whole journey, with real lock state ----------------------------
	# Only the list scrolls. Wrapping the entire column in a scroller (as this used to)
	# pushed the action buttons below the fold even at 1280x720, so the screen looked
	# like it had no way out.
	var list_scroll: ScrollContainer = ScrollContainer.new()
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# A visible carved scrollbar, so the journey list announces that it continues below the
	# fold instead of looking like it stops at the last fully visible row.
	UIKit.style_scrollbar(list_scroll)
	column.add_child(list_scroll)

	var list_card: PanelContainer = UIKit.padded_card(44.0, 44.0)
	list_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Extra room on the right: the scrollbar sits over the card's right edge, and the
	# right-aligned DONE/LOCKED labels were being drawn underneath it and read as "DON".
	var list_style: StyleBoxFlat = (list_card.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	list_style.content_margin_right = UIKit.px(52.0)
	list_card.add_theme_stylebox_override("panel", list_style)
	list_scroll.add_child(list_card)
	var list: VBoxContainer = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", int(UIKit.px(1)))
	list_card.add_child(list)
	for place: Location in progression.ordered_locations():
		var completed: bool = GameState.is_mission_completed(place.id)
		var unlocked: bool = GameState.is_location_unlocked(place.id)
		var state: String = "DONE" if completed else ("OPEN" if unlocked else "LOCKED")
		var colour: Color = UITheme.COLOR_SUCCESS if completed else (UITheme.COLOR_GREEN_PRIMARY if unlocked else UITheme.COLOR_LOCKED)

		# One line per place. These were two stacked labels, which doubled the row height
		# and left the status word floating in the middle of the row.
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", int(UIKit.px(8)))
		list.add_child(row)
		var name_line: Label = UIKit.body_label("Day %d   %s" % [place.day_index, place.display_name], 16, true)
		name_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		# Wraps onto a second line rather than widening the row. Without a wrap the longest
		# place name ("Sari-Sari Store") set the row's minimum width wider than the scroll
		# viewport, and with horizontal scrolling disabled the status word was pushed past
		# the card's right edge and read as a clipped "DON".
		name_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_line.custom_minimum_size = Vector2(UIKit.px(180.0), 0.0)
		name_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_line)
		var state_label: Label = UIKit.body_label(state, 16, true)
		state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		# Reserved width, so LOCKED/DONE/OPEN is never the thing that gives way.
		state_label.custom_minimum_size = Vector2(UIKit.px(76.0), 0.0)
		state_label.add_theme_color_override("font_color", colour)
		row.add_child(state_label)

	# --- actions ------------------------------------------------------------
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(UIKit.px(12)))
	column.add_child(buttons)
	var progress_button: Button = UIKit.button("MY PROGRESS", false, Vector2(220, 80), 19)
	progress_button.pressed.connect(func() -> void: SceneRouter.goto_scene(PROGRESS_SCENE))
	buttons.add_child(progress_button)
	var map_button: Button = UIKit.button("BACK TO MAP", false, Vector2(220, 80), 19)
	map_button.pressed.connect(func() -> void: SceneRouter.goto_scene(MAP_SCENE))
	buttons.add_child(map_button)
	if entry != null:
		var play: Button = UIKit.button("OPEN MISSION", true, Vector2(250, 80), 20)
		play.pressed.connect(_on_play)
		buttons.add_child(play)


func _on_play() -> void:
	GameState.active_session_id = GameState.current_mission_id()
	SceneRouter.goto_scene(PREVIEW_SCENE)
