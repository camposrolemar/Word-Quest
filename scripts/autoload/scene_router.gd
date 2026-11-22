extends Node
## Single entry point for scene transitions in WORD QUEST.
## Validates the target scene exists before committing to the change, so a
## typo produces a clear error instead of a black screen. Knows nothing about
## game state or audio.
##
## Return host. A scene that shows another scene *as an overlay* while keeping its own tree
## alive can register itself as the return host. While a host is registered, a navigation
## request is handed to the host instead of replacing the current scene, so the host's world
## and all of its state -- including where the player is standing -- survive the round trip.
## The router stays ignorant of what the host is: it never inspects the current scene, scene
## names or game state. Nothing in the shipped 2D flow registers a host, so behaviour there
## is unchanged; with no host registered this file does exactly what it did before.

signal scene_change_requested(path: String)
signal scene_changed(path: String)
signal scene_change_failed(path: String)
## Emitted when a background prewarm has a PackedScene ready for `goto_scene_async()`.
signal scene_prewarmed(path: String)

const ASYNC_TIMEOUT_MS: int = 30000
enum PrewarmState {
	NONE,
	LOADING,
	READY,
}

var _pending_path: String = ""
var _pending_packed: PackedScene = null
var _is_changing: bool = false
var _return_host: Node = null
var _return_handler: Callable = Callable()
var _fade_canvas: CanvasLayer = null
var _fade_overlay: ColorRect = null
var _fade_in_progress: bool = false

var _prewarm_path: String = ""
var _prewarm_state: int = PrewarmState.NONE
var _prewarm_scene: PackedScene = null
var _prewarm_started_ms: int = 0
var _async_pending: bool = false
var _async_path: String = ""
var _async_progress: Callable = Callable()
var _async_last_progress: float = -1.0


func _ready() -> void:
	set_process(false)


func goto_scene(path: String) -> bool:
	# Restore original synchronous behavior to prevent cold-start deadlocks.
	if _is_changing or _fade_in_progress:
		push_warning("[SceneRouter] A scene change is already in progress; ignoring request for '%s'." % path)
		return false

	if not path.begins_with("res://"):
		push_error("[SceneRouter] Scene path must start with 'res://'. Got '%s'." % path)
		scene_change_failed.emit(path)
		return false

	var packed: Resource = null
	if _prewarm_path == path and _prewarm_state == PrewarmState.READY and _prewarm_scene != null:
		packed = _prewarm_scene
	else:
		packed = ResourceLoader.load(path)
	if packed == null:
		push_error("[SceneRouter] Scene not found: '%s'." % path)
		scene_change_failed.emit(path)
		return false

	if not (packed is PackedScene):
		push_error("[SceneRouter] '%s' is a %s, not a PackedScene." % [path, packed.get_class()])
		scene_change_failed.emit(path)
		return false

	if has_return_host():
		scene_change_requested.emit(path)
		_return_handler.call(path)
		return true

	_pending_path = path
	_pending_packed = packed as PackedScene
	_is_changing = true
	scene_change_requested.emit(path)
	_perform_change.call_deferred()
	return true


# --- fade transition (opt-in) --------------------------------------------------

## Opt-in fade transition. Preserves `goto_scene()` semantics for all existing callers.
## Returns false (and falls back to instant navigation) when busy or when a return host
## is registered, so overlays and async loading are never affected.
func goto_scene_faded(path: String) -> bool:
	# Redirect to async for a consistent branded loading experience.
	return goto_scene_async(path)


func _create_fade_overlay() -> void:
	if _fade_canvas != null and is_instance_valid(_fade_canvas):
		_fade_canvas.queue_free()
		_fade_canvas = null
		_fade_overlay = null
	_fade_canvas = CanvasLayer.new()
	_fade_canvas.layer = 128
	_fade_overlay = ColorRect.new()
	_fade_overlay.color = Color(0, 0, 0, 0)
	_fade_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_fade_canvas.add_child(_fade_overlay)
	get_tree().root.add_child(_fade_canvas)


func _on_fade_in_complete() -> void:
	_perform_change()
	# Keep the lock held through the fade-out so rapid presses cannot overlap.
	_fade_in_progress = true
	var tween: Tween = create_tween()
	tween.tween_property(_fade_overlay, "color:a", 0.0, 0.12) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_cleanup_fade_overlay)


