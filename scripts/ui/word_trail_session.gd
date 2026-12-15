class_name WordTrailSession
extends Control
## Day 2-4 Word Trail session screen: LEARN, EXPLORE, SIMULATE, PLAY plus the Daily Task.
##
## This is the production presentation for Road, Church and Sari-Sari Store. It follows the
## same layering as the Day 1 Word Corner screen: all teaching content comes from
## `WordTrailContent` (JSON in `data/sessions/`), progress is read and written only through
## `GameState`, and this file renders controls and reports answers. It never writes a save
## field of its own and never decides an unlock.
##
## The four steps are one mechanism with five item kinds, so the exact supplied item sets,
## choices and answer keys are data rather than code:
##   listen_choice  - the app says a word, the learner taps it
##   find_sentence  - the learner finds a requested word among three choices
##   signpost       - the learner taps the requested word among the five target signposts
##   follow_words   - the learner taps the requested word inside the displayed sentence
##   fill_blank     - the learner completes a sentence/dialogue from three choices
##
## Both a Daily Task and a main step finish their own record. Only the PLAY step calls
## `GameState.record_attempt()`, which is the existing path that awards stars and unlocks the
## next location. Finishing a Daily Task therefore cannot unlock anything, and finishing a
## main step cannot mark the Daily Task done.
##
## The visual language is the approved cream/flat-card family: warm-white panels, rounded
## corners, hairline edges, soft shadows, dark ink, leaf-green primary actions and gold stars.
## No carved wood or parchment panels are built here.

const WQStyles = preload("res://scripts/ui/word_quest_styles.gd")
const StorybookBackdrop = preload("res://scripts/ui/components/road_storybook_backdrop.gd")

const MAP_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const PLAYER_HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"
const PROGRESS_SCENE: String = "res://scenes/ui/MyProgressScreen.tscn"

## Entry contract. SceneRouter replaces the whole scene, so these statics are the only channel
## that survives the change. `entry_location` is set when the main menu opens a Daily Task;
## otherwise the screen reads GameState.active_session_id set by the village overlay.
static var entry_location: String = ""
static var entry_view: String = "hub"

const STEP_ORDER: Array[String] = ["step1", "step2", "step3", "step4"]
## Session 2 ROAD / Activity 1 LEARN has its own production word-trail screen. The shipped
## in-screen step1 view remains intact for the existing tests and direct callers.
const SAFE_ROAD_SCENE: String = "res://scenes/ui/SafeRoadWordTrail.tscn"
const SAFE_ROAD_EXPLORE_SCENE: String = "res://scenes/ui/SafeRoadExplore.tscn"
const SAFE_ROAD_SIMULATE_SCENE: String = "res://scenes/ui/SafeRoadSimulate.tscn"
## Session 2 ROAD / Activity 4 PLAY has its own production word-trail screen.
const SAFE_ROAD_PLAY_SCENE: String = "res://scenes/ui/SafeRoadPlay.tscn"
## Session 3 CHURCH / Activity 1 LEARN has its own production Church Word Path screen.
const CHURCH_WORD_PATH_SCENE: String = "res://scenes/ui/ChurchWordPath.tscn"
## Session 3 CHURCH / Activity 2 EXPLORE has its own production Church Word Match screen.
const CHURCH_WORD_MATCH_SCENE: String = "res://scenes/ui/ChurchWordMatch.tscn"
## Session 3 CHURCH / Activity 3 SIMULATE has its own production Kindness Words screen.
const CHURCH_KINDNESS_WORDS_SCENE: String = "res://scenes/ui/ChurchKindnessWords.tscn"
const CHURCH_KINDNESS_PLAY_SCENE: String = "res://scenes/ui/ChurchKindnessPlay.tscn"
## Session 4 SARI-SARI STORE / Activity 1 LEARN has its own production Store Word Cards screen.
const SARI_SARI_WORD_CARDS_SCENE: String = "res://scenes/ui/SariSariWordCards.tscn"
## Session 4 SARI-SARI STORE / Activity 3 SIMULATE has its own dialogue screen.
const SARI_SARI_STORE_DIALOGUE_SCENE: String = "res://scenes/ui/SariSariStoreDialogue.tscn"
## Session 4 SARI-SARI STORE / Activity 2 EXPLORE has its own production Complete the Store Messages screen.
const SARI_SARI_STORE_MESSAGES_SCENE: String = "res://scenes/ui/SariSariStoreMessages.tscn"
## Session 4 SARI-SARI STORE / Activity 4 PLAY has its own production Return-the-Purse Mission screen.
const SARI_SARI_RETURN_PURSE_SCENE: String = "res://scenes/ui/SariSariReturnPurse.tscn"
## Day 5 FARM / Activity 1 LEARN has its own production Farm Word Cards screen.
const FARM_WORD_CARDS_SCENE: String = "res://scenes/ui/FarmWordCards.tscn"
## Day 5 FARM / Activity 2 EXPLORE has its own production Helpful Farm Mission signboard screen.
const FARM_EXPLORE_SCENE: String = "res://scenes/ui/FarmExploreSignboards.tscn"
## Day 5 FARM / Activity 3 SIMULATE has its own production Helpful Farm Mission simulation screen.
const FARM_SIMULATE_SCENE: String = "res://scenes/ui/FarmSimulateMission.tscn"
## Day 5 FARM / Activity 4 PLAY has its own production Farm Helper Challenge screen.
const FARM_PLAY_SCENE: String = "res://scenes/ui/FarmHelperChallenge.tscn"
## Day 6 GYMNASIUM / Activity 1 LEARN has its own production Gym Word Badges screen.
const GYM_WORD_BADGES_SCENE: String = "res://scenes/ui/GymWordBadges.tscn"
## Day 6 GYMNASIUM / Activity 2 EXPLORE has its own production Gym Word Hunt screen.
const GYM_EXPLORE_SCENE: String = "res://scenes/ui/GymWordHunt.tscn"
## Day 6 GYMNASIUM / Activity 3 SIMULATE has its own production Kind Words Challenge screen.
const GYM_KIND_WORDS_SCENE: String = "res://scenes/ui/GymKindWords.tscn"
## Day 6 GYMNASIUM / Activity 4 PLAY has its own production Gym Sentence Builder screen.
const GYM_SENTENCE_BUILDER_SCENE: String = "res://scenes/ui/GymSentenceBuilder.tscn"
## Session 7 LIBUACAN / Activity 1 LEARN has its own production Cold Spring Word Cards screen.
const LIBUACAN_WORD_CARDS_SCENE: String = "res://scenes/ui/LibuacanWordCards.tscn"
## Session 8 SCHOOL / Activity 1 LEARN has its own production Final Challenge review screen.
const SCHOOL_WORD_CARDS_SCENE: String = "res://scenes/ui/SchoolWordCards.tscn"
## Session 8 SCHOOL / Activity 2 EXPLORE has its own production Find the Word screen.
const SCHOOL_EXPLORE_SCENE: String = "res://scenes/ui/SchoolWordExplore.tscn"
## Session 8 SCHOOL / Activity 3 SIMULATE has its own production Final Challenge screen.
const SCHOOL_SIMULATE_SCENE: String = "res://scenes/ui/SchoolWordSimulate.tscn"
## Session 8 SCHOOL / Activity 4 PLAY has its own production Final Word Quest screen.
const SCHOOL_PLAY_SCENE: String = "res://scenes/ui/SchoolWordPlay.tscn"
## Session 7 LIBUACAN / Activity 2 EXPLORE has its own production Community Story Hunt screen.
const LIBUACAN_STORY_HUNT_SCENE: String = "res://scenes/ui/LibuacanStoryHunt.tscn"
## Session 7 LIBUACAN / Activity 3 SIMULATE has its own production Community Story Hunt screen.
const LIBUACAN_LOST_PURSE_SCENE: String = "res://scenes/ui/LibuacanLostPurse.tscn"
## Session 7 LIBUACAN / Activity 4 PLAY has its own production Libuacan Word Quest screen.
const LIBUACAN_WORD_QUEST_SCENE: String = "res://scenes/ui/LibuacanWordQuest.tscn"
const STEP_ICONS: Dictionary = {
	"step1": ArtLibrary.UI_ICON_CREDITS,
	"step2": ArtLibrary.UI_ACTIVITY_SOUND,
	"step3": ArtLibrary.UI_ACTIVITY_SENTENCE,
	"step4": ArtLibrary.UI_STAR,
}
const STEP_CAPTIONS: Dictionary = {
	"step1": "Meet the five target words.",
	"step2": "Listen and find the words.",
	"step3": "Use the words in sentences.",
	"step4": "Play the final mission.",
}
const NON_ANSWER_CAPTIONS: Array[String] = [
	"BACK", "BACK TO VILLAGE", "BACK TO HUB", "NEXT", "TRY AGAIN", "REPLAY", "LISTEN",
	"PLAY AGAIN", "CONTINUE", "VIEW MY PROGRESS", "OPEN", "DAILY WORD WARM-UP",
]

# --- palette (approved flat-card family) --------------------------------------
const COLOR_INK: Color = Color(0.075, 0.145, 0.28)
const COLOR_INK_SOFT: Color = Color(0.32, 0.39, 0.50)
const COLOR_PANEL: Color = Color(0.995, 0.988, 0.968)
const COLOR_PANEL_EDGE: Color = Color(0.855, 0.885, 0.925)
const COLOR_CARD: Color = Color(1.0, 1.0, 1.0)
const COLOR_CARD_EDGE: Color = Color(0.875, 0.905, 0.94)
const COLOR_CHIP: Color = Color(1.0, 0.975, 0.91)
const COLOR_CHIP_EDGE: Color = Color(0.97, 0.83, 0.58)
const COLOR_LEAF: Color = Color(0.196, 0.588, 0.275)
const COLOR_LEAF_DEEP: Color = Color(0.129, 0.435, 0.196)
const COLOR_ACTION: Color = Color(0.157, 0.486, 0.235)
const COLOR_SKY: Color = Color(0.902, 0.957, 0.996)
const COLOR_SKY_EDGE: Color = Color(0.42, 0.70, 0.90)
const COLOR_STAR_SOFT: Color = Color(1.0, 0.945, 0.79)
const COLOR_SCRIM: Color = Color(0.09, 0.20, 0.33)
const COLOR_CORRECT: Color = Color(0.85, 0.96, 0.87)
const COLOR_WRONG: Color = Color(1.0, 0.87, 0.87)
const COLOR_WRONG_EDGE: Color = Color(0.72, 0.25, 0.25)
const COLOR_MUTED: Color = Color(0.94, 0.95, 0.97)

const PAGE_MARGIN_H: float = 22.0
const PAGE_MARGIN_V: float = 12.0
const PAGE_GAP: float = 10.0

var _content: WordTrailContent = null
var _location_id: String = ""
var _entry: Location = null
var _view: String = "hub"
var _road_backdrop_cache: Control = null

# --- Daily Task state ---------------------------------------------------------
var _daily_index: int = 0
var _daily_correct: int = 0
var _daily_missed: Array = []
var _daily_answered: bool = false
var _daily_tried: bool = false
var _daily_recorded: bool = false

# --- main step state ----------------------------------------------------------
var _step_id: String = ""
var _items: Array[Dictionary] = []
var _index: int = 0
var _correct: int = 0
var _missed: Array = []
var _answered: bool = false
var _tried: bool = false
var _step_recorded: bool = false
var _narrated_key: String = ""
var _last_stars: int = 0
## Day 7/8 sequence puzzles: the event ids tapped in the correct order so far.
var _sequence_tapped: Array[String] = []
## Node names used by the active question footer, so a result message can be painted without
## rebuilding the whole page.
var _feedback_label: Label = null
var _feedback_panel_node: PanelContainer = null
var _next_button: Button = null
var _score_label: Label = null
var _completed_sentence: Label = null
## Completion jingles already played, so a re-render of a result never restarts the sound.
var _completion_played: Dictionary = {}


func _ready() -> void:
	UIKit.fill(self)
	UIKit.begin_for(self)

	var requested: String = entry_location
	entry_location = ""
	var requested_view: String = entry_view
	entry_view = "hub"
	_open_requested(requested, requested_view)


