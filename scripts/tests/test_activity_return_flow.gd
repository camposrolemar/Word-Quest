extends Node3D
## Regression cover for the 3D prototype's activity round trip.
##
## TEST-ONLY. The prototype opens the shipped 2D activities as overlays on a live 3D village and
## has to hand the screen back afterwards without losing the world. That is four things, and
## every one of them can break silently:
##   1. **Opening** from a world interaction, with `SceneRouter` redirected to the overlay
##      instead of replacing the scene.
##   2. **Closing by hand** (ESC / CLOSE), which must record nothing and leave no trace.
##   3. **Finishing**, which must reach the real rewards screen and record the attempt exactly
##      once -- not twice, and not zero times.
##   4. **Returning** to the *same* village node, with the learner standing exactly where they
##      were and the shipped flow still owning scene transitions.
##
## It also covers the hosted screen that is not the activity itself: REPLAY must host
## `LocationPreview` over the same village, because replacing the scene there would throw the
## world away on the learner's own "play again" tap.
##
## What this test deliberately does not do: walk. The avatar is parked at the interaction anchor,
## because the thing under test is the screen handoff and the doorway walk-through is measured
## by the prototype's own `--verify` pass. Keeping it frame-based also keeps it cheap enough to
## run inside the suite's `--quit-after` budget.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 1800 \
##     scenes/gameplay/prototype/test_return_flow_harness.tscn

const VILLAGE_SCENE: String = "res://scenes/gameplay/prototype/Village3DPrototype.tscn"
const ACTIVITY_SCENE: String = "res://scenes/gameplay/ActivitySession.tscn"
const COMPLETE_SCENE: String = "res://scenes/ui/LevelComplete.tscn"
const PREVIEW_SCENE: String = "res://scenes/ui/LocationPreview.tscn"
const SESSION_PATH: String = "res://data/challenges/session_1_home.json"
const LOCATION_ID: String = "home"
const CHROME_NODE: String = "PrototypeChrome"

## A metre of slack is far more than the "did not move" claim needs, and far less than the
## several metres a scene change, a re-spawn or a resumed fall would produce.
const POSITION_EPSILON: float = 0.05

var _failures: int = 0
## Finishing an activity records the attempt, which autosaves; this run writes to a disposable
## save so the player's own profile is never opened for writing.
var _save: TestSaveGuard = null
# Typed as the prototype itself, not as a bare Node3D: the interaction anchor is read through the
# village's public accessor, and typing it this way is what makes a missing accessor a compile
# error rather than a silently failing string lookup.
var _village: Village3DPrototype = null
var _player: PrototypePlayer3D = null
var _overlay: PrototypeActivityOverlay = null
var _harness_scene_path: String = ""


func _ready() -> void:
	_save = TestSaveGuard.new("test_activity_return_flow")
	# The harness stays the tree's current scene on purpose: `SceneRouter.current_scene_path()`
	# is then a live answer to "did anything replace the world?", and it only stays truthful if
	# this node is still the one the tree considers current.
	#
	# A headless window has no vsync, so the main loop would otherwise spin far more iterations
	# than physics steps and could exhaust the runner's `--quit-after` budget before this test
	# reached its verdict. Pinning the frame rate makes one frame one physics step.
	Engine.max_fps = 60
	await get_tree().process_frame

	GameState.reset_progress()
	await get_tree().process_frame

	print("== the shipped 2D activity, overlaid on the 3D village ==")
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

	_harness_scene_path = scene_file_path
	_check(not _harness_scene_path.is_empty(), "the harness knows its own scene path")
	_check(SceneRouter.current_scene_path() == _harness_scene_path,
		"the harness is the current scene before the round trip")
	_check(not _overlay.is_open(), "the overlay starts closed")
	_check(not SceneRouter.has_return_host(), "the router starts with no return host")
	_check(SceneRouter.current_scene_path() != VILLAGE_SCENE,
		"a scene path this test can tell apart from the world's own file")

	await _test_open_then_close_by_hand()
	await _test_finish_then_return()
	await _test_replay_hosts_the_preview()
	_report()


# --- A: open from the world, then close by hand --------------------------------------

