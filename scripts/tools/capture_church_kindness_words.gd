extends Node
## Windowed visual QA capture for CHURCH / Activity 3 - SIMULATE.
##
##   & "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --resolution 1280x720 `
##       "res://scenes/tools/capture_church_kindness_words.tscn" -- `
##       --test-save-dir=user://__test_saves__/kindness_capture/local
##
## Writes 12 required states for the Boy and the Girl avatar. Every PNG is read back and
## checked for real pixel variation, so a blank frame can never be reported as QA evidence.

const SCREEN_SCENE: String = "res://scenes/ui/ChurchKindnessWords.tscn"
const OUT_DIR_SUFFIX: String = "church_kindness_words"
const WARM_UP: int = 90
const SETTLE: int = 12
const STATES: int = 12

var _screen: Control = null
var _out_dir: String = ""
var _written: int = 0
var _blank: int = 0
var _save: TestSaveGuard = null
var _gs: Node = null


func _ready() -> void:
	_save = TestSaveGuard.new("capture_church_kindness_words")
	_out_dir = "%s/%s" % [ReviewPaths.build_screenshots(), OUT_DIR_SUFFIX]
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_gs = get_node_or_null("/root/GameState")
	ChurchKindnessWords.suppress_navigation = true
	call_deferred("_run")


func _run() -> void:
	var intro_only: bool = "--intro-only" in OS.get_cmdline_user_args()
	if intro_only:
		await _capture_intro_only("boy")
		ChurchKindnessWords.suppress_navigation = false
		print("capture_church_kindness_words: intro-only %d written, %d blank/invalid." % [_written, _blank])
		var ok_intro: bool = _blank == 0 and _written >= 1
		if _save != null and not _save.finish():
			ok_intro = false
		get_tree().quit(0 if ok_intro else 1)
		return
	await _capture_for("boy")
	await _capture_for("girl")
	ChurchKindnessWords.suppress_navigation = false
	print("capture_church_kindness_words: %d written, %d blank/invalid." % [
		_written, _blank])
	var ok: bool = _blank == 0 and _written >= STATES * 2
	if _save != null and not _save.finish():
		ok = false
	get_tree().quit(0 if ok else 1)


func _capture_for(char_id: String) -> void:
	if _screen != null and is_instance_valid(_screen):
		_screen.queue_free()
		_screen = null
		for _i: int in 5:
			await get_tree().process_frame
	if _gs != null:
		_gs.call("reset_progress")
		_gs.call("set_profile", "Learner", char_id)
	var packed: PackedScene = load(SCREEN_SCENE) as PackedScene
	if packed == null:
		_blank += 1
		return
	_screen = packed.instantiate() as Control
	get_tree().root.add_child(_screen)
	for _i: int in WARM_UP:
		await get_tree().process_frame
	# The full-screen village builds in slices; wait for the real reveal instead
	# of guessing a frame count.
	for _i: int in 600:
		if bool(_sval("church_ready", false)):
			break
		await get_tree().process_frame

	# 1. Discussion + numbered instructions + target words.
	await _shot("%s_01_intro_instructions" % char_id)

	var start: Button = _screen.find_child("StartButton", true, false) as Button
	if start == null:
		_blank += 1
		return
	start.pressed.emit()
	await _settle(10)

	# 2. Part 1, item 1: sentence board, three choices, LISTEN/REPLAY.
	await _shot("%s_02_part1_item1" % char_id)

	# 3. Part 1 correct answer: the tapped word locks and NEXT appears at once.
	await _answer_current_correct()
	await _settle(10)
	await _shot("%s_03_part1_correct" % char_id)
	await _click_next()
	await _settle(8)

	# 4. Part 1 supportive retry (no point, no star, no advance) on item 2.
	var wrong: Button = _find_wrong_word_tap()
	if wrong != null:
		wrong.pressed.emit()
		await _settle(8)
		await _shot("%s_04_part1_retry" % char_id)
		await _answer_current_correct()
	else:
		_blank += 1
	await _click_next()

	# 5. Part 1, item 10: "We went to the church." with church as the target.
	await _advance_to(9)
	await _shot("%s_05_part1_item10" % char_id)
	await _answer_current_correct()
	await _click_next()

	# 6. Part 2, item 11: five tappable blocks with position badges and arrows.
	await _settle(8)
	await _shot("%s_06_part2_item11" % char_id)

	# 7. Part 2 correct first-word answer.
	await _answer_current_correct()
	await _settle(10)
	await _shot("%s_07_part2_correct" % char_id)
	await _click_next()

	# 8. Part 2 position retry: a real word tapped in the wrong position fails.
	var item: Dictionary = _item_at(int(_sval("item_index", 0)))
	var bad_block: Button = _word_block(1 if int(item.get("position", -1)) != 1 else 0)
	if bad_block != null:
		bad_block.pressed.emit()
		await _settle(8)
		await _shot("%s_08_part2_position_retry" % char_id)
		await get_tree().create_timer(0.62).timeout
		await _answer_current_correct()
		await _settle(8)
		await _click_next()
	else:
		_blank += 1

	# 9. Part 2, item 20: "We went to the church.", last word.
	await _advance_to(19)
	await _shot("%s_09_part2_item20" % char_id)
	await _answer_current_correct()
	await _settle(8)
	await _click_next()

	# 10. Supplemental comprehension, question 1.
	await _settle(10)
	await _shot("%s_10_comprehension_q1" % char_id)
	await _answer_comprehension("They")
	await _settle(8)
	await _click_comp_next()

	# 11. Supplemental comprehension, question 2.
	await _settle(10)
	await _shot("%s_11_comprehension_q2" % char_id)
	await _answer_comprehension("To the church")
	await _settle(8)
	await _click_comp_next()
	await _settle(16)

	# 12. Completion with exact heading, message, scores and actions.
	await _shot("%s_12_completion" % char_id)


