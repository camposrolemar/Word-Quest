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
	# The name survives (screens still duplicate this stylebox), but what it builds is
	# the approved cream card rather than a carved board. Same for every other shared
	# panel stylebox: a brown wood fill anywhere here would be an obsolete surface
	# waiting to be rendered.
	_check(theme.stylebox_wooden_panel.bg_color == theme.COLOR_CARD_FILL,
		"stylebox_wooden_panel is the cream card, not a wood fill")
	_check(theme.stylebox_plaque.bg_color == theme.COLOR_CARD_FILL,
		"stylebox_plaque is the cream card, not a wood fill")
	_check(theme.stylebox_menu_plate.bg_color == theme.COLOR_CARD_FILL,
		"stylebox_menu_plate is the cream card, not a wood fill")
	_check(theme.stylebox_card.bg_color == theme.COLOR_CARD_FILL,
		"stylebox_card is the cream card, not a parchment fill")
	_check(theme.stylebox_wooden_panel.border_width_top == 2,
		"the shared panel contour is the 2px line, not a heavy wood border")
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

	# WoodenPanel -- the outer-wood-frame + inner-parchment-inset component -- was
	# removed along with the wooden surfaces it existed to draw. Nothing in scenes/ or
	# scripts/ referenced it (only this test did), so keeping it would have left an
	# obsolete wooden panel in the codebase that no screen could ever show.
	_check(not FileAccess.file_exists("res://scripts/ui/components/wooden_panel.gd"),
		"WoodenPanel is gone; no obsolete wooden component remains")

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

	# The title screen is now one generated illustration plus three transparent hit targets.
	# The logo, subtitle plaque and both children are painted INTO that image, so there must
	# be no live Label or logo TextureRect left declared here: any of them would draw a second
	# copy of lettering or a second plank on top of the artwork.
	_check(not _has(state, "LogoGroup"), "LogoGroup is gone; the logo is painted into the art")
	_check(not _has(state, "Subtitle"), "Subtitle is gone; the plaque lettering is painted into the art")
	_check(not _has(state, "SubtitlePlaque"), "SubtitlePlaque is gone; the plaque is painted into the art")
	_check(not _has(state, "CharacterPlaceholders"), "CharacterPlaceholders is gone; both children are painted into the art")
	for node_name: String in ["LogoSign", "SubtitlePlaque", "Char1", "Char2", "Line1", "Line2", "Subtitle"]:
		_check(not _declared_types(TITLE_SCENE_PATH).has(node_name),
			"%s is no longer declared" % node_name)

	# Actions: three real Buttons, still grouped so they cannot be rebuilt as one overlapping
	# stack, and still reachable at the paths the navigation test clicks.
	_check(_has(state, "ButtonContainer/PlayButton"), "TitleScreen declares PlayButton")
	_check(_has(state, "ButtonContainer/SmallButtons"), "ButtonContainer/SmallButtons still exists")
	_check(_has(state, "ButtonContainer/SmallButtons/SettingsButton"),
		"TitleScreen declares SettingsButton in the corner group")
	_check(_has(state, "ButtonContainer/SmallButtons/CreditsButton"),
		"TitleScreen declares CreditsButton in the corner group")

	# They must be Buttons, not empty Controls, and must carry no text: the painted boards
	# already show PLAY, Settings and Credits.
	var types: Dictionary = _declared_types(TITLE_SCENE_PATH)
	for node_name: String in ["PlayButton", "SettingsButton", "CreditsButton"]:
		_check(str(types.get(node_name, "")) == "Button",
			"%s is a real Button so it can take focus and touch input" % node_name)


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
	_check(_declared_before(title, "SchoolBackdrop", "ButtonContainer"),
		"TitleScreen: the button layer is declared after SchoolBackdrop")
	_check(_is_first_root_child(character, "Backdrop"),
		"CharacterSelect: Backdrop is the first root child")
	_check(_declared_before(character, "Backdrop", "Background"),
		"CharacterSelect: Background is declared after Backdrop")

	# Ordering alone is not enough: an opaque overlay would hide the backdrop.
	# Assert the declared colours so the backdrop is actually visible.
	# TitleScreen no longer declares a translucent Background tint: the illustration is a
	# finished, colour-balanced image and a cream wash over it only desaturates it.
	var title_colors: Dictionary = _declared_colors(TITLE_SCENE_PATH, ["SchoolBackdrop"])
	_check(title_colors.has("SchoolBackdrop"), "TitleScreen: SchoolBackdrop declares a color")
	_check(not title_colors.has("Background"),
		"TitleScreen: no tint layer is declared over the illustration")
	if title_colors.has("SchoolBackdrop"):
		_check(title_colors["SchoolBackdrop"].a >= 0.999,
			"TitleScreen: SchoolBackdrop is fully opaque so it is not hidden by anything above it")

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


## Node names in the .tscn that declare a `script =` line. Lets the structure test check
## that a node is still the upgraded component rather than an empty box of the same name,
## which a path-only assertion cannot tell apart.
func _declared_scripts(path: String) -> Dictionary:
	var found: Dictionary = {}
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		return found
	for node_name: String in _node_names_with_property(text, "script = "):
		found[node_name] = true
	return found


## Node type ("TextureRect", "Button", ...) for each declared node in the .tscn.
func _declared_types(path: String) -> Dictionary:
	var found: Dictionary = {}
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		return found
	for block: PackedStringArray in _node_blocks(text):
		var header: PackedStringArray = str(block[0]).split(" name=\"")
		if header.size() < 2:
			continue
		var tail: PackedStringArray = header[1].split("\" type=\"")
		if tail.size() < 2:
			continue
		var type_tail: PackedStringArray = tail[1].split("\"")
		if type_tail.is_empty():
			continue
		found[tail[0]] = type_tail[0]
	return found


## Splits a .tscn into `[node ...]` blocks, header first, so a property can be confirmed
## to belong to the node being inspected rather than the next one down.
func _node_blocks(text: String) -> Array:
	var blocks: Array = []
	var current: PackedStringArray = PackedStringArray()
	for line: String in text.split("\n"):
		var trimmed: String = line.strip_edges()
		if trimmed.begins_with("[node "):
			if not current.is_empty():
				blocks.append(current)
			current = PackedStringArray([trimmed])
		elif not current.is_empty():
			current.append(trimmed)
	if not current.is_empty():
		blocks.append(current)
	return blocks


## Names of nodes whose own block contains `property`.
func _node_names_with_property(text: String, property: String) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for block: PackedStringArray in _node_blocks(text):
		var found: bool = false
		for line: String in block:
			if line.begins_with(property):
				found = true
				break
		if not found:
			continue
		var header: PackedStringArray = str(block[0]).split(" name=\"")
		if header.size() >= 2:
			names.append(str(header[1]).split("\"")[0])
	return names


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
