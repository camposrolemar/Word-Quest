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
const DETACH_CLEANUP_BUDGET_MS: float = 4.0
const DETACH_QUIESCE_MAX_FRAMES: int = 120
## Wall bound for sliced cleanup. At 30 fps frame pacing a 4 ms slice needs
## ~950 ms wall just to yield 28 frames; the cap must exceed that or the
## sync-remainder fallback reintroduces the spike it removed. 2000 ms only
## trips on pathological pacing (<=15 fps sustained).
const DETACH_WALL_CAP_MS: int = 2000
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
var _detach_candidate: Node = null
var _detach_root: Node = null
var _detach_token: int = 0
var _detach_cleanup_active: bool = false
var _last_detach_cleanup: Dictionary = {}

## Stage-based truthful progress. The reported value is a weighted sum of work
## that has ACTUALLY completed -- threaded resource load, scene activation,
## destination construction (polled via the destination's
## get_loading_progress() when it exposes one) and first rendered frames -- and
## it is capped below 1.0 until every stage completes, so 100% can only mean
## "ready to play". The old behaviour mapped the bar to the resource load alone
## and forced 1.0 the moment the PackedScene was decoded, while the destination
## (e.g. the live village build) was still blocking the main thread.
## Weights calibrated from the loaded-pipeline baseline: the threaded load and
## the destination build dominate; activation and first frames are short tails.
const STAGE_WEIGHT_RESOURCE: float = 0.40
const STAGE_WEIGHT_ACTIVATION: float = 0.10
const STAGE_WEIGHT_DESTINATION: float = 0.40
const STAGE_WEIGHT_FRAMES: float = 0.10
const READY_FRAMES_REQUIRED: int = 2
## [WQ-LOAD] stage timings. Set false to silence them in production.
const LOAD_DIAGNOSTICS_ENABLED: bool = true

var _stage_resource: float = 0.0
var _stage_activation_done: bool = false
var _stage_destination: float = 0.0
var _stage_frames: int = 0
var _finishing: bool = false
var _finish_path: String = ""
var _finish_started_ms: int = 0
var _finish_dest_has_progress: bool = false
var _resource_loaded_ms: int = 0
var _activation_ms: int = 0


func _ready() -> void:
	set_process(false)
	print("[WQ-PERF] stage=autoloads_ready t_ms=%d" % Time.get_ticks_msec())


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


## Deferred variant used after a successful scene change: waits for the destination
## to render its first frames before fading, so the card never freezes half-faded
## (or vanishes into the previous scene) while destination _ready() work runs.
## The strong capture is released by the awaited frames themselves; the WeakRef
## timer keeps the same guaranteed-removal fallback as _hide_loading_overlay().
func _hide_loading_overlay_deferred() -> void:
	if _loading_screen == null:
		return
	var screen: CanvasLayer = _loading_screen
	_loading_screen = null
	_hide_overlay_after_frames(screen)


func _hide_overlay_after_frames(screen: CanvasLayer) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(screen):
		return
	if screen.has_method("fade_out"):
		screen.fade_out()
	elif is_instance_valid(screen):
		screen.queue_free()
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


## H1-a: CS registers its preview village before START navigation. The router
## detaches + incrementally frees it pre-swap ONLY after the destination is
## known-loaded (inside _finish_async_change). Owner-match clearing, like the
## return host, so a stale registration can never survive its owner.
func register_detach_candidate(node: Node) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	if _detach_cleanup_active:
		return false
	_detach_candidate = node
	return true