## Resolves the location, validates the content and the progression gate, then renders. A
## direct scene launch with no session id shows an honest error rather than a blank report.
func _open_requested(requested: String, requested_view: String) -> void:
	_location_id = requested
	if _location_id.is_empty():
		_location_id = GameState.active_session_id
	if _location_id.is_empty() or not WordTrailContent.has_content(_location_id):
		_build_missing("No Word Trail mission was selected.")
		return

	_entry = GameState.progression().find(_location_id)
	if _entry == null:
		_build_missing("That place is not part of the village journey.")
		return
	if not GameState.progression().can_start_session(_location_id, GameState.unlocked_locations):
		_build_locked()
		return

	_content = WordTrailContent.load_content(_location_id)
	if _content == null or not _content.loaded:
		var detail: String = "This mission's content could not be loaded."
		if _content != null and not _content.errors.is_empty():
			push_error("[WordTrailSession] %s" % _content.errors[0])
		_build_missing(detail)
		return

	GameState.active_session_id = _location_id
	_view = "hub"
	if ["daily", "step1", "step2", "step3", "step4"].has(requested_view):
		_enter_view(requested_view)
	else:
		_render()


func _enter_view(view: String) -> void:
	# Session 8 SCHOOL direct entry to step4 opens the dedicated Final Word
	# Quest screen, exactly like the hub card route in _open_step. The call is
	# deferred one frame: when an ActivityOverlay3D is opening this hub it
	# shows the hub before registering itself as the SceneRouter return host,
	# and deferring lets that registration land first so the navigation is
	# handed to the host (hosted swap) instead of starting an async scene
	# load that would bypass the hosting village.
	if _location_id == "school" and view == "step4":
		call_deferred("_open_school_play")
		return
	_view = view
	if view == "daily":
		_completion_played.erase("daily")
		_daily_index = 0
		_daily_correct = 0
		_daily_missed.clear()
		_daily_answered = false
		_daily_tried = false
		_daily_recorded = false
	elif STEP_ORDER.has(view):
		_begin_step(view)
	_render()


# =============================================================================
# Page scaffolding
# =============================================================================

func _render() -> void:
	_clear()
	# The page is rebuilt from scratch, so every reference into the old page must be dropped
	# immediately. `queue_free()` keeps the old nodes alive until the frame ends, and a stale
	# `_next_button` would otherwise suppress the NEXT control on the next question.
	_feedback_label = null
	_feedback_panel_node = null
	_next_button = null
	_score_label = null
	_completed_sentence = null
	var backdrop: Control = _calm_backdrop()
	if backdrop.get_parent() == null:
		add_child(backdrop)

	var page: MarginContainer = MarginContainer.new()
	UIKit.fill(page)
	page.add_theme_constant_override("margin_left", int(UIKit.px(PAGE_MARGIN_H)))
	page.add_theme_constant_override("margin_right", int(UIKit.px(PAGE_MARGIN_H)))
	page.add_theme_constant_override("margin_top", int(UIKit.px(PAGE_MARGIN_V)))
	page.add_theme_constant_override("margin_bottom", int(UIKit.px(PAGE_MARGIN_V)))
	add_child(page)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "PageColumn"
	column.add_theme_constant_override("separation", int(UIKit.px(PAGE_GAP)))
	page.add_child(column)

	column.add_child(_header())

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "PageScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# The compact hub is authored to fit every supported landscape size without a scrollbar.
	# AUTO is still the honest fallback: if a translation or a very short window does overflow,
	# the rest of the page stays reachable instead of being clipped. Tests for the activity
	# views keep their established landscape/portrait policy.
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	scroll.vertical_scroll_mode = (
		ScrollContainer.SCROLL_MODE_AUTO
		if _view == "hub" or viewport_size.y > viewport_size.x or viewport_size.y < 600.0
		else ScrollContainer.SCROLL_MODE_DISABLED)
	_style_scroll(scroll)
	column.add_child(scroll)

	var content: VBoxContainer = VBoxContainer.new()
	content.name = "PageContent"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", int(UIKit.px(PAGE_GAP)))
	scroll.add_child(content)
	scroll.resized.connect(_match_page_height.bind(scroll, content))
	_match_page_height.call_deferred(scroll, content)

	match _view:
		"hub":
			_render_hub(content)
		"daily":
			_render_daily(content)
		_:
			_render_step(content)


func _clear() -> void:
	for child: Node in get_children():
		if child == _road_backdrop_cache:
			continue
		remove_child(child)
		child.queue_free()


func _match_page_height(scroll: ScrollContainer, content: Control) -> void:
	# Let the scroll area fill the available column space, but never force the content
	# to be at least a viewport tall: doing so pushed the footer below the page and
	# made it overlap the last activity cards.
	if not is_instance_valid(scroll) or not is_instance_valid(content):
		return
	content.custom_minimum_size.y = 0.0


func _calm_backdrop() -> Control:
	# ROAD uses a dedicated presentation-only 3D village view (never the live gameplay camera).
	# This keeps the composition stable and scenic both in standalone runs and when hosted over
	# the real VillageWorld through ActivityOverlay3D.
	if _location_id == "road":
		# Build the full-village preview once per screen instance and keep it
		# across re-renders (the Road3DPresentation pattern); rebuilding it on
		# every render re-ran the whole procedural village build per hub visit.
		if _road_backdrop_cache != null and is_instance_valid(_road_backdrop_cache):
			return _road_backdrop_cache
		_road_backdrop_cache = _build_village_preview_backdrop()
		return _road_backdrop_cache
	return UIKit.calm_backdrop()


func _build_village_preview_backdrop() -> Control:
	var root: Control = Control.new()
	root.name = "Village3DBackdrop"
	UIKit.fill(root)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var container: SubViewportContainer = SubViewportContainer.new()
	container.name = "VillageViewportContainer"
	UIKit.fill(container)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(container)

	var viewport: SubViewport = SubViewport.new()
	viewport.name = "VillagePreviewViewport"
	viewport.handle_input_locally = false
	viewport.size = Vector2i(1280, 720)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if OS.has_feature("mobile"):
		viewport.scaling_3d_scale = 0.85
	container.add_child(viewport)

	var world_scene: PackedScene = load(MAP_SCENE) as PackedScene
	if world_scene == null:
		push_warning("[WordTrailSession] Village 3D backdrop unavailable: %s" % MAP_SCENE)
		return root
	var village: Node = world_scene.instantiate()
	var village_3d: Node3D = village as Node3D
	if village_3d == null:
		village.free()
		return root
	# Remove the default gameplay player before entering the tree, matching the
	# established hub/backdrop pattern.
	var default_player: Node = village_3d.get_node_or_null("Player")
	if default_player != null:
		default_player.free()
	village_3d.set("hub_mode", true)
	viewport.add_child(village_3d)

	# Disable the world's own follow camera rig so our fixed scenic camera is the only active view.
	var rig: Node = village_3d.get_node_or_null("CameraRig")
	if rig != null:
		rig.set_process(false)
		rig.set_physics_process(false)
		var rig_cam: Camera3D = rig.get_node_or_null("Camera3D") as Camera3D
		if rig_cam != null:
			rig_cam.current = false

	var cam: Camera3D = Camera3D.new()
	cam.name = "RoadHubCamera"
	# Fixed elevated scenic overview of the actual village (no gameplay/follow camera).
	# Coordinates chosen from production site layout (road x~0, z 4..-158; buildings on both sides).
	cam.position = Vector3(42.0, 30.0, 14.0)
	cam.fov = 50.0
	cam.far = 400.0
	cam.current = true
	village_3d.add_child(cam)
	# This SubViewport subtree is still detached from the tree, so look_at() cannot
	# resolve a global transform. look_at_from_position() applies the same aim from
	# the explicit position and is safe before the node enters the tree.
	cam.look_at_from_position(cam.position, Vector3(2.0, 1.0, -58.0), Vector3.UP)

	# Light readability scrim over the 3D view; UI cards remain opaque on top.
	var scrim: ColorRect = ColorRect.new()
	scrim.name = "VillageScrim"
	UIKit.fill(scrim)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.color = Color(0.08, 0.12, 0.10, 0.10)
	root.add_child(scrim)
	return root


func _header() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "TrailHeader"
	panel.add_theme_stylebox_override("panel", _panel_box(16.0, 10.0, 20.0))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(12.0)))
	panel.add_child(row)

	var back_text: String = "BACK TO VILLAGE" if _view == "hub" else "BACK"
	var back: Button = _flat_button(back_text, false, 210.0, 15)
	back.name = "HeaderBack"
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.tooltip_text = "Back to the village" if _view == "hub" else "Back to the four steps"
	back.pressed.connect(_on_header_back)
	row.add_child(back)

	var names: VBoxContainer = VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	names.add_theme_constant_override("separation", int(UIKit.px(1.0)))
	row.add_child(names)

	var day_name: String = "%s  -  DAY %d" % [_entry.display_name.to_upper(), _entry.day_index]
	var title: Label = _display_label(day_name, 22)
	title.name = "LocationTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	names.add_child(title)

	var subtitle_text: String = _content.title if _content != null else "Word Trail"
	var subtitle: Label = _body_label(subtitle_text, 13, COLOR_INK_SOFT, true)
	subtitle.name = "SessionTitle"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	names.add_child(subtitle)

	row.add_child(_star_chip())
	return panel


func _star_chip() -> PanelContainer:
	var chip: PanelContainer = PanelContainer.new()
	var box: StyleBoxFlat = _flat_box(COLOR_STAR_SOFT, 16.0)
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(14.0)
	box.content_margin_top = UIKit.px(4.0)
	box.content_margin_bottom = UIKit.px(4.0)
	chip.add_theme_stylebox_override("panel", box)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(6.0)))
	chip.add_child(row)
	row.add_child(ArtLibrary.sprite(ArtLibrary.UI_STAR, Vector2(UIKit.px(22.0), UIKit.px(22.0))))
	var count: Label = _display_label(str(GameState.stars), 18)
	count.name = "StarCount"
	row.add_child(count)
	return chip


func _daily_row() -> VBoxContainer:
	var wrap: VBoxContainer = VBoxContainer.new()
	wrap.name = "DailyRow"
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_theme_constant_override("separation", int(UIKit.px(8.0)))

	# The Daily Task unlock rule: Days 5-8 open their warm-up only after this destination's
	# own main session (LEARN-EXPLORE-SIMULATE-PLAY) is complete. Review Mode never fakes
	# that record, so it cannot open a Daily Task either.
	var daily_locked: bool = GameState.daily_requires_main(_location_id) \
		and not GameState.word_trail_completed(_location_id)

	var center: HBoxContainer = HBoxContainer.new()
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_child(center)

	var compact: bool = get_viewport().get_visible_rect().size.y <= 620.0
	var daily: Button = _flat_button("DAILY WORD WARM-UP", not daily_locked, 330.0 if compact else 360.0, 18 if compact else 20)
	daily.name = "DailyLocked" if daily_locked else "OpenDaily"
	daily.disabled = daily_locked
	daily.tooltip_text = "Warm up with today's words"
	if daily_locked:
		daily.tooltip_text = "Finish the PLAY step to open the Daily Task"
	daily.pressed.connect(_open_daily)
	center.add_child(daily)

	if daily_locked:
		var note_row: HBoxContainer = HBoxContainer.new()
		note_row.alignment = BoxContainer.ALIGNMENT_CENTER
		note_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wrap.add_child(note_row)
		var lock_note: Label = _body_label(
			"Finish the PLAY step of this mission to open the Daily Task.",
			13, COLOR_INK_SOFT, true)
		lock_note.name = "DailyLockNote"
		lock_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lock_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note_row.add_child(lock_note)
	return wrap


# =============================================================================
# Hub: the four steps
# =============================================================================

func _render_hub(content_box: VBoxContainer) -> void:
	var is_road: bool = _location_id == "road"
	var compact: bool = get_viewport().get_visible_rect().size.y <= 620.0
	if not is_road:
		content_box.add_child(_hero_panel())

	if is_road:
		var top_spacer: Control = Control.new()
		top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content_box.add_child(top_spacer)

	var grid: GridContainer = GridContainer.new()
	grid.name = "StepGrid"
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	grid.add_theme_constant_override("h_separation", int(UIKit.px(18.0 if compact else 24.0)))
	grid.add_theme_constant_override("v_separation", int(UIKit.px(14.0 if compact else 20.0)))
	content_box.add_child(grid)

	for step_id: String in STEP_ORDER:
		grid.add_child(_step_card(step_id, is_road))

	if is_road:
		var mid_spacer: Control = Control.new()
		mid_spacer.custom_minimum_size = Vector2(0.0, UIKit.px(10.0 if compact else 18.0))
		mid_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content_box.add_child(mid_spacer)

	content_box.add_child(_daily_row())

	if is_road:
		var bottom_spacer: Control = Control.new()
		bottom_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		bottom_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content_box.add_child(bottom_spacer)
	else:
		var bottom_pad: Control = Control.new()
		bottom_pad.custom_minimum_size = Vector2(0.0, UIKit.px(10.0))
		bottom_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content_box.add_child(bottom_pad)


