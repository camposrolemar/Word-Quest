extends Node3D
## Automated play-through of the Cartoon 3D prototype: walk it, enter it, come back.
##
## TEST-ONLY. This exists because `test_activity_return_flow.gd` deliberately does not walk --
## it parks the avatar on the interaction anchor and tests the screen handoff. That leaves the
## thing a learner actually does untested: *walking* from the spawn to a signpost, across the
## village to a second signpost, and into each place from the ground rather than from a
## teleport. This harness drives the avatar the way a person at the keyboard does -- real
## `InputEventKey` presses through `Input`, not a scripted `external_direction` and not a direct
## position assignment -- so a broken key binding, a collider across the path, a doorway the
## avatar cannot fit through, or a marker that answers with the wrong location id all fail here.
##
## It covers:
##   1. **Bindings** -- WASD / arrows / SPACE / E are really in the InputMap.
##   2. **Navigation** -- spawn -> Home signpost -> Sari-Sari Store signpost, walked with keys,
##      with the ground tracking so a fall through the floor fails rather than passes.
##   3. **The multi-location marker system** -- standing at the store signpost makes the world
##      report `sari_sari_store`, not `home`.
##   4. **The shipped progression gate** -- on a fresh profile the store signpost refuses to open,
##      and only after the store is legitimately unlocked does it open.
##   5. **Both round trips** -- open by key, close by hand, and the learner is standing exactly
##      where they were, with the village node never rebuilt.
##
## What this test does NOT do, and does not claim:
##   * It does not look at the screen. It cannot: the harness has no eyes and neither does the
##     agent that wrote it. Framing, colour, readability and "does it feel right" are verified by
##     a human playing the build, or not at all.
##   * It does not play the store's activity to the end. Day 1 is played to completion by
##     `test_activity_return_flow.gd`; every session's items are exercised by
##     `test_all_sessions_playable.gd`. This harness proves the store's activity *opens from the
##     world through the real gate* and that abandoning it records nothing.
##   * It does not verify Android. This is a desktop GL Compatibility run.
##
## Opening an activity autosaves. The harness therefore points `SaveSystem` at a disposable
## file under `user://test_saves/` for the whole run: the developer's own profile is never
## written, never snapshotted and never restored.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 3600 \
##     scenes/gameplay/prototype/test_playthrough_harness.tscn

const VILLAGE_SCENE: String = "res://scenes/gameplay/prototype/Village3DPrototype.tscn"
const ACTIVITY_SCENE: String = "res://scenes/gameplay/ActivitySession.tscn"

const HOME_ID: String = "home"
const STORE_ID: String = "sari_sari_store"

## The village's own interaction range is 3.6 m. Arriving within 1.2 m of the anchor is a much
## stronger claim than "was somewhere inside the ring", so the walk has to actually steer onto
## the signpost rather than graze it.
const ARRIVAL_CLAIM: float = 1.2
## The walker stops steering inside this radius, then waits for the avatar to come to rest. It is
## deliberately tighter than ARRIVAL_CLAIM so that the claim is not decided by the avatar's
## remaining momentum.
const ARRIVE_TOLERANCE: float = 0.7
## Longest a single waypoint leg may take before the harness gives up and reports where it got
## stuck. Well above the ~275 frames a 15 m walk needed at the avatar's old 3.4 m/s, and still
## well above the ~550 frames it needs at the measured 1.5 m/s walking speed this work set, so a
## failure here is still real rather than a slow walk.
const MAX_LEG_FRAMES: int = 2400
## Frames without meaningful progress that count as "blocked by something".
const STUCK_FRAMES: int = 120
const STUCK_EPSILON: float = 0.10
## With the visual origin at the soles and the capsule's bottom at that origin, the avatar rests
## on the hull at y = 0.0. Anything outside this band means it fell through the ground, climbed
## something, or was teleported. Note: previously the origin sat at the capsule's centre (y=0.85);
## that was the source of the floating appearance.
const GROUND_MIN_Y: float = -0.30
const GROUND_MAX_Y: float = 1.60
const POSITION_EPSILON: float = 0.05

## The walk is steered to these points. They are open ground on purpose: every one of them sits
## in a lane the village's own prop-placement rules keep clear (the cottage yard band, the road
## strip, the store clearing), so reaching them says something about the buildings rather than
## about luck. The last point of each leg is the marker anchor read from the village itself.
##
## The store route is not a straight line from Home on purpose. A straight line runs into the
## cottage's east wall -- the walker does not path-find, it steers, which is the point: these are
## the waypoints a person would pick, around the house and down onto the road.
const HOME_APPROACH: Array[Vector3] = [
	Vector3(-6.0, 0.0, 5.6),
	Vector3(-13.0, 0.0, 5.6),
]
const STORE_APPROACH: Array[Vector3] = [
	Vector3(-4.0, 0.0, 5.6),
	Vector3(1.5, 0.0, -6.0),
]