func _cleanup_fade_overlay() -> void:
	if _fade_canvas != null and is_instance_valid(_fade_canvas):
		_fade_canvas.queue_free()
	_fade_canvas = null
	_fade_overlay = null
	_fade_in_progress = false


# --- Loading Overlay (Async) ----------------------------------------------------

var _loading_screen: CanvasLayer = null
var _async_loading: bool = false
## A skeleton that appears for a 15 ms screen is a flash, not feedback. The overlay is only
## built once the load has actually been slow (or the destination is already known to be
## heavy because it was prewarmed), so light screens switch with no loading card at all.
const LOADING_OVERLAY_DELAY_MS: int = 120
var _async_started_ms: int = 0
var _async_show_loading: bool = false

## Internal helper to manage the branded loading overlay.
func _create_loading_overlay(path: String = "") -> void:
	if _loading_screen != null and is_instance_valid(_loading_screen):
		return

	var scene_res = load("res://scenes/ui/LoadingScreen.tscn")
	if scene_res == null:
		push_error("[SceneRouter] LoadingScreen scene not found!")
		return

	_loading_screen = scene_res.instantiate()
	if _loading_screen != null and "destination" in _loading_screen:
		_loading_screen.destination = path
	get_tree().root.add_child(_loading_screen)

func _update_loading_progress(ratio: float) -> void:
	if _loading_screen != null and _loading_screen.has_method("update_progress"):
		_loading_screen.update_progress(ratio)

func _hide_loading_overlay() -> void:
	if _loading_screen == null:
		return
	var screen: CanvasLayer = _loading_screen
	_loading_screen = null
	if is_instance_valid(screen) and screen.has_method("fade_out"):
		screen.fade_out()
	elif is_instance_valid(screen):
			screen.queue_free()
	# Fallback guarantee: ensure removal even if fade tween fails to fire its callback.
	# The timer outlives the overlay's own 0.25s fade, so it must not hold the overlay in a
	# lambda capture: a strong capture on a freed node makes the timeout itself error out
	# ("Lambda capture at index 0 was freed"). A WeakRef keeps the guard callable clean.
	var tree: SceneTree = get_tree()
	if tree != null:
		var weak: WeakRef = weakref(screen)
		var timer: SceneTreeTimer = tree.create_timer(0.45)
		timer.timeout.connect(func() -> void:
			var leftover: Object = weak.get_ref()
			if leftover != null and is_instance_valid(leftover):
				if leftover is Node:
					(leftover as Node).queue_free()
		)


## Registers `host` as the target for every subsequent navigation request. `handler` is called
## with the requested path and is responsible for deciding what the learner sees next.
## Returns false (and registers nothing) when either argument cannot be used.
func set_return_host(host: Node, handler: Callable) -> bool:
	if host == null:
		push_error("[SceneRouter] set_return_host() needs a live host node.")
		return false
	if not handler.is_valid():
		push_error("[SceneRouter] set_return_host() needs a valid handler.")
		return false
	if _return_host != null and _return_host != host and is_instance_valid(_return_host):
		push_warning("[SceneRouter] Replacing the registered return host '%s'." % _return_host.name)
	_return_host = host
	_return_handler = handler
	return true


## Clears the return host. Pass a node to clear only when that node is the registered host, so
## one overlay closing cannot unhook a different one that replaced it.
func clear_return_host(host: Node = null) -> void:
	if host != null and _return_host != host:
		return
	_return_host = null
	_return_handler = Callable()


## True while navigation requests would be redirected. A host that has been freed since it
## registered counts as absent, so a leaked registration can never swallow a real transition.
func has_return_host() -> bool:
	return _return_host != null and is_instance_valid(_return_host) and _return_handler.is_valid()


## Name of the node currently receiving redirected navigation, or "" when scenes change the
## normal way. Diagnostics only.
func return_host_name() -> String:
	if not has_return_host():
		return ""
	return str(_return_host.name)


