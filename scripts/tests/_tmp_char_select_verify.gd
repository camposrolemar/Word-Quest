extends Node
## TEMPORARY VERIFICATION HARNESS -- not part of the game.
## Verifies new-profile behavior for Character Selection.

const CHARACTER_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"
const OUT_DIR: String = "C:/Users/Rolemar Campos/AppData/Local/Temp/opencode/"

var _save: TestSaveGuard = null
var _failures: int = 0

func _ready() -> void:
	_save = TestSaveGuard.new("_tmp_char_select_verify")
	GameState.reset_progress() # Start fresh for new-profile tests
	
	var screen: Control = (load(CHARACTER_SELECT_SCENE) as PackedScene).instantiate() as Control
	add_child(screen)
	await get_tree().process_frame
	
	print("== Testing New Profile State ==")
	var name_input: LineEdit = screen.find_child("NameInput", true, false) as LineEdit
	var start_btn: Button = screen.find_child("StartButton", true, false) as Button
	var boy_btn: Button = screen.find_child("BoyButton", true, false) as Button
	var girl_btn: Button = screen.find_child("GirlButton", true, false) as Button
	
	_check(name_input.text == "", "name field is empty")
	_check(screen.get("_selected_id") == "", "no character selected by default")
	_check(start_btn.disabled == true, "start button is disabled initially")
	_capture(OUT_DIR + "char_select_initial.png", screen)
	
	print("\\n== Testing Selection Flow ==")
	boy_btn.pressed.emit()
	_check(screen.get("_selected_id") == "boy", "boy selected")
	_check(start_btn.disabled == true, "start still disabled without name")
	_capture(OUT_DIR + "char_select_boy.png", screen)
	
	girl_btn.pressed.emit()
	_check(screen.get("_selected_id") == "girl", "girl selected")
	_check(start_btn.disabled == true, "start still disabled without name")
	_capture(OUT_DIR + "char_select_girl.png", screen)
	
	name_input.text = "Kid"
	name_input.text_changed.emit(name_input.text)
	_check(start_btn.disabled == false, "start enabled after name and character")
	_capture(OUT_DIR + "char_select_enabled.png", screen)
	
	print("\\n== Testing Existing Profile Restoration ==")
	GameState.set_profile("Existing", "girl")
	var screen2: Control = (load(CHARACTER_SELECT_SCENE) as PackedScene).instantiate() as Control
	add_child(screen2)
	await get_tree().process_frame
	var name_input2: LineEdit = screen2.find_child("NameInput", true, false) as LineEdit
	_check(name_input2.text == "Existing", "saved name restored")
	_check(screen2.get("_selected_id") == "girl", "saved character restored")
	
	print("\\nRESULT %s (%d failures)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(0 if _failures == 0 else 1)

func _capture(path: String, node: Control) -> void:
	var image = get_tree().root.get_texture().get_image()
	if image:
		image.save_png(path)
		print("Capture saved: %s" % path)

func _check(condition: bool, label: String) -> void:
	if condition:
		print("ok   %s" % label)
	else:
		_failures += 1
		print("FAIL %s" % label)