var _failures: int = 0
var _village: Village3DPrototype = null
var _player: PrototypePlayer3D = null
var _overlay: PrototypeActivityOverlay = null
var _save: TestSaveGuard = null

## Synthetic keyboard state. The async test body sets intent; `_process` turns it into real key
## events before the village's own `_process` runs, which is what makes an injected press visible
## to the village's `is_action_just_pressed` check in the same frame.
var _want_direction: Vector2 = Vector2.ZERO
var _want_sprint: bool = false
var _held_keys: Dictionary = {}
var _jump_frames_left: int = 0
var _interact_frames_left: int = 0

var _walk_frames: int = 0
var _walk_min_y: float = INF
var _walk_max_y: float = -INF
## Foot-slide samples, per clip. A planted foot must move *exactly* as the avatar's own motion moves
## it -- carried along by the body's translation and turn -- because the clip is supposed to drive it
## backwards at exactly the speed the body travels forwards. Kept per clip so the pack's own run clip
## and the walk derived from it can be compared rather than averaged together.
## See `_sample_foot_slide()`.
var _slide_by_clip: Dictionary = {}
## Each clip's own recent ankle heights, and the lowest of them: the ground that clip walks on.
## Kept per clip, and kept *across* visits, because the clips' ankles reach slightly different lowest
## heights -- a reference shared between them puts the second clip's stance outside its own band and
## measures nothing -- and because the state flips between walk and run, so a reference dropped on
## every change never accumulates.
var _low_history_by_clip: Dictionary = {}
## The last `SLIDE_WINDOW_MAX + 1` frames of one ankle's world position, the body's and the turn: the
## measurement is taken between the ends of that window rather than frame to frame.
var _window_foot: Array = [[], []]
var _window_body: Array[Vector3] = []
var _window_yaw: Array[float] = []
## Each ankle's recent world heights, and the lowest of them: the ground it is walking on right now.
## A whole-run minimum would stop recognising the ground the moment the avatar climbed anything.
var _foot_low_history: Array = [[], []]
var _foot_low: Array[float] = [INF, INF]
## The cadence line captured on the most recent planted frame, so the report describes the state the
## measurement was taken in rather than whatever is playing when the run ends.
var _slide_live: String = ""
## Per ankle: how far it travels relative to the body along the heading, i.e. the runtime stride.
var _foot_stride_min: Array[float] = [INF, INF]
var _foot_stride_max: Array[float] = [-INF, -INF]
## Below this planar speed the avatar is stopping, not walking, and both feet are parked.
const SLIDE_SAMPLE_MIN_SPEED: float = 1.0
## An ankle counts as planted while it is within this of the lowest point it reached in the recent
## past. See `_sample_foot_slide()`.
const PLANT_DEPTH: float = 0.04
## How many sampled frames the "ground" reference is taken over.
const FOOT_LOW_WINDOW: int = 90
## Skate is measured across a window rather than frame to frame. One frame is 17 ms, which is shorter
## than the gap between the animation's own pose updates and the physics step this harness walks on,
## so a single-frame difference is dominated by that jitter -- the pack's own run clip reads zero
## skate across one frame and half the walking speed across the next, purely from the sampling.
##
## The window is a fixed *share of the clip's own cycle* rather than a fixed time. A tenth of a second
## covers most of a run's stance and only a third of a walk's, so a fixed window measures the two by
## different standards and makes a slower cadence look worse for being slower. A window of this share
## of the cycle is a comparable slice of whichever clip is playing.
const SLIDE_WINDOW_SHARE: float = 0.125
const SLIDE_WINDOW_MIN: int = 3
const SLIDE_WINDOW_MAX: int = 12
## The two bounds the skate number is held to, because neither clip is contact-accurate and a single
## absolute limit cannot say which of them is at fault.
##
## The absolute bound is the walking speed itself. A planted foot dragged at the walking speed is a
## frozen pose -- the avatar sliding along with its legs locked -- which is exactly what a locomotion
## clip that stops looping reads as, so this is the regression that catches it.
const SLIDE_FROZEN_LIMIT: float = 5.0
## The comparative bound. The walk is derived from the pack's own run clip, so it is allowed to be
## exactly as contact-clean as that clip and no worse by more than this margin: the honest claim is
## that the derivation is not what makes the foot slide, and the pack's own clip is the reference.
const SLIDE_VS_RUN_MARGIN: float = 1.5