## Starts loading `path` in the background. The current scene keeps running and the
## engine's threaded loader does the disk work off the main thread. A later
## `goto_scene_async()` for the same path reuses the finished PackedScene. Returns false
## when the request could not be started; it never changes scene by itself.
func prewarm_scene(path: String) -> bool:
	if not path.begins_with("res://"):
		push_error("[SceneRouter] Scene path must start with 'res://'. Got '%s'." % path)
		return false
	if _prewarm_path == path and _prewarm_state == PrewarmState.READY:
		return true
	if _prewarm_state == PrewarmState.LOADING:
		return _prewarm_path == path
	if _prewarm_state == PrewarmState.READY and _prewarm_path != path:
		_clear_prewarm()
	if ResourceLoader.has_cached(path):
		var cached: Resource = ResourceLoader.load(path)
		if cached is PackedScene:
			_prewarm_path = path
			_prewarm_scene = cached as PackedScene
			_prewarm_state = PrewarmState.READY
			scene_prewarmed.emit(path)
			return true
		push_warning("[SceneRouter] Cached resource at '%s' is not a PackedScene." % path)
		return false
	var error: int = ResourceLoader.load_threaded_request(path, "PackedScene", true)
	if error != OK:
		push_warning("[SceneRouter] Could not start prewarm for '%s' (error %d)." % [path, error])
		return false
	_prewarm_path = path
	_prewarm_scene = null
	_prewarm_state = PrewarmState.LOADING
	_prewarm_started_ms = Time.get_ticks_msec()
	set_process(true)
	return true


## Scene-change variant for a scene that can take a noticeable time to load. It validates
## the path, starts or joins a threaded load, reports 0..1 progress through `progress`,
## and only changes scene once the PackedScene is ready. `is_changing_scene()` is true for
## the whole load, so a second tap cannot start a competing transition.
func goto_scene_async(path: String, progress: Callable = Callable()) -> bool:
	if _is_changing or _fade_in_progress:
		push_warning("[SceneRouter] A scene change is already in progress; ignoring request for '%s'." % path)
		return false
	if not path.begins_with("res://"):
		push_error("[SceneRouter] Scene path must start with 'res://'. Got '%s'." % path)
		scene_change_failed.emit(path)
		return false
	if has_return_host():
		# Hosts own their overlays and already keep a live world in memory. Keep their
		# existing synchronous hand-off rather than introducing a second loading policy.
		return goto_scene(path)

	# Same-scene guard: don't start a load for the scene we are already in.
	if get_tree().current_scene != null and get_tree().current_scene.scene_file_path == path:
		push_warning("[SceneRouter] Target scene '%s' is already the current scene; ignoring request." % path)
		return false

	_async_started_ms = Time.get_ticks_msec()
	_async_show_loading = false

	if _prewarm_path == path and _prewarm_state == PrewarmState.READY and _prewarm_scene != null:
		_async_path = path
		_async_progress = progress
		_async_pending = true
		_async_last_progress = -1.0
		_is_changing = true
		# A prewarmed destination is by definition one the caller expects to be expensive.
		_async_show_loading = true
		_create_loading_overlay(path)
		scene_change_requested.emit(path)
		_notify_async_progress(1.0)
		_finish_async_change()
		return true

	if _prewarm_path == path and _prewarm_state == PrewarmState.LOADING:
		_async_path = path
		_async_progress = progress
		_async_pending = true
		_async_last_progress = -1.0
		_is_changing = true
		_async_show_loading = true
		_create_loading_overlay(path)
		scene_change_requested.emit(path)
		_notify_async_progress(0.0)
		set_process(true)
		return true

	var error: int = ResourceLoader.load_threaded_request(path, "PackedScene", true)
	if error != OK:
		push_warning("[SceneRouter] Could not start threaded load for '%s' (error %d)." % [path, error])
		_hide_loading_overlay()
		_is_changing = false # Ensure guard is released on immediate failure
		return false
	_prewarm_path = path
	_prewarm_scene = null
	_prewarm_state = PrewarmState.LOADING
	_prewarm_started_ms = Time.get_ticks_msec()
	_async_path = path
	_async_progress = progress
	_async_pending = true
	_async_last_progress = -1.0
	_is_changing = true
	scene_change_requested.emit(path)
	_notify_async_progress(0.0)
	set_process(true)
	return true


## True when `prewarm_scene(path)` has finished and the PackedScene is held in memory.
func is_scene_prewarmed(path: String) -> bool:
	return _prewarm_state == PrewarmState.READY \
		and _prewarm_path == path \
		and _prewarm_scene != null


