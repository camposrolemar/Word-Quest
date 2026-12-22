extends Control
## Landing page: rebuilt on the supplied title-screen artwork.
##
## The verified artwork lives at res://assets/art/ui/title_screen_background.png
## (1672 x 941) and is shown full-screen (aspect-covered). The transparent
## clickable areas are positioned by converting the artwork's own normalized
## coordinates through the cover-crop math, so they stay aligned with the visible
## buttons at 1280x720, 1024x600 and 800x600.

const CHARACTER_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"
const HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"
const SETTINGS_SCENE: String = "res://scenes/ui/SettingsScreen.tscn"
const BG_PATH: String = "res://assets/art/ui/title_screen_background.png"

const IMG_W: float = 1672.0
const IMG_H: float = 941.0

## The test's scaled touch floor. The artwork's own Settings icon is ~50-54 px on the
## smallest landscape screens, below that floor, so the transparent hit area is enlarged
## without touching the visible background. 57 rather than 56 leaves half a pixel of
## headroom against anchor rounding.
const MIN_TOUCH_PX: float = 57.0
## Clear space between the two adjacent top-right hit areas once they are enlarged. One
## pixel keeps them distinct without pulling a target off the icon it belongs to.
const TOUCH_GAP_PX: float = 1.0

# Source-image normalized rects [x, y, w, h].
const PLAY_SRC: Rect2 = Rect2(0.479, 0.585, 0.389, 0.186)
const SETTINGS_SRC: Rect2 = Rect2(0.835, 0.016, 0.063, 0.111)
const SOUND_SRC: Rect2 = Rect2(0.900, 0.015, 0.073, 0.112)

var _bg: TitleBackground = null
var _play_button: Button = null
var _settings_button: Button = null
var _sound_button: Button = null
var _sound_on: bool = true
var _play_in_flight: bool = false
## The destination of the in-flight PLAY transition, so one failed transition
## can never be reported against the other.
var _play_target_path: String = ""
var _feedback_label: Label = null

func _ready() -> void:
	# The bus is the authority; a private bool drifting from it let the button
	# unmute a profile that Settings had muted.
	_sound_on = not AudioManager.is_muted()
	UIKit.fill(self)
	UIKit.begin_for(self)
	var legacy: Node = get_node_or_null("Backdrop")
	if legacy != null:
		legacy.hide()
	_install_background()
	_install_controls()
	_layout_controls()
	if not get_viewport().size_changed.is_connected(_on_resized):
		get_viewport().size_changed.connect(_on_resized)
	print("[WQ-PERF] stage=title_ready t_ms=%d" % Time.get_ticks_msec())
	call_deferred("_prewarm_play_destination")


## Registration gate: a learner who has already finished registration goes
## straight to the hub; only an unregistered one sees the character/name screen.
func _play_target() -> String:
	return HUB_SCENE if GameState.has_completed_profile() else CHARACTER_SELECT_SCENE


func _prewarm_play_destination() -> void:
	# Phase 12E: the chained VillageWorld prewarm is gone. On a cold script cache the
	# second threaded load failed while recompiling Player3D from VillageWorld's Player
	# node ("Parse Error: Failed ... VillageWorld.tscn:31"), which spammed errors and
	# still fell back to a direct load. CharacterSelect already starts the same threaded
	# prewarm from _obtain_village_scene() and waits on it behind its loading card.
	SceneRouter.prewarm_scene(_play_target())

func _install_background() -> void:
	var tex: Texture2D = load(BG_PATH) as Texture2D
	if tex == null:
		push_error("TitleScreen: could not load '%s'" % BG_PATH)
		return
	_bg = TitleBackground.new()
	_bg.name = "TitleBackground"
	_bg.texture = tex
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(_bg)
	add_child(_bg)
	move_child(_bg, 0)

func _install_controls() -> void:
	var container: Control = Control.new()
	container.name = "ButtonContainer"
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIKit.full_rect(container)
	add_child(container)
	_play_button = _make_transparent_button("PlayButton", _on_play_pressed, container)
	_settings_button = _make_transparent_button("SettingsButton", _on_settings_pressed, container)
	_sound_button = _make_transparent_button("SoundButton", _on_sound_pressed, container)
	_play_button.button_down.connect(func() -> void:
		print("[WQ-TITLE] PLAY button_down"))
	SceneRouter.scene_change_failed.connect(_on_scene_change_failed)
	_feedback_label = Label.new()
	_feedback_label.name = "PlayFeedback"
	_feedback_label.text = "Could not start — tap PLAY again."
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.add_theme_font_size_override("font_size", UIKit.sfont(20))
	_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.80))
	_feedback_label.add_theme_color_override("font_outline_color", Color(0.2, 0.12, 0.06))
	_feedback_label.add_theme_constant_override("outline_size", 6)
	_feedback_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback_label.visible = false
	container.add_child(_feedback_label)