func _hero_panel() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "TrailHero"
	# ROAD uses the real nine-patch wooden signboard artwork; the other destinations keep
	# the cream panel. This is the global design system's StyleBoxTexture application.
	var wood_hero: bool = _location_id == "road"
	if wood_hero:
		panel.add_theme_stylebox_override("panel", WQStyles.wooden_sign_compact())
	else:
		panel.add_theme_stylebox_override("panel", _panel_box(22.0, 16.0, 22.0))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	var compact: bool = get_viewport().get_visible_rect().size.y <= 620.0
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(UIKit.px(14.0 if compact else 18.0)))
	panel.add_child(row)

	var art: PanelContainer = UIKit.picture_frame()
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var art_side: float = 88.0 if compact else 118.0
	art.custom_minimum_size = Vector2(UIKit.px(art_side), UIKit.px(art_side))
	row.add_child(art)
	var picture: TextureRect = TextureRect.new()
	picture.texture = ArtLibrary.location(_location_id)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(UIKit.px(art_side - 18.0), UIKit.px(art_side - 18.0))
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.add_child(picture)

	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation", int(UIKit.px(6.0)))
	row.add_child(column)

	var hero_ink: Color = Color(1.0, 0.96, 0.86) if wood_hero else COLOR_LEAF_DEEP
	var hero_soft: Color = Color(1.0, 0.96, 0.86, 0.92) if wood_hero else COLOR_INK_SOFT
	var mission: Label = _display_label("MISSION GOAL", 16)
	mission.name = "TrailMissionLabel"
	mission.add_theme_color_override("font_color", Color(1.0, 0.90, 0.52) if wood_hero else COLOR_LEAF_DEEP)
	if wood_hero:
		mission.add_theme_color_override("font_outline_color", Color(0.20, 0.10, 0.04))
		mission.add_theme_constant_override("outline_size", 2)
	column.add_child(mission)

	var objective: String = "Identify at least 4 of 5 target words."
	if not _content.learning_objectives.is_empty():
		objective = _content.learning_objectives[0]
	var objective_label: Label = _body_label(objective, 16, hero_ink, true)
	objective_label.name = "TrailObjective"
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(objective_label)

	var words_label: Label = _body_label("Target words:", 13, hero_soft, false)
	words_label.name = "TrailWordsLabel"
	column.add_child(words_label)

	var words: HFlowContainer = HFlowContainer.new()
	words.name = "TargetWords"
	words.add_theme_constant_override("h_separation", int(UIKit.px(8.0)))
	words.add_theme_constant_override("v_separation", int(UIKit.px(6.0)))
	column.add_child(words)
	for word: String in _content.target_words:
		words.add_child(_word_chip(word))
	return panel


func _step_card(step_id: String, road_hub: bool = false) -> PanelContainer:
	var step_data: Dictionary = _content.step(step_id)
	var compact: bool = get_viewport().get_visible_rect().size.y <= 620.0
	var card: PanelContainer = PanelContainer.new()
	card.name = "StepCard_" + step_id
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0.0, UIKit.px(168.0 if compact else 210.0) if road_hub else UIKit.px(138.0 if compact else 166.0))
	card.add_theme_stylebox_override("panel", _card_box())

	var body: MarginContainer = MarginContainer.new()
	body.add_theme_constant_override("margin_left", int(UIKit.px(18.0)))
	body.add_theme_constant_override("margin_right", int(UIKit.px(18.0)))
	body.add_theme_constant_override("margin_top", int(UIKit.px(14.0 if road_hub else (8.0 if compact else 12.0))))
	body.add_theme_constant_override("margin_bottom", int(UIKit.px(14.0 if road_hub else (8.0 if compact else 12.0))))
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(body)

	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(UIKit.px(12.0 if road_hub else (4.0 if compact else 6.0))))
	body.add_child(column)

	var icon_size: float = 72.0 if (road_hub and not compact) else 58.0 if road_hub else (44.0 if compact else 54.0)
	var icon: TextureRect = ArtLibrary.sprite(
		STEP_ICONS.get(step_id, ArtLibrary.UI_STAR) as Texture2D,
		Vector2(UIKit.px(icon_size), UIKit.px(icon_size)))
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(icon)

	var label: Label = _display_label(str(step_data.get("label", step_id)), 28 if (road_hub and not compact) else 24 if road_hub else (20 if compact else 22))
	label.name = "StepLabel_" + step_id
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)

	var status_text: String = _step_status(step_id)
	if not status_text.is_empty():
		var status: Label = _body_label(status_text, 13, COLOR_LEAF_DEEP, true)
		status.name = "Status_" + step_id
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(status)
	else:
		# Keep the name available for tests/debugging without showing repetitive copy.
		var status: Label = _body_label("", 1, COLOR_INK_SOFT, false)
		status.name = "Status_" + step_id
		status.visible = false
		column.add_child(status)

	if not road_hub:
		column.add_child(_action_pill(str(step_data.get("label", step_id))))

	var hit: Button = Button.new()
	hit.name = "Open_" + step_id
	hit.text = ""
	hit.focus_mode = Control.FOCUS_NONE
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.tooltip_text = "%s - %s" % [str(step_data.get("label", "")), str(step_data.get("title", ""))]
	hit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	hit.add_theme_stylebox_override("hover", _hit_box(0.08))
	hit.add_theme_stylebox_override("pressed", _hit_box(0.16))
	hit.add_theme_stylebox_override("hover_pressed", _hit_box(0.16))
	hit.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	hit.pressed.connect(_open_step.bind(step_id))
	card.add_child(hit)
	_ignore_mouse(body)
	return card


func _step_status(step_id: String) -> String:
	var record: Dictionary = GameState.word_trail_step(_location_id, step_id)
	if bool(record.get("completed", false)):
		var total: int = int(record.get("total", 0))
		return "Completed - %d/%d" % [int(record.get("correct", 0)), total] if total > 0 else "Completed"
	# Incomplete cards show no repetitive status line.
	return ""


func _action_pill(text: String) -> PanelContainer:
	var pill: PanelContainer = PanelContainer.new()
	pill.name = "ActionPill_" + text
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pill.custom_minimum_size = Vector2(UIKit.px(148.0), UIKit.px(42.0))
	var box: StyleBoxFlat = _flat_box(COLOR_ACTION, 14.0)
	box.border_color = Color(0.72, 0.50, 0.24)
	box.set_border_width_all(3)
	box.border_width_bottom = 4
	box.content_margin_left = UIKit.px(18.0)
	box.content_margin_right = UIKit.px(18.0)
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	box.shadow_color = Color(0.10, 0.05, 0.02, 0.16)
	box.shadow_size = int(UIKit.px(3.0))
	box.shadow_offset = Vector2(0.0, UIKit.px(2.0))
	pill.add_theme_stylebox_override("panel", box)
	var label: Label = _display_label(text, 18)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pill.add_child(label)
	return pill


func _word_chip(word: String) -> PanelContainer:
	var chip: PanelContainer = PanelContainer.new()
	var box: StyleBoxFlat = _flat_box(COLOR_CHIP, 12.0)
	box.set_border_width_all(2)
	box.border_color = COLOR_CHIP_EDGE
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(2.0)
	chip.add_theme_stylebox_override("panel", box)
	var label: Label = _display_label(word, 17)
	chip.add_child(label)
	return chip


# =============================================================================
# Daily Task
# =============================================================================

func _render_daily(content_box: VBoxContainer) -> void:
	var items: Array[Dictionary] = _content.daily_items()
	if _daily_index >= items.size():
		_render_daily_result(content_box)
		return
	var item: Dictionary = items[_daily_index]

	content_box.add_child(_activity_heading(
		"MY DAILY WORD WARM-UP",
		str(_content.daily.get("instructions", "Listen and tap the word you hear.")),
		"%s  -  DAY %d" % [_entry.display_name.to_upper(), _entry.day_index]))
	content_box.add_child(_progress_line(
		_daily_index + 1, items.size(),
		"QUESTION %d OF %d" % [_daily_index + 1, items.size()]))

	var body: PanelContainer = PanelContainer.new()
	body.add_theme_stylebox_override("panel", _panel_box(20.0, 14.0, 22.0))
	content_box.add_child(body)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(8.0)))
	body.add_child(column)

	var spoken: String = str(item.get("spoken", ""))
	column.add_child(_listen_row(spoken, false, "PLAY THE WORD"))
	column.add_child(_prompt("Listen, then tap the correct word."))

	var choices: Array = item.get("choices", [])
	var row: HFlowContainer = HFlowContainer.new()
	row.name = "AnswerRow"
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", int(UIKit.px(14.0)))
	row.add_theme_constant_override("v_separation", int(UIKit.px(10.0)))
	column.add_child(row)
	for choice: Variant in choices:
		var button: Button = _answer_button(str(choice), 30)
		button.name = "Choice_" + _word_key(str(choice))
		button.pressed.connect(_on_daily_choice.bind(button, str(choice), item))
		row.add_child(button)

	content_box.add_child(_feedback_panel())
	_maybe_narrate("daily:%d" % _daily_index, spoken, "")
	_update_daily_labels()
	if _answered:
		_show_next(content_box, _next_daily_item)


func _on_daily_choice(button: Button, choice: String, item: Dictionary) -> void:
	if _daily_answered:
		return
	var answer: String = str(item.get("answer", ""))
	var correct: bool = _same_word(choice, answer)
	if correct:
		_daily_answered = true
		if not _daily_tried:
			_daily_correct += 1
		_resolve_choices(button, answer, true)
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_set_feedback("Great job! You found '%s'." % answer, COLOR_LEAF_DEEP)
		_update_daily_labels()
		_show_next(_container_for_feedback(), _next_daily_item)
	else:
		_daily_tried = true
		if not _daily_missed.has(answer):
			_daily_missed.append(answer)
		_paint_choice(button, "wrong")
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_set_feedback("Try again! Listen one more time, then tap the word '%s'." % answer, COLOR_WRONG_EDGE)
		WordTrailAudio.speak_word(str(item.get("spoken", "")))


func _next_daily_item() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_daily_index += 1
	_daily_answered = false
	_daily_tried = false
	_narrated_key = ""
	_render()


func _render_daily_result(content_box: VBoxContainer) -> void:
	if not _daily_recorded:
		_daily_recorded = true
		GameState.record_daily(_location_id, _daily_correct, _content.daily_items().size(), _daily_missed)
		_play_completion("daily")
	var missed_text: String = "none" if _daily_missed.is_empty() else ", ".join(_daily_missed)
	var lines: Array = [
		"Score: %d / 10" % _daily_correct,
		"Words to practise: %s" % missed_text,
		str(_content.daily.get("encouragement", "Great job! Keep practising your words.")),
	]
	content_box.add_child(_result_panel("DAILY TASK COMPLETE!", lines))

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(UIKit.px(12.0)))
	content_box.add_child(buttons)
	var again: Button = _flat_button("TRY AGAIN", false, 190.0, 16)
	again.pressed.connect(_open_daily)
	buttons.add_child(again)
	var hub: Button = _flat_button("BACK TO HUB", true, 210.0, 16)
	hub.pressed.connect(_open_hub)
	buttons.add_child(hub)
	var village: Button = _flat_button("BACK TO VILLAGE", false, 220.0, 16)
	village.pressed.connect(_back_to_village)
	buttons.add_child(village)


func _update_daily_labels() -> void:
	if _score_label != null and is_instance_valid(_score_label):
		_score_label.text = "Score %d" % _daily_correct


# =============================================================================
# Main steps
# =============================================================================

func _begin_step(step_id: String) -> void:
	_completion_played.erase(step_id)
	_step_id = step_id
	_items = _content.flat_items(step_id)
	_index = 0
	_correct = 0
	_missed.clear()
	_answered = false
	_tried = false
	_step_recorded = false
	_narrated_key = ""
	_last_stars = 0
	_sequence_tapped.clear()


