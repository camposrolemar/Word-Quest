extends Node
## TEST-ONLY. Performance-lifecycle regressions (duplicate rendering, SubViewport
## updates, animation caching):
##
##   A. Animation library cache: BOY then GIRL on the same rig share ONE synthesized
##      library (one miss, then hits), the hit instance restores the swim clip list,
##      locomotion loops are frozen LINEAR before publish, a different model scale is a
##      separate key, and the cache stays bounded. Counters via
##      Player3D.library_cache_report().
##   B. Vignette pools: parked (hidden) Student/SchoolStory vignettes switch their
##      SubViewport to UPDATE_DISABLED; showing returns to UPDATE_ALWAYS; reparenting
##      while hidden stays disabled.
##   C. PlayerHub: the character-stage viewport disables while the loading or rewards
##      overlay covers the hub and reactivates when it closes.
##   D. ActivityOverlay host visibility: a presentation-backed hosted screen hides the
##      retained live village (one world drawing), the live-mode Road LEARN screen keeps
##      it visible, and _shutdown restores it.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 60000 \
##       res://scenes/ui/test_performance_lifecycle_harness.tscn \
##       -- --test-save-dir=user://__test_saves__/performance_lifecycle/local

const PLAYER_SCRIPT: Script = preload("res://scripts/gameplay/player/player_3d.gd")
const OVERLAY_SCRIPT: Script = preload("res://scripts/gameplay/activity_overlay.gd")
const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"
const PRESENTATION_SCREEN: String = "res://scenes/ui/WordTrailSession.tscn"
const LIVE_SCREEN: String = "res://scenes/ui/SafeRoadWordTrail.tscn"
const SWIM_CLIPS: Array[String] = ["SwimForward", "SwimIdle"]

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_performance_lifecycle")
	print("WORD QUEST - performance lifecycle regression test")
	if not _real_autoloads_present():
		_report()
		return
	var gs: Node = get_tree().root.get_node_or_null("GameState")
	if gs != null:
		gs.call("reset_progress")
		gs.call("set_profile", "TEST_PLAYER_ONLY", "boy")
	await _test_animation_cache()
	await _test_vignette_lifecycle()
	await _test_hub_viewports()
	await _test_overlay_host_visibility()
	_report()


# --- A: animation cache ---------------------------------------------------------

func _make_avatar(gender: String, scale: float) -> Node3D:
	var avatar: Node3D = PLAYER_SCRIPT.new() as Node3D
	VillageWorld.configure_avatar(avatar, gender)
	avatar.set("model_scale", scale)
	avatar.set("analyze_gait", false)
	add_child(avatar)
	return avatar


func _library_of(avatar: Node3D) -> AnimationLibrary:
	var player: AnimationPlayer = avatar.get("_animation_player") as AnimationPlayer
	if player == null:
		return null
	return player.get_animation_library("")


func _test_animation_cache() -> void:
	print("== A: animation library cache ==")
	var before: Dictionary = PLAYER_SCRIPT.call("library_cache_report") as Dictionary
	var boy: Node3D = _make_avatar("boy", 0.45)
	await _frames(2)
	var after_boy: Dictionary = PLAYER_SCRIPT.call("library_cache_report") as Dictionary
	var girl: Node3D = _make_avatar("girl", 0.45)
	await _frames(2)
	var after_girl: Dictionary = PLAYER_SCRIPT.call("library_cache_report") as Dictionary

	var boy_lib: AnimationLibrary = _library_of(boy)
	var girl_lib: AnimationLibrary = _library_of(girl)
	_check(boy_lib != null and girl_lib != null, "both avatars installed an animation library")
	if boy_lib != null and girl_lib != null:
		_check(boy_lib.get_instance_id() == girl_lib.get_instance_id(),
			"BOY and GIRL share one synthesized library instance")
		for clip_name: String in SWIM_CLIPS:
			_check(girl_lib.has_animation(clip_name),
				"cached library carries %s for the GIRL hit instance" % clip_name)
		var walk: Animation = girl_lib.get_animation("Walk")
		_check(walk != null and walk.loop_mode == Animation.LOOP_LINEAR,
			"locomotion loops are frozen LINEAR before publish (shared clips never mutate later)")
	var swim_state: Array = girl.get("_authored_swim_clips") as Array
	for clip_name: String in SWIM_CLIPS:
		_check(swim_state.has(clip_name),
			"hit instance restores swim state (%s) from the cache" % clip_name)
	_check(int(after_girl.get("library_misses", -1)) == int(after_boy.get("library_misses", -2)),
		"GIRL on the cached rig is a hit, not a second synthesis (misses %s -> %s)" % [
			str(after_boy.get("library_misses")), str(after_girl.get("library_misses"))])
	_check(int(after_girl.get("library_hits", 0)) > int(after_boy.get("library_hits", 0)),
		"library hits accumulate across avatars")

	var variant: Node3D = _make_avatar("boy", 0.5)
	await _frames(2)
	var after_variant: Dictionary = PLAYER_SCRIPT.call("library_cache_report") as Dictionary
	_check(int(after_variant.get("library_misses", -1)) == int(after_girl.get("library_misses", -2)) + 1,
		"a different model scale is a separate cache key (one more miss)")
	_check(int(after_variant.get("cached_libraries", 99)) <= 4,
		"library cache stays bounded (size=%s)" % str(after_variant.get("cached_libraries")))
	print("   cache report after A: %s" % str(after_variant))
	print("   cache report delta misses=%d hits=%d" % [
		int(after_variant.get("library_misses", 0)) - int(before.get("library_misses", 0)),
		int(after_variant.get("library_hits", 0)) - int(before.get("library_hits", 0)),
	])

	boy.queue_free()
	girl.queue_free()
	variant.queue_free()
	await _frames(3)