func _test_open_then_close_by_hand() -> void:
	print("")
	print("== A. open from the world, then close by hand ==")
	if not await _park_at_the_marker():
		return

	_check(not SceneRouter.has_return_host(), "no host before the activity opens")
	_check(GameState.active_session_id == "", "no session id before the activity opens")
	_check(GameState.attempts_for(LOCATION_ID) == 0, "no attempt recorded before playing")

	# The world's own control, not a private method call: if the prompt never appears, opening
	# the activity is something the learner cannot actually do.
	var enter: Button = _find_visible_button(_village, "ENTER")
	_check(enter != null, "standing at the marker reveals the world's ENTER button")
	if enter == null:
		return

	var world_instance: int = _village.get_instance_id()
	var before: Vector3 = _player.global_position
	enter.pressed.emit()
	await _frames(3)

	_check(_overlay.is_open(), "pressing ENTER opens the overlay")
	_check(_overlay.hosted_screen() == ACTIVITY_SCENE,
		"it hosts the real ActivitySession scene (got '%s')" % _overlay.hosted_screen())
	_check(GameState.active_session_id == LOCATION_ID,
		"the shipped handoff ran: active_session_id='%s'" % GameState.active_session_id)
	_check(SceneRouter.has_return_host(), "the router is redirected while the activity is open")
	_check(SceneRouter.return_host_name() == _overlay.name, "the overlay is the registered host")
	_check(not SceneRouter.is_changing_scene(), "the router has no scene change in flight")
	_check(_village.get_instance_id() == world_instance, "the village was not replaced")
	_check(_village.is_inside_tree(), "the village is still in the tree")
	_check(SceneRouter.current_scene_path() == _harness_scene_path,
		"no scene change happened (still '%s')" % SceneRouter.current_scene_path())
	_check(not _player.simulate_physics, "the avatar is frozen while the activity owns the screen")
	_check(_player.global_position.distance_to(before) <= POSITION_EPSILON,
		"the learner has not drifted while the activity is open (moved %.4f m)"
			% _player.global_position.distance_to(before))

	var close: Button = _find_visible_button(_overlay, "CLOSE")
	_check(close != null, "the overlay offers its own CLOSE control")
	if close == null:
		return
	close.pressed.emit()
	await _frames(3)

	_check(not _overlay.is_open(), "CLOSE closes the overlay")
	_check(not SceneRouter.has_return_host(), "the router redirect is released")
	_check(GameState.active_session_id == "",
		"aborting mid-activity clears the half-finished session id")
	_check(_player.simulate_physics and _player.control_enabled,
		"the avatar is handed back to the learner")
	_check(_village.get_instance_id() == world_instance, "the same village node is still alive")
	_check(_village.is_inside_tree(), "and still in the tree")
	_check(SceneRouter.current_scene_path() == _harness_scene_path,
		"closing did not change the scene")
	_check(_player.global_position.distance_to(before) <= POSITION_EPSILON,
		"the learner is where they left off (moved %.4f m)"
			% _player.global_position.distance_to(before))
	_check(GameState.attempts_for(LOCATION_ID) == 0, "aborting records no attempt")


# --- B: finish it, then take the rewards screen's own way back ------------------------

func _test_finish_then_return() -> void:
	print("")
	print("== B. play it to the end, then take the rewards screen's own way back ==")
	var world_instance: int = _village.get_instance_id()
	var before: Vector3 = _player.global_position

	if not await _open_from_the_world("the world offers ENTER again after returning"):
		return
	_check(_overlay.is_open() and _overlay.hosted_screen() == ACTIVITY_SCENE,
		"the activity reopens over the same village")

	var answered: int = await _answer_all_correctly()
	await _frames(3)
	_check(answered == 5, "all five Day 1 questions were answerable (got %d)" % answered)

	_check(GameState.attempts_for(LOCATION_ID) == 1,
		"finishing records exactly one attempt (got %d)" % GameState.attempts_for(LOCATION_ID))
	_check(_overlay.is_open(), "the overlay stays open on the rewards screen")
	_check(_overlay.hosted_screen() == COMPLETE_SCENE,
		"the real rewards screen is hosted (got '%s')" % _overlay.hosted_screen())
	_check(SceneRouter.has_return_host(), "the router is still redirected on the rewards screen")
	_check(GameState.active_session_id == LOCATION_ID,
		"LevelComplete keeps the session id, exactly as it does in 2D")
	_check(_village.get_instance_id() == world_instance, "the village survived the completion")
	_check(SceneRouter.current_scene_path() == _harness_scene_path,
		"finishing did not change the scene")

	# Scaffolding must not sit on top of the rewards screen's own action row. That is precisely
	# what the close strip used to do on this screen.
	var chrome: Node = _overlay.get_node_or_null(CHROME_NODE)
	_check(chrome != null, "the prototype close strip exists")
	if chrome != null:
		_check(not (chrome as CanvasItem).visible,
			"the close strip is hidden over the rewards screen")

	var back: Button = _find_visible_button(_overlay, "BACK TO MAP")
	_check(back != null, "the rewards screen offers its own BACK TO MAP")
	if back == null:
		return
	back.pressed.emit()
	await _frames(4)

	_check(not _overlay.is_open(), "BACK TO MAP closes the overlay")
	_check(not SceneRouter.has_return_host(), "the router redirect is released again")
	_check(_village.get_instance_id() == world_instance, "the same village node, never rebuilt")
	_check(_village.is_inside_tree(), "and still in the tree")
	_check(SceneRouter.current_scene_path() == _harness_scene_path,
		"BACK TO MAP did not change the scene")
	_check(_player.global_position.distance_to(before) <= POSITION_EPSILON,
		"the learner is still where they were (moved %.4f m)"
			% _player.global_position.distance_to(before))
	_check(GameState.attempts_for(LOCATION_ID) == 1,
		"returning does not record a second attempt (got %d)" % GameState.attempts_for(LOCATION_ID))
	_check(_player.simulate_physics and _player.control_enabled, "the avatar is driveable again")