func _render_step(content_box: VBoxContainer) -> void:
	var step_data: Dictionary = _content.step(_step_id)
	if step_data.is_empty() or _items.is_empty():
		content_box.add_child(_result_panel("STEP NOT AVAILABLE", ["This step has no items."]))
		return

	content_box.add_child(_step_heading(step_data))

	# Day 7's Lost Purse story and Day 8's final passage: the story the items refer to is
	# always on screen, exactly as the source describes reading it while answering.
	if not str(step_data.get("passage", "")).is_empty():
		content_box.add_child(_passage_panel(step_data))

	if _index >= _items.size():
		_render_step_result(content_box, step_data)
		return

	var item: Dictionary = _items[_index]

	if str(step_data.get("presentation", "")) == "road_path":
		content_box.add_child(_road_path(_index, _items.size()))

	if _index == 0 and not str(step_data.get("discussion", "")).is_empty():
		content_box.add_child(_discussion_panel(step_data))

	content_box.add_child(_progress_line(
		_index + 1, _items.size(),
		"QUESTION %d OF %d" % [_index + 1, _items.size()]))

	if not str(item.get("_part_title", "")).is_empty():
		var part: HBoxContainer = HBoxContainer.new()
		part.alignment = BoxContainer.ALIGNMENT_CENTER
		content_box.add_child(part)
		var pill: PanelContainer = PanelContainer.new()
		var box: StyleBoxFlat = _flat_box(COLOR_SKY, 12.0)
		box.set_border_width_all(2)
		box.border_color = COLOR_SKY_EDGE
		box.content_margin_left = UIKit.px(14.0)
		box.content_margin_right = UIKit.px(14.0)
		box.content_margin_top = UIKit.px(2.0)
		box.content_margin_bottom = UIKit.px(2.0)
		pill.add_theme_stylebox_override("panel", box)
		part.add_child(pill)
		var part_label: Label = _body_label(str(item.get("_part_title", "")), 13, COLOR_INK, false)
		part_label.name = "PartTitle"
		pill.add_child(part_label)

	var body: PanelContainer = PanelContainer.new()
	body.add_theme_stylebox_override("panel", _panel_box(14.0, 10.0, 22.0))
	content_box.add_child(body)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(6.0)))
	body.add_child(column)

	_render_item(column, item)

	content_box.add_child(_feedback_panel())
	_update_step_score()
	if _answered:
		_show_next(content_box, _next_step_item)


func _step_heading(step_data: Dictionary) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_box(20.0, 12.0, 22.0))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(3.0)))
	panel.add_child(column)

	var label: String = "STEP %d  -  %s" % [
		STEP_ORDER.find(_step_id) + 1, str(step_data.get("label", ""))]
	var step_label: Label = _body_label(label, 13, COLOR_LEAF_DEEP, false)
	step_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(step_label)

	var title: Label = _display_label(str(step_data.get("title", "")), 26)
	title.name = "ActivityTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	var instructions: Label = _body_label(str(step_data.get("instructions", "")), 14, COLOR_INK, true)
	instructions.name = "Instruction"
	instructions.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(instructions)

	# Reviewer-facing content status (Days 5-8). `source_verified` is silent on screen;
	# anything else is labelled so a not-yet-teacher-approved step cannot pass unnoticed.
	var status: String = str(step_data.get("content_status", "")).strip_edges()
	if not status.is_empty() and status != WordTrailContent.STATUS_VERIFIED:
		var status_label: Label = _body_label(
			"CONTENT STATUS: %s - review copy, pending teacher approval." % status,
			12, COLOR_WRONG_EDGE, true)
		status_label.name = "ContentStatus"
		status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(status_label)
	return panel


func _discussion_panel(step_data: Dictionary) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "DiscussionPanel"
	var box: StyleBoxFlat = _flat_box(COLOR_SKY, 16.0)
	box.set_border_width_all(2)
	box.border_color = COLOR_SKY_EDGE
	box.content_margin_left = UIKit.px(14.0)
	box.content_margin_right = UIKit.px(14.0)
	box.content_margin_top = UIKit.px(8.0)
	box.content_margin_bottom = UIKit.px(8.0)
	panel.add_theme_stylebox_override("panel", box)

	# Two columns keep the discussion, its questions and the remember line together without
	# pushing the answer card below the fold on a 720px-tall screen.
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(18.0)))
	panel.add_child(row)

	var left: VBoxContainer = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", int(UIKit.px(2.0)))
	row.add_child(left)

	var heading: Label = _display_label("TALK ABOUT IT", 14)
	left.add_child(heading)

	var discussion: Label = _body_label(str(step_data.get("discussion", "")), 12, COLOR_INK, true)
	discussion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(discussion)

	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", int(UIKit.px(2.0)))
	row.add_child(right)

	var questions: Array = step_data.get("questions", [])
	for question: Variant in questions:
		var line: Label = _body_label("- " + str(question), 12, COLOR_INK, true)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(line)

	var remember: String = str(step_data.get("remember", ""))
	if not remember.is_empty():
		var remember_label: Label = _body_label("Remember: " + remember, 12, COLOR_LEAF_DEEP, true)
		remember_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(remember_label)
	return panel


## The story panel for steps that carry a `passage` (Day 7 Lost Purse, Day 8 final passage).
func _passage_panel(step_data: Dictionary) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "StoryPanel"
	var box: StyleBoxFlat = _flat_box(COLOR_STAR_SOFT, 16.0)
	box.set_border_width_all(2)
	box.border_color = COLOR_CHIP_EDGE
	box.content_margin_left = UIKit.px(16.0)
	box.content_margin_right = UIKit.px(16.0)
	box.content_margin_top = UIKit.px(8.0)
	box.content_margin_bottom = UIKit.px(8.0)
	panel.add_theme_stylebox_override("panel", box)

	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(3.0)))
	panel.add_child(column)

	var title: Label = _display_label(str(step_data.get("passage_title", "")), 18)
	title.name = "StoryTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	var text: Label = _body_label(str(step_data.get("passage", "")), 15, COLOR_INK, true)
	text.name = "PassageText"
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(text)
	return panel


func _render_item(column: VBoxContainer, item: Dictionary) -> void:
	var kind: String = str(item.get("kind", ""))
	if kind == "learn_card":
		_render_learn_card(column, item)
		return
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(12.0)))
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(row)

	# The location art is the picture clue every Word Trail item carries.
	var frame: PanelContainer = UIKit.picture_frame()
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.custom_minimum_size = Vector2(UIKit.px(108.0), UIKit.px(108.0))
	row.add_child(frame)
	var picture: TextureRect = TextureRect.new()
	picture.texture = ArtLibrary.location(_location_id)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(UIKit.px(92.0), UIKit.px(92.0))
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(picture)

	var main: VBoxContainer = VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", int(UIKit.px(6.0)))
	row.add_child(main)

	match kind:
		"listen_choice":
			var spoken: String = str(item.get("spoken", ""))
			main.add_child(_audio_row(spoken, false, "LISTEN"))
			main.add_child(_prompt("Tap the word you heard."))
			main.add_child(_choice_row(item, false))
			_maybe_narrate("step:%d" % _index, spoken, "")
		"signpost":
			var spoken: String = str(item.get("target", ""))
			main.add_child(_audio_row(spoken, false, "LISTEN"))
			main.add_child(_prompt(str(item.get("prompt", "Tap the requested signpost."))))
			main.add_child(_signpost_row(item))
			_maybe_narrate("step:%d" % _index, spoken, "")
		"find_sentence":
			var target: String = str(item.get("target", ""))
			main.add_child(_audio_row(target, false, "LISTEN"))
			main.add_child(_prompt("Tap the word '%s' in the choices." % target))
			main.add_child(_sentence_display(str(item.get("sentence", ""))))
			main.add_child(_choice_row(item, false))
			_maybe_narrate("step:%d" % _index, target, "")
		"follow_words":
			var request: String = str(item.get("request", ""))
			main.add_child(_audio_row("", true, "HEAR THE SENTENCE", str(item.get("sentence", ""))))
			var instruction: String = "Tap the word '%s'." % request
			if request == "first word":
				instruction = "Tap the first word."
			elif request == "last word":
				instruction = "Tap the last word."
			main.add_child(_prompt(instruction))
			main.add_child(_tappable_sentence(item))
			_maybe_narrate("step:%d" % _index, "", str(item.get("sentence", "")))
		"fill_blank":
			var sentence: String = str(item.get("sentence", ""))
			var speaker: String = str(item.get("speaker", ""))
			main.add_child(_audio_row("", true, "HEAR THE SENTENCE", sentence))
			if not speaker.is_empty():
				main.add_child(_speaker_chip(speaker))
			main.add_child(_prompt("Choose the word that completes the sentence."))
			main.add_child(_blank_sentence_display(sentence))
			main.add_child(_choice_row(item, true))
			_maybe_narrate("step:%d" % _index, "", sentence)
		"sentence_choice":
			var spoken_word: String = str(item.get("spoken", ""))
			main.add_child(_audio_row(spoken_word, false, "LISTEN"))
			main.add_child(_prompt("Tap the sentence that contains the word '%s'." % spoken_word))
			main.add_child(_sentence_choice_row(item))
			_maybe_narrate("step:%d" % _index, spoken_word, "")
		"question":
			var question_text: String = str(item.get("question", ""))
			main.add_child(_audio_row("", true, "HEAR THE QUESTION", question_text))
			main.add_child(_prompt(question_text))
			main.add_child(_lettered_choice_row(item))
			_maybe_narrate("step:%d" % _index, "", question_text)
		"sequence_events":
			var sequence_prompt: String = str(item.get(
				"question", "Arrange the events in the correct order."))
			main.add_child(_audio_row("", true, "HEAR THE PROMPT", sequence_prompt))
			main.add_child(_prompt(sequence_prompt))
			main.add_child(_sequence_progress_row(item))
			main.add_child(_sequence_row(item))
			_maybe_narrate("step:%d" % _index, "", sequence_prompt)
		_:
			main.add_child(_prompt("This item type is not supported."))


## LEARN word card (Days 5-8): the large readable word, its pronunciation audio, the example
## sentence and the location scene. Nothing here is scored; the card advances with NEXT, and a
## `picture_clue: false` card (Farm round two) drops the picture so the word must carry itself.
func _render_learn_card(parent: VBoxContainer, item: Dictionary) -> void:
	var word: String = str(item.get("word", ""))
	var sentence: String = str(item.get("sentence", ""))
	var picture_clue: bool = bool(item.get("picture_clue", true))

	var card: PanelContainer = PanelContainer.new()
	card.name = "LearnCard"
	card.add_theme_stylebox_override("panel", _panel_box(20.0, 14.0, 22.0))
	parent.add_child(card)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(16.0)))
	card.add_child(row)

	if picture_clue:
		var frame: PanelContainer = UIKit.picture_frame()
		frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		frame.custom_minimum_size = Vector2(UIKit.px(132.0), UIKit.px(132.0))
		row.add_child(frame)
		var picture: TextureRect = TextureRect.new()
		picture.texture = ArtLibrary.location(_location_id)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size = Vector2(UIKit.px(116.0), UIKit.px(116.0))
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(picture)

	var main: VBoxContainer = VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", int(UIKit.px(6.0)))
	row.add_child(main)

	var badge: PanelContainer = PanelContainer.new()
	badge.name = "WordBadge"
	var badge_box: StyleBoxFlat = _flat_box(COLOR_SKY, 18.0)
	badge_box.set_border_width_all(2)
	badge_box.border_color = COLOR_SKY_EDGE
	badge_box.content_margin_left = UIKit.px(18.0)
	badge_box.content_margin_right = UIKit.px(18.0)
	badge_box.content_margin_top = UIKit.px(4.0)
	badge_box.content_margin_bottom = UIKit.px(4.0)
	badge.add_theme_stylebox_override("panel", badge_box)
	var badge_word: Label = _display_label(word, 40)
	badge_word.name = "WordBadge_%s" % _word_key(word)
	badge_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_child(badge_word)
	main.add_child(badge)

	main.add_child(_audio_row(word, false, "TAP TO LISTEN TO THE WORD"))
	if not sentence.is_empty():
		main.add_child(_prompt("Read the sentence aloud."))
		main.add_child(_sentence_display(sentence))
	_show_next(parent, _next_step_item)
	_maybe_narrate("step:%d" % _index, word, sentence)


## The Day 7 sentence strips: three whole sentences, the learner taps the one holding the spoken
## word. Choices keep their source A/B/C presentation order.
func _sentence_choice_row(item: Dictionary) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "AnswerRow"
	column.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	var choices: Array = item.get("choices", [])
	for index: int in choices.size():
		var button: Button = _answer_button("%s.  %s" % [char(65 + index), str(choices[index])], 18)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.name = "Sentence_%s" % char(65 + index)
		button.pressed.connect(_on_sentence_choice.bind(button, str(choices[index]), item))
		column.add_child(button)
	return column


func _on_sentence_choice(button: Button, choice: String, item: Dictionary) -> void:
	if _answered:
		return
	var spoken: String = str(item.get("spoken", ""))
	var answer: String = str(item.get("answer", ""))
	if _same_text(choice, answer):
		_answered = true
		if not _tried:
			_correct += 1
		button.disabled = true
		_paint_choice(button, "correct")
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_set_feedback("Great job! That sentence contains '%s'." % spoken, COLOR_LEAF_DEEP)
		_update_step_score()
		_show_next(_container_for_feedback(), _next_step_item)
	else:
		_tried = true
		if not _missed.has(spoken):
			_missed.append(spoken)
		_paint_choice(button, "wrong")
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_set_feedback("Try again! Find the sentence that contains the word '%s'." % spoken, COLOR_WRONG_EDGE)


