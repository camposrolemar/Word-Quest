extends SceneTree
## Windowed visual QA capture for Church Word Path.
##   Godot.exe --path <project> --script res://scripts/tools/capture_church_word_path.gd

const SCREEN_SCENE: String = "res://scenes/ui/ChurchWordPath.tscn"
const OUT_DIR_SUFFIX: String = "church_word_path"
const WARM_UP: int = 90
const SETTLE: int = 12

var _screen: Control = null
var _out_dir: String = ""
var _written: int = 0
var _blank: int = 0
var _save: TestSaveGuard = null
var _gs: Node = null


func _initialize() -> void:
	_save = TestSaveGuard.new("capture_church_word_path")
	_out_dir = "%s/%s" % [ReviewPaths.build_screenshots(), OUT_DIR_SUFFIX]
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_gs = root.get_node_or_null("GameState")
	ChurchWordPath.suppress_navigation = true
	call_deferred("_run")


func _run() -> void:
	await _capture_character("boy")
	await _capture_character("girl")
	print("capture_church_word_path: %d written, %d blank/invalid." % [_written, _blank])
	ChurchWordPath.suppress_navigation = false
	var ok: bool = _blank == 0 and _written >= 10
	if _save != null and not _save.finish():
		ok = false
	quit(0 if ok else 1)


func _capture_character(char_id: String) -> void:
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
		push_error("capture_church_word_path: cannot load scene")
		_blank += 1
		return
	_screen = packed.instantiate() as Control
	root.add_child(_screen)
	for _i: int in WARM_UP:
		await process_frame
	await _shot("%s_01_initial" % char_id)

	await _advance_to(2)
	await _shot("%s_02_q3" % char_id)

	await _advance_to(4)
	await _shot("%s_03_q5" % char_id)

	await _advance_to(6)
	await _shot("%s_04_q7" % char_id)

	await _advance_to(8)
	await _shot("%s_05_q9" % char_id)

	await _advance_to(9)
	var last_ans: String = str((ChurchWordPath.ITEMS[9] as Dictionary).get("answer", ""))
	var last_btn: Button = _find_choice(last_ans)
	if last_btn != null:
		last_btn.pressed.emit()
	await _wait_move()
	await _settle(24)
	await _shot("%s_06_arrival" % char_id)

	await _settle(30)
	await _shot("%s_07_completion" % char_id)

	# Replay and re-entry check
	var replay: Button = _screen.find_child("ReplayActivityButton", true, false) as Button
	if replay != null:
		replay.pressed.emit()
		await _settle(20)
		await _shot("%s_08_replay" % char_id)


func _sval(key: String, default_val: Variant) -> Variant:
	if _screen == null:
		return default_val
	var v: Variant = _screen.get(key)
	return default_val if v == null else v


func _advance_to(target_index: int) -> void:
	var guard: int = 0
	while int(_sval("item_index", 0)) < target_index and not bool(_sval("completed", false)) and guard < 200:
		guard += 1
		if not bool(_sval("answered", false)):
			var idx: int = int(_sval("item_index", 0))
			var ans: String = str((ChurchWordPath.ITEMS[idx] as Dictionary).get("answer", ""))
			var btn: Button = _find_choice(ans)
			if btn != null:
				btn.pressed.emit()
			await _wait_move()
		var next: Button = _screen.find_child("NextButton", true, false) as Button
		if next != null and next.visible:
			next.pressed.emit()
			await _settle(8)
		else:
			await process_frame
	await _settle(8)


func _wait_move() -> void:
	for _i: int in 180:
		await process_frame
		var moving: bool = bool(_sval("character_moving", false))
		var pending: bool = bool(_sval("_pending_advance", false))
		if not moving and not pending:
			await process_frame
			await process_frame
			return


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
		push_error("capture_church_word_path: no texture for %s" % name)
		_blank += 1
		return
	var image: Image = vp_tex.get_image()
	if image == null:
		push_error("capture_church_word_path: no image for %s" % name)
		_blank += 1
		return
	var path: String = "%s/%s.png" % [_out_dir, name]
	if image.save_png(path) != OK:
		push_error("capture_church_word_path: write failed %s" % path)
		_blank += 1
		return
	var spread: int = _pixel_spread(image)
	if spread < 8:
		push_error("capture_church_word_path: blank %s spread=%d" % [name, spread])
		_blank += 1
		return
	print("capture_church_word_path: wrote %s (%dx%d, spread %d)" % [path, image.get_width(), image.get_height(), spread])
	_written += 1


func _pixel_spread(image: Image) -> int:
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
	return max_v - min_v