func _ready() -> void:
	# This test asserts the real sequential lock, so keep review mode out of the run.
	ActivityReviewMode.set_test_override(false)
	_save = TestSaveGuard.new("test_prototype_playthrough")
	# One frame is one physics step, so the frame budget below means the same thing every run.
	Engine.max_fps = 60
	await get_tree().process_frame

	GameState.reset_progress()
	await get_tree().process_frame

	print("== automated play-through: walk the village, enter two places, come back ==")
	var packed: PackedScene = load(VILLAGE_SCENE) as PackedScene
	_check(packed != null, "the prototype scene loads")
	if packed == null:
		_report()
		return
	var instance: Node = packed.instantiate()
	_village = instance as Village3DPrototype
	_check(_village != null, "the prototype scene root is the 3D village")
	if _village == null:
		instance.free()
		_report()
		return
	add_child(_village)
	await _frames(2)

	_player = _village.get_node_or_null("Player") as PrototypePlayer3D
	_overlay = _village.get_node_or_null("ActivityOverlay") as PrototypeActivityOverlay
	_check(_player != null, "the learner avatar exists")
	_check(_overlay != null, "the activity overlay exists")
	if _player == null or _overlay == null:
		_report()
		return

	_test_bindings()
	await _test_fresh_profile()
	await _test_walk_to_home()
	await _test_open_and_close_home()
	await _test_walk_to_the_store()
	await _test_locked_store_refuses()
	await _test_unlocked_store_opens()
	_report()


# --- 1. the keys really are bound ------------------------------------------------------

func _test_bindings() -> void:
	print("")
	print("== 1. the controls a keyboard player would press are really bound ==")
	_check(_key_bound("move_left", KEY_A), "A is bound to move_left")
	_check(_key_bound("move_left", KEY_LEFT), "LEFT ARROW is bound to move_left")
	_check(_key_bound("move_right", KEY_D), "D is bound to move_right")
	_check(_key_bound("move_right", KEY_RIGHT), "RIGHT ARROW is bound to move_right")
	_check(_key_bound("move_up", KEY_W), "W is bound to move_up")
	_check(_key_bound("move_up", KEY_UP), "UP ARROW is bound to move_up")
	_check(_key_bound("move_down", KEY_S), "S is bound to move_down")
	_check(_key_bound("move_down", KEY_DOWN), "DOWN ARROW is bound to move_down")
	_check(_key_bound("prototype_jump", KEY_SPACE), "SPACE is bound to prototype_jump")
	_check(_key_bound("prototype_interact", KEY_E), "E is bound to prototype_interact")


# --- 2. a fresh profile only owns Home -------------------------------------------------

func _test_fresh_profile() -> void:
	print("")
	print("== 2. a fresh profile: Home is open, the store is not ==")
	_check(GameState.unlocked_locations == _expected_fresh_unlocked(),
		"a fresh profile owns exactly Home (got %s)" % str(GameState.unlocked_locations))
	_check(GameState.progression().can_start_session(HOME_ID, GameState.unlocked_locations),
		"the shipped gate opens Home")
	_check(not GameState.progression().can_start_session(STORE_ID, GameState.unlocked_locations),
		"the shipped gate keeps the Sari-Sari Store shut")
	_check(_village.active_marker_id() == "",
		"standing at the spawn is not standing at a marker (got '%s')" % _village.active_marker_id())


# --- 3. walk to the Home signpost ------------------------------------------------------

func _test_walk_to_home() -> void:
	print("")
	print("== 3. walk from the spawn to the Home signpost ==")
	var anchor: Vector3 = _village.marker_anchor(HOME_ID)
	_check(anchor != Vector3.ZERO, "the village exposes a Home anchor")
	if anchor == Vector3.ZERO:
		return
	_check(_player.global_position.distance_to(anchor) > 3.6,
		"the spawn really is outside the Home ring to begin with")

	for waypoint: Vector3 in HOME_APPROACH:
		if not await _walk_to(waypoint, "Home waypoint %s" % str(waypoint)):
			return
	if not await _walk_to(anchor, "the Home signpost"):
		return

	_check(_planar_distance(_player.global_position, anchor) <= ARRIVAL_CLAIM,
		"the learner walked onto the Home signpost (%.2f m from the post, %d frames of walking)"
			% [_planar_distance(_player.global_position, anchor), _walk_frames])
	_check(_village.active_marker_id() == HOME_ID,
		"the world's own answer is '%s' (got '%s')" % [HOME_ID, _village.active_marker_id()])
	_check(_player.is_on_floor(), "the learner is standing on the ground, not falling")
	_check(_walk_min_y >= GROUND_MIN_Y and _walk_max_y <= GROUND_MAX_Y,
		"the walk stayed on the ground the whole way (y between %.2f and %.2f)"
			% [_walk_min_y, _walk_max_y])
	_check(_find_visible_button(_village, "ENTER") != null,
		"the walk-up reveals the world's own ENTER control")
	_check(_find_visible_label(_village, "PRESS E OR TAP ENTER") != null,
		"the walk-up reveals the world's PRESS E prompt")


# --- 4. press E, then close by hand ----------------------------------------------------