## Comprehension questions (Day 7 story items): the question is read aloud, the three
## full-text answers keep their source A/B/C presentation order.
func _lettered_choice_row(item: Dictionary) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "AnswerRow"
	column.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	var choices: Array = item.get("choices", [])
	for index: int in choices.size():
		var button: Button = _answer_button("%s.  %s" % [char(65 + index), str(choices[index])], 16)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.name = "Option_%s" % char(65 + index)
		button.pressed.connect(_on_question_choice.bind(button, str(choices[index]), item))
		column.add_child(button)
	return column


func _on_question_choice(button: Button, choice: String, item: Dictionary) -> void:
	if _answered:
		return
	var answer: String = str(item.get("answer", ""))
	if _same_text(choice, answer):
		_answered = true
		if not _tried:
			_correct += 1
		button.disabled = true
		_paint_choice(button, "correct")
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_set_feedback("Great job! You chose the correct answer.", COLOR_LEAF_DEEP)
		_update_step_score()
		_show_next(_container_for_feedback(), _next_step_item)
	else:
		_tried = true
		if not _missed.has(answer):
			_missed.append(answer)
		_paint_choice(button, "wrong")
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_set_feedback("Try again! Read the story once more, then choose again.", COLOR_WRONG_EDGE)


## Sequence puzzles (Day 7 and Day 8): tap the events in the source's correct order.
func _sequence_progress_row(item: Dictionary) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "SequenceProgress"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var order: Array = item.get("order", [])
	var label: Label = _body_label(
		"Events in order: %d of %d" % [_sequence_tapped.size(), order.size()],
		13, COLOR_INK_SOFT, false)
	label.name = "SequenceCount"
	row.add_child(label)
	return row


func _sequence_row(item: Dictionary) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.name = "SequenceRow"
	column.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	var events: Array = item.get("events", [])
	for event_variant: Variant in events:
		if typeof(event_variant) != TYPE_DICTIONARY:
			continue
		var event_data: Dictionary = event_variant
		var event_id: String = str(event_data.get("id", ""))
		var button: Button = _answer_button(
			"%s.  %s" % [event_id, str(event_data.get("text", ""))], 16)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.name = "Event_" + event_id
		button.pressed.connect(_on_sequence_event.bind(button, event_id, item))
		column.add_child(button)
	return column


func _on_sequence_event(button: Button, event_id: String, item: Dictionary) -> void:
	if _answered:
		return
	var order: Array = item.get("order", [])
	if _sequence_tapped.size() >= order.size():
		return
	var expected: String = str(order[_sequence_tapped.size()])
	if _same_text(event_id, expected):
		_sequence_tapped.append(event_id)
		button.disabled = true
		_paint_choice(button, "correct")
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_refresh_sequence_progress(item)
		if _sequence_tapped.size() == order.size():
			_answered = true
			if not _tried:
				_correct += 1
			_set_feedback("Wonderful! The events are in the correct order.", COLOR_LEAF_DEEP)
			_update_step_score()
			_show_next(_container_for_feedback(), _next_step_item)
		else:
			_set_feedback("Correct! Now tap the event that comes next.", COLOR_LEAF_DEEP)
	else:
		_tried = true
		var answer_text: String = _sequence_answer_text(order)
		if not _missed.has(answer_text):
			_missed.append(answer_text)
		_paint_choice(button, "wrong")
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_set_feedback("Not quite. Tap the event that comes next in the story.", COLOR_WRONG_EDGE)


func _refresh_sequence_progress(item: Dictionary) -> void:
	var row: Node = _panel_of(item, "SequenceProgress")
	if row == null:
		return
	var label: Label = row.find_child("SequenceCount", true, false) as Label
	if label != null:
		label.text = "Events in order: %d of %d" % [
			_sequence_tapped.size(), (item.get("order", []) as Array).size()]


## Locates a rendered control by name on the current page, so the sequence counter can be
## repainted without rebuilding the whole page.
func _panel_of(_item: Dictionary, node_name: String) -> Node:
	return find_child(node_name, true, false)


## A compact "Words to practise" entry for a missed sequence, independent of event wording.
func _sequence_answer_text(order: Array) -> String:
	var parts: Array[String] = []
	for event_id: Variant in order:
		parts.append(str(event_id))
	return "Event order: " + " - ".join(parts)


func _choice_row(item: Dictionary, track_completion: bool) -> HFlowContainer:
	var row: HFlowContainer = HFlowContainer.new()
	row.name = "AnswerRow"
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", int(UIKit.px(12.0)))
	row.add_theme_constant_override("v_separation", int(UIKit.px(8.0)))
	var choices: Array = item.get("choices", [])
	for choice: Variant in choices:
		var button: Button = _answer_button(str(choice), 26)
		button.name = "Choice_" + _word_key(str(choice))
		button.pressed.connect(_on_choice.bind(button, str(choice), item, track_completion))
		row.add_child(button)
	return row


func _signpost_row(item: Dictionary) -> HFlowContainer:
	var row: HFlowContainer = HFlowContainer.new()
	row.name = "SignpostRow"
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", int(UIKit.px(10.0)))
	row.add_theme_constant_override("v_separation", int(UIKit.px(8.0)))
	for word: String in _content.target_words:
		var button: Button = _answer_button(word, 28)
		button.custom_minimum_size = Vector2(UIKit.px(166.0), UIKit.px(92.0))
		button.name = "Signpost_" + _word_key(word)
		# A flat sign face, not a wooden plank: sky tint, blue edge, dark ink.
		button.add_theme_stylebox_override("normal", _answer_style(COLOR_SKY, COLOR_SKY_EDGE, 2))
		button.add_theme_stylebox_override("hover", _answer_style(Color(0.86, 0.94, 1.0), COLOR_LEAF, 3))
		button.pressed.connect(_on_sentence_word.bind(button, word, item, true))
		row.add_child(button)
	return row


func _sentence_display(sentence: String) -> HFlowContainer:
	var row: HFlowContainer = HFlowContainer.new()
	row.name = "SentenceDisplay"
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", int(UIKit.px(4.0)))
	row.add_theme_constant_override("v_separation", int(UIKit.px(4.0)))
	for raw: String in sentence.split(" "):
		if raw.strip_edges().is_empty():
			continue
		var chip: PanelContainer = PanelContainer.new()
		var box: StyleBoxFlat = _flat_box(COLOR_CHIP, 10.0)
		box.set_border_width_all(1)
		box.border_color = COLOR_CHIP_EDGE
		box.content_margin_left = UIKit.px(8.0)
		box.content_margin_right = UIKit.px(8.0)
		box.content_margin_top = UIKit.px(2.0)
		box.content_margin_bottom = UIKit.px(2.0)
		chip.add_theme_stylebox_override("panel", box)
		var label: Label = _display_label(raw, 20)
		chip.add_child(label)
		row.add_child(chip)
	return row


func _blank_sentence_display(sentence: String) -> HFlowContainer:
	var row: HFlowContainer = HFlowContainer.new()
	row.name = "BlankSentence"
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", int(UIKit.px(4.0)))
	row.add_theme_constant_override("v_separation", int(UIKit.px(4.0)))
	for raw: String in sentence.split(" "):
		if raw.strip_edges().is_empty():
			continue
		if raw.contains("___"):
			var blank: PanelContainer = PanelContainer.new()
			var box: StyleBoxFlat = _flat_box(COLOR_STAR_SOFT, 10.0)
			box.set_border_width_all(2)
			box.border_color = COLOR_CHIP_EDGE
			box.content_margin_left = UIKit.px(12.0)
			box.content_margin_right = UIKit.px(12.0)
			box.content_margin_top = UIKit.px(2.0)
			box.content_margin_bottom = UIKit.px(2.0)
			blank.add_theme_stylebox_override("panel", box)
			var blank_label: Label = _display_label("____", 20)
			blank_label.name = "Blank"
			blank.add_child(blank_label)
			row.add_child(blank)
		else:
			var chip: PanelContainer = PanelContainer.new()
			var box: StyleBoxFlat = _flat_box(COLOR_CHIP, 10.0)
			box.set_border_width_all(1)
			box.border_color = COLOR_CHIP_EDGE
			box.content_margin_left = UIKit.px(8.0)
			box.content_margin_right = UIKit.px(8.0)
			box.content_margin_top = UIKit.px(2.0)
			box.content_margin_bottom = UIKit.px(2.0)
			chip.add_theme_stylebox_override("panel", box)
			chip.add_child(_display_label(raw, 20))
			row.add_child(chip)
	return row


func _tappable_sentence(item: Dictionary) -> HFlowContainer:
	var row: HFlowContainer = HFlowContainer.new()
	row.name = "FollowWordsRow"
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", int(UIKit.px(6.0)))
	row.add_theme_constant_override("v_separation", int(UIKit.px(6.0)))
	for raw: String in str(item.get("sentence", "")).split(" "):
		if raw.strip_edges().is_empty():
			continue
		var button: Button = _answer_button(raw, 22)
		button.custom_minimum_size = Vector2(UIKit.px(112.0), UIKit.px(72.0))
		button.name = "Word_" + _word_key(raw)
		button.pressed.connect(_on_sentence_word.bind(button, raw, item, false))
		row.add_child(button)
	return row


func _on_choice(button: Button, choice: String, item: Dictionary, track_completion: bool) -> void:
	if _answered:
		return
	var answer: String = str(item.get("answer", ""))
	if _same_word(choice, answer):
		_answered = true
		if not _tried:
			_correct += 1
		_resolve_choices(button, answer, true)
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_set_feedback("Great job! You got it.", COLOR_LEAF_DEEP)
		if track_completion:
			_show_completed_sentence(item, choice)
		_update_step_score()
		_show_next(_container_for_feedback(), _next_step_item)
	else:
		_tried = true
		if not _missed.has(answer):
			_missed.append(answer)
		_paint_choice(button, "wrong")
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_set_feedback("Try again! Listen one more time.", COLOR_WRONG_EDGE)


func _on_sentence_word(button: Button, word: String, item: Dictionary, signpost: bool) -> void:
	if _answered:
		return
	# Signpost items name their requested word `target`; follow-the-word items name it
	# `answer`. Both are the same check for the learner.
	var answer: String = str(item.get("answer", item.get("target", "")))
	if _same_word(word, answer):
		_answered = true
		if not _tried:
			_correct += 1
		button.disabled = true
		_paint_choice(button, "correct")
		Session1Audio.play_sfx(Session1Audio.KEY_CORRECT)
		_set_feedback("Great job! You found '%s'." % answer, COLOR_LEAF_DEEP)
		if not signpost:
			_show_completed_sentence(item, word)
		_update_step_score()
		_show_next(_container_for_feedback(), _next_step_item)
	else:
		_tried = true
		if not _missed.has(answer):
			_missed.append(answer)
		_paint_choice(button, "wrong")
		button.disabled = true
		Session1Audio.play_sfx(Session1Audio.KEY_INCORRECT)
		_set_feedback("Not quite. Look for '%s' and tap it." % answer, COLOR_WRONG_EDGE)


func _show_completed_sentence(item: Dictionary, word: String) -> void:
	if _completed_sentence == null or not is_instance_valid(_completed_sentence):
		return
	var sentence: String = str(item.get("sentence", ""))
	var replacement: String = word
	if sentence.strip_edges().begins_with("___") or sentence.strip_edges().begins_with("____"):
		replacement = word.substr(0, 1).to_upper() + word.substr(1)
	_completed_sentence.text = "Complete sentence: " + sentence.replace("_____", replacement).replace("___", replacement)
	_completed_sentence.visible = true


func _resolve_choices(chosen: Button, answer: String, correct: bool) -> void:
	var row: Node = chosen.get_parent()
	for child: Node in row.get_children():
		if child is Button:
			var button: Button = child as Button
			if _same_word(button.text, answer):
				_paint_choice(button, "correct")
			elif button == chosen and not correct:
				_paint_choice(button, "wrong")
			else:
				_paint_choice(button, "dim")
			button.disabled = true
			button.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _next_step_item() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	_index += 1
	_answered = false
	_tried = false
	_narrated_key = ""
	_sequence_tapped.clear()
	_render()


