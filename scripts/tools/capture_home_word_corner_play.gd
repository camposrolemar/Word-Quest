extends Node
## DIAGNOSTIC TOOL - live visual QA for Session 1 HOME / Activity 4 PLAY.
##
## Not part of the game. Run WINDOWED (headless cannot screenshot), once per
## resolution. Walks the REAL sequence with real button emits: welcome -> START ->
## Part 1 (wrong tap framed on item 1) -> Part 2 sentence tokens (wrong tap framed)
## -> absent-word cards -> completion with missed review -> PRACTICE AGAIN.
##
##   Godot.exe --path C:\Maglambing-Word-Quest --resolution 1280x720 \
##       scenes/tools/capture_home_word_corner_play.tscn \
##       -- --test-save-dir=user://__test_saves__/capture_home_word_corner_play/local
##
## Output: <project>-review/build/screenshots/session_1_home_play/

const LESSON_SCENE: String = "res://scenes/ui/WordCornerPlay.tscn"

var _out_dir: String = ReviewPaths.build_screenshots() + "/session_1_home_play"
var _save: TestSaveGuard = null
var _lesson: Control = null
var _shots: int = 0
var _shot_failures: int = 0


func _ready() -> void:
	_save = TestSaveGuard.new("capture_home_word_corner_play")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	get_tree().root.get_viewport().gui_disable_input = true

	GameState.reset_progress()
	GameState.set_profile("Jelian", "girl")
	WordCornerPlay.suppress_navigation = true
	await get_tree().process_frame

	_lesson = (load(LESSON_SCENE) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_lesson)
	await _settle(40)
	await _shot("01_welcome")

	_press_named("StartButton")
	await _settle(16)
	await _shot("02_part1_item1")
	_press_named("ListenButton")
	await _settle(4)

	# Item 1 wrong, then correct.
	if not _press_wrong():
		push_error("capture: no wrong choice on item 1")
		_finish_capture(1)
		return
	await _settle(8)
	await _shot("03_part1_item1_wrong")
	if not _press_correct():
		push_error("capture: no correct choice on item 1")
		_finish_capture(1)
		return
	await _settle(8)
	await _shot("04_part1_item1_correct")
	_press_named("NextButton")
	await _settle(12)

	# Items 2..9 straight correct.
	for index: int in range(1, 9):
		if not _press_correct():
			push_error("capture: no correct choice on item %d" % (index + 1))
			_finish_capture(1)
			return
		await _settle(5)
		_press_named("NextButton")
		await _settle(10)

	# Item 10 (Part 1 final), then Part 2 opens on the sentence tokens.
	await _shot("05_part1_item10")
	if not _press_correct():
		push_error("capture: no correct choice on item 10")
		_finish_capture(1)
		return
	await _settle(6)
	_press_named("NextButton")
	await _settle(14)
	await _shot("06_part2_sentence")

	# Part 2 item 11 wrong tap on a sentence token, then correct.
	if not _press_wrong():
		push_error("capture: no wrong token on item 11")
		_finish_capture(1)
		return
	await _settle(8)
	await _shot("07_part2_wrong")
	if not _press_correct():
		push_error("capture: no correct token on item 11")
		_finish_capture(1)
		return
	await _settle(6)
	_press_named("NextButton")
	await _settle(12)

	# Items 12-13 correct, item 14 is the first absent-word card item.
	for index: int in range(11, 13):
		if not _press_correct():
			push_error("capture: no correct choice on item %d" % (index + 1))
			_finish_capture(1)
			return
		await _settle(5)
		_press_named("NextButton")
		await _settle(12)
	await _shot("08_part2_absent_cards")
	if not _press_correct():
		push_error("capture: no correct card on item 14")
		_finish_capture(1)
		return
	await _settle(6)
	_press_named("NextButton")
	await _settle(12)

	# Items 15..20 correct to completion.
	for index: int in range(14, 20):
		if not _press_correct():
			push_error("capture: no correct choice on item %d" % (index + 1))
			_finish_capture(1)
			return
		await _settle(5)
		_press_named("NextButton")
		await _settle(12)
	await _settle(10)
	await _shot("09_completion_missed_review")
	_press_named("ReviewButton")
	await _settle(6)
	await _shot("09b_completion_review_open")
	_check(_lesson != null and bool(_lesson.get("completed")),
		"capture reached completion")
	# Approved D2 first-try scoring: this walk deliberately misses items 1 and 11
	# first, so the final first-try score is 18/20, not a perfect 20/20.
	_check(int(_lesson.get("score")) == 18, "capture final score is 18 (first-try rule)")

	# Missed-word review -> missed-only practice (missed words: the, it).
	_press_named("PracticeMissedButton")
	await _settle(12)
	await _shot("11_missed_practice_item1")
	if not _press_practice_correct():
		push_error("capture: no correct practice choice on missed item 1")
		_finish_capture(1)
		return
	await _settle(6)
	await _shot("12_missed_practice_correct")
	_press_named("PracticeNextButton")
	await _settle(12)
	if not _press_practice_correct():
		push_error("capture: no correct practice choice on missed item 2")
		_finish_capture(1)
		return
	await _settle(5)
	_press_named("PracticeNextButton")
	await _settle(12)
	await _shot("13_missed_practice_done")
	_check(int(_lesson.get("score")) == 18,
		"missed practice does not change the original score")
	_press_named("BackToResultsButton")
	await _settle(10)

	_press_named("PracticeAgainButton")
	await _settle(14)
	await _shot("10_practice_again_item1")
	_check(int(_lesson.get("item_index")) == 0 and int(_lesson.get("score")) == 0,
		"PRACTICE AGAIN resets to item 1")
	_check(int(_lesson.get("completed_items")) == 0
		and int(_lesson.get("first_attempt_errors")) == 0,
		"PRACTICE AGAIN resets completed/error counters")
	_finish_capture(0 if _shot_failures == 0 else 1)


