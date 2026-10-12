extends SceneTree
## TEST-ONLY. Theme, component and structural checks for Step 1.
##
##   & "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --script res://scripts/tests/test_theme_components.gd
##
## SCOPE: this test does NOT verify navigation. See
## scripts/tests/test_title_navigation.gd, which must run as a project scene so
## the autoloads exist.
##
## Scene structure is validated through PackedScene.get_state() rather than
## PackedScene.instantiate(). --script mode does not register autoloads, so
## instantiating the UI scenes would try to compile TitleScreen.gd and
## CharacterSelect.gd and emit "Identifier not found: SceneRouter" errors.
## Reading the serialized SceneState checks the declared parent paths - which is
## exactly the class of bug that was fixed - without executing any script.
## Vanished-parent warnings are covered by the navigation test, which does
## instantiate both scenes with the real autoloads present.

const UITheme := preload("res://scripts/ui/theme.gd")
const WoodenPanel := preload("res://scripts/ui/components/wooden_panel.gd")
const ChunkyButton := preload("res://scripts/ui/components/chunky_button.gd")
const FoliageSprig := preload("res://scripts/ui/components/foliage_sprig.gd")
const PadlockIcon := preload("res://scripts/ui/components/padlock_icon.gd")

const TITLE_SCENE_PATH: String = "res://scenes/ui/TitleScreen.tscn"
const CHARACTER_SCENE_PATH: String = "res://scenes/ui/CharacterSelect.tscn"

var _failures: int = 0


func _initialize() -> void:
	print("WORD QUEST - theme, component and structure test")
	print("Godot version: " + str(Engine.get_version_info()["string"]))
	print("(navigation is NOT covered here - see test_title_navigation.gd)")
	print("")

	_test_theme_exports()
	_test_component_instantiation()
	_test_title_screen_structure()
	_test_character_select_structure()
	_test_backdrop_layering()
	_report()


func _test_theme_exports() -> void:
	print("-- UITheme exports --")
	var theme: UITheme = UITheme.new()
	theme._post_init()

	_check(theme.font_title != null, "font_title resolved")
	_check(theme.font_body != null, "font_body resolved")
	_check(theme.stylebox_wooden_panel != null, "stylebox_wooden_panel built")
	_check(theme.stylebox_parchment_inset != null, "stylebox_parchment_inset built")
	_check(theme.stylebox_chunky_button_normal != null, "chunky_button_normal built")
	_check(theme.stylebox_chunky_button_hover != null, "chunky_button_hover built")
	_check(theme.stylebox_chunky_button_pressed != null, "chunky_button_pressed built")
	_check(theme.stylebox_chunky_button_green_normal != null, "chunky_button_green_normal built")
	_check(theme.stylebox_chunky_button_green_hover != null, "chunky_button_green_hover built")
	_check(theme.stylebox_chunky_button_green_pressed != null, "chunky_button_green_pressed built")
	_check(theme.COLOR_WOOD_DARK != Color(0, 0, 0, 0), "COLOR_WOOD_DARK defined")
	_check(theme.COLOR_PARCHMENT != Color(0, 0, 0, 0), "COLOR_PARCHMENT defined")
	_check(theme.COLOR_GREEN_PRIMARY != Color(0, 0, 0, 0), "COLOR_GREEN_PRIMARY defined")
	_check(theme.COLOR_GOLD_STAR != Color(0, 0, 0, 0), "COLOR_GOLD_STAR defined")


func _test_component_instantiation() -> void:
	print("-- Component instantiation --")

	var wp: WoodenPanel = WoodenPanel.new()
	_check(wp != null, "WoodenPanel instantiates")
	wp.free()

	var cb_tan: ChunkyButton = ChunkyButton.new()
	cb_tan.is_primary = false
	_check(cb_tan != null, "ChunkyButton (tan variant) instantiates")
	cb_tan.free()

	var cb_green: ChunkyButton = ChunkyButton.new()
	cb_green.is_primary = true
	_check(cb_green.is_primary == true, "ChunkyButton (green variant) exposes is_primary")
	cb_green.free()

	var fs: FoliageSprig = FoliageSprig.new()
	_check(fs != null, "FoliageSprig instantiates")
	fs.free()

	var pi: PadlockIcon = PadlockIcon.new()
	_check(pi.locked == true, "PadlockIcon defaults to locked")
	pi.set_locked(false)
	_check(pi.locked == false, "PadlockIcon set_locked(false) applies")
	pi.free()