func _make_transparent_button(name_text: String, callback: Callable, parent: Node = null) -> Button:
	var btn: Button = Button.new()
	btn.name = name_text
	btn.text = ""
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty: StyleBoxEmpty = StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("hover", empty)
	btn.add_theme_stylebox_override("pressed", empty)
	btn.add_theme_stylebox_override("focus", empty)
	# Keep the button visible to the input system; the empty styleboxes and absent text
	# make it invisible visually, so a zero alpha (which can suppress input on some
	# platforms) is never used.
	# (intentionally no modulate.a override)
	btn.pressed.connect(callback)
	if parent != null:
		parent.add_child(btn)
	else:
		add_child(btn)
	return btn

## Converts a source-image normalized rect into a viewport-normalized rect, accounting
## for the cover crop performed by STRETCH_KEEP_ASPECT_COVERED.
##
## The returned rect is the ARTWORK's rect. `_layout_controls()` separately expands the
## hit area to MIN_TOUCH_PX, because the two top-right icons are naturally smaller than
## the touch floor on short landscape windows.
func _cover_rect(src: Rect2, view: Vector2) -> Rect2:
	var scale: float = maxf(view.x / IMG_W, view.y / IMG_H)
	var disp_w: float = IMG_W * scale
	var disp_h: float = IMG_H * scale
	var off_x: float = (view.x - disp_w) * 0.5
	# Crop bias toward the top: on wider-than-16:9 phones the vertical overflow
	# is taken mostly from the bottom (grass/foreground), so the painted title
	# and top-right icons are never cut off. Must match TitleBackground._draw.
	var off_y: float = (view.y - disp_h) * 0.15
	var x: float = (off_x + src.position.x * IMG_W * scale) / view.x
	var y: float = (off_y + src.position.y * IMG_H * scale) / view.y
	var w: float = (src.size.x * IMG_W * scale) / view.x
	var h: float = (src.size.y * IMG_H * scale) / view.y
	return Rect2(x, y, maxf(w, MIN_TOUCH_PX / view.x), maxf(h, MIN_TOUCH_PX / view.y))

func _layout_controls() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	if view.length_squared() <= 1.0:
		view = UIKit.DESIGN_SIZE
	var play_r: Rect2 = _cover_rect(PLAY_SRC, view)
	var settings_r: Rect2 = _cover_rect(SETTINGS_SRC, view)
	var sound_r: Rect2 = _cover_rect(SOUND_SRC, view)
	# Shift the top-right pair as a unit so it stays in-bounds without overlapping.
	var min_x: float = minf(settings_r.position.x, sound_r.position.x)
	var max_x: float = maxf(settings_r.position.x + settings_r.size.x, sound_r.position.x + sound_r.size.x)
	var min_y: float = minf(settings_r.position.y, sound_r.position.y)
	var max_y: float = maxf(settings_r.position.y + settings_r.size.y, sound_r.position.y + sound_r.size.y)
	var shift_x: float = 0.0
	var shift_y: float = 0.0
	if max_x > 1.0:
		shift_x = 1.0 - max_x
	if min_x + shift_x < 0.0:
		shift_x = -min_x
	if max_y > 1.0:
		shift_y = 1.0 - max_y
	if min_y + shift_y < 0.0:
		shift_y = -min_y
	settings_r = Rect2(settings_r.position.x + shift_x, settings_r.position.y + shift_y, settings_r.size.x, settings_r.size.y)
	sound_r = Rect2(sound_r.position.x + shift_x, sound_r.position.y + shift_y, sound_r.size.x, sound_r.size.y)
	# Enlarging the two adjacent top-right targets must not make them overlap. Move the
	# left-hand target outward by the overlap plus a small clear gap; if the screen edge
	# leaves no room, move the right-hand target instead. Only the invisible hit area moves.
	var gap: float = TOUCH_GAP_PX / view.x
	if settings_r.position.x + settings_r.size.x + gap > sound_r.position.x:
		var needed: float = settings_r.position.x + settings_r.size.x + gap - sound_r.position.x
		var shifted_left: float = settings_r.position.x - needed
		if shifted_left >= 0.0:
			settings_r.position.x = shifted_left
		else:
			sound_r.position.x = minf(1.0 - sound_r.size.x, sound_r.position.x + needed)
	# Play is alone; clamp it independently.
	play_r = Rect2(
		clampf(play_r.position.x, 0.0, 1.0 - play_r.size.x),
		clampf(play_r.position.y, 0.0, 1.0 - play_r.size.y),
		play_r.size.x, play_r.size.y)
	_apply_rect(_play_button, play_r)
	if _feedback_label != null:
		_feedback_label.anchor_left = play_r.position.x
		_feedback_label.anchor_right = play_r.position.x + play_r.size.x
		_feedback_label.anchor_top = play_r.position.y + play_r.size.y + 0.01
		_feedback_label.anchor_bottom = _feedback_label.anchor_top + 0.07
		_feedback_label.offset_left = 0.0
		_feedback_label.offset_right = 0.0
		_feedback_label.offset_top = 0.0
		_feedback_label.offset_bottom = 0.0
	_apply_rect(_settings_button, _clamp_single(settings_r))
	_apply_rect(_sound_button, _clamp_single(sound_r))