func _process(_delta: float) -> void:
	if _prewarm_state != PrewarmState.LOADING:
		if not _async_pending:
			set_process(false)
		return
	var progress: Array = []
	var status: int = ResourceLoader.load_threaded_get_status(_prewarm_path, progress)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if _async_pending and _async_path == _prewarm_path:
			if not _async_show_loading \
					and Time.get_ticks_msec() - _async_started_ms >= LOADING_OVERLAY_DELAY_MS:
				_async_show_loading = true
				_create_loading_overlay(_async_path)
			var ratio: float = 0.0
			if progress.size() > 0:
				ratio = float(progress[0])
			_notify_async_progress(ratio)
			_update_loading_progress(ratio)
		if Time.get_ticks_msec() - _prewarm_started_ms > ASYNC_TIMEOUT_MS:
			if _async_pending:
				_fail_async(_prewarm_path, "timed out after %d ms" % ASYNC_TIMEOUT_MS)
			else:
				push_warning("[SceneRouter] Prewarm for '%s' timed out." % _prewarm_path)
				_clear_prewarm()
		return

	if status == ResourceLoader.THREAD_LOAD_LOADED:
		var loaded: Resource = ResourceLoader.load_threaded_get(_prewarm_path)
		if not (loaded is PackedScene):
			if _async_pending:
				_fail_async(_prewarm_path, "loaded resource is not a PackedScene")
			else:
				push_warning("[SceneRouter] Prewarm for '%s' produced a %s." % [
					_prewarm_path, loaded.get_class() if loaded != null else "null",
				])
				_clear_prewarm()
			return
		_prewarm_scene = loaded as PackedScene
		_prewarm_state = PrewarmState.READY
		scene_prewarmed.emit(_prewarm_path)
		if _async_pending and _async_path == _prewarm_path:
			_notify_async_progress(1.0)
			_update_loading_progress(1.0)
			_finish_async_change()
	else:
		if _async_pending:
			_fail_async(_prewarm_path, "threaded load failed with status %d" % status)
		else:
			push_warning("[SceneRouter] Prewarm for '%s' failed with status %d." % [
				_prewarm_path, status,
			])
			_clear_prewarm()

	if not _async_pending and _prewarm_state != PrewarmState.LOADING:
		set_process(false)


func _finish_async_change() -> void:
	var target: String = _async_path
	var packed: PackedScene = _prewarm_scene if _prewarm_path == target else null
	if packed == null:
		_fail_async(target, "the prewarmed PackedScene is missing")
		return
	# A load that only proved expensive at the very end still gets a card before the
	# destination's instantiation, so a heavy scene never blocks behind the old screen.
	if _async_show_loading:
		_create_loading_overlay(target)
	_async_pending = false
	_async_progress = Callable()
	_async_path = ""
	_pending_path = target
	_pending_packed = packed
	# `_is_changing` stays true until `_perform_change` completes.
	_perform_change.call_deferred()


func _notify_async_progress(ratio: float) -> void:
	var clamped: float = clampf(ratio, 0.0, 1.0)
	if absf(clamped - _async_last_progress) < 0.005 and clamped < 1.0:
		return
	_async_last_progress = clamped
	if _async_progress.is_valid():
		_async_progress.call(clamped)


func _fail_async(path: String, reason: String) -> void:
	push_error("[SceneRouter] Could not load '%s' asynchronously: %s." % [path, reason])
	if _prewarm_path == path:
		_clear_prewarm()
	_async_pending = false
	_async_progress = Callable()
	_async_path = ""
	_async_last_progress = -1.0
	_async_show_loading = false
	_is_changing = false
	_pending_path = ""
	_pending_packed = null
	set_process(false)
	scene_change_failed.emit(path)


func _clear_prewarm() -> void:
	_prewarm_path = ""
	_prewarm_state = PrewarmState.NONE
	_prewarm_scene = null
	if not _async_pending:
		set_process(false)


func _perform_change() -> void:
	var target: String = _pending_path
	var packed: PackedScene = _pending_packed
	_pending_path = ""
	_pending_packed = null
	var error: int = OK
	if packed != null:
		error = get_tree().change_scene_to_packed(packed)
	else:
		error = get_tree().change_scene_to_file(target)

	# The loading overlay fades out over ~0.3s via _hide_loading_overlay(), which keeps
	# it visible long enough for the destination to mount and render its first frame.
	_hide_loading_overlay()

	_is_changing = false
	if _prewarm_path == target:
		_clear_prewarm()
	if error != OK:
		push_error("[SceneRouter] Failed to change scene to '%s' (error %d)." % [target, error])
		scene_change_failed.emit(target)
		return
	scene_changed.emit(target)


func is_changing_scene() -> bool:
	return _is_changing or _fade_in_progress


func current_scene_path() -> String:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return ""
	return scene.scene_file_path