func _render_step_result(content_box: VBoxContainer, step_data: Dictionary) -> void:
	if not _step_recorded:
		_step_recorded = true
		GameState.record_word_trail_step(
			_location_id, _step_id, _correct, _items.size(), _missed)
		if _step_id == "step4":
			var stars_before: int = GameState.stars
			GameState.record_attempt(_location_id, _correct, _items.size())
			GameState.record_competency("EN3VWK-I-1", float(_correct) / float(maxi(_items.size(), 1)))
			GameState.save_progress()
			_last_stars = GameState.best_stars(_location_id)
			if GameState.stars > stars_before:
				get_tree().create_timer(0.6).timeout.connect(func() -> void:
					Session1Audio.play_sfx(Session1Audio.KEY_STAR))
		_play_completion(_step_id)

	var missed_text: String = "none" if _missed.is_empty() else ", ".join(_missed)
	var lines: Array = [
		"Score: %d / %d" % [_correct, _items.size()],
		"Words to practise: %s" % missed_text,
	]
	var reward_name: String = str(step_data.get("pass_reward_name", "")).strip_edges()
	if not reward_name.is_empty():
		lines.append("You earned one %s for every correct answer." % reward_name)
	var threshold: int = int(step_data.get("pass_threshold", 0))
	if threshold > 0:
		lines.append("Goal: earn %d or more correct answers. You earned %d." % [threshold, _correct])
	if _step_id == "step4":
		var next_id: String = GameState.progression().unlocks_on_completion(_location_id)
		var next_entry: Location = GameState.progression().find(next_id) if not next_id.is_empty() else null
		# Day 8's final progress report: mastered words and words needing practice, exactly as
		# the source describes the final challenge's progress display.
		if bool(step_data.get("final_report", false)):
			var missed_keys: Array[String] = []
			for entry: Variant in _missed:
				missed_keys.append(_word_key(str(entry)))
			var mastered: Array[String] = []
			for word: String in _content.target_words:
				if not missed_keys.has(_word_key(word)):
					mastered.append(word)
			lines.append("Mastered words: %s" % (", ".join(mastered) if not mastered.is_empty() else "none yet"))
		lines.append("Stars earned for this place: %d" % _last_stars)
		if next_entry != null and GameState.is_location_unlocked(next_id):
			lines.append("%s is now open in the village!" % next_entry.display_name)
		else:
			lines.append("You finished the %s mission." % _entry.display_name)
		lines.append("Great job! Read each sentence aloud and keep practising the words you missed.")

	var title: String = "MISSION COMPLETE!" if _step_id == "step4" else "%s COMPLETE!" % str(step_data.get("label", "STEP"))
	if _step_id == "step4" and bool(step_data.get("final_report", false)):
		title = "FINAL PROGRESS REPORT!"
	content_box.add_child(_result_panel(title, lines))

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	content_box.add_child(buttons)

	if _step_id == "step4":
		var progress: Button = _flat_button("VIEW MY PROGRESS", false, 240.0, 15)
		progress.pressed.connect(_open_progress)
		buttons.add_child(progress)
		var again: Button = _flat_button("PLAY AGAIN", false, 190.0, 15)
		again.pressed.connect(_open_step.bind("step4"))
		buttons.add_child(again)
		var village: Button = _flat_button("BACK TO VILLAGE", true, 230.0, 15)
		village.pressed.connect(_back_to_village)
		buttons.add_child(village)
	else:
		var index: int = STEP_ORDER.find(_step_id)
		var next_step: String = STEP_ORDER[mini(index + 1, STEP_ORDER.size() - 1)]
		var again: Button = _flat_button("TRY AGAIN", false, 170.0, 15)
		again.pressed.connect(_open_step.bind(_step_id))
		buttons.add_child(again)
		var hub: Button = _flat_button("BACK TO HUB", false, 190.0, 15)
		hub.pressed.connect(_open_hub)
		buttons.add_child(hub)
		if index + 1 < STEP_ORDER.size():
			var next_label: String = str(_content.step(next_step).get("label", "NEXT"))
			var forward: Button = _flat_button("CONTINUE TO " + next_label, true, 270.0, 15)
			forward.pressed.connect(_open_step.bind(next_step))
			buttons.add_child(forward)


func _update_step_score() -> void:
	if _score_label != null and is_instance_valid(_score_label):
		_score_label.text = "Score %d" % _correct


# =============================================================================
# Shared question furniture
# =============================================================================

func _activity_heading(title: String, instruction: String, eyebrow: String) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_box(16.0, 10.0, 22.0))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(3.0)))
	panel.add_child(column)

	var small: Label = _body_label(eyebrow, 13, COLOR_LEAF_DEEP, false)
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(small)

	var heading: Label = _display_label(title, 24)
	heading.name = "ActivityTitle"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)

	var line: Label = _body_label(instruction, 13, COLOR_INK, true)
	line.name = "Instruction"
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(line)
	return panel


func _progress_line(current: int, total: int, caption: String) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", int(UIKit.px(4.0)))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	column.add_child(row)
	var counter: Label = _body_label(caption, 14, COLOR_INK_SOFT, false)
	counter.name = "ProgressText"
	counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(counter)
	_score_label = _body_label("Score 0", 14, COLOR_INK_SOFT, false)
	_score_label.name = "ScoreLabel"
	row.add_child(_score_label)

	var track: PanelContainer = PanelContainer.new()
	track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track.custom_minimum_size = Vector2(0.0, UIKit.px(12.0))
	track.add_theme_stylebox_override("panel", _flat_box(Color(0.09, 0.20, 0.33, 0.14), 6.0))
	column.add_child(track)
	var inner: MarginContainer = MarginContainer.new()
	inner.add_theme_constant_override("margin_left", 3)
	inner.add_theme_constant_override("margin_right", 3)
	inner.add_theme_constant_override("margin_top", 3)
	inner.add_theme_constant_override("margin_bottom", 3)
	track.add_child(inner)
	var bar: ProgressBar = ProgressBar.new()
	bar.max_value = 1.0
	bar.value = clampf(float(current) / float(maxi(total, 1)), 0.0, 1.0)
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	bar.add_theme_stylebox_override("fill", _flat_box(COLOR_ACTION, 4.0))
	inner.add_child(bar)
	return column


func _prompt(text: String) -> Label:
	var label: Label = _body_label(text, 15, COLOR_INK, true)
	label.name = "QuestionPrompt"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _feedback_panel() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	_feedback_panel_node = panel
	panel.name = "FeedbackPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# No empty strip before the learner has answered.
	panel.visible = false
	panel.add_theme_stylebox_override("panel", _panel_box(16.0, 8.0, 14.0))
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(2.0)))
	panel.add_child(column)
	_feedback_label = _body_label("", 14, COLOR_INK, true)
	_feedback_label.name = "Feedback"
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_feedback_label)
	_completed_sentence = _body_label("", 14, COLOR_LEAF_DEEP, true)
	_completed_sentence.name = "CompletedSentence"
	_completed_sentence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_completed_sentence.visible = false
	column.add_child(_completed_sentence)
	return panel


func _set_feedback(text: String, colour: Color) -> void:
	if _feedback_label == null or not is_instance_valid(_feedback_label):
		return
	if _feedback_panel_node != null and is_instance_valid(_feedback_panel_node):
		_feedback_panel_node.visible = true
	_feedback_label.text = text
	_feedback_label.add_theme_color_override("font_color", colour)


## Appends the NEXT control in its own centred row, below the constant feedback panel. It is
## only built once the item is answered, so a wrong answer never shows a way past it.
func _show_next(parent: Node, callback: Callable) -> void:
	if _next_button != null and is_instance_valid(_next_button):
		return
	if parent == null:
		return
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "NextRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	parent.add_child(row)
	_next_button = _flat_button("NEXT", true, 190.0, 17)
	_next_button.name = "NextButton"
	_next_button.pressed.connect(callback)
	row.add_child(_next_button)


## The feedback panel's parent is the page content; a result row appended there sits under
## the feedback, which is where NEXT belongs.
func _container_for_feedback() -> Node:
	if _feedback_panel_node != null and is_instance_valid(_feedback_panel_node):
		return _feedback_panel_node.get_parent()
	return null


func _audio_row(word: String, sentence: bool, caption: String, sentence_text: String = "") -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "AudioRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(UIKit.px(10.0)))

	if not WordTrailAudio.is_available():
		var missing: Label = _body_label(
			"Audio is not available on this device. Read the word aloud with your teacher.",
			12, COLOR_INK_SOFT, true)
		missing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(missing)
		return row

	var text: String = sentence_text if sentence else word
	var listen: Button = _flat_button(caption, true, 220.0, 15)
	listen.name = "ListenButton"
	listen.pressed.connect(_play_audio.bind(word, sentence, sentence_text))
	row.add_child(listen)

	var replay: Button = _flat_button("REPLAY", false, 150.0, 15)
	replay.name = "ReplayButton"
	replay.pressed.connect(_play_audio.bind(word, sentence, sentence_text))
	row.add_child(replay)

	if not AudioManager.is_voice_enabled():
		var note: Label = _body_label("Voice is off.", 12, COLOR_WRONG_EDGE, false)
		row.add_child(note)
		var restore: Button = _flat_button("TURN VOICE ON", false, 170.0, 13)
		restore.pressed.connect(func() -> void:
			AudioManager.set_voice_enabled(true)
			_render())
		row.add_child(restore)
	elif text.is_empty():
		row.get_child(0).visible = false
	return row


func _play_audio(word: String, sentence: bool, sentence_text: String) -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	if sentence:
		WordTrailAudio.speak_sentence(sentence_text)
	else:
		WordTrailAudio.speak_word(word)


func _maybe_narrate(key: String, word: String, sentence: String) -> void:
	if _narrated_key == key:
		return
	if not AudioManager.is_voice_enabled():
		return
	var played: bool = false
	if not sentence.is_empty():
		played = WordTrailAudio.speak_sentence(sentence)
	elif not word.is_empty():
		played = WordTrailAudio.speak_word(word)
	if played:
		_narrated_key = key


func _listen_row(word: String, sentence: bool, caption: String) -> HBoxContainer:
	return _audio_row(word, sentence, caption)


func _speaker_chip(speaker: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var chip: PanelContainer = PanelContainer.new()
	var box: StyleBoxFlat = _flat_box(COLOR_CHIP, 12.0)
	box.set_border_width_all(2)
	box.border_color = COLOR_CHIP_EDGE
	box.content_margin_left = UIKit.px(12.0)
	box.content_margin_right = UIKit.px(12.0)
	box.content_margin_top = UIKit.px(2.0)
	box.content_margin_bottom = UIKit.px(2.0)
	chip.add_theme_stylebox_override("panel", box)
	var label: Label = _display_label(speaker.to_upper(), 13)
	chip.add_child(label)
	row.add_child(chip)
	return row


func _road_path(current: int, total: int) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "RoadPath"
	var box: StyleBoxFlat = _flat_box(COLOR_SKY, 14.0)
	box.set_border_width_all(2)
	box.border_color = COLOR_SKY_EDGE
	box.content_margin_left = UIKit.px(14.0)
	box.content_margin_right = UIKit.px(14.0)
	box.content_margin_top = UIKit.px(6.0)
	box.content_margin_bottom = UIKit.px(6.0)
	panel.add_theme_stylebox_override("panel", box)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", int(UIKit.px(8.0)))
	panel.add_child(row)
	row.add_child(_body_label("START", 12, COLOR_INK_SOFT, false))
	var bar: ProgressBar = ProgressBar.new()
	bar.max_value = float(maxi(total, 1))
	bar.value = float(current)
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.custom_minimum_size = Vector2(0.0, UIKit.px(26.0))
	bar.add_theme_stylebox_override("background", _flat_box(Color(1, 1, 1, 0.85), 9.0))
	bar.add_theme_stylebox_override("fill", _flat_box(COLOR_ACTION, 9.0))
	row.add_child(bar)
	var finish: Label = _body_label("FINISH", 12, COLOR_LEAF_DEEP, false)
	row.add_child(finish)
	return panel


func _result_panel(title: String, lines: Array) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ResultPanel"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _panel_box(22.0, 16.0, 22.0))
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(5.0)))
	panel.add_child(column)
	var heading: Label = _display_label(title, 25)
	heading.name = "ResultTitle"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	for line: Variant in lines:
		var label: Label = _body_label(str(line), 14, COLOR_INK, true)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(label)
	return panel


# =============================================================================
# Styling helpers
# =============================================================================

func _flat_box(fill: Color, radius: float) -> StyleBoxFlat:
	return WQStyles.flat(fill, UIKit.px(radius))


func _panel_box(pad_h: float, pad_v: float, radius: float) -> StyleBoxFlat:
	# The hub keeps its hairline panel edge while sharing the activity's radii, padding
	# and soft shadow through the reusable StyleBoxFlat helper.
	var box: StyleBoxFlat = WQStyles.flat(COLOR_PANEL, UIKit.px(radius))
	box.border_color = COLOR_PANEL_EDGE
	box.border_width_left = 1
	box.border_width_top = 1
	box.border_width_right = 1
	box.border_width_bottom = 1
	box.content_margin_left = UIKit.px(pad_h)
	box.content_margin_right = UIKit.px(pad_h)
	box.content_margin_top = UIKit.px(pad_v)
	box.content_margin_bottom = UIKit.px(pad_v)
	box.shadow_color = Color(COLOR_SCRIM.r, COLOR_SCRIM.g, COLOR_SCRIM.b, 0.10)
	box.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	box.shadow_size = int(UIKit.px(6.0))
	return box