func clear_detach_candidate(node: Node = null) -> void:
	if node != null and _detach_candidate != node:
		return
	_detach_candidate = null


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
	# No subthreads: the load is script-compilation bound, and parallel sub-resource
	# workers contend with the main/render threads on low-core Android devices (and
	# cold-cache threaded script preloads proved fragile in the headless smoke).
	var error: int = ResourceLoader.load_threaded_request(path, "PackedScene", false)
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

	print("[WQ-PERF] stage=request path=%s t_ms=%d" % [path, Time.get_ticks_msec()])
	_load_print("request path=%s t_ms=%d" % [path, Time.get_ticks_msec()])
	_async_started_ms = Time.get_ticks_msec()
	_async_show_loading = false
	_reset_stages()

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
		# Resources are done, but activation + destination build + first frames
		# are still ahead: report only the earned resource share, never 1.0.
		_stage_resource = 1.0
		_resource_loaded_ms = Time.get_ticks_msec()
		_load_print("resource_ready(cached) path=%s load_ms=0" % path)
		_push_stage_progress()
		_refresh_stage_text()
		_finish_async_change()
		return true

	if _prewarm_path == path and _prewarm_state == PrewarmState.LOADING:
		_async_path = path
		_async_progress = progress
		_async_pending = true
		_async_last_progress = -1.0
		_is_changing = true
		# The 30 s budget covers this transition request, not however long the
		# background prewarm had already been running before the tap.
		_prewarm_started_ms = Time.get_ticks_msec()
		_async_show_loading = true
		_create_loading_overlay(path)
		scene_change_requested.emit(path)
		_notify_async_progress(0.0)
		set_process(true)
		return true

	# No subthreads: see prewarm_scene() — script-bound loads gain nothing from
	# parallel sub-resource workers and lose main-thread time on low-core devices.
	var error: int = ResourceLoader.load_threaded_request(path, "PackedScene", false)
	if error != OK:
		var status: int = ResourceLoader.load_threaded_get_status(path)
		if error == ERR_ALREADY_EXISTS and status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			# A load for this path is already running (e.g. a retry after a timeout
			# that could not be cancelled): join it instead of wedging the router.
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
		if status == ResourceLoader.THREAD_LOAD_FAILED \
				or status == ResourceLoader.THREAD_LOAD_LOADED:
			ResourceLoader.load_threaded_get(path) # drain the stale registration
			error = ResourceLoader.load_threaded_request(path, "PackedScene", false)
		if error != OK:
			push_warning("[SceneRouter] Could not start threaded load for '%s' (error %d)." % [path, error])
			_hide_loading_overlay()
			_is_changing = false # Ensure guard is released on immediate failure
			scene_change_failed.emit(path)
			return false
		# Retry request succeeded: fall through to the normal registration below.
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
	if _finishing:
		_poll_finishing()
		# Fall through while a prewarm/threaded load is also running: finishing
		# must never starve loader polling (a failure queued behind a finishing
		# transition previously wedged the router until the 30 s timeout).
		if _prewarm_state != PrewarmState.LOADING:
			return
	if _prewarm_state != PrewarmState.LOADING:
		if _async_pending and _prewarm_state == PrewarmState.READY and _async_path != _prewarm_path:
			# Latent wedge guard: a finished prewarm for a different scene must fail
			# loudly instead of leaving the async request pending forever.
			_fail_async(_async_path, "prewarm finished for a different scene")
			return
		if not _async_pending and not _finishing:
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
			_stage_resource = clampf(ratio, 0.0, 1.0)
			_push_stage_progress()
			_refresh_stage_text()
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
		_stage_resource = 1.0
		_resource_loaded_ms = Time.get_ticks_msec()
		var base_ms: int = _async_started_ms if _async_pending else _prewarm_started_ms
		_load_print("resource_loaded path=%s load_ms=%d" % [
			_prewarm_path, _resource_loaded_ms - base_ms])
		if _async_pending and _async_path == _prewarm_path:
			_push_stage_progress()
			_refresh_stage_text()
			_finish_async_change()
	else:
		if _async_pending:
			_fail_async(_prewarm_path, "threaded load failed with status %d" % status)
		else:
			push_warning("[SceneRouter] Prewarm for '%s' failed with status %d." % [
				_prewarm_path, status,
			])
			_clear_prewarm()

	if not _async_pending and not _finishing and _prewarm_state != PrewarmState.LOADING:
		set_process(false)


