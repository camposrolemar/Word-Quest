extends Node
## DIAGNOSTIC TOOL - captures the Day 5-8 Word Trail screens from the real window.
##
## Not part of the game. Mirrors capture_word_trail.gd, but for the Gymnasium, Farm,
## Libuacan Cold Spring and Maglambing Integrated School days, which use the extended
## content kinds (learn_card, sentence_choice, question, sequence_events). Every screen is
## the shipped scene, opened through the same static entry contract the hub uses, and the
## main sessions are completed through the real progression path so each location's Daily
## Task is shown at its honest, unlocked state.
##
##   Godot.exe --path C:\Maglambing-Word-Quest --resolution 1280x720 \
##       scenes/tools/capture_word_trail_days_5_8.tscn
##
## Output: <project>-review/build/screenshots/word_trail_days_5_8/

const SCREEN: String = "res://scenes/ui/WordTrailSession.tscn"
## Journey order. Each one must be completed before the next unlocks, so the capture
## walks the real chain instead of forcing unlock records.
const LOCATIONS: Array[String] = ["farm", "gymnasium", "libuacan_cold_spring", "school"]
const STEP_KINDS: Array[String] = ["learn", "explore", "simulate", "play"]

var _out_dir: String = ReviewPaths.build_screenshots() + "/word_trail_days_5_8"
var _save: TestSaveGuard = null
var _screen: Control = null
var _shots: int = 0


func _ready() -> void:
	_save = TestSaveGuard.new("capture_word_trail_days_5_8")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	get_tree().root.get_viewport().gui_disable_input = true

	# A hard failsafe: this tool runs a real window, and a missing quit would leave the
	# capture waiting forever with no result.
	get_tree().create_timer(120.0).timeout.connect(func() -> void:
		push_error("capture: timed out before finishing")
		get_tree().quit(2))

	_reset_profile()
	await get_tree().process_frame

	# A completely fresh profile with review off: the locked-location gate is the learner's
	# real first view of a Day 5-8 destination.
	ActivityReviewMode.set_test_override(false)
	await _open("farm", "hub")
	await _shot("locked_location_farm")

	# The gated Daily state: the early journey is complete, so the Farm hub is open,
	# but its own main session is not finished yet and the Daily Task stays locked even
	# with review mode on (review bypasses access only, never the Daily gate).
	ActivityReviewMode.set_test_override(true)
	GameState.record_attempt("home", 20, 20)
	GameState.record_attempt("road", 20, 20)
	GameState.record_attempt("church", 20, 20)
	GameState.record_attempt("sari_sari_store", 20, 20)
	await _open("gymnasium", "hub")
	# The Daily gate sits below the four step cards; scroll to the bottom of the hub so the
	# locked Daily control is in frame. Settle first, then set the offset twice with gaps in
	# between so the scroll container has finished its layout before the value is applied.
	await _settle(10)
	_scroll_bottom(_screen)
	await _settle(6)
	_scroll_bottom(_screen)
	await _settle(6)
	await _shot("gated_daily_farm")
	await get_tree().process_frame

	# Contrast shot: Road's Daily Task follows the original Days 1-4 rule, so its hub
	# bottom shows the green unlocked button instead of the locked one.
	await _open("road", "hub")
	await _settle(10)
	_scroll_bottom(_screen)
	await _settle(6)
	_scroll_bottom(_screen)
	await _settle(6)
	await _shot("hub_road_ungated_daily")
	await get_tree().process_frame

	# Finish every main session through the real completion path so each location's Daily
	# Task is shown at its honest, unlocked state.
	for location: String in LOCATIONS:
		for index: int in 4:
			GameState.record_word_trail_step(location, "step%d" % (index + 1), 20, 20, [])
		GameState.record_attempt(location, 20, 20)
	await get_tree().process_frame

	for location: String in LOCATIONS:
		await _open(location, "daily")
		await _shot("%s_01_daily" % location)
		for index: int in 4:
			await _open(location, "step%d" % (index + 1))
			await _shot("%s_0%d_%s" % [location, index + 2, STEP_KINDS[index]])

	# Mid-step states the first item cannot show: the Farm's second round drops the picture
	# clue, and the School's PLAY step carries its find-the-word and fill-in-the-blank forms
	# plus the final progress report. Advancing only re-renders; nothing is scored here.
	await _open("farm", "step1")
	_advance(10)
	await _shot("farm_06_learn_round2")
	await _open("school", "step4")
	_advance(5)
	await _shot("school_06_play_find_word")
	_advance(5)
	await _shot("school_07_play_fill_blank")
	_advance(10)
	await _shot("school_08_final_report")

	print("CAPTURE DONE - %d screenshot(s) in %s" % [_shots, _out_dir])
	if not _save.finish():
		get_tree().quit(1)
		return
	get_tree().quit(0)