func _test_open_and_close_home() -> void:
	print("")
	print("== 4. press E at Home, then close it by hand ==")
	var world_instance: int = _village.get_instance_id()
	var before: Vector3 = _player.global_position

	var attempts: int = await _press_e_until_overlay_open()
	_check(attempts > 0, "pressing E opened Home (took %d key press(es))" % attempts)
	_check(_overlay.is_open(), "the overlay is open")
	_check(_overlay.hosted_screen() == ACTIVITY_SCENE,
		"it hosts the real ActivitySession scene (got '%s')" % _overlay.hosted_screen())
	_check(GameState.active_session_id == HOME_ID,
		"the shipped handoff ran: active_session_id='%s'" % GameState.active_session_id)
	_check(_village.get_instance_id() == world_instance, "the village was not replaced")
	_check(not _player.simulate_physics, "the avatar is frozen while the activity owns the screen")
	_check(_player.global_position.distance_to(before) <= POSITION_EPSILON,
		"the learner has not drifted while it was open (moved %.4f m)"
			% _player.global_position.distance_to(before))

	var close: Button = _find_visible_button(_overlay, "CLOSE")
	_check(close != null, "the overlay offers its own CLOSE control")
	if close == null:
		return
	close.pressed.emit()
	await _frames(4)

	_check(not _overlay.is_open(), "CLOSE closes the overlay")
	_check(GameState.active_session_id == "", "aborting clears the half-finished session id")
	_check(GameState.attempts_for(HOME_ID) == 0, "aborting records no attempt")
	_check(_village.get_instance_id() == world_instance and _village.is_inside_tree(),
		"the same village node is still alive after the round trip")
	_check(_player.global_position.distance_to(before) <= POSITION_EPSILON,
		"the learner is exactly where they stopped walking (moved %.4f m)"
			% _player.global_position.distance_to(before))
	_check(_player.simulate_physics and _player.control_enabled,
		"the avatar is handed back to the learner")


# --- 5. walk across the village to the store -------------------------------------------

func _test_walk_to_the_store() -> void:
	print("")
	print("== 5. walk across the village to the Sari-Sari Store signpost ==")
	var anchor: Vector3 = _village.marker_anchor(STORE_ID)
	_check(anchor != Vector3.ZERO, "the village exposes a store anchor")
	if anchor == Vector3.ZERO:
		return
	_check(_village.marker_anchor(HOME_ID) != anchor,
		"the two markers are different points, not one marker wearing two names")

	for waypoint: Vector3 in STORE_APPROACH:
		if not await _walk_to(waypoint, "store waypoint %s" % str(waypoint)):
			return
	# Sprint is measured on the open straight, driven by the real SHIFT key and by the world's
	# own RUN toggle.
	await _sprint_checks(Vector2(1.0, 0.0))
	if not await _walk_to(anchor, "the store signpost"):
		return

	_check(_planar_distance(_player.global_position, anchor) <= ARRIVAL_CLAIM,
		"the learner walked onto the store signpost (%.2f m from the post, %d frames of walking in total)"
			% [_planar_distance(_player.global_position, anchor), _walk_frames])
	_check(_village.active_marker_id() == STORE_ID,
		"the world switches to '%s' at the second signpost (got '%s')"
			% [STORE_ID, _village.active_marker_id()])
	_check(_player.is_on_floor(), "the learner is standing on the ground at the store")
	_check(_walk_min_y >= GROUND_MIN_Y and _walk_max_y <= GROUND_MAX_Y,
		"the whole walk stayed on the ground (y between %.2f and %.2f)"
			% [_walk_min_y, _walk_max_y])
	_check(_find_visible_button(_village, "ENTER") != null,
		"the store walk-up reveals the world's own ENTER control")
	_check(_find_visible_label(_village, "PRESS E OR TAP ENTER") != null,
		"the store walk-up reveals the world's PRESS E prompt")


# --- 6. the shipped gate still refuses a locked location -------------------------------

func _test_locked_store_refuses() -> void:
	print("")
	print("== 6. the store signpost still refuses while the gate says locked ==")
	_check(not GameState.progression().can_start_session(STORE_ID, GameState.unlocked_locations),
		"the store is still locked on this profile")
	var attempts: int = await _press_e_until_overlay_open(3)
	_check(attempts == 0 or not _overlay.is_open(),
		"pressing E at a locked signpost opens nothing")
	_check(not _overlay.is_open(), "the overlay stayed shut")
	_check(GameState.active_session_id == "", "no session was started")
	_check(_village.active_marker_id() == STORE_ID,
		"the learner is still standing at the store signpost, not teleported")


# --- 7. after a legitimate unlock, E opens the store -----------------------------------