func _finish_async_change() -> void:
	var target: String = _async_path
	print("[WQ-PERF] stage=loaded path=%s t_ms=%d" % [target, Time.get_ticks_msec()])
	var packed: PackedScene = _prewarm_scene if _prewarm_path == target else null
	if packed == null:
		_fail_async(target, "the prewarmed PackedScene is missing")
		return
	# A load that only proved expensive at the very end still gets a card before the
	# destination's instantiation, so a heavy scene never blocks behind the old screen.
	if _async_show_loading:
		_create_loading_overlay(target)
	_async_pending = false
	# NOTE: _async_progress stays valid through the finishing stage so the
	# caller keeps receiving activation/build/frames updates; it is cleared
	# in _complete_finishing() after the final 1.0 has been delivered.
	_async_path = ""
	_pending_path = target
	_pending_packed = packed
	# `_is_changing` stays true until `_perform_change` completes. The stage
	# tracker then keeps polling the destination until it reports ready.
	_finishing = true
	_finish_path = target
	_finish_started_ms = Time.get_ticks_msec()
	set_process(true)
	if _detach_candidate != null and is_instance_valid(_detach_candidate) \
			and not _detach_cleanup_active \
			and DisplayServer.get_name() != "headless" \
			and get_tree().current_scene != null \
			and get_tree().current_scene.is_ancestor_of(_detach_candidate) \
			and _detach_candidate.has_method("cancel_pending_batch"):
		_detach_token += 1
		_detach_root = _detach_candidate
		_detach_candidate = null
		_detach_cleanup_active = true
		_detach_and_cleanup_and_perform(_detach_token)
	else:
		_perform_change.call_deferred()


