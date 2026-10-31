extends Node
## TEMPORARY verification harness for the Adventure Hub's 3D upgrade.
##
## Runs with a real renderer (not headless), loads the production PlayerHub exactly as a
## player would, and asserts:
##   * the live VillageWorld backdrop arrives, in hub_mode, with no avatar node built,
##   * exactly one Player3D exists in the whole hub tree (the showcase figure), configured
##     from the saved character,
##   * the showcase viewport really renders the figure (non-uniform pixels), and
##   * the cost: hub UI build time, backdrop build time, steady draw calls.
## Deleted after use; nothing here is part of the game.

const HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"

var _failures: int = 0
var _hub: Control = null


func _ready() -> void:
	# A disposable profile so the hub has a character to show and nothing is written to the
	# developer's real save.
	var guard: TestSaveGuard = TestSaveGuard.new("tmp_hub_probe")
	GameState.reset_progress()
	GameState.set_profile("Ana", "ana")
	await get_tree().process_frame

	var ui_start_us: int = Time.get_ticks_usec()
	var packed: PackedScene = ResourceLoader.load(HUB_SCENE) as PackedScene
	_hub = packed.instantiate() as Control
	get_tree().root.add_child(_hub)
	for frame: int in 3:
		await get_tree().process_frame
	var ui_ms: float = float(Time.get_ticks_usec() - ui_start_us) / 1000.0

	# Wait for the deferred backdrop build (0.05 s timer + the world's own _ready).
	var backdrop_start_us: int = Time.get_ticks_usec()
	var deadline: int = Time.get_ticks_usec() + int(30.0 * 1000000.0)
	while _hub.get("_world_backdrop") == null and Time.get_ticks_usec() < deadline:
		await get_tree().process_frame
	var world: Node = _hub.get("_world_backdrop") as Node
	var backdrop_ms: float = float(Time.get_ticks_usec() - backdrop_start_us) / 1000.0
	_check(world != null, "the live village backdrop was built (world=%s)" % str(world))
	if world != null:
		_check(world.get("hub_mode") == true, "the backdrop world is in hub_mode")
		_check(world.get_node_or_null("Player") == null,
			"the backdrop world carries no avatar node (no model built twice)")
		_check(world.get_node_or_null("CameraRig/Camera3D") != null,
			"the shared camera rig is present behind the menu")

	var players: Array = []
	_collect_players(_hub, players)
	_check(players.size() == 1, "exactly one Player3D in the hub (got %d)" % players.size())
	if players.size() == 1:
		var avatar: Player3D = players[0] as Player3D
		_check(avatar.control_enabled == false and avatar.simulate_physics == false,
			"the showcase figure is display-only (no steering, no gravity)")
		_check(avatar.find_child("PrototypeAnimPlayer", true, false) != null,
			"the showcase figure installed its animation player (idle clip)")

	# Let the art-to-3D fade finish, then sample the steady state.
	for frame: int in 40:
		await get_tree().process_frame
	var viewport: SubViewport = _hub.get_node_or_null("CharacterStage") as SubViewport
	_check(viewport != null, "the showcase viewport exists")
	if viewport != null:
		_check(viewport.size.x > 64 and viewport.size.y > 64,
			"the showcase viewport is sized to its panel (%dx%d)" % [viewport.size.x, viewport.size.y])
		var image: Image = viewport.get_texture().get_image()
		_check(image != null and not image.is_empty(), "the showcase viewport rendered pixels")
		if image != null and not image.is_empty():
			var opaque: int = 0
			for y: int in range(0, image.get_height(), 8):
				for x: int in range(0, image.get_width(), 8):
					if image.get_pixel(x, y).a > 0.05:
						opaque += 1
			_check(opaque > 20, "the showcase figure is actually drawn (%d sampled opaque px)" % opaque)

	var art: TextureRect = _hub.get("_backdrop_art") as TextureRect
	_check(art != null and (not art.visible or art.modulate.a < 0.05),
		"the illustrated backdrop is gone once the 3D village is up")

	var draw_calls: float = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS)
	var objects: float = Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	print("HUB_PROBE ui_build_ms=%.1f  backdrop_build_ms=%.1f  world_ready_ms=%.1f  "
		% [ui_ms, backdrop_ms, VillageWorld.last_ready_ms]
		+ "draw_calls=%.0f  render_objects=%.0f" % [draw_calls, objects])

	# The hub must still be a working menu: the primary action is present and enabled.
	var map_button: Button = _hub.get_node_or_null("Margin/VBox/HBox/Left/QuestBoard/MapButton") \
		as Button
	if map_button == null:
		map_button = _find_button(_hub, "MapButton")
	_check(map_button != null and not map_button.disabled,
		"Adventure Map is still a live, enabled button over the 3D background")

	print("")
	if _failures == 0:
		print("HUB_PROBE RESULT: PASS")
		get_tree().quit(0)
		return
	print("HUB_PROBE RESULT: FAIL - %d problem(s)" % _failures)
	get_tree().quit(1)


func _collect_players(node: Node, out: Array) -> void:
	for child: Node in node.get_children():
		if child is Player3D:
			out.append(child)
		_collect_players(child, out)


func _find_button(node: Node, wanted: String) -> Button:
	for child: Node in node.get_children():
		if child is Button and child.name == wanted:
			return child as Button
		var nested: Button = _find_button(child, wanted)
		if nested != null:
			return nested
	return null


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_failures += 1
	print("   FAIL %s" % message)