func _card_box() -> StyleBoxFlat:
	var box: StyleBoxFlat = WQStyles.flat(COLOR_CARD, UIKit.px(18.0))
	box.border_color = COLOR_CARD_EDGE
	box.border_width_left = 1
	box.border_width_top = 1
	box.border_width_right = 1
	box.border_width_bottom = 1
	box.shadow_color = Color(COLOR_SCRIM.r, COLOR_SCRIM.g, COLOR_SCRIM.b, 0.11)
	box.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	box.shadow_size = int(UIKit.px(5.0))
	return box


func _hit_box(alpha: float) -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(Color(COLOR_LEAF.r, COLOR_LEAF.g, COLOR_LEAF.b, alpha), 18.0)
	box.set_border_width_all(maxi(1, int(UIKit.px(2.0))))
	box.border_color = COLOR_LEAF_DEEP
	return box


func _style_scroll(scroll: ScrollContainer) -> void:
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	var pad: float = UIKit.px(5.0)
	var trough: StyleBoxFlat = _flat_box(Color(COLOR_SCRIM.r, COLOR_SCRIM.g, COLOR_SCRIM.b, 0.10), 6.0)
	trough.content_margin_left = pad
	trough.content_margin_right = pad
	bar.add_theme_stylebox_override("scroll", trough)
	bar.add_theme_stylebox_override("scroll_focus", StyleBoxEmpty.new())
	var thumb: StyleBoxFlat = _flat_box(Color(0.196, 0.42, 0.60, 0.65), 6.0)
	thumb.content_margin_left = pad
	thumb.content_margin_right = pad
	bar.add_theme_stylebox_override("grabber", thumb)
	bar.add_theme_stylebox_override("grabber_highlight", thumb)
	bar.add_theme_stylebox_override("grabber_pressed", thumb)


func _flat_button(text: String, primary: bool, min_width: float, font_size: int) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = false
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(
		maxf(UIKit.px(min_width), UIKit.px(UIKit.MIN_TOUCH.x)),
		UIKit.px(UIKit.MIN_TOUCH.y))
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", UIKit.sfont(font_size))
	var ink: Color = Color.WHITE if primary else COLOR_INK
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, ink)

	var radius: float = 20.0
	var rest: StyleBoxFlat
	if primary:
		rest = _flat_box(COLOR_ACTION, radius)
		rest.border_color = COLOR_LEAF_DEEP
	else:
		rest = _flat_box(COLOR_CHIP, radius)
		rest.border_color = COLOR_CHIP_EDGE
	rest.set_border_width_all(2)
	rest.content_margin_left = UIKit.px(16.0)
	rest.content_margin_right = UIKit.px(16.0)
	rest.content_margin_top = UIKit.px(4.0)
	rest.content_margin_bottom = UIKit.px(4.0)
	button.add_theme_stylebox_override("normal", rest)

	var hover: StyleBoxFlat = rest.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.22, 0.60, 0.32) if primary else Color(1.0, 0.99, 0.96)
	hover.border_color = COLOR_LEAF_DEEP if primary else COLOR_LEAF
	button.add_theme_stylebox_override("hover", hover)

	var pressed: StyleBoxFlat = rest.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.12, 0.40, 0.19) if primary else Color(0.96, 0.91, 0.81)
	pressed.border_color = COLOR_LEAF_DEEP
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed.duplicate())
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	PressFeedback.attach(button)
	return button


func _answer_button(text: String, font_size: int) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = false
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(UIKit.px(150.0), UIKit.px(88.0))
	button.add_theme_font_override("font", UIKit.font_display_face())
	button.add_theme_font_size_override("font_size", UIKit.sfont(font_size))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(state, COLOR_INK)
	button.add_theme_stylebox_override("normal", _answer_style(COLOR_CARD, COLOR_CARD_EDGE, 1))
	button.add_theme_stylebox_override("hover", _answer_style(Color(0.96, 0.98, 1.0), COLOR_LEAF, 2))
	button.add_theme_stylebox_override("pressed", _answer_style(Color(0.88, 0.94, 1.0), COLOR_LEAF_DEEP, 2))
	button.add_theme_stylebox_override("hover_pressed", _answer_style(Color(0.88, 0.94, 1.0), COLOR_LEAF_DEEP, 2))
	button.add_theme_stylebox_override("disabled", _answer_style(COLOR_MUTED, COLOR_CARD_EDGE, 1))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	PressFeedback.attach(button, -1, false)
	return button


func _answer_style(fill: Color, border: Color, width: int) -> StyleBoxFlat:
	var box: StyleBoxFlat = _flat_box(fill, 14.0)
	box.set_border_width_all(maxi(1, int(UIKit.px(float(width)))))
	box.border_color = border
	box.content_margin_left = UIKit.px(10.0)
	box.content_margin_right = UIKit.px(10.0)
	box.content_margin_top = UIKit.px(4.0)
	box.content_margin_bottom = UIKit.px(4.0)
	box.shadow_color = Color(COLOR_SCRIM.r, COLOR_SCRIM.g, COLOR_SCRIM.b, 0.11)
	box.shadow_offset = Vector2(0.0, UIKit.px(3.0))
	box.shadow_size = int(UIKit.px(5.0))
	return box


## Repaints one answer card as correct, wrong or spent. Every state (including disabled) is
## overridden so the result cannot be wiped by the engine's own disabled style.
func _paint_choice(button: Button, state: String) -> void:
	var fill: Color = COLOR_CARD
	var border: Color = COLOR_CARD_EDGE
	var ink: Color = COLOR_INK
	var width: int = 1
	if state == "correct":
		fill = COLOR_CORRECT
		border = COLOR_LEAF_DEEP
		width = 3
	elif state == "wrong":
		fill = COLOR_WRONG
		border = COLOR_WRONG_EDGE
		ink = Color(0.45, 0.12, 0.12)
		width = 3
	elif state == "dim":
		fill = COLOR_MUTED
		border = COLOR_CARD_EDGE
		ink = COLOR_INK_SOFT
		width = 1
	var box: StyleBoxFlat = _answer_style(fill, border, width)
	for state_name: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		button.add_theme_stylebox_override(state_name, box.duplicate())
	for color_state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(color_state, ink)


func _display_label(text: String, size: int) -> Label:
	var label: Label = UIKit.display_label(text, size, COLOR_INK)
	label.add_theme_constant_override("outline_size", 0)
	return label


func _body_label(text: String, size: int, colour: Color, wrap: bool) -> Label:
	var label: Label = UIKit.body_medium_label(text, size, true, wrap)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_constant_override("outline_size", 0)
	return label