## H1-a test seam + production path: quiesce, detach out-of-tree, leaf-up free
## the preview root at budget_ms per frame. Returns stats Dictionary:
## {nodes, freed, frames, slice_max_ms, total_ms, detach_ms, worklist_ms, fallback}
## fallback == "" on clean completion. On "quiesce_timeout"/"invalid_root"/
## "no_parent" the root is NOT detached/freed. Never touches any other node.
func run_preview_cleanup(root, budget_ms: float = DETACH_CLEANUP_BUDGET_MS) -> Dictionary:
	var stats: Dictionary = {"nodes": 0, "freed": 0, "frames": 0, "slice_max_ms": 0.0,
		"total_ms": 0.0, "detach_ms": 0.0, "worklist_ms": 0.0, "fallback": ""}
	var total_start: int = Time.get_ticks_usec()
	if root == null or not is_instance_valid(root):
		stats["fallback"] = "invalid_root"
		return stats
	# Quiesce first, while still in-tree: cancel flag + meta (batcher polls meta),
	# then wait for the deferred merge to actually exit its await chain.
	root.set_meta("wq_batch_cancelled", true)
	if root.has_method("cancel_pending_batch"):
		root.call("cancel_pending_batch")
	var waited: int = 0
	while root.has_method("is_pending_batch_active") \
			and bool(root.call("is_pending_batch_active")) \
			and waited < DETACH_QUIESCE_MAX_FRAMES:
		await get_tree().process_frame
		waited += 1
	if root.has_method("is_pending_batch_active") \
			and bool(root.call("is_pending_batch_active")):
		stats["fallback"] = "quiesce_timeout"
		stats["total_ms"] = float(Time.get_ticks_usec() - total_start) / 1000.0
		return stats
	# Two grace frames: covers one-frame coroutines suspended on the preview
	# subtree (CS _play_idle) and the village build loop's is_inside_tree check.
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(root):
		stats["fallback"] = "invalid_root"
		stats["total_ms"] = float(Time.get_ticks_usec() - total_start) / 1000.0
		return stats
	var parent: Node = root.get_parent()
	if parent == null:
		stats["fallback"] = "no_parent"
		stats["total_ms"] = float(Time.get_ticks_usec() - total_start) / 1000.0
		return stats
	# Invisible + detach OUT of tree. Held only by the caller's reference; never
	# re-added anywhere (CS SubViewport shares the main World3D, so an in-tree
	# holder would keep physics/rendering registered). Root-only visible=false:
	# detach alone removes rendering; no recursive walk.
	root.set("visible", false)
	root.set("process_mode", Node.PROCESS_MODE_DISABLED)
	var detach_start: int = Time.get_ticks_usec()
	parent.remove_child(root)
	stats["detach_ms"] = float(Time.get_ticks_usec() - detach_start) / 1000.0
	# Worklist: iterative preorder snapshot (parent recorded), built with the
	# same slice yields so the collect itself never spikes a frame.
	var worklist_start: int = Time.get_ticks_usec()
	var order: Array[Node] = []
	var parents: Array[Node] = []
	var stack: Array[Node] = [root]
	var visited: int = 0
	var frames: int = 0
	var slice_max_ms: float = 0.0
	var slice_start: int = Time.get_ticks_usec()
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		visited += 1
		order.append(node)
		parents.append(node.get_parent())
		var children: Array[Node] = node.get_children()
		for ci: int in range(children.size() - 1, -1, -1):
			stack.append(children[ci])
		if visited % 512 == 0:
			var spent_ms: float = float(Time.get_ticks_usec() - slice_start) / 1000.0
			if spent_ms >= budget_ms:
				slice_max_ms = maxf(slice_max_ms, spent_ms)
				await get_tree().process_frame
				frames += 1
				slice_start = Time.get_ticks_usec()
	stats["worklist_ms"] = float(Time.get_ticks_usec() - worklist_start) / 1000.0
	stats["nodes"] = order.size()
	# Leaf-up free: reverse preorder guarantees every descendant precedes its
	# parent; root is last. Synchronous free() per node (queue_free would pile
	# the cost into an unmeasured frame-end flush).
	var freed: int = 0
	slice_start = Time.get_ticks_usec()
	var since_check: int = 0
	for i: int in range(order.size() - 1, -1, -1):
		var node: Node = order[i]
		if not is_instance_valid(node):
			continue
		var expected_parent: Node = parents[i]
		if node != root and (expected_parent == null or not is_instance_valid(expected_parent) \
				or node.get_parent() != expected_parent):
			# Parent changed unexpectedly: never free, count via fallback below.
			stats["fallback"] = "parent_mismatch"
			continue
		node.free()
		freed += 1
		since_check += 1
		if since_check >= 32:
			since_check = 0
			var spent: float = float(Time.get_ticks_usec() - slice_start) / 1000.0
			if spent >= budget_ms:
				slice_max_ms = maxf(slice_max_ms, spent)
				await get_tree().process_frame
				frames += 1
				slice_start = Time.get_ticks_usec()
				if float(Time.get_ticks_usec() - total_start) / 1000.0 > float(DETACH_WALL_CAP_MS):
					if is_instance_valid(root):
						root.free()
					stats["fallback"] = "wall_cap_exceeded"
					freed = order.size()
					break
	stats["freed"] = freed
	stats["frames"] = frames
	stats["slice_max_ms"] = slice_max_ms
	stats["total_ms"] = float(Time.get_ticks_usec() - total_start) / 1000.0
	if stats["fallback"] == "" and freed < order.size():
		stats["fallback"] = "incomplete"
	print("[P15D] cleanup nodes=%d freed=%d frames=%d slice_max_ms=%.2f total_ms=%.1f detach_ms=%.1f worklist_ms=%.1f fallback=%s" % [
		stats["nodes"], stats["freed"], stats["frames"], stats["slice_max_ms"],
		stats["total_ms"], stats["detach_ms"], stats["worklist_ms"], str(stats["fallback"])])
	return stats