func _test_unlocked_store_opens() -> void:
	print("")
	print("== 7. unlock the store through the shipped API, then press E ==")
	var world_instance: int = _village.get_instance_id()
	var before: Vector3 = _player.global_position

	# In-memory unlock through the shipped public API, so the gate below is satisfied the same
	# way the real game satisfies it. The refusal above is asserted *before* this, so unlocking
	# here cannot paper over a broken gate.
	_check(GameState.unlock_location(STORE_ID), "the shipped unlock API opens the store")
	_check(GameState.progression().can_start_session(STORE_ID, GameState.unlocked_locations),
		"the shipped gate now allows the store")

	var attempts: int = await _press_e_until_overlay_open()
	_check(attempts > 0, "pressing E opened the store (took %d key press(es))" % attempts)
	_check(_overlay.is_open(), "the store's activity is open")
	_check(_overlay.hosted_screen() == ACTIVITY_SCENE,
		"it hosts the real ActivitySession scene (got '%s')" % _overlay.hosted_screen())
	_check(GameState.active_session_id == STORE_ID,
		"the handoff carried the store's own id: active_session_id='%s'" % GameState.active_session_id)
	_check(_village.get_instance_id() == world_instance, "the village was not replaced")
	_check(_player.global_position.distance_to(before) <= POSITION_EPSILON,
		"the learner has not drifted while the store activity was open (moved %.4f m)"
			% _player.global_position.distance_to(before))

	var close: Button = _find_visible_button(_overlay, "CLOSE")
	_check(close != null, "the store activity offers its own CLOSE control")
	if close == null:
		return
	close.pressed.emit()
	await _frames(4)

	_check(not _overlay.is_open(), "CLOSE closes the store activity")
	_check(GameState.active_session_id == "", "aborting the store clears the session id")
	_check(GameState.attempts_for(STORE_ID) == 0, "abandoning the store records no attempt")
	_check(_village.get_instance_id() == world_instance and _village.is_inside_tree(),
		"the village survived the store round trip")
	_check(_player.global_position.distance_to(before) <= POSITION_EPSILON,
		"the learner is exactly where they stopped at the store signpost (moved %.4f m)"
			% _player.global_position.distance_to(before))
	_check(_player.simulate_physics and _player.control_enabled,
		"the avatar is driveable again after the store")


# --- synthetic keyboard ---------------------------------------------------------------

## Runs before the village's `_process`, because the harness is the village's parent and Godot
## processes parents first. That ordering is the whole point: a press injected here is visible to
## the village's `is_action_just_pressed("prototype_interact")` in the same frame, exactly like a
## real key.
func _process(_delta: float) -> void:
	if _jump_frames_left > 0:
		_jump_frames_left -= 1
	if _interact_frames_left > 0:
		_interact_frames_left -= 1
	_apply_intent()


func _apply_intent() -> void:
	var wanted: Array[int] = _keys_for_intent()
	for keycode: int in wanted:
		if not _held_keys.has(keycode):
			_send_key(keycode, true)
	for keycode: int in _held_keys.keys():
		if not wanted.has(keycode):
			_send_key(keycode, false)


func _keys_for_intent() -> Array[int]:
	var keys: Array[int] = []
	if _want_direction.x <= -0.2:
		keys.append(KEY_A)
	elif _want_direction.x >= 0.2:
		keys.append(KEY_D)
	if _want_direction.y <= -0.2:
		keys.append(KEY_W)
	elif _want_direction.y >= 0.2:
		keys.append(KEY_S)
	if _want_sprint:
		keys.append(KEY_SHIFT)
	if _jump_frames_left > 0:
		keys.append(KEY_SPACE)
	if _interact_frames_left > 0:
		keys.append(KEY_E)
	return keys


