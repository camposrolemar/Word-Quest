extends Node
## DIAGNOSTIC TOOL - captures the Session 8 Step 4 PLAY screen from the real window.
##
## Not part of the game. Opens the shipped SchoolWordPlay scene, walks the
## five stages through the real answer handlers, and saves rendered frames:
## stage 1, stage 2, stage 3 (blank solved), stage 4 story, stage 5 question,
## the completion report, missed-word practice, and a mobile landscape frame.
##
##   Godot.exe --path C:\Maglambing-Word-Quest --resolution 1280x720 \
##       scenes/tools/capture_school_word_play.tscn -- --test-save-dir=user://__test_saves__/capture_play/local
##
## Output: build/screenshots/school_word_play/

const SCREEN: String = "res://scenes/ui/SchoolWordPlay.tscn"

var _out_dir: String = ""
var _screen: Control = null
var _shots: int = 0


func _ready() -> void:
	_out_dir = ProjectSettings.globalize_path("res://build/screenshots/school_word_play")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	get_tree().root.get_viewport().gui_disable_input = true

	get_tree().create_timer(240.0).timeout.connect(func() -> void:
		push_error("capture: timed out before finishing")
		get_tree().quit(2))

	GameState.reset_progress()
	GameState.set_profile("Ana", "girl")
	SchoolWordPlay.suppress_navigation = true
	# Let the root finish its own setup before adopting the capture screen;
	# adding a child to the root from inside _ready fails ("parent is busy").
	await get_tree().process_frame
	await _open_screen()
	await _settle(20)
	await _shot("stage1_listen_and_choose")

	# Stage 1 solved state, then walk to each stage's first item.
	await _solve_current(false)
	await _shot("stage1_solved")
	await _advance()
	for _i: int in 4:
		await _solve_current(false)
		await _advance()
	await _settle(10)
	await _shot("stage2_find_the_word")
	get_window().size = Vector2i(800, 360)
	await _settle(18)
	await _shot("stage2_mobile_800x360")
	get_window().size = Vector2i(1280, 720)
	await _settle(14)

	for _i: int in 5:
		await _solve_current(false)
		await _advance()
	await _settle(10)
	# Incorrect-answer feedback at mobile landscape: one wrong tap, captured
	# before solving at the same size.
	get_window().size = Vector2i(854, 480)
	await _settle(16)
	var stage3_item: Dictionary = _screen.call("current_item") as Dictionary
	_screen.call("_on_choice_pressed", (int(stage3_item.get("answer_index", 0)) + 1) % 3)
	await _settle(6)
	await _shot("stage3_incorrect_feedback_854x480")
	get_window().size = Vector2i(1280, 720)
	await _settle(16)
	await _shot("stage3_before_choice")
	get_window().size = Vector2i(800, 360)
	await _settle(18)
	await _shot("stage3_mobile_800x360")
	get_window().size = Vector2i(1280, 720)
	await _settle(14)
	await _solve_current(false)
	await _settle(6)
	await _shot("stage3_blank_solved")

	# Finish stage 3 (its first item is already solved and advanced below).
	await _advance()
	for _i: int in 3:
		await _solve_current(false)
		await _advance()
	await _settle(10)
	await _shot("stage4_read_the_story")
	await _solve_current(false)
	await _advance()
	await _settle(8)
	await _shot("stage4_chunk2_said")
	await _solve_current(false)
	await _advance()
	await _settle(8)
	await _shot("stage4_chunk3_returning")
	get_window().size = Vector2i(800, 360)
	await _settle(18)
	await _shot("stage4_mobile_800x360")
	get_window().size = Vector2i(1280, 720)
	await _settle(14)
	await _solve_current(false)
	await _advance()
	await _settle(10)
	await _shot("stage5_answer_the_question")
	await _solve_current(false)
	await _advance()
	await _settle(10)
	await _shot("stage5_q19_who_said")
	await _solve_current(false)
	await _advance()
	await _settle(10)
	await _shot("stage5_q20_longest")
	get_window().size = Vector2i(800, 360)
	await _settle(18)
	await _shot("stage5_mobile_800x360")
	get_window().size = Vector2i(1280, 720)
	await _settle(14)

	# Finish with one miss so the report shows words to practice.
	await _solve_current(true)
	await _advance()
	await _settle(14)
	await _shot("completion_report")
	# Completion report at the smallest landscape size must still fit whole.
	get_window().size = Vector2i(800, 360)
	await _settle(20)
	await _shot("completion_mobile_800x360")
	get_window().size = Vector2i(1280, 720)
	await _settle(16)

	var practice_button: Button = _screen.find_child("PracticeMissedButton", true, false) as Button
	if practice_button != null:
		practice_button.pressed.emit()
		await _settle(12)
		await _shot("practice_missed_words")
	else:
		push_error("capture: no PracticeMissedButton on the completion report")

	# Mobile landscape: a narrower window must keep NEXT visible without scrolling.
	get_window().size = Vector2i(854, 480)
	await _settle(24)
	await _shot("mobile_landscape_854x480")

	# Direct entry: a survivor node on the root (outside this tool's scene,
	# so the router's scene change cannot free it) captures the result of
	# opening WordTrailSession with entry_view="step4" at 1280x720 and
	# 800x360. This tool's scene is replaced by that navigation; the
	# survivor finishes the run and quits.
	_clear_screen()
	get_window().size = Vector2i(1280, 720)
	if not GameState.unlocked_locations.has("school"):
		GameState.unlocked_locations.append("school")
	var survivor_script: GDScript = load("res://scripts/tools/capture_direct_entry_survivor.gd") as GDScript
	var survivor: Node = survivor_script.new()
	survivor.set("out_dir", _out_dir)
	get_tree().root.add_child(survivor)
	WordTrailSession.entry_location = "school"
	WordTrailSession.entry_view = "step4"
	_screen = (load("res://scenes/ui/WordTrailSession.tscn") as PackedScene).instantiate() as Control
	get_tree().root.add_child(_screen)
	print("CAPTURE DONE - %d screenshot(s) in %s (direct-entry survivor continues)" % [_shots, _out_dir])
	return
	SchoolWordPlay.suppress_navigation = false
	get_tree().quit(0)


