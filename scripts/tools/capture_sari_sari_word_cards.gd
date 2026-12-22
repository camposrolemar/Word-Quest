extends Node
## Windowed visual QA capture for SARI-SARI STORE / Activity 1 - LEARN: Store Word Cards.
##
##   & "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --resolution 1280x720 `
##       "res://scenes/tools/capture_sari_sari_word_cards.tscn" -- `
##       --test-save-dir=user://__test_saves__/sari_capture/local
##
## Writes 7 required states for the Boy and the Girl avatar. Every PNG is read back and
## checked for real pixel variation, so a blank frame can never be reported as QA evidence.

const SCREEN_SCENE: String = "res://scenes/ui/SariSariWordCards.tscn"
const OUT_DIR_SUFFIX: String = "sari_sari_word_cards"
const WARM_UP: int = 90
const SETTLE: int = 12
const STATES: int = 7

var _screen: Control = null
var _out_dir: String = ""
var _written: int = 0
var _blank: int = 0
var _save: TestSaveGuard = null
var _gs: Node = null


func _ready() -> void:
	_save = TestSaveGuard.new("capture_sari_sari_word_cards")
	_out_dir = "%s/%s" % [ReviewPaths.build_screenshots(), OUT_DIR_SUFFIX]
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_gs = get_node_or_null("/root/GameState")
	SariSariWordCards.suppress_navigation = true
	call_deferred("_run")


func _run() -> void:
	await _capture_for("boy")
	await _capture_for("girl")
	SariSariWordCards.suppress_navigation = false
	print("capture_sari_sari_word_cards: %d written, %d blank/invalid." % [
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
	# The full-screen store builds in slices; wait for the real reveal.
	for _i: int in 600:
		if bool(_screen.get("store_ready")):
			break
		await get_tree().process_frame

	# 1. LEARN introduction: first item, word cards, controls and panels.
	await _shot("%s_01_learn_intro" % char_id)
	# 2. Sample Item panel, cropped from the same frame.
	await _shot_region("%s_02_sample_item" % char_id, "SampleItemPanel")
	# 3. Incorrect answer / supportive retry on item 1.
	var wrong: Button = _find_choice(_wrong_word())
	if wrong != null:
		wrong.pressed.emit()
		await _settle(8)
		await _shot("%s_03_wrong_retry" % char_id)
	else:
		_blank += 1
	# 4. Correct answer with the star reward and NEXT.
	await _answer_current_correct()
	await _settle(8)
	await _shot("%s_04_correct_feedback" % char_id)
	await _click_next()
	# 5. Middle item (item 10).
	await _advance_to(9)
	await _shot("%s_05_middle_item10" % char_id)
	# 6. Final item (item 20).
	await _advance_to(19)
	await _shot("%s_06_final_item20" % char_id)
	# 7. Completion.
	await _answer_current_correct()
	await _settle(8)
	await _click_next()
	await _settle(16)
	await _shot("%s_07_completion" % char_id)


func _current_item() -> Dictionary:
	if _screen == null:
		return {}
	var items: Array = _screen.get("items") as Array
	var index: int = int(_screen.get("item_index"))
	if index < 0 or index >= items.size():
		return {}
	return items[index] as Dictionary


func _wrong_word() -> String:
	var item: Dictionary = _current_item()
	if item.is_empty():
		return ""
	var answer: String = str(item.get("answer", ""))
	for choice: Variant in item.get("choices", []):
		if str(choice) != answer:
			return str(choice)
	return ""


func _answer_current_correct() -> void:
	var item: Dictionary = _current_item()
	if item.is_empty():
		return
	var button: Button = _find_choice(str(item.get("answer", "")))
	if button != null:
		button.pressed.emit()


func _advance_to(target_index: int) -> void:
	var guard: int = 0
	while int(_screen.get("item_index")) < target_index \
			and not bool(_screen.get("completed")) and guard < 80:
		guard += 1
		if not bool(_screen.get("answered")):
			await _answer_current_correct()
		await _click_next()


func _click_next() -> void:
	var next: Button = _screen.find_child("NextButton", true, false) as Button
	if next != null and next.visible:
		next.pressed.emit()
		await _settle(8)


func _find_choice(word: String) -> Button:
	if _screen == null or word.is_empty():
		return null
	for child: Node in _screen.find_children("*", "Button", true, false):
		var button: Button = child as Button
		if button != null and button.name.begins_with("Choice_") \
				and button.text.strip_edges().to_lower() == word.strip_edges().to_lower() \
				and not button.disabled:
			return button
	return null


func _settle(frames: int) -> void:
	for _i: int in frames:
		await get_tree().process_frame


func _frame_image() -> Image:
	await RenderingServer.frame_post_draw
	var vp_tex: Texture2D = get_viewport().get_texture()
	if vp_tex == null:
		return null
	return vp_tex.get_image()


func _save_image(image: Image, name: String) -> void:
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
		print("capture_sari_sari_word_cards: BLANK %s" % path)
		_blank += 1
		return
	print("capture_sari_sari_word_cards: wrote %s (%dx%d, spread %d)" % [
		path, image.get_width(), image.get_height(), max_v - min_v])
	_written += 1


func _shot(name: String) -> void:
	for _i: int in SETTLE:
		await get_tree().process_frame
	var image: Image = await _frame_image()
	_save_image(image, name)


func _shot_region(name: String, node_name: String) -> void:
	for _i: int in SETTLE:
		await get_tree().process_frame
	var image: Image = await _frame_image()
	if image == null:
		_blank += 1
		return
	var node: Control = _screen.find_child(node_name, true, false) as Control
	if node == null:
		# The panel may be intentionally hidden on very short windows; skip honestly.
		print("capture_sari_sari_word_cards: %s not present, skipping %s" % [node_name, name])
		return
	var rect: Rect2 = node.get_global_rect()
	# The screen lays out in logical (stretched canvas) units while the captured
	# image is the physical window, so map the panel rect through the stretch.
	var logical: Vector2 = _screen.get_viewport().get_visible_rect().size
	if logical.x <= 1.0 or logical.y <= 1.0:
		logical = Vector2(image.get_width(), image.get_height())
	var scale: Vector2 = Vector2(
		float(image.get_width()) / logical.x, float(image.get_height()) / logical.y)
	var origin: Vector2 = rect.position * scale
	var extent: Vector2 = rect.size * scale
	var x0: int = clampi(int(origin.x), 0, image.get_width() - 1)
	var y0: int = clampi(int(origin.y), 0, image.get_height() - 1)
	var crop: Rect2i = Rect2i(
		x0, y0,
		maxi(1, mini(int(extent.x), image.get_width() - x0)),
		maxi(1, mini(int(extent.y), image.get_height() - y0)))
	_save_image(image.get_region(crop), name)