## H1-a gate wrapper: run cleanup, then perform the already-validated swap.
## Stale token (transition failed/superseded mid-cleanup) never performs.
func _detach_and_cleanup_and_perform(token: int) -> void:
	var root: Node = _detach_root
	var stats: Dictionary = await run_preview_cleanup(root, DETACH_CLEANUP_BUDGET_MS)
	_last_detach_cleanup = stats
	_detach_cleanup_active = false
	_detach_root = null
	if token != _detach_token:
		if root != null and is_instance_valid(root):
			root.free()
		return
	_perform_change.call_deferred()


func _load_print(message: String) -> void:
	if LOAD_DIAGNOSTICS_ENABLED:
		print("[WQ-LOAD] " + message)


func _reset_stages() -> void:
	_stage_resource = 0.0
	_stage_activation_done = false
	_stage_destination = 0.0
	_stage_frames = 0
	_finish_dest_has_progress = false


func _overall_progress() -> float:
	var total: float = STAGE_WEIGHT_RESOURCE * _stage_resource
	if _stage_activation_done:
		total += STAGE_WEIGHT_ACTIVATION
	total += STAGE_WEIGHT_DESTINATION * clampf(_stage_destination, 0.0, 1.0)
	total += STAGE_WEIGHT_FRAMES * (
		float(mini(_stage_frames, READY_FRAMES_REQUIRED)) / float(READY_FRAMES_REQUIRED))
	return clampf(total, 0.0, 1.0)


func _stages_complete() -> bool:
	return _stage_resource >= 1.0 and _stage_activation_done \
		and _stage_destination >= 1.0 and _stage_frames >= READY_FRAMES_REQUIRED


## Reports the earned stage sum. While any stage is incomplete the value is
## capped at 0.99, so the bar can never show 100% before genuine readiness;
## the completing call reports exactly 1.0.
func _push_stage_progress() -> void:
	var value: float = 1.0 if _stages_complete() else minf(_overall_progress(), 0.99)
	_notify_async_progress(value)
	_update_loading_progress(value)


func _refresh_stage_text() -> void:
	if _loading_screen == null or not is_instance_valid(_loading_screen) \
			or not _loading_screen.has_method("set_stage_text"):
		return
	var text: String = ""
	if _stage_resource < 1.0:
		text = "Loading game resources..."
	elif _stage_destination >= 1.0 and _stage_activation_done:
		text = "Finalizing your world..."
	elif _finish_dest_has_progress:
		text = "Preparing your village..."
	else:
		text = "Initializing your adventure..."
	_loading_screen.set_stage_text(text)


## Polls the destination after the scene change: activation when it becomes
## the current scene, then its own reported build progress when it exposes
## get_loading_progress() (VillageWorld), then first rendered frames. Only
## then is the transition complete and the card dismissed.
func _poll_finishing() -> void:
	var dest: Node = get_tree().current_scene
	if dest != null and _stage_activation_done and dest.scene_file_path != _finish_path:
		# A newer navigation superseded this transition after it activated
		# (e.g. BACK pressed during the finishing frames): abandon quietly
		# instead of polling a destination that will never be current again.
		_abandon_finishing()
		return
	if dest != null and dest.scene_file_path == _finish_path:
		if not _stage_activation_done:
			_stage_activation_done = true
			_activation_ms = Time.get_ticks_msec()
			_load_print("activated path=%s since_loaded_ms=%d" % [
				_finish_path, _activation_ms - _resource_loaded_ms])
		if not _finish_dest_has_progress and dest.has_method("get_loading_progress"):
			_finish_dest_has_progress = true
		if _finish_dest_has_progress:
			_stage_destination = clampf(
				float(dest.call("get_loading_progress")), 0.0, 1.0)
		else:
			_stage_destination = 1.0
		if _stage_destination >= 1.0:
			_stage_frames += 1
		_push_stage_progress()
		_refresh_stage_text()
		if _stages_complete():
			_complete_finishing()
			return
	# Safety net: a destination that never reports ready must not strand the
	# player behind the loading card forever.
	if _finish_started_ms > 0 \
			and Time.get_ticks_msec() - _finish_started_ms > ASYNC_TIMEOUT_MS:
		push_warning("[WQ-LOAD] destination did not report ready within %d ms; finishing path=%s." % [
			ASYNC_TIMEOUT_MS, _finish_path])
		_stage_activation_done = true
		_stage_destination = 1.0
		_stage_frames = READY_FRAMES_REQUIRED
		_complete_finishing()


