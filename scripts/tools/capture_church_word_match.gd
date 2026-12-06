extends SceneTree
## Windowed visual QA capture for Church Word Match.
## Run windowed: Godot.exe --path <project> --script res://scripts/tools/capture_church_word_match.gd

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


func _initialize() -> void:
	_save = TestSaveGuard.new("capture_church_word_match")
	_out_dir = "%s/%s" % [ReviewPaths.build_screenshots(), OUT_DIR_SUFFIX]
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_gs = root.get_node_or_null("GameState")
	ChurchWordMatch.suppress_navigation = true
	call_deferred("_run")


func _run() -> void:
	await _capture_for("boy")
	await _capture_for("girl", true)
	print("capture_church_word_match: %d written, %d blank/invalid." % [_written, _blank])
	ChurchWordMatch.suppress_navigation = false
	var ok: bool = _blank == 0 and _written >= 11
	if _save != null and not _save.finish():
		ok = false
	quit(0 if ok else 1)


func _capture_for(char_id: String, only_initial: bool = false) -> void:
	if _screen != null and is_instance_valid(_screen):
		_screen.queue_free()
		_screen = null
		for _i: int in 5:
			await process_frame
	if _gs != null:
		_gs.call("reset_progress")
		_gs.call("set_profile", "Learner", char_id)
	var packed: PackedScene = load(SCREEN_SCENE) as PackedScene
	if packed == null:
		_blank += 1
		return
	_screen = packed.instantiate() as Control
	root.add_child(_screen)
	for _i: int in WARM_UP:
		await process_frame
	await _shot("%s_01_intro" % char_id)
	if only_initial:
		return

	# 2. Part 1 first question is already shown
	await _shot("02_p1_first_question")

	# 3. P1 correct feedback
	await _answer_current_correct()
	await _settle(12)
	await _shot("03_p1_correct_feedback")
	await _click_next()

	# 4. P1 incorrect feedback
	await _answer_current_wrong()
	await _settle(10)
	await _shot("04_p1_incorrect_feedback")
	await _answer_current_correct()
	await _settle(8)
	await _click_next()

	# advance to P1 final question (index 9)
	await _advance_to(9)
	await _shot("05_p1_final_question")
	await _answer_current_correct()
	await _settle(8)
	await _click_next()

	# 6. Part 2 first question
	await _settle(8)
	await _shot("06_p2_first_question")

	# 7. P2 correct feedback
	await _answer_current_correct()
	await _settle(12)
	await _shot("07_p2_correct_feedback")
	await _click_next()

	# 8. P2 incorrect feedback
	await _answer_current_wrong()
	await _settle(10)
	await _shot("08_p2_incorrect_feedback")
	await _answer_current_correct()
	await _settle(8)
	await _click_next()

	# 9. P2 final question
	await _advance_to(14)
	await _shot("09_p2_final_question")
	await _answer_current_correct()
	await _settle(20)
	# completion may appear after last correct; in our flow _finish rebuilds
	await _shot("10_completion")


func _sval(key: String, default_val: Variant) -> Variant:
	if _screen == null:
		return default_val
	var v: Variant = _screen.get(key)
	return default_val if v == null else v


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
	var next: Button = _screen.find_child("NextButton", true, false) as Button
	if next != null and next.visible:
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
		await process_frame


func _shot(name: String) -> void:
	for _i: int in SETTLE:
		await process_frame
	await RenderingServer.frame_post_draw
	var vp_tex: Texture2D = root.get_texture()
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
		_blank += 1
		return
	print("capture_church_word_match: wrote %s (%dx%d, spread %d)" % [path, image.get_width(), image.get_height(), max_v - min_v])
	_written += 1
