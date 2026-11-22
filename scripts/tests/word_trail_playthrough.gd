extends Node
## Plays every Day 2-4 activity through the real screen, pressing the real answer buttons
## and NEXT control. Verifies the recorded scores, the Daily/main separation, and the
## unlock chain. Runs against a disposable save only.
##
## Run:
##   Godot --headless --path <project> --quit-after 6000 \
##       res://scenes/tests/WordTrailHarness.tscn

const SCENE_PATH: String = "res://scenes/ui/WordTrailSession.tscn"
const LOCATIONS: Array[String] = ["road", "church", "sari_sari_store"]

var _failures: int = 0
var _guard: TestSaveGuard = null


func _ready() -> void:
	# This test asserts the real sequential lock, so keep review mode out of the run.
	ActivityReviewMode.set_test_override(false)
	_guard = TestSaveGuard.new("word_trail_playthrough")
	if _guard.path.is_empty():
		_fail("the save guard could not isolate this run")
		_finish()
		return
	GameState.reset_progress()
	await get_tree().process_frame

	# Unlock the destinations through the real completion path, so the session gate the
	# screen applies is the same one a learner passes.
	GameState.record_attempt("home", 20, 20)
	_check(GameState.is_location_unlocked("road"), "Home completion unlocks Road")

	for location: String in LOCATIONS:
		print("")
		print("== %s ==" % location)
		_check(GameState.is_location_unlocked(location), "%s is unlocked before play" % location)
		await _play_daily(location)
		if location == "road":
			_check(not GameState.is_location_unlocked("church"),
				"finishing Road's Daily Task does not unlock Church")
		await _play_steps(location)
		_check(GameState.is_location_unlocked(location), "%s stays accessible" % location)

	_check(GameState.is_location_unlocked("church"), "Road PLAY unlocks Church")
	_check(GameState.is_location_unlocked("sari_sari_store"), "Church PLAY unlocks Store")
	_check(GameState.is_location_unlocked("farm"), "Store PLAY unlocks Farm")

	print("")
	print("== Stars ==")
	for location: String in LOCATIONS:
		_check(GameState.best_stars(location) > 0,
			"%s earned at least one star through the existing reward path (got %d)" % [
				location, GameState.best_stars(location)])

	await _test_review_access()
	_finish()


func _play_daily(location: String) -> void:
	var screen: Control = _open(location, "daily")
	if screen == null:
		return
	var content: WordTrailContent = screen.get("_content")
	var items: Array = content.daily_items()
	for item: Dictionary in items:
		if not _press_answer(screen, str(item.get("answer", ""))):
			_fail("%s Daily Task: no enabled button for '%s'" % [location, str(item.get("answer", ""))])
			_free(screen)
			return
		_press_next(screen)
		await get_tree().process_frame
	_check(int(screen.get("_daily_index")) >= items.size(),
		"%s Daily Task reached the end (%d/%d)" % [location, int(screen.get("_daily_index")), items.size()])
	_check(int(screen.get("_daily_correct")) == items.size(),
		"%s Daily Task scored %d/10" % [location, int(screen.get("_daily_correct"))])
	_check(GameState.daily_completed(location), "%s Daily Task is recorded" % location)
	_check(GameState.daily_correct(location) == items.size(),
		"%s saved Daily score is 10" % location)
	_free(screen)
	await get_tree().process_frame


func _play_steps(location: String) -> void:
	for step_id: String in ["step1", "step2", "step3", "step4"]:
		var screen: Control = _open(location, step_id)
		if screen == null:
			return
		var items: Array = screen.get("_items")
		for item: Dictionary in items:
			var answer: String = str(item.get("answer", item.get("target", "")))
			if not _press_answer(screen, answer):
				_fail("%s %s: no enabled button for '%s'" % [location, step_id, answer])
				_free(screen)
				return
			_press_next(screen)
			await get_tree().process_frame
		_check(int(screen.get("_index")) >= items.size(),
			"%s %s reached the end" % [location, step_id])
		_check(int(screen.get("_correct")) == items.size(),
			"%s %s scored %d/%d (got %d)" % [location, step_id, items.size(), items.size(),
				int(screen.get("_correct"))])
		_check(GameState.word_trail_step_completed(location, step_id),
			"%s %s is recorded complete" % [location, step_id])
		_check(int(GameState.word_trail_step(location, step_id).get("correct", -1)) == items.size(),
			"%s %s saved score is %d" % [location, step_id, items.size()])
		_free(screen)
		await get_tree().process_frame


func _open(location: String, view: String) -> Control:
	WordTrailSession.entry_location = location
	WordTrailSession.entry_view = view
	var screen: Control = load(SCENE_PATH).instantiate()
	add_child(screen)
	if screen.get("_content") == null:
		_fail("%s %s failed to open its content" % [location, view])
		_free(screen)
		return null
	return screen


## Opens the real Day 2-4 screens on a completely fresh profile. Review mode must let each
## one load its content without a single earlier completion, and turning it off must put the
## original lock straight back.
func _test_review_access() -> void:
	print("")
	print("== Review mode opens Day 2-4 with no prior progress ==")
	GameState.reset_progress()
	ActivityReviewMode.set_test_override(true)
	for location: String in LOCATIONS:
		_check(GameState.progression().can_start_session(location, GameState.unlocked_locations),
			"%s passes the shipped gate in review mode" % location)
		var screen: Control = _open(location, "hub")
		if screen != null:
			_check(str(screen.get("_view")) == "hub", "%s opened its real hub screen" % location)
			_free(screen)
			await get_tree().process_frame
	_check(GameState.progression().can_start_session("farm", GameState.unlocked_locations),
		"Day 5 Farm is enterable even though its content is pending")

	ActivityReviewMode.set_test_override(false)
	_check(not GameState.progression().can_start_session("road", GameState.unlocked_locations),
		"turning review mode off locks Road again on the same fresh profile")


func _press_answer(screen: Control, answer: String) -> bool:
	var needle: String = _word_key(answer)
	for button: Button in _buttons(screen):
		if button.disabled or _word_key(button.text) != needle:
			continue
		button.pressed.emit()
		return true
	return false


func _press_next(screen: Control) -> void:
	var next: Node = screen.find_child("NextButton", true, false)
	if next is Button:
		next.pressed.emit()


## Sentence words keep their punctuation on screen ("church."), while the answer key names
## the word itself ("church"). Normalise both sides the same way the screen does.
func _word_key(word: String) -> String:
	return word.strip_edges().to_lower().trim_suffix(".").trim_suffix(",").trim_suffix("!") \
		.trim_suffix("?").trim_suffix(":").trim_suffix(";").strip_edges()


func _buttons(node: Node) -> Array[Button]:
	var out: Array[Button] = []
	for child: Node in node.get_children():
		if child is Button:
			out.append(child as Button)
		out.append_array(_buttons(child))
	return out


func _free(screen: Control) -> void:
	if screen != null and is_instance_valid(screen):
		remove_child(screen)
		screen.queue_free()


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)


func _finish() -> void:
	if _guard != null and not _guard.finish():
		_failures += 1
		print("   FAIL the inherited save changed during this run")
	if _failures == 0:
		print("RESULT: PASS - every Day 2-4 Daily Task and step was played and recorded.")
	else:
		print("RESULT: FAIL - %d error(s)." % _failures)
	get_tree().quit(0 if _failures == 0 else 1)