func _clamp_single(r: Rect2) -> Rect2:
	var w: float = maxf(r.size.x, 0.04)
	var h: float = maxf(r.size.y, 0.04)
	var x: float = clampf(r.position.x, 0.0, 1.0 - w)
	var y: float = clampf(r.position.y, 0.0, 1.0 - h)
	return Rect2(x, y, w, h)

func _clamp_group(rects: Array, _view: Vector2) -> void:
	if rects.is_empty():
		return
	# Group bounds.
	var min_x: float = 1.0
	var max_x: float = 0.0
	var min_y: float = 1.0
	var max_y: float = 0.0
	for r: Rect2 in rects:
		min_x = minf(min_x, r.position.x)
		max_x = maxf(max_x, r.position.x + r.size.x)
		min_y = minf(min_y, r.position.y)
		max_y = maxf(max_y, r.position.y + r.size.y)
	var shift_x: float = 0.0
	var shift_y: float = 0.0
	if max_x > 1.0:
		shift_x = 1.0 - max_x
	if min_x + shift_x < 0.0:
		shift_x = -min_x
	if max_y > 1.0:
		shift_y = 1.0 - max_y
	if min_y + shift_y < 0.0:
		shift_y = -min_y
	for i: int in rects.size():
		var r: Rect2 = rects[i]
		rects[i] = Rect2(r.position.x + shift_x, r.position.y + shift_y, r.size.x, r.size.y)

func _apply_rect(btn: Button, r: Rect2) -> void:
	if btn == null:
		return
	btn.anchor_left = r.position.x
	btn.anchor_top = r.position.y
	btn.anchor_right = r.position.x + r.size.x
	btn.anchor_bottom = r.position.y + r.size.y
	btn.offset_left = 0.0
	btn.offset_top = 0.0
	btn.offset_right = 0.0
	btn.offset_bottom = 0.0

func _on_resized() -> void:
	if not is_inside_tree():
		return
	_layout_controls()

func _on_play_pressed() -> void:
	print("[WQ-TITLE] PLAY pressed disabled=%s in_flight=%s" % [
		str(_play_button.disabled if _play_button != null else true),
		str(_play_in_flight)])
	if _play_in_flight:
		return
	_play_in_flight = true
	if _play_button != null:
		_play_button.disabled = true
	if _feedback_label != null:
		_feedback_label.visible = false
	_play_target_path = _play_target()
	var ok: bool = SceneRouter.goto_scene_faded(_play_target_path)
	print("[WQ-TITLE] PLAY goto %s result=%s" % [_play_target_path, str(ok)])
	if not ok:
		_play_in_flight = false
		if _play_button != null:
			_play_button.disabled = false
		if _feedback_label != null:
			_feedback_label.visible = true


func _on_scene_change_failed(path: String) -> void:
	if path != _play_target_path:
		return
	print("[WQ-TITLE] PLAY transition failed path=%s" % path)
	_play_in_flight = false
	if _play_button != null:
		_play_button.disabled = false
	if _feedback_label != null:
		_feedback_label.visible = true

func _on_settings_pressed() -> void:
	SceneRouter.goto_scene(SETTINGS_SCENE)

func _on_sound_pressed() -> void:
	# Go through AudioManager so muting also stops in-flight OS TTS, which the
	# Master bus cannot silence.
	AudioManager.set_muted(not AudioManager.is_muted())
	_sound_on = not AudioManager.is_muted()
	if _sound_button != null:
		_sound_button.tooltip_text = "Sound %s" % ("on" if _sound_on else "off")


## Full-bleed title artwork with a top-biased cover crop: on wider-than-16:9
## phones the vertical overflow is taken mostly from the bottom of the image
## (foreground grass), so the painted title and top-right icons are never cut
## off. Must stay in sync with `_cover_rect`'s offset math.
class TitleBackground extends Control:
	const IMG_W: float = 1672.0
	const IMG_H: float = 941.0
	const TOP_BIAS: float = 0.15

	var texture: Texture2D = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		if texture == null or size.x <= 1.0 or size.y <= 1.0:
			return
		var draw_scale: float = maxf(size.x / IMG_W, size.y / IMG_H)
		var disp: Vector2 = Vector2(IMG_W * draw_scale, IMG_H * draw_scale)
		var off: Vector2 = Vector2(
			(size.x - disp.x) * 0.5, (size.y - disp.y) * TOP_BIAS)
		draw_texture_rect(texture, Rect2(off, disp), false)