func _open(location: String, view: String) -> void:
	_clear_screen()
	# Session 8 step4 direct entry now routes to the dedicated Final Word
	# Quest screen (see WordTrailSession._enter_view), which would replace
	# this tool's scene mid-run. Open that screen directly instead and drive
	# it through its own handlers in _advance.
	if location == "school" and view == "step4":
		WordTrailSession.entry_location = ""
		WordTrailSession.entry_view = "hub"
		_screen = (load("res://scenes/ui/SchoolWordPlay.tscn") as PackedScene).instantiate() as Control
		get_tree().root.add_child(_screen)
		await _settle(12)
		return
	WordTrailSession.entry_location = location
	WordTrailSession.entry_view = view
	_screen = (load(SCREEN) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_screen)
	await _settle(8)


## Advances the hosted step renderer the way an answered NEXT does, without scoring
## anything, to reveal later items. Presentation only: nothing is recorded here.
## The dedicated School PLAY screen has no unscored advance, so it is walked by
## answering each item correctly (this tool runs on a disposable profile).
func _advance(count: int) -> void:
	if _screen == null or not is_instance_valid(_screen):
		return
	if _screen.scene_file_path == "res://scenes/ui/SchoolWordPlay.tscn":
		for _index: int in count:
			_solve_play_item(_screen)
			_screen.call("_on_next_pressed")
			await _settle(3)
		return
	for _index: int in count:
		_screen.call("_next_step_item")
	await _settle(4)


func _solve_play_item(screen: Control) -> void:
	match str(screen.call("current_kind")):
		"listen_choice", "fill_blank", "question":
			var item: Dictionary = screen.call("current_item") as Dictionary
			screen.call("_on_choice_pressed", int(item.get("answer_index", 0)))
		"find_word", "story_find":
			var target: String = str((screen.call("current_item") as Dictionary).get("answer", "")).to_lower()
			for entry: Dictionary in (screen.get("_tokens") as Array):
				if str(entry.get("word", "")) == target:
					screen.call("_on_token_pressed", int(entry.get("index", -1)))
					return


## Scrolls the hosted page all the way down. Re-settling parallel to the value change keeps
## the offset from being applied against a stale layout.
func _scroll_bottom(screen: Control) -> void:
	if screen == null or not is_instance_valid(screen):
		return
	var scroll: ScrollContainer = screen.find_child("PageScroll", true, false) as ScrollContainer
	if scroll == null:
		return
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		push_error("capture: no framebuffer image for %s" % tag)
		return
	var size: Vector2i = image.get_size()
	var path: String = "%s/%s_%dx%d.png" % [_out_dir, tag, size.x, size.y]
	var status: int = image.save_png(path)
	if status != OK:
		push_error("capture: could not save %s (error %d)" % [path, status])
		return
	_shots += 1
	print("  shot %s" % path)


func _reset_profile() -> void:
	GameState.reset_progress()
	GameState.set_profile("Ana", "ana")


func _clear_screen() -> void:
	if _screen != null and is_instance_valid(_screen):
		get_tree().root.remove_child(_screen)
		_screen.queue_free()
	_screen = null


func _settle(frames: int) -> void:
	for _frame: int in frames:
		await get_tree().process_frame