func _test_title_screen_structure() -> void:
	print("-- TitleScreen declared hierarchy --")
	var state: SceneState = _load_state(TITLE_SCENE_PATH)
	if state == null:
		return

	# The four nodes whose parent paths were previously wrong.
	_check(_has(state, "TitleContainer/FoliageTop/FoliageLeft"),
		"FoliageLeft resolves under TitleContainer/FoliageTop")
	_check(_has(state, "TitleContainer/FoliageTop/FoliageRight"),
		"FoliageRight resolves under TitleContainer/FoliageTop")
	_check(_has(state, "TitleContainer/CharacterPlaceholders/Char1"),
		"Char1 resolves under TitleContainer/CharacterPlaceholders")
	_check(_has(state, "TitleContainer/CharacterPlaceholders/Char2"),
		"Char2 resolves under TitleContainer/CharacterPlaceholders")

	# None of them may remain direct children of the scene root.
	_check(not _has(state, "FoliageLeft"), "FoliageLeft is not a direct root child")
	_check(not _has(state, "FoliageRight"), "FoliageRight is not a direct root child")
	_check(not _has(state, "Char1"), "Char1 is not a direct root child")
	_check(not _has(state, "Char2"), "Char2 is not a direct root child")

	# Containers that must survive the move.
	_check(_has(state, "TitleContainer"), "TitleContainer still exists")
	_check(_has(state, "TitleContainer/FoliageTop"), "FoliageTop still exists")
	_check(_has(state, "TitleContainer/CharacterPlaceholders"), "CharacterPlaceholders still exists")

	# Buttons.
	_check(_has(state, "ButtonContainer/PlayButton"), "TitleScreen declares PlayButton")
	_check(_has(state, "ButtonContainer/SettingsButton"), "TitleScreen declares SettingsButton")
	_check(_has(state, "ButtonContainer/CreditsButton"), "TitleScreen declares CreditsButton")

	# Leaf text.
	_check(_has(state, "TitleContainer/TitleSign"), "TitleSign still exists")
	_check(_has(state, "TitleContainer/Subtitle"), "Subtitle still exists")


func _test_character_select_structure() -> void:
	print("-- CharacterSelect declared hierarchy --")
	var state: SceneState = _load_state(CHARACTER_SCENE_PATH)
	if state == null:
		return

	_check(_has(state, "BackButton"), "CharacterSelect declares BackButton")
	_check(_has(state, "NameInput"), "CharacterSelect declares NameInput")
	_check(_has(state, "StartButton"), "CharacterSelect declares StartButton")
	_check(_has(state, "Header"), "CharacterSelect declares Header")
	_check(not _has(state, "BackButton/BackButton"), "BackButton is not double nested")


func _test_backdrop_layering() -> void:
	print("-- Backdrop layering (both scenes) --")
	var title: SceneState = _load_state(TITLE_SCENE_PATH)
	var character: SceneState = _load_state(CHARACTER_SCENE_PATH)
	if title == null or character == null:
		return

	_check(_is_first_root_child(title, "SchoolBackdrop"),
		"TitleScreen: SchoolBackdrop is the first root child (painted behind everything)")
	_check(_declared_before(title, "SchoolBackdrop", "Background"),
		"TitleScreen: Background is declared after SchoolBackdrop")
	_check(_is_first_root_child(character, "Backdrop"),
		"CharacterSelect: Backdrop is the first root child")
	_check(_declared_before(character, "Backdrop", "Background"),
		"CharacterSelect: Background is declared after Backdrop")

	# Ordering alone is not enough: an opaque overlay would hide the backdrop.
	# Assert the declared colours so the backdrop is actually visible.
	var title_colors: Dictionary = _declared_colors(TITLE_SCENE_PATH, ["SchoolBackdrop", "Background"])
	_check(title_colors.has("SchoolBackdrop"), "TitleScreen: SchoolBackdrop declares a color")
	_check(title_colors.has("Background"), "TitleScreen: Background declares a color")
	if title_colors.has("SchoolBackdrop") and title_colors.has("Background"):
		_check(title_colors["SchoolBackdrop"].a >= 0.999,
			"TitleScreen: SchoolBackdrop is fully opaque so it is not hidden by the tint above it")
		_check(title_colors["Background"].a < 0.999,
			"TitleScreen: Background is translucent so SchoolBackdrop shows through")

	var character_colors: Dictionary = _declared_colors(CHARACTER_SCENE_PATH, ["Backdrop", "Background"])
	_check(character_colors.has("Backdrop"), "CharacterSelect: Backdrop declares a color")
	if character_colors.has("Backdrop") and character_colors.has("Background"):
		_check(character_colors["Backdrop"].a >= 0.999, "CharacterSelect: Backdrop is fully opaque")
		_check(character_colors["Background"].a < 0.999, "CharacterSelect: Background is translucent")