func _clear_screen() -> void:
	if _screen != null and is_instance_valid(_screen):
		get_tree().root.remove_child(_screen)
		_screen.queue_free()
	_screen = null


func _open_screen() -> void:
	_screen = (load(SCREEN) as PackedScene).instantiate() as Control
	get_tree().root.add_child(_screen)
	await _settle(8)


func _settle(frames: int) -> void:
	for _frame: int in frames:
		await get_tree().process_frame


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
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


func _token_index_for(word: String, skip_first: bool = false) -> int:
	var tokens: Array = _screen.get("_tokens") as Array
	var seen: bool = false
	for entry: Dictionary in tokens:
		if str(entry.get("word", "")) != word.to_lower():
			continue
		if skip_first and not seen:
			seen = true
			continue
		return int(entry.get("index", -1))
	return -1


func _wrong_token_index() -> int:
	var tokens: Array = _screen.get("_tokens") as Array
	var target: String = str((_screen.call("current_item") as Dictionary).get("answer", "")).to_lower()
	for entry: Dictionary in tokens:
		if str(entry.get("word", "")) != target:
			return int(entry.get("index", -1))
	return -1


func _solve_current(miss_first: bool) -> void:
	var kind: String = str(_screen.call("current_kind"))
	match kind:
		"listen_choice", "fill_blank", "question":
			var item: Dictionary = _screen.call("current_item") as Dictionary
			var answer: int = int(item.get("answer_index", 0))
			if miss_first:
				_screen.call("_on_choice_pressed", (answer + 1) % 3)
				await _settle(3)
			_screen.call("_on_choice_pressed", answer)
		"find_word", "story_find":
			if miss_first:
				_screen.call("_on_token_pressed", _wrong_token_index())
				await _settle(3)
			var target: String = str((_screen.call("current_item") as Dictionary).get("answer", ""))
			_screen.call("_on_token_pressed", _token_index_for(target))
	await _settle(3)


func _advance() -> void:
	_screen.call("_on_next_pressed")
	await _settle(8)