func _finish_capture(code: int) -> void:
	print("CAPTURE DONE - %d screenshot(s), %d failure(s), exit %d" % [_shots, _shot_failures, code])
	WordCornerPlay.suppress_navigation = false
	if not _save.finish() and code == 0:
		code = 1
	get_tree().quit(code)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("CAPTURE OK   %s" % message)
	else:
		_shot_failures += 1
		print("CAPTURE FAIL %s" % message)


func _expected() -> String:
	return str(_lesson.call("_expected_answer")).strip_edges().to_lower()


func _choice_buttons() -> Array:
	return _lesson.get("_choice_buttons") as Array


func _press_practice_correct() -> bool:
	var expected: String = str(_lesson.call("_practice_current_word")).strip_edges().to_lower()
	for entry: Variant in _choice_buttons():
		var button: Button = entry as Button
		if button != null and button.text.strip_edges().to_lower() == expected:
			button.pressed.emit()
			return true
	return false


func _press_correct() -> bool:
	var expected: String = _expected()
	for entry: Variant in _choice_buttons():
		var button: Button = entry as Button
		if button != null and button.text.strip_edges().to_lower() == expected:
			button.pressed.emit()
			return true
	return false


func _press_wrong() -> bool:
	var expected: String = _expected()
	for entry: Variant in _choice_buttons():
		var button: Button = entry as Button
		if button != null and button.text.strip_edges().to_lower() != expected:
			button.pressed.emit()
			return true
	return false


func _press_named(node_name: String) -> void:
	if _lesson == null:
		return
	var button: Button = _lesson.find_child(node_name, true, false) as Button
	if button == null:
		push_warning("capture: button '%s' missing" % node_name)
		_shot_failures += 1
		return
	button.pressed.emit()


func _settle(frames: int) -> void:
	for frame: int in frames:
		await get_tree().process_frame


func _shot(tag: String) -> void:
	await _settle(2)
	await RenderingServer.frame_post_draw
	var image: Image = get_tree().root.get_texture().get_image()
	if image == null:
		print("CAPTURE FAILED: no image for %s" % tag)
		_shot_failures += 1
		return
	var path: String = "%s/%s_%dx%d.png" % [
		_out_dir, tag, image.get_width(), image.get_height()]
	var error: int = image.save_png(path)
	if error == OK:
		_shots += 1
		print("CAPTURE OK   %s" % path)
	else:
		_shot_failures += 1
		print("CAPTURE FAIL %s  error %d" % [path, error])