# --- C: REPLAY hosts the preview over the same village --------------------------------

func _test_replay_hosts_the_preview() -> void:
	print("")
	print("== C. REPLAY hosts the location preview over the same village ==")
	var world_instance: int = _village.get_instance_id()
	var before: Vector3 = _player.global_position

	if not await _open_from_the_world("the world offers ENTER a third time"):
		return
	_check(_overlay.hosted_screen() == ACTIVITY_SCENE, "the activity opens again")

	# A second run, so the rewards screen and its own PLAY AGAIN are reachable again.
	var answered: int = await _answer_all_correctly()
	await _frames(3)
	_check(answered == 5, "the second play-through answers all five questions")
	_check(_overlay.hosted_screen() == COMPLETE_SCENE, "the rewards screen is reached again")
	_check(GameState.attempts_for(LOCATION_ID) == 2,
		"each finish records exactly one more attempt (got %d)" % GameState.attempts_for(LOCATION_ID))

	var again: Button = _find_visible_button(_overlay, "PLAY AGAIN")
	_check(again != null, "the rewards screen offers PLAY AGAIN")
	if again == null:
		return
	again.pressed.emit()
	await _frames(4)

	_check(_overlay.is_open(), "PLAY AGAIN keeps the overlay open instead of unloading the world")
	_check(_overlay.hosted_screen() == PREVIEW_SCENE,
		"it hosts the location preview (got '%s')" % _overlay.hosted_screen())
	_check(SceneRouter.has_return_host() and SceneRouter.return_host_name() == _overlay.name,
		"the router is still redirected to the overlay")
	_check(_village.get_instance_id() == world_instance, "the village is still the same node")
	_check(SceneRouter.current_scene_path() == _harness_scene_path,
		"hosting a second screen did not change the scene")
	_check(_player.global_position.distance_to(before) <= POSITION_EPSILON,
		"the learner has not moved through the replay (moved %.4f m)"
			% _player.global_position.distance_to(before))

	# The preview owns its own way back; it must close the round trip, not orphan it.
	var back: Button = _find_visible_button(_overlay, "BACK TO MAP")
	_check(back != null, "the preview offers BACK TO MAP")
	if back == null:
		return
	back.pressed.emit()
	await _frames(4)

	_check(not _overlay.is_open(), "the preview's BACK TO MAP closes the overlay")
	_check(not SceneRouter.has_return_host(), "the router is handed back to the shipped flow")
	_check(_village.get_instance_id() == world_instance and _village.is_inside_tree(),
		"the village survived the whole session")
	_check(SceneRouter.current_scene_path() == _harness_scene_path,
		"the shipped flow still owns the scene")
	_check(GameState.attempts_for(LOCATION_ID) == 2,
		"and the two recorded attempts are still exactly two (got %d)"
			% GameState.attempts_for(LOCATION_ID))


# --- helpers --------------------------------------------------------------------------

