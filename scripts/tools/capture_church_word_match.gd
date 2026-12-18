extends Node
## Windowed visual QA capture for Church Word Match.
## Godot.exe --path <project> --resolution 1280x720 --windowed \
##   res://scenes/tools/capture_church_word_match.tscn \
##   -- --out=<dir-suffix> --test-save-dir=user://__test_saves__/capture_church_word_match/local
## (windowed on purpose: do NOT add --headless; the isolation arg is mandatory.
##  Scene-based because a --script SceneTree launch never registers autoloads,
##  so the screen's dependencies fail to compile.)

const SCREEN_SCENE: String = "res://scenes/ui/ChurchWordMatch.tscn"
const OUT_DIR_SUFFIX: String = "church_word_match"
const WARM_UP: int = 90
const SETTLE: int = 12

var _screen: Control = null
var _out_dir: String = ""
var _written: int = 0
var _blank: int = 0
var _save: TestSaveGuard = null
var _gs: Node = null


func _ready() -> void:
	_save = TestSaveGuard.new("capture_church_word_match")
	_out_dir = "%s/%s" % [ReviewPaths.build_screenshots(), OUT_DIR_SUFFIX]
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			_out_dir = ReviewPaths.build_screenshots() + "/" + argument.substr(6)
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_gs = get_tree().root.get_node_or_null("GameState")
	ChurchWordMatch.suppress_navigation = true
	ChurchWordMatch.fast_audio = true
	# Let the tree finish setting up before parenting the screen to the root.
	await get_tree().process_frame
	await get_tree().process_frame
	await _run()
	ChurchWordMatch.suppress_navigation = false
	ChurchWordMatch.fast_audio = false
	print("capture_church_word_match: %d written, %d blank/invalid." % [_written, _blank])
	var ok: bool = _blank == 0 and _written >= 10
	if _save != null and not _save.finish():
		ok = false
	get_tree().quit(0 if ok else 1)


func _run() -> void:
	await _capture_for("boy")
	await _capture_for("girl", true)


func _capture_for(char_id: String, only_initial: bool = false) -> void:
	if _screen != null and is_instance_valid(_screen):
		_screen.queue_free()
		_screen = null
		for _i: int in 5:
			await get_tree().process_frame
	if _gs != null:
		_gs.call("reset_progress")
		_gs.call("set_profile", "TEST_PLAYER_ONLY", char_id)
	var packed: PackedScene = load(SCREEN_SCENE) as PackedScene
	if packed == null:
		_blank += 1
		return
	_screen = packed.instantiate() as Control
	get_tree().root.add_child(_screen)
	for _i: int in WARM_UP:
		await get_tree().process_frame
	await _shot("%s_01_p1_initial" % char_id)
	if only_initial:
		return

	# Part 1 wrong feedback on Q1, then correct.
	await _answer_current_wrong()
	await _settle(10)
	await _shot("02_p1_incorrect_feedback")
	await _answer_current_correct()
	await _settle(10)
	await _shot("03_p1_correct_feedback")
	await _click_next()

	# Part 1 final question.
	await _advance_to(9)
	await _shot("04_p1_final_question")
	await _answer_current_correct()
	await _settle(8)
	await _click_next()

	# Part 2 first question: sentence + instruction have played (autoplay).
	await _wait_idle()
	await _settle(8)
	await _shot("05_p2_initial_sentence_and_instruction")

	# Part 2 wrong feedback, then correct.
	await _answer_current_wrong()
	await _settle(10)
	await _shot("06_p2_incorrect_feedback")
	await _answer_current_correct()
	await _settle(10)
	await _shot("07_p2_correct_feedback")
	await _click_next()

	# Part 2 final question, then completion (NEXT finishes the activity).
	await _advance_to(14)
	await _shot("08_p2_final_question")
	await _answer_current_correct()
	await _settle(8)
	await _click_next()
	await _settle(12)
	await _shot("09_completion")


func _sval(key: String, default_val: Variant) -> Variant:
	if _screen == null:
		return default_val
	var v: Variant = _screen.get(key)
	return default_val if v == null else v


func _wait_idle(max_frames: int = 300) -> void:
	for _i: int in max_frames:
		if _screen == null or not is_instance_valid(_screen):
			return
		if not bool(_screen.get("audio_busy")):
			return
		await get_tree().process_frame


func _advance_to(target_index: int) -> void:
	var guard: int = 0
	while int(_sval("item_index", 0)) < target_index and not bool(_sval("completed", false)) and guard < 80:
		guard += 1
		if not bool(_sval("answered", false)):
			await _answer_current_correct()
			await _settle(6)
		await _click_next()
		await _settle(6)


func _answer_current_correct() -> void:
	await _wait_idle()
	var idx: int = int(_sval("item_index", 0))
	var items: Array = []
	items.append_array(ChurchWordMatch.PART1)
	items.append_array(ChurchWordMatch.PART2)
	if idx < 0 or idx >= items.size():
		return
	var ans: String = str((items[idx] as Dictionary).get("answer", ""))
	var btn: Button = _find_choice(ans)
	if btn != null:
		btn.pressed.emit()
		await _settle(4)


func _answer_current_wrong() -> void:
	await _wait_idle()
	var idx: int = int(_sval("item_index", 0))
	var items: Array = []
	items.append_array(ChurchWordMatch.PART1)
	items.append_array(ChurchWordMatch.PART2)
	if idx < 0 or idx >= items.size():
		return
	var item: Dictionary = items[idx] as Dictionary
	var ans: String = str(item.get("answer", ""))
	var choices: Array = item.get("choices", []) as Array
	for c: Variant in choices:
		var cs: String = str(c)
		if cs.to_lower() != ans.to_lower():
			var btn: Button = _find_choice(cs)
			if btn != null:
				btn.pressed.emit()
				await _settle(4)
				return


func _click_next() -> void:
	await _wait_idle()
	if _screen == null:
		return
	var next: Button = _screen.find_child("NextButton", true, false) as Button
	if next != null and next.visible and not next.disabled:
		next.pressed.emit()
		await _settle(8)


func _find_choice(word: String) -> Button:
	if _screen == null:
		return null
	for child: Node in _screen.find_children("*", "Button", true, false):
		var b: Button = child as Button
		if b != null and b.name.begins_with("Choice_") and b.text.strip_edges().to_lower() == word.strip_edges().to_lower():
			return b
	return null


func _settle(frames: int) -> void:
	for _i: int in frames:
		await get_tree().process_frame


func _shot(tag: String) -> void:
	for _i: int in SETTLE:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var vp_tex: Texture2D = get_tree().root.get_texture()
	if vp_tex == null:
		_blank += 1
		return
	var image: Image = vp_tex.get_image()
	if image == null:
		_blank += 1
		return
	var path: String = "%s/%s.png" % [_out_dir, tag]
	if image.save_png(path) != OK:
		_blank += 1
		return
	var min_v: int = 255
	var max_v: int = 0
	var sx: int = maxi(1, image.get_width() / 32)
	var sy: int = maxi(1, image.get_height() / 18)
	for y: int in range(0, image.get_height(), sy):
		for x: int in range(0, image.get_width(), sx):
			var c: Color = image.get_pixel(x, y)
			for ch: float in [c.r, c.g, c.b]:
				var v: int = int(ch * 255.0)
				min_v = mini(min_v, v)
				max_v = maxi(max_v, v)
	if max_v - min_v < 8:
		_blank += 1
		return
	print("capture_church_word_match: wrote %s (%dx%d, spread %d)" % [path, image.get_width(), image.get_height(), max_v - min_v])
	_written += 1