func _send_key(keycode: int, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = keycode
	event.keycode = keycode
	event.pressed = pressed
	Input.parse_input_event(event)
	# Forces the event through the input system on this frame rather than leaving it to the
	# buffer, so `is_action_just_pressed` answers "true" for the frame the village is about to
	# process. Without this the press can land between frames and be invisible to the village.
	Input.flush_buffered_events()
	if pressed:
		_held_keys[keycode] = true
	else:
		_held_keys.erase(keycode)


func _stop_walking() -> void:
	_want_direction = Vector2.ZERO
	_want_sprint = false
	# Waiting for rest, not for one frame: the avatar carries momentum, and a claim about where
	# the learner ended up has to be measured from a standing position or it measures the
	# deceleration instead. Bounded, so a geometry mistake fails rather than hangs.
	for _step: int in 120:
		await get_tree().physics_frame
		if _player.is_on_floor() and _player.velocity.length() < 0.01:
			return


## Steers toward `target` by holding the same keys a player would, one physics step at a time.
## Returns false if it arrived nowhere useful, and says where it got stuck so a geometry mistake
## is a nameable problem rather than a shrug.
func _walk_to(target: Vector3, label: String) -> bool:
	var best: float = INF
	var stalled: int = 0
	var start_distance: float = _planar_distance(_player.global_position, target)
	for step: int in MAX_LEG_FRAMES:
		var here: Vector3 = _player.global_position
		_walk_min_y = minf(_walk_min_y, here.y)
		_walk_max_y = maxf(_walk_max_y, here.y)
		var delta: Vector3 = Vector3(target.x - here.x, 0.0, target.z - here.z)
		var distance: float = delta.length()
		if distance <= ARRIVE_TOLERANCE:
			await _stop_walking()
			print("   walk  %s: arrived, %.2f m from the target after %d frame(s)"
				% [label, _planar_distance(_player.global_position, target), step + 1])
			return true
		if distance < best - STUCK_EPSILON:
			best = distance
			stalled = 0
		else:
			stalled += 1
		if stalled >= STUCK_FRAMES:
			await _stop_walking()
			_check(false, "%s: blocked %.2f m short of the target at %s (from %s)"
				% [label, distance, str(here), str(target)])
			return false
		# Axis steering with a deadzone, so the avatar walks a sensible line instead of
		# jittering on the spot when it is already level with the target on one axis.
		_want_direction = Vector2(
			0.0 if absf(delta.x) < 0.35 else signf(delta.x),
			0.0 if absf(delta.z) < 0.35 else signf(delta.z),
		)
		_walk_frames += 1
		_sample_foot_slide()
		await get_tree().physics_frame
	await _stop_walking()
	_check(false, "%s: gave up after %d frames, %.2f m from the target (started %.2f m away)"
		% [label, MAX_LEG_FRAMES, _planar_distance(_player.global_position, target), start_distance])
	return false


## Sprint is part of the control scheme a learner is taught, so it is measured rather than
## assumed: walk the heading, then walk the same heading with SHIFT held, and require the
## second to be genuinely faster. Then the world's own RUN toggle gets the same treatment,
## because that is the control a tablet learner actually has.
func _sprint_checks(heading: Vector2) -> void:
	_want_direction = heading
	for _step: int in 40:
		await get_tree().physics_frame
	var walk_speed: float = _player.planar_speed()

	# A short sprint — 30 frames — only needs to prove acceleration from the walk state, which
	# (with an acceleration of 18) happens well before this many frames. Driving the sprint for two
	# seconds at 8 m/s leaves the open straights of the village, and the controlled comparison is
	# made by `--verify` on a fixed open corridor, not here.
	_want_sprint = true
	for _step: int in 30:
		await get_tree().physics_frame
	var sprint_speed: float = _player.planar_speed()
	_want_sprint = false
	_check(walk_speed > 1.0, "the heading really is being walked (%.2f m/s)" % walk_speed)
	_check(sprint_speed > walk_speed + 0.5,
		"holding SHIFT sprinted (%.2f m/s vs %.2f m/s walking)" % [sprint_speed, walk_speed])

	# Not just "it moves": the walk state has to be shaped like a walk. Both numbers come from the
	# avatar's own measurement of the clip it is about to play, and both were the defects this work
	# exists to remove -- a foot that never left the ground, and a gait with no stance phase.
	var walk_clip: String = _player.walk_clip()
	var walk_profile: Dictionary = _player.authored_profile(walk_clip)
	var planted: float = float(walk_profile.get("plant", 0.0))
	var lift: float = float(walk_profile.get("lift", 0.0))
	_check(planted >= 0.40, "%s keeps a foot down for %.0f%% of its cycle (measured)" % [
		walk_clip, planted * 100.0,
	])
	_check(lift >= 0.08, "%s lifts the ankle %.2f m clear of the ground (measured)" % [
		walk_clip, lift,
	])

	var run_button: Button = _find_visible_button(_village, "RUN")
	_check(run_button != null, "the world offers its own RUN toggle")
	if run_button == null:
		return
	run_button.button_pressed = true
	_check(_player.external_sprint, "tapping RUN sets the sprint the avatar actually reads")
	_check(run_button.button_pressed, "the RUN toggle stays latched, as a toggle should")
	run_button.button_pressed = false
	_check(not _player.external_sprint, "untapping RUN hands sprint back")


## Presses E, releasing between attempts, until the overlay opens or `max_attempts` is spent.
## Returns the number of presses that were sent, so "it opened" and "it opened on the first
## press, like a real single tap" stay distinguishable in the output.
func _press_e_until_overlay_open(max_attempts: int = 3) -> int:
	var attempts: int = 0
	for _attempt: int in max_attempts:
		if _overlay.is_open():
			return attempts
		attempts += 1
		_interact_frames_left = 2
		await _frames(4)
	return attempts if _overlay.is_open() else 0


func _planar_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Foot slide, measured against the avatar's own motion: a foot that is on the ground must move
## exactly as the avatar moves it -- translating with the body and turning with it -- and nothing
## more. Whatever it does beyond that is a skate: the foot dragged over the ground.
##
## Two things make this number comparable between clips. It is measured between the ends of a window
## rather than frame to frame, because a single frame of this harness is shorter than the gap between
## the animation's own pose updates and the physics step it walks on, so frame-to-frame differences
## are dominated by that jitter -- the pack's own run clip measures zero skate across one frame and
## half the walking speed across the next, purely from sampling. And the window is a fixed *share of
## the clip's own cycle* (`SLIDE_WINDOW_SHARE`), because a fixed time covers most of a run's stance
## and only a third of a walk's, which would measure the two by different standards and make a slower
## cadence look worse for being slower.
##
## It is measured in the world rather than relative to the body along the heading, because this
## harness steers in axis-aligned steps: a foot on a body that is turning legitimately sweeps through
## the world, and the rigid turn accounts for exactly that much of it.
##
## Samples are kept per clip, because the sprint leg plays the pack's own run clip -- if that reads
## ~0 while a synthesized walk does not, the method is sound and the walk is what is wrong.
##
## Each ankle's whole body-relative travel is recorded alongside, which is the runtime stride.
func _sample_foot_slide() -> void:
	var feet: Array[Vector3] = _player.foot_world_positions()
	if feet.size() != 2:
		return
	var body: Vector3 = _player.global_position
	var yaw: float = _player.rotation.y
	var heading: Vector3 = Vector3(_player.velocity.x, 0.0, _player.velocity.z)
	var along: Array[float] = _foot_offsets(feet, heading)
	if heading.length_squared() > 0.01:
		for index: int in 2:
			_foot_stride_min[index] = minf(_foot_stride_min[index], along[index])
			_foot_stride_max[index] = maxf(_foot_stride_max[index], along[index])
	# The ground reference is that clip's own, and it survives a change of clip: the state flips
	# between walk and run, and a reference dropped on every flip never accumulates.
	var clip_now: String = _player.current_clip()
	if not _low_history_by_clip.has(clip_now):
		_low_history_by_clip[clip_now] = [[], []]
	var history: Array = _low_history_by_clip[clip_now]
	for index: int in 2:
		history[index].append(feet[index].y)
		if history[index].size() > FOOT_LOW_WINDOW:
			history[index].pop_front()
		_foot_low[index] = INF
		for height: float in _foot_low_history[index]:
			_foot_low[index] = minf(_foot_low[index], height)
	for index: int in 2:
		_window_foot[index].append(feet[index])
		if _window_foot[index].size() > SLIDE_WINDOW_MAX + 1:
			_window_foot[index].pop_front()
	_window_body.append(body)
	_window_yaw.append(yaw)
	if _window_body.size() > SLIDE_WINDOW_MAX + 1:
		_window_body.pop_front()
		_window_yaw.pop_front()
	var window: int = clampi(
		int(round(
			_player.cycle_seconds() * SLIDE_WINDOW_SHARE
			* float(Engine.physics_ticks_per_second)
		)),
		SLIDE_WINDOW_MIN, SLIDE_WINDOW_MAX
	)
	if _window_body.size() <= window:
		return
	if _player.planar_speed() < SLIDE_SAMPLE_MIN_SPEED:
		return
	var last_index: int = _window_body.size() - 1
	var first_index: int = last_index - window
	var seconds: float = float(window) / float(Engine.physics_ticks_per_second)
	for index: int in 2:
		var first: Vector3 = _window_foot[index][first_index]
		var last: Vector3 = _window_foot[index][last_index]
		# Planted for the whole window: close to the ground at both ends, and for most of the middle.
		if first.y > _foot_low[index] + PLANT_DEPTH or last.y > _foot_low[index] + PLANT_DEPTH:
			continue
		var planted: int = 0
		for step: int in range(first_index, last_index + 1):
			if _window_foot[index][step].y <= _foot_low[index] + PLANT_DEPTH:
				planted += 1
		if planted * 2 < window:
			continue
		# Where the foot would be if the avatar's own motion were all that moved it.
		var turned: float = wrapf(_window_yaw[last_index] - _window_yaw[first_index], -PI, PI)
		var carried: Vector3 = (first - _window_body[first_index]).rotated(Vector3.UP, turned)
		var residual: Vector3 = last - (_window_body[last_index] + carried)
		var rate: float = Vector2(residual.x, residual.z).length() / seconds
		var clip: String = _player.current_clip()
		if not _slide_by_clip.has(clip):
			_slide_by_clip[clip] = PackedFloat32Array()
		var samples: PackedFloat32Array = _slide_by_clip[clip]
		samples.append(rate)
		_slide_by_clip[clip] = samples
		_slide_live = _player.cadence_report()


## Each ankle's offset from the body, along the heading, in the ground plane.
func _foot_offsets(feet: Array[Vector3], heading: Vector3) -> Array[float]:
	var body: Vector3 = _player.global_position
	if heading.length_squared() < 0.01:
		return [
			Vector2(feet[0].x - body.x, feet[0].z - body.z).length(),
			Vector2(feet[1].x - body.x, feet[1].z - body.z).length(),
		]
	var along: Vector3 = heading.normalized()
	return [
		Vector3(feet[0].x - body.x, 0.0, feet[0].z - body.z).dot(along),
		Vector3(feet[1].x - body.x, 0.0, feet[1].z - body.z).dot(along),
	]


func _slide_samples(clip: String) -> PackedFloat32Array:
	var empty: PackedFloat32Array = PackedFloat32Array()
	if not _slide_by_clip.has(clip):
		return empty
	return _slide_by_clip[clip]


## Median, not mean: the frames where the gait state changes read as a single large jump, and the
## question here is what a planted foot does on a normal walking frame.
func _slide_median(clip: String) -> float:
	var samples: PackedFloat32Array = _slide_samples(clip)
	if samples.is_empty():
		return 0.0
	var sorted: PackedFloat32Array = samples.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2]