## The world's own interaction anchor, read through the village's public accessor rather than by
## reaching into a private member, so this test cannot quietly drift away from the prototype's
## geometry and cannot break when the marker table is extended with another location.
func _park_at_the_marker() -> bool:
	var anchor: Vector3 = _village.marker_anchor(LOCATION_ID)
	# An id the village does not know resolves to the origin, which is not a point the learner can
	# be parked at -- so a renamed or missing location fails here rather than passing by accident.
	_check(anchor != Vector3.ZERO, "the village exposes an anchor for '%s'" % LOCATION_ID)
	if anchor == Vector3.ZERO:
		return false
	_player.global_position = anchor + Vector3(0.0, 0.9, 1.4)
	_player.velocity = Vector3.ZERO
	# Settle onto the ground before opening. The claim this test makes is that the learner's
	# position does not change across the round trip, and a position that was still falling is
	# not a position that can hold still -- so wait for a resting one rather than guessing how
	# many frames a fall takes.
	await _settle_physics()
	await _frames(2)
	_check(_player.global_position.distance_to(anchor) <= 3.6,
		"the learner is parked inside the interaction range (%.2f m away)"
			% _player.global_position.distance_to(anchor))
	return true


## Runs physics steps until the avatar is standing still on the ground. Capped, so a geometry
## mistake fails this test rather than hanging it.
func _settle_physics() -> void:
	for _step: int in 240:
		await get_tree().physics_frame
		if _player.is_on_floor() and _player.velocity.length() < 0.01:
			return


func _open_from_the_world(failure_label: String) -> bool:
	var enter: Button = _find_visible_button(_village, "ENTER")
	_check(enter != null, failure_label)
	if enter == null:
		return false
	enter.pressed.emit()
	await _frames(3)
	return true


## Answers the five verified Day 1 items through the real CHECK and NEXT buttons. The answers
## come from the session data rather than a hardcoded list, so editing the content cannot make
## this test lie about which word was tapped.
func _answer_all_correctly() -> int:
	var screen: Control = _hosted_screen()
	if screen == null:
		_check(false, "the overlay is hosting an activity screen to play")
		return 0
	var session: ChallengeSession = ChallengeSession.load_session(SESSION_PATH)
	if not session.is_valid():
		_check(false, "the Day 1 session file validates")
		return 0
	var answered: int = 0
	for item: Dictionary in session.items:
		var answer: String = str(item.get("correct_answer", ""))
		var card: Button = _find_answer_card(screen, answer)
		_check(card != null, "question %d offers its verified answer '%s'" % [answered + 1, answer])
		if card == null:
			return answered
		card.pressed.emit()
		await _frames(1)
		var check: Button = _find_button(screen, "CHECK", true)
		_check(check != null, "question %d shows CHECK" % (answered + 1))
		if check == null:
			return answered
		check.pressed.emit()
		await _frames(1)
		var next: Button = _find_button(screen, "NEXT", true)
		_check(next != null, "question %d shows NEXT after a correct answer" % (answered + 1))
		if next == null:
			return answered
		next.pressed.emit()
		await _frames(1)
		answered += 1
	return answered


## The Control the overlay is currently showing, or null.
func _hosted_screen() -> Control:
	if _overlay == null:
		return null
	var wanted: String = _overlay.hosted_screen()
	if wanted.is_empty():
		return null
	for child: Node in _overlay.get_children():
		var screen: Control = child as Control
		if screen != null and screen.visible and screen.scene_file_path == wanted:
			return screen
	return null


## Scoped to the answer row: the footer controls are legitimately large buttons too, so matching
## by size or by "any large word" sweeps HINT and CHECK into the results.
func _find_answer_card(root: Node, answer: String) -> Button:
	for row: Node in _find_containers(root, "AnswerRow"):
		for child: Node in row.get_children():
			var card: Button = child as Button
			if card != null and card.text.strip_edges() == answer:
				return card
	return null


func _find_visible_button(root: Node, label: String) -> Button:
	return _find_button(root, label, true)


func _find_button(root: Node, label: String, must_be_visible: bool) -> Button:
	if root is Button:
		var button: Button = root
		if button.text.strip_edges().to_upper() == label.to_upper():
			if not must_be_visible or button.is_visible_in_tree():
				return button
	for child: Node in root.get_children():
		var found: Button = _find_button(child, label, must_be_visible)
		if found != null:
			return found
	return null


func _find_containers(root: Node, node_name: String) -> Array[Node]:
	var found: Array[Node] = []
	if root.name == node_name:
		found.append(root)
	for child: Node in root.get_children():
		found.append_array(_find_containers(child, node_name))
	return found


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
	if _failures == 0:
		print("RESULT: PASS - the activity round trip keeps the world, the score and the learner.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d error(s)." % _failures)
	get_tree().quit(1)