func _abandon_finishing() -> void:
	_detach_token += 1
	_detach_candidate = null
	_load_print("superseded path=%s now=%s" % [_finish_path, current_scene_path()])
	_finishing = false
	_finish_path = ""
	_async_progress = Callable()
	_hide_loading_overlay()
	_reset_stages()
	if _prewarm_state != PrewarmState.LOADING:
		set_process(false)


func _complete_finishing() -> void:
	var total_ms: int = Time.get_ticks_msec() - _async_started_ms
	_load_print("ready path=%s total_ms=%d" % [_finish_path, total_ms])
	_finishing = false
	_finish_path = ""
	_finish_dest_has_progress = false
	_push_stage_progress() # stages complete: reports exactly 1.0 before the fade
	_async_progress = Callable()
	_hide_loading_overlay_deferred()
	if _prewarm_state != PrewarmState.LOADING:
		set_process(false)


## True while a background threaded load for `path` is still running.
func is_prewarm_in_progress(path: String) -> bool:
	return _prewarm_state == PrewarmState.LOADING and _prewarm_path == path


func _notify_async_progress(ratio: float) -> void:
	var clamped: float = clampf(ratio, 0.0, 1.0)
	# Reported progress never regresses (stage values are monotonic by
	# construction; this guards the contract at the single exit point).
	if clamped < 1.0 and _async_last_progress >= 0.0:
		clamped = maxf(clamped, _async_last_progress)
	# Completion is reported exactly once (the finishing poll and the
	# completion path both push 1.0; only the first may reach the caller).
	if clamped >= 1.0 and _async_last_progress >= 1.0:
		return
	if absf(clamped - _async_last_progress) < 0.005 and clamped < 1.0:
		return
	_async_last_progress = clamped
	if _async_progress.is_valid():
		_async_progress.call(clamped)


func _fail_async(path: String, reason: String) -> void:
	_detach_token += 1
	_detach_candidate = null
	push_error("[SceneRouter] Could not load '%s' asynchronously: %s." % [path, reason])
	_load_print("failed path=%s reason=%s" % [path, reason])
	_finishing = false
	_finish_path = ""
	_reset_stages()
	_hide_loading_overlay()
	if _prewarm_path == path:
		var status: int = ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED \
				or status == ResourceLoader.THREAD_LOAD_FAILED:
			ResourceLoader.load_threaded_get(path) # drain so a retry can re-request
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
	# _finishing still needs _process to poll destination readiness.
	if not _async_pending and not _finishing:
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

	# Async transitions keep the card up until _poll_finishing() confirms the
	# destination has built and rendered its first frames; hiding it here left
	# a frozen mid-fade card (or the bare previous scene) on screen while a
	# heavy destination _ready() blocked the main thread. Synchronous
	# transitions keep the original two-frame deferred hide.
	if not _finishing:
		_hide_loading_overlay_deferred()
	else:
		set_process(true)

	_is_changing = false
	if _prewarm_path == target:
		_clear_prewarm()
	if error != OK:
		push_error("[SceneRouter] Failed to change scene to '%s' (error %d)." % [target, error])
		if _finishing:
			_finishing = false
			_finish_path = ""
			_hide_loading_overlay()
			_reset_stages()
			if _prewarm_state != PrewarmState.LOADING:
				set_process(false)
		scene_change_failed.emit(target)
		return
	scene_changed.emit(target)
	print("[WQ-PERF] stage=instantiated path=%s t_ms=%d" % [target, Time.get_ticks_msec()])


func is_changing_scene() -> bool:
	return _is_changing or _fade_in_progress


func current_scene_path() -> String:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return ""
	return scene.scene_file_path