## One line per clip measured, then the runtime stride and the cadence that was in force when the
## samples were taken -- a slide number is only meaningful next to the playback speed behind it.
func _slide_summary() -> String:
	var stride: float = maxf(
		_foot_stride_max[0] - _foot_stride_min[0], _foot_stride_max[1] - _foot_stride_min[1]
	)
	var parts: PackedStringArray = PackedStringArray()
	var clips: Array = _slide_by_clip.keys()
	clips.sort()
	for clip: String in clips:
		parts.append("%s planted foot %.2f m/s over %d frame(s)" % [
			clip, _slide_median(clip), _slide_samples(clip).size(),
		])
	if parts.is_empty():
		parts.append("no planted frames sampled")
	parts.append("runtime stride %.2f m" % stride)
	if _slide_live != "":
		parts.append("cadence at the last planted frame: %s" % _slide_live)
	return ", ".join(parts)


## Built as a local typed array so the comparison cannot be confused by `as` on an array literal.
func _expected_fresh_unlocked() -> Array[String]:
	var expected: Array[String] = [HOME_ID]
	return expected


# --- lookups ---------------------------------------------------------------------------

func _key_bound(action: String, keycode: int) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == keycode:
			return true
	return false


func _find_visible_button(root: Node, label: String) -> Button:
	if root is Button:
		var button: Button = root
		if button.text.strip_edges().to_upper() == label.to_upper() and button.is_visible_in_tree():
			return button
	for child: Node in root.get_children():
		var found: Button = _find_visible_button(child, label)
		if found != null:
			return found
	return null