# --- SceneState helpers -----------------------------------------------------

func _load_state(path: String) -> SceneState:
	var packed: Resource = ResourceLoader.load(path)
	if not (packed is PackedScene):
		_fail("could not load PackedScene at '%s'" % path)
		return null
	return (packed as PackedScene).get_state()


## SceneState.get_node_path() returns each node's RESOLVED path, e.g.
## "./TitleContainer/FoliageTop/FoliageLeft" - the exact hierarchy
## instantiate() would build, obtained without executing a single script.
## Godot 4.7's SceneState exposes no get_node_parent(), so this is the
## supported way to verify parent wiring.
func _relative_path(state: SceneState, index: int) -> String:
	var path: String = String(state.get_node_path(index))
	if path.begins_with("./"):
		return path.substr(2)
	return path


func _has(state: SceneState, path: String) -> bool:
	for index: int in state.get_node_count():
		if _relative_path(state, index) == path:
			return true
	return false


## True when `node_name` is the earliest-declared child of the scene root.
## SceneState preserves declaration order and 2D Control siblings draw in that
## order, so the earliest root child paints furthest back.
func _is_first_root_child(state: SceneState, node_name: String) -> bool:
	for index: int in range(1, state.get_node_count()):
		if not _relative_path(state, index).contains("/"):
			return String(state.get_node_name(index)) == node_name
	return false


## True when `first_name` is declared before `second_name` among the scene
## root's direct children. Declaration order is draw order for 2D Controls.
func _declared_before(state: SceneState, first_name: String, second_name: String) -> bool:
	var first_index: int = _root_child_index(state, first_name)
	var second_index: int = _root_child_index(state, second_name)
	if first_index == -1 or second_index == -1:
		return false
	return first_index < second_index


func _root_child_index(state: SceneState, node_name: String) -> int:
	for index: int in range(1, state.get_node_count()):
		var path: String = _relative_path(state, index)
		if not path.contains("/") and String(state.get_node_name(index)) == node_name:
			return index
	return -1


## Reads the declared ColorRect colors straight from the .tscn source. SceneState
## exposes the node tree but not per-node properties, and instantiating the
## scenes is deliberately avoided in --script mode.
func _declared_colors(path: String, node_names: Array) -> Dictionary:
	var result: Dictionary = {}
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		return result
	for node_name: String in node_names:
		var header: String = "[node name=\"%s\" type=\"ColorRect\"" % node_name
		var start: int = text.find(header)
		if start == -1:
			continue
		var next_block: int = text.find("\n[", start + 1)
		if next_block == -1:
			next_block = text.length()
		var color_at: int = text.find("color = ", start)
		if color_at == -1 or color_at > next_block:
			continue
		var line_end: int = text.find("\n", color_at)
		var line: String = text.substr(color_at, line_end - color_at).strip_edges()
		var parsed: Variant = _parse_color(line)
		if parsed != null:
			result[node_name] = parsed
	return result


func _parse_color(line: String) -> Variant:
	var expression: String = line.replace("color = ", "").strip_edges()
	# Colors are authored as Color(r, g, b, a); parse the four floats directly.
	var open: int = expression.find("(")
	var close: int = expression.rfind(")")
	if open == -1 or close == -1:
		return null
	var parts: PackedStringArray = expression.substr(open + 1, close - open - 1).split(",")
	if parts.size() < 4:
		return null
	var channels: Array[float] = [0.0, 0.0, 0.0, 0.0]
	for channel: int in mini(parts.size(), 4):
		channels[channel] = parts[channel].strip_edges().to_float()
	return Color(channels[0], channels[1], channels[2], channels[3])


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
	else:
		_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)


func _report() -> void:
	print("")
	if _failures == 0:
		print("RESULT: PASS - theme, components and declared scene structure OK. Navigation NOT covered here.")
		quit(0)
		return
	print("RESULT: FAIL - %d assertion(s) failed." % _failures)
	quit(1)