# --- B: vignette pool lifecycle ---------------------------------------------------

func _check_vignette(vignette: Node, label: String) -> void:
	var viewport: SubViewport = vignette.get("_viewport") as SubViewport
	_check(viewport != null, "%s built its SubViewport" % label)
	if viewport == null:
		return
	_check(viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
		"%s renders while visible (at-load contract)" % label)
	vignette.set("visible", false)
	await _frames(2)
	_check(viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED,
		"parked %s stops rendering (UPDATE_DISABLED)" % label)
	_check(not bool(vignette.get("_viewport_active")), "parked %s reports inactive" % label)
	# Reparent while hidden: still disabled afterwards (pool churn).
	vignette.get_parent().remove_child(vignette)
	add_child(vignette)
	await _frames(2)
	_check(viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED,
		"reparented-while-hidden %s stays disabled" % label)
	vignette.set("visible", true)
	await _frames(2)
	_check(viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
		"shown %s renders again (UPDATE_ALWAYS, never a one-shot)" % label)
	_check(bool(vignette.get("_viewport_active")), "shown %s reports active" % label)


func _test_vignette_lifecycle() -> void:
	print("== B: vignette SubViewport lifecycle ==")
	var student: StudentVignette = StudentVignette.new()
	add_child(student)
	student.build(0)
	await _frames(2)
	await _check_vignette(student, "student vignette")
	student.queue_free()
	await _frames(2)

	var story: SchoolStoryVignette = SchoolStoryVignette.new()
	add_child(story)
	story.build(0)
	await _frames(2)
	await _check_vignette(story, "school story vignette")
	story.queue_free()
	await _frames(2)


# --- C: hub viewport overlays -----------------------------------------------------

func _test_hub_viewports() -> void:
	print("== C: PlayerHub viewport overlays ==")
	var hub: Node = (load(HUB_SCENE) as PackedScene).instantiate()
	add_child(hub)
	await _frames(10)
	var stage: SubViewport = hub.get("_character_viewport") as SubViewport
	_check(stage != null, "hub built its character-stage viewport")
	if stage != null:
		_check(stage.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
			"hub stage renders with no overlay up")
		hub.call("_set_loading_visible", true)
		await _frames(2)
		_check(stage.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"hub stage stops while the loading overlay covers it")
		hub.call("_set_loading_visible", false)
		await _frames(2)
		_check(stage.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
			"hub stage renders again when loading closes")
		hub.call("_toggle_rewards")
		await _frames(2)
		_check(stage.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"hub stage stops while the rewards overlay covers it")
		hub.call("_toggle_rewards")
		await _frames(2)
		_check(stage.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
			"hub stage renders again when rewards closes")
	hub.queue_free()
	await _frames(3)


# --- D: overlay host-world visibility ----------------------------------------------

func _find_overlay(root_node: Node) -> Node:
	if root_node.get_script() == OVERLAY_SCRIPT:
		return root_node
	for child: Node in root_node.get_children():
		var found: Node = _find_overlay(child)
		if found != null:
			return found
	return null


func _test_overlay_host_visibility() -> void:
	print("== D: one world draws under the activity overlay ==")
	var village: Node3D = (load(WORLD_SCENE) as PackedScene).instantiate() as Node3D
	_check(village != null, "VillageWorld instantiates")
	if village == null:
		return
	add_child(village)
	await _frames(5)
	var overlay: Node = _find_overlay(village)
	_check(overlay != null, "VillageWorld hosts its ActivityOverlay3D")
	if overlay == null:
		village.queue_free()
		return
	_check(village.visible, "host village visible before any hosted screen")

	var stub: Control = Control.new()
	overlay.set("_screen", stub)
	stub.scene_file_path = PRESENTATION_SCREEN
	overlay.call("_apply_host_world_visibility")
	_check(not village.visible,
		"presentation-backed screen hides the retained host village (one world draws)")

	stub.scene_file_path = LIVE_SCREEN
	overlay.call("_apply_host_world_visibility")
	_check(village.visible, "live-mode Road LEARN screen keeps the host village visible")

	stub.scene_file_path = PRESENTATION_SCREEN
	overlay.call("_apply_host_world_visibility")
	_check(not village.visible, "host village hides again for the presentation screen")

	overlay.call("_shutdown")
	_check(village.visible, "_shutdown restores the host village")
	village.queue_free()
	await _frames(3)


# --- harness plumbing ---------------------------------------------------------------

func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _real_autoloads_present() -> bool:
	var all_present: bool = get_tree().root.get_node_or_null("SceneRouter") != null \
		and get_tree().root.get_node_or_null("GameState") != null \
		and get_tree().root.get_node_or_null("SaveSystem") != null \
		and get_tree().root.get_node_or_null("AudioManager") != null
	if not all_present:
		_fail("autoloads missing")
	return all_present


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
	else:
		_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)


func _report() -> void:
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("RESULT: PASS - performance lifecycle (animation cache, vignette/hub SubViewport updates, one-world overlay) verified.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d assertion(s) failed. Performance lifecycle is NOT verified." % _failures)
	get_tree().quit(1)