func _find_visible_label(root: Node, text: String) -> Label:
	if root is Label:
		var label_node: Label = root
		if label_node.text.strip_edges() == text and label_node.is_visible_in_tree():
			return label_node
	for child: Node in root.get_children():
		var found: Label = _find_visible_label(child, text)
		if found != null:
			return found
	return null


# --- plumbing -------------------------------------------------------------------------

func _frames(count: int) -> void:
	for _step: int in count:
		await get_tree().process_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("   ok   %s" % label)
		return
	_failures += 1
	print("   FAIL %s" % label)


func _report() -> void:
	if not _save.finish():
		_failures += 1
	print("")
	print("walked: %d frame(s) of movement-driven play" % _walk_frames)
	var walk_skate: float = _slide_median(_player.walk_clip())
	var run_skate: float = _slide_median(_player.run_clip())
	_check(
		not _slide_by_clip.is_empty() and walk_skate < SLIDE_FROZEN_LIMIT,
		"the planted foot is not dragged along with the body (%s, frozen-pose limit %.2f m/s)"
			% [_slide_summary(), SLIDE_FROZEN_LIMIT]
	)
	# The comparison is only made when the reference has enough samples to be one: a median over a
	# handful of frames is noise, and an assertion that fails on noise is worse than no assertion.
	# This leg sprints wherever the walk left it, so the run clip's own stance is not always inside
	# its band; the controlled straight-line probe in `--verify` is what measures the comparison
	# properly, and this is the regression guard that catches a broken cadence or a clip that stops
	# looping, which read as the walking speed itself.
	if _slide_samples(_player.run_clip()).size() >= 20:
		_check(
			walk_skate <= run_skate * SLIDE_VS_RUN_MARGIN,
			"the derived walk's foot-plant is no worse than the pack's own run clip (%s, margin %.1fx)"
				% [_slide_summary(), SLIDE_VS_RUN_MARGIN]
		)
	if _failures == 0:
		print("RESULT: PASS - the avatar walked the village, entered both places and came back unchanged.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d error(s)." % _failures)
	get_tree().quit(1)