func _ignore_mouse(node: Node) -> void:
	if node is Control:
		(node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Node in node.get_children():
		_ignore_mouse(child)


func _same_word(choice: String, answer: String) -> bool:
	return _word_key(choice) == _word_key(answer)


## Whole-text compare for sentence choices, questions and event ids, which are matched on
## their exact supplied wording rather than a single word key.
func _same_text(a: String, b: String) -> bool:
	return a.strip_edges().to_lower() == b.strip_edges().to_lower()


func _word_key(word: String) -> String:
	return word.strip_edges().to_lower().trim_suffix(".").trim_suffix(",").trim_suffix("!").trim_suffix("?") \
		.trim_suffix(":").trim_suffix(";").strip_edges()


func _play_completion(key: String) -> void:
	if _completion_played.has(key):
		return
	_completion_played[key] = true
	Session1Audio.play_sfx(Session1Audio.KEY_COMPLETE)


# =============================================================================
# Navigation
# =============================================================================

func _on_header_back() -> void:
	if _view == "hub":
		_back_to_village()
	else:
		_open_hub()


func _open_hub() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	_view = "hub"
	_render()


func _open_daily() -> void:
	# Belt and braces: the hub already disables the locked button, but a stale signal or a
	# direct entry (`entry_view = "daily"`) must not open an un-unlocked warm-up.
	if GameState.daily_requires_main(_location_id) \
			and not GameState.word_trail_completed(_location_id):
		return
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	_enter_view("daily")


## Opens the dedicated Session 2 ROAD Activity 1 LEARN screen. The overlay hosts it, and the
## screen's own BACK TO ROAD control returns here with the road session active.
func _open_safe_road_word_trail() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(SAFE_ROAD_SCENE):
		push_warning("[WordTrailSession] Safe Road Word Trail could not be opened: %s"
			% SAFE_ROAD_SCENE)


## ROAD Activity 2 EXPLORE has its own production route.
func _open_safe_road_explore() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(SAFE_ROAD_EXPLORE_SCENE):
		push_warning("[WordTrailSession] Safe Road Explore could not be opened: %s"
			% SAFE_ROAD_EXPLORE_SCENE)


## ROAD Activity 3 SIMULATE has its own production route.
func _open_safe_road_simulate() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(SAFE_ROAD_SIMULATE_SCENE):
		push_warning("[WordTrailSession] Safe Road Simulate could not be opened: %s"
			% SAFE_ROAD_SIMULATE_SCENE)


## ROAD Activity 4 PLAY -- The Safe Road Word Trail -- has its own production route.
func _open_safe_road_play() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(SAFE_ROAD_PLAY_SCENE):
		push_warning("[WordTrailSession] Safe Road Play could not be opened: %s"
			% SAFE_ROAD_PLAY_SCENE)


## CHURCH Activity 1 LEARN -- Church Word Path -- has its own production route.
func _open_church_word_path() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(CHURCH_WORD_PATH_SCENE):
		push_warning("[WordTrailSession] Church Word Path could not be opened: %s"
			% CHURCH_WORD_PATH_SCENE)


## CHURCH Activity 2 EXPLORE -- Church Word Match -- has its own production route.
func _open_church_word_match() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(CHURCH_WORD_MATCH_SCENE):
		push_warning("[WordTrailSession] Church Word Match could not be opened: %s"
			% CHURCH_WORD_MATCH_SCENE)


## CHURCH Activity 3 SIMULATE -- The Kindness Words at Church -- production route.
func _open_church_kindness_words() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(CHURCH_KINDNESS_WORDS_SCENE):
		push_warning("[WordTrailSession] Church Kindness Words could not be opened: %s"
			% CHURCH_KINDNESS_WORDS_SCENE)


## CHURCH Activity 4 PLAY -- The Kindness Words at Church -- production route.
func _open_church_kindness_play() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(CHURCH_KINDNESS_PLAY_SCENE):
		push_warning("[WordTrailSession] Church Kindness Play could not be opened: %s"
			% CHURCH_KINDNESS_PLAY_SCENE)


## SARI-SARI STORE Activity 1 LEARN -- Store Word Cards -- production route.
func _open_sari_sari_word_cards() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(SARI_SARI_WORD_CARDS_SCENE):
		push_warning("[WordTrailSession] Store Word Cards could not be opened: %s"
			% SARI_SARI_WORD_CARDS_SCENE)


## Day 5 FARM Activity 1 LEARN -- The Helpful Farm Mission -- production route.
func _open_farm_word_cards() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(FARM_WORD_CARDS_SCENE):
		push_warning("[WordTrailSession] Farm Word Cards could not be opened: %s"
			% FARM_WORD_CARDS_SCENE)


## Day 5 FARM Activity 2 EXPLORE -- The Helpful Farm Mission signboards -- production route.
func _open_farm_explore_signboards() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(FARM_EXPLORE_SCENE):
		push_warning("[WordTrailSession] Farm Explore signboards could not be opened: %s"
			% FARM_EXPLORE_SCENE)


## Day 5 FARM Activity 3 SIMULATE -- The Helpful Farm Mission simulation -- production route.
func _open_farm_simulate() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(FARM_SIMULATE_SCENE):
		push_warning("[WordTrailSession] Farm Simulate Mission could not be opened: %s"
			% FARM_SIMULATE_SCENE)


## Day 5 FARM Activity 4 PLAY -- Farm Helper Challenge -- production route.
func _open_farm_play() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(FARM_PLAY_SCENE):
		push_warning("[WordTrailSession] Farm Helper Challenge could not be opened: %s"
			% FARM_PLAY_SCENE)


## Day 6 GYMNASIUM Activity 1 LEARN -- Gym Word Badges -- production route.
func _open_gym_word_badges() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(GYM_WORD_BADGES_SCENE):
		push_warning("[WordTrailSession] Gym Word Badges could not be opened: %s"
			% GYM_WORD_BADGES_SCENE)


## Day 6 GYMNASIUM Activity 2 EXPLORE -- Gym Word Hunt -- production route.
func _open_gym_explore() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(GYM_EXPLORE_SCENE):
		push_warning("[WordTrailSession] Gym Word Hunt could not be opened: %s"
			% GYM_EXPLORE_SCENE)


## Day 6 GYMNASIUM Activity 3 SIMULATE -- Kind Words Challenge -- production route.
func _open_gym_kind_words() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(GYM_KIND_WORDS_SCENE):
		push_warning("[WordTrailSession] Kind Words Challenge could not be opened: %s"
			% GYM_KIND_WORDS_SCENE)


## Day 6 GYMNASIUM Activity 4 PLAY -- Gym Sentence Builder -- production route.
func _open_gym_sentence_builder() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(GYM_SENTENCE_BUILDER_SCENE):
		push_warning("[WordTrailSession] Gym Sentence Builder could not be opened: %s"
			% GYM_SENTENCE_BUILDER_SCENE)


## Session 7 LIBUACAN Activity 1 LEARN -- Cold Spring Word Cards -- production route.
func _open_libuacan_word_cards() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(LIBUACAN_WORD_CARDS_SCENE):
		push_warning("[WordTrailSession] Libuacan Word Cards could not be opened: %s"
			% LIBUACAN_WORD_CARDS_SCENE)


## Session 8 SCHOOL Activity 1 LEARN -- Maglambing Word Quest Final Challenge -- production route.
func _open_school_word_cards() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(SCHOOL_WORD_CARDS_SCENE):
		push_warning("[WordTrailSession] School Word Cards could not be opened: %s"
			% SCHOOL_WORD_CARDS_SCENE)


## Session 8 SCHOOL Activity 2 EXPLORE -- Final Challenge: Find the Word -- production route.
func _open_school_explore() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(SCHOOL_EXPLORE_SCENE):
		push_warning("[WordTrailSession] School Explore could not be opened: %s"
			% SCHOOL_EXPLORE_SCENE)


## Session 8 SCHOOL Activity 3 SIMULATE -- Maglambing Word Quest Final Challenge.
func _open_school_simulate() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(SCHOOL_SIMULATE_SCENE):
		push_warning("[WordTrailSession] School Simulate could not be opened: %s"
			% SCHOOL_SIMULATE_SCENE)


## Session 8 SCHOOL Activity 4 PLAY -- Maglambing Word Quest Final Challenge.
func _open_school_play() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(SCHOOL_PLAY_SCENE):
		push_warning("[WordTrailSession] School Play could not be opened: %s"
			% SCHOOL_PLAY_SCENE)


## Session 7 LIBUACAN Activity 2 EXPLORE -- Community Story Hunt -- production route.
func _open_libuacan_story_hunt() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(LIBUACAN_STORY_HUNT_SCENE):
		push_warning("[WordTrailSession] Libuacan Story Hunt could not be opened: %s"
			% LIBUACAN_STORY_HUNT_SCENE)


## Session 7 LIBUACAN Activity 3 SIMULATE -- Libuacan Community Story Hunt -- production route.
func _open_libuacan_lost_purse() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(LIBUACAN_LOST_PURSE_SCENE):
		push_warning("[WordTrailSession] Libuacan Community Story Hunt could not be opened: %s"
			% LIBUACAN_LOST_PURSE_SCENE)


## Session 7 LIBUACAN Activity 4 PLAY -- Libuacan Word Quest -- production route.
func _open_libuacan_word_quest() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(LIBUACAN_WORD_QUEST_SCENE):
		push_warning("[WordTrailSession] Libuacan Word Quest could not be opened: %s"
			% LIBUACAN_WORD_QUEST_SCENE)


## SARI-SARI STORE Activity 2 EXPLORE -- Complete the Store Messages -- production route.
func _open_sari_sari_store_messages() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(SARI_SARI_STORE_MESSAGES_SCENE):
		push_warning("[WordTrailSession] Complete the Store Messages could not be opened: %s"
			% SARI_SARI_STORE_MESSAGES_SCENE)


## SARI-SARI STORE Activity 3 SIMULATE -- Customer and Storekeeper Dialogue.
func _open_sari_sari_store_dialogue() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(SARI_SARI_STORE_DIALOGUE_SCENE):
		push_warning("[WordTrailSession] Customer and Storekeeper Dialogue could not be opened: %s"
			% SARI_SARI_STORE_DIALOGUE_SCENE)


## SARI-SARI STORE Activity 4 PLAY -- Return-the-Purse Mission -- production route.
func _open_sari_sari_return_purse() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	if not SceneRouter.goto_scene_faded(SARI_SARI_RETURN_PURSE_SCENE):
		push_warning("[WordTrailSession] Return-the-Purse Mission could not be opened: %s"
			% SARI_SARI_RETURN_PURSE_SCENE)


func _open_step(step_id: String) -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	# ROAD Activity 1 LEARN is the dedicated Safe Road Word Trail screen. The in-screen
	# step1 view stays reachable through the documented entry_view hook and its tests.
	if _location_id == "road" and step_id == "step1":
		_open_safe_road_word_trail()
		return
	if _location_id == "road" and step_id == "step2":
		_open_safe_road_explore()
		return
	if _location_id == "road" and step_id == "step3":
		_open_safe_road_simulate()
		return
	if _location_id == "road" and step_id == "step4":
		_open_safe_road_play()
		return
	# CHURCH Activity 1 LEARN is the dedicated Church Word Path screen. The in-screen
	# step1 view stays reachable through the documented entry_view hook and its tests.
	if _location_id == "church" and step_id == "step1":
		_open_church_word_path()
		return
	# CHURCH Activity 2 EXPLORE is the dedicated Church Word Match screen.
	if _location_id == "church" and step_id == "step2":
		_open_church_word_match()
		return
	# CHURCH Activity 3 SIMULATE is the dedicated Kindness Words screen.
	if _location_id == "church" and step_id == "step3":
		_open_church_kindness_words()
		return
	# CHURCH Activity 4 PLAY is the dedicated Kindness Words Play screen.
	if _location_id == "church" and step_id == "step4":
		_open_church_kindness_play()
		return
	# SARI-SARI STORE Activity 1 LEARN is the dedicated Store Word Cards screen.
	if _location_id == "sari_sari_store" and step_id == "step1":
		_open_sari_sari_word_cards()
		return
	# SARI-SARI STORE Activity 3 SIMULATE is the Customer and Storekeeper Dialogue.
	if _location_id == "sari_sari_store" and step_id == "step3":
		_open_sari_sari_store_dialogue()
		return
	# SARI-SARI STORE Activity 2 EXPLORE is the dedicated Complete the Store Messages screen.
	if _location_id == "sari_sari_store" and step_id == "step2":
		_open_sari_sari_store_messages()
		return
	# SARI-SARI STORE Activity 4 PLAY is the dedicated Return-the-Purse Mission screen.
	if _location_id == "sari_sari_store" and step_id == "step4":
		_open_sari_sari_return_purse()
		return
	# Day 5 FARM Activity 1 LEARN is the dedicated Helpful Farm Mission screen.
	if _location_id == "farm" and step_id == "step1":
		_open_farm_word_cards()
		return
	# Day 5 FARM Activity 2 EXPLORE is the dedicated Helpful Farm Mission signboard screen.
	if _location_id == "farm" and step_id == "step2":
		_open_farm_explore_signboards()
		return
	# Day 5 FARM Activity 3 SIMULATE is the dedicated Helpful Farm Mission simulation screen.
	if _location_id == "farm" and step_id == "step3":
		_open_farm_simulate()
		return
	# Day 5 FARM Activity 4 PLAY is the dedicated Farm Helper Challenge screen.
	if _location_id == "farm" and step_id == "step4":
		_open_farm_play()
		return
	# Day 6 GYMNASIUM Activity 1 LEARN is the dedicated Gym Word Badges screen.
	if _location_id == "gymnasium" and step_id == "step1":
		_open_gym_word_badges()
		return
	# Day 6 GYMNASIUM Activity 2 EXPLORE is the dedicated Gym Word Hunt screen.
	if _location_id == "gymnasium" and step_id == "step2":
		_open_gym_explore()
		return
	# Day 6 GYMNASIUM Activity 3 SIMULATE is the dedicated Kind Words Challenge screen.
	if _location_id == "gymnasium" and step_id == "step3":
		_open_gym_kind_words()
		return
	# Day 6 GYMNASIUM Activity 4 PLAY is the dedicated Gym Sentence Builder screen.
	if _location_id == "gymnasium" and step_id == "step4":
		_open_gym_sentence_builder()
		return
	# Session 7 LIBUACAN Activity 1 LEARN is the dedicated Cold Spring Word Cards screen.
	# The in-screen step1 view stays reachable through the documented entry_view hook.
	if _location_id == "libuacan_cold_spring" and step_id == "step1":
		_open_libuacan_word_cards()
		return
	# Session 8 SCHOOL Activity 1 LEARN is the dedicated Final Challenge review screen.
	# The in-screen step1 view stays reachable through the documented entry_view hook.
	if _location_id == "school" and step_id == "step1":
		_open_school_word_cards()
		return
	# Session 8 SCHOOL Activity 2 EXPLORE is the dedicated Find the Word screen.
	# The in-screen step2 view stays reachable through the documented entry_view hook.
	if _location_id == "school" and step_id == "step2":
		_open_school_explore()
		return
	# Session 8 SCHOOL Activity 3 SIMULATE is the dedicated Final Challenge screen.
	# The in-screen step3 view stays reachable through the documented entry_view hook.
	if _location_id == "school" and step_id == "step3":
		_open_school_simulate()
		return
	# Session 8 SCHOOL Activity 4 PLAY is the dedicated Final Word Quest screen.
	# Direct entry (entry_view = "step4") routes here too, from _enter_view.
	if _location_id == "school" and step_id == "step4":
		_open_school_play()
		return
	# Session 7 LIBUACAN Activity 2 EXPLORE is the dedicated Community Story Hunt screen.
	if _location_id == "libuacan_cold_spring" and step_id == "step2":
		_open_libuacan_story_hunt()
		return
	# Session 7 LIBUACAN Activity 3 SIMULATE is the dedicated Lost Purse screen.
	if _location_id == "libuacan_cold_spring" and step_id == "step3":
		_open_libuacan_lost_purse()
		return
	# Session 7 LIBUACAN Activity 4 PLAY is the dedicated Libuacan Word Quest screen.
	if _location_id == "libuacan_cold_spring" and step_id == "step4":
		_open_libuacan_word_quest()
		return
	_view = step_id
	_begin_step(step_id)
	_render()


func _open_progress() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	GameState.active_session_id = ""
	SceneRouter.goto_scene(PROGRESS_SCENE)


func _back_to_village() -> void:
	Session1Audio.play_sfx(Session1Audio.KEY_CLICK)
	WordTrailAudio.stop()
	GameState.active_session_id = ""
	SceneRouter.goto_scene(MAP_SCENE)


func _build_missing(message: String) -> void:
	_clear()
	add_child(_calm_backdrop())
	var margin: MarginContainer = MarginContainer.new()
	UIKit.fill(margin)
	margin.add_theme_constant_override("margin_left", int(UIKit.px(80)))
	margin.add_theme_constant_override("margin_right", int(UIKit.px(80)))
	add_child(margin)
	var centre: CenterContainer = CenterContainer.new()
	margin.add_child(centre)
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_box(28.0, 22.0, 22.0))
	centre.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	panel.add_child(column)
	var title: Label = _display_label("MISSION NOT AVAILABLE", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var body: Label = _body_label(message, 16, COLOR_INK, true)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(body)
	var back: Button = _flat_button("BACK TO VILLAGE", true, 260.0, 17)
	back.pressed.connect(_back_to_village)
	column.add_child(back)


func _build_locked() -> void:
	_clear()
	add_child(_calm_backdrop())
	var margin: MarginContainer = MarginContainer.new()
	UIKit.fill(margin)
	margin.add_theme_constant_override("margin_left", int(UIKit.px(80)))
	margin.add_theme_constant_override("margin_right", int(UIKit.px(80)))
	add_child(margin)
	var centre: CenterContainer = CenterContainer.new()
	margin.add_child(centre)
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_box(28.0, 22.0, 22.0))
	centre.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", int(UIKit.px(10.0)))
	panel.add_child(column)
	var title: Label = _display_label("STILL LOCKED", 28)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var message: String = GameState.progression().access_message(_location_id, GameState.unlocked_locations)
	var body: Label = _body_label(message, 16, COLOR_INK, true)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(body)
	var back: Button = _flat_button("BACK TO VILLAGE", true, 260.0, 17)
	back.pressed.connect(_back_to_village)
	column.add_child(back)