func _sval(key: String, default_val: Variant) -> Variant:
	if _screen == null:
		return default_val
	var v: Variant = _screen.get(key)
	return default_val if v == null else v


func _item_at(index: int) -> Dictionary:
	var items: Array[Dictionary] = []
	items.append_array(ChurchKindnessWords.PART1)
	items.append_array(ChurchKindnessWords.PART2)
	if index < 0 or index >= items.size():
		return {}
	return items[index]


func _advance_to(target_index: int) -> void:
	var guard: int = 0
	while int(_sval("item_index", 0)) < target_index \
			and not bool(_sval("completed", false)) and guard < 80:
		guard += 1
		if not bool(_sval("answered", false)):
			await _answer_current_correct()
		await _click_next()
		await _settle(6)


func _answer_current_correct() -> void:
	var idx: int = int(_sval("item_index", 0))
	var item: Dictionary = _item_at(idx)
	if item.is_empty():
		return
	if int(item.get("part", 1)) == 2:
		var block: Button = _word_block(int(item.get("position", -1)))
		if block != null:
			block.pressed.emit()
		return
	var btn: Button = _find_word_tap(str(item.get("target", "")))
	if btn != null:
		btn.pressed.emit()


func _find_wrong_word_tap() -> Button:
	var idx: int = int(_sval("item_index", 0))
	var item: Dictionary = _item_at(idx)
	if item.is_empty():
		return null
	var target: String = str(item.get("target", "")).to_lower()
	for child: Node in _screen.find_children("*", "Button", true, false):
		var button: Button = child as Button
		if button != null and button.name.begins_with("WordTap_") \
				and button.text.to_lower() != target and not button.disabled:
			return button
	return null


func _word_block(position: int) -> Button:
	if position < 0:
		return null
	var button: Button = _screen.find_child("WordBlock_%d" % (position + 1),
		true, false) as Button
	if button == null or button.disabled:
		return null
	return button


func _find_word_tap(word: String) -> Button:
	if _screen == null:
		return null
	for child: Node in _screen.find_children("*", "Button", true, false):
		var button: Button = child as Button
		if button != null and button.name.begins_with("WordTap_") \
				and button.text.strip_edges().to_lower() == word.strip_edges().to_lower():
			return button
	return null


func _answer_comprehension(answer: String) -> void:
	if _screen == null:
		return
	for child: Node in _screen.find_children("CompChoice_*", "Button", true, false):
		var button: Button = child as Button
		if button != null and button.text.strip_edges().to_lower() \
				== answer.strip_edges().to_lower() and not button.disabled:
			button.pressed.emit()
			return
	_blank += 1


func _click_next() -> void:
	var next: Button = _screen.find_child("NextButton", true, false) as Button
	if next != null and next.visible:
		next.pressed.emit()
		await _settle(8)


func _click_comp_next() -> void:
	var next: Button = _screen.find_child("ComprehensionNextButton", true, false) as Button
	if next != null and next.visible:
		next.pressed.emit()
		await _settle(8)


func _settle(frames: int) -> void:
	for _i: int in frames:
		await get_tree().process_frame


func _shot(name: String) -> void:
	for _i: int in SETTLE:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var vp_tex: Texture2D = get_viewport().get_texture()
	if vp_tex == null:
		_blank += 1
		return
	var image: Image = vp_tex.get_image()
	if image == null:
		_blank += 1
		return
	var path: String = "%s/%s.png" % [_out_dir, name]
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
		print("capture_church_kindness_words: BLANK %s" % path)
		_blank += 1
		return
	print("capture_church_kindness_words: wrote %s (%dx%d, spread %d)" % [
		path, image.get_width(), image.get_height(), max_v - min_v])
	_written += 1

func _capture_intro_only(char_id: String) -> void:
	if _gs != null:
		_gs.call("reset_progress")
		_gs.call("set_profile", "Learner", char_id)
	var packed: PackedScene = load(SCREEN_SCENE) as PackedScene
	if packed == null:
		_blank += 1
		return
	_screen = packed.instantiate() as Control
	get_tree().root.add_child(_screen)
	for _i: int in WARM_UP:
		await get_tree().process_frame
	# The full-screen village builds in slices; wait for the real reveal instead
	# of guessing a frame count.
	for _i: int in 600:
		if bool(_sval("church_ready", false)):
			break
		await get_tree().process_frame
	var sz: Vector2i = get_viewport().get_visible_rect().size
	await _shot("%s_%dx%d_intro" % [char_id, sz.x, sz.y])
