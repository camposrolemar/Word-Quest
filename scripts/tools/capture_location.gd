extends SceneTree
## Captures a same-pose before/after screenshot pair for one location of VillageWorld.tscn.
##
##   Godot.exe --path <project> --script res://scripts/tools/capture_location.gd -- <location_id> <out_dir>
##
## Written for the entrance-correction passes: a before/after pair has to be shot from *identical*
## poses or the comparison proves nothing, and `capture_world.gd` writes into one fixed directory, so
## running it before and after an edit would overwrite the "before" images it had just written. The
## location and the output directory are therefore both arguments, so the same poses can be shot into
## e.g. `gym_before` and `gym_after` and diffed.
##
## `capture_farm.gd` was the Farm's own copy of this harness, written before this one existed. It
## was retired in the 2026-10-21 cleanup together with its capture archive; it had been a special
## case of this tool, and nothing here ever read or changed it.
##
## Poses are the learner's own wherever possible: the arrival shot stands the avatar on the
## location's marker anchor and snaps the real follow rig, exactly as `capture_world.gd` does, so a
## shot that looks wrong means the world is wrong rather than the capture. The approach shot puts the
## avatar on the road up-street of the marker. Any extra *detail* views a location declares are free
## camera poses, and exist for the one thing a learner-arrival pose cannot show -- a facade square-on.
##
## MUST run windowed: under `--headless` the dummy display driver returns an empty viewport texture
## and every PNG would be blank. Each image is checked for non-uniform pixels and the tool exits
## non-zero if any shot is blank.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"

## Where the pair lives: outside `res://`, so Godot never imports review images (see
## `review_paths.gd`). The second argument names a subdirectory of this, so `-- gymnasium
## gym_before` writes to `<project>-review/world_screens/gym_before`.
var _out_base: String = ReviewPaths.world_screens()

## Frames to let the world settle after it is on screen, before the first shot: the sky/tonemap
## materials to compile.
const SETTLE_FRAMES: int = 40

## Frames to settle after moving the avatar before reading the buffer back.
##
## The intermittent blend, measured, and what was tried against it.
##
## Some runs come back with roughly half of an earlier pose's frame blended into part of a shot: the
## previous road over the current grass, the previous marker board beside the current one, a straight
## vertical seam where the two contents meet, all of it at a rose cast. It is the previous *pose* -- not
## a duplicated node, and the 3D of the current pose is fully present underneath it -- and it is neither
## the settle nor the read. Measured, on this machine: one run at six settle frames carried it over
## `12`..`14` and the next run at the same six frames was clean in all twenty shots, while two runs at
## thirty frames carried it, one of them with a one-frame camera nudge that makes every pixel of the
## read frame differ from the frame before it. Nothing the harness controls was found to govern it, so
## nothing is kept against it: the tool stays at the value the accepted sets were shot at, and a run
## that comes back carrying the blend has to be re-shot. `capture_farm.gd`, older than any of this
## (removed 2026-10-21), showed it too.
const SHOT_SETTLE_FRAMES: int = 6

## The world's own 2D HUD layer, built at runtime by `VillageWorld._setup_hud()`.
const HUD_NODE: String = "HUD"

## The tiled-HUD artifact, measured rather than guessed at, and what is done about it.
##
## A read taken while the window's buffer holds no world yet comes back with the HUD alone, drawn many
## times over a blank frame at every scale the canvas passed through. That is not the HUD being drawn
## twice and not the first read being early: the world is *built across the first frames of a run*, and
## those frames are read before the 3D has ever painted over them. `school_after/01` came out that way
## even with 40 settle frames ahead of it, while the shots taken after the world had been on screen
## (`/02`, `/03`) were clean -- the same is true of every clean shot in the production set.
##
## So the HUD is hidden while the world is still arriving and the wait is ended on evidence instead of
## on a count: with the HUD out of the frame a worldless frame is one flat colour, and a frame with the
## world in it is not, which is the measure this tool already uses to reject a blank shot. Once a world
## frame has been seen the HUD is shown again, over frames that belong to the world, and the shots are
## taken `SETTLE_FRAMES` later -- the state `/02` and `/03` were shot in.
const WORLD_READY_SPREAD: int = 24
const WORLD_READY_MAX_FRAMES: int = 900
const CENTER_SPREAD_MIN: int = 32

## How far up the street the learner stands for the approach shot, matching `capture_world.gd` so
## the two tools frame a location the same way.
const APPROACH_DISTANCE: float = 16.0

## Free camera poses for the shots a learner-arrival pose cannot provide, keyed by location id. Each
## entry is `{name, eye, look, player}`: the camera's position, the point it looks at, and where to
## park the avatar so it is not stood in the frame with its back to camera. Every viewer is set with
## the rig's own `follow_paused`, so the pose cannot drift before the frame is drawn.
const DETAIL_VIEWS: Dictionary = {
	"gymnasium": [
		{
			"name": "doors",
			# South-east of the double doors, high enough that the entrance signboard -- which is
			# wider than one doorway and hangs above head height -- cannot sit across them, and
			# east of the marker post so the post is out of the sight line too.
			"eye": Vector3(16.0, 3.5, -84.0),
			"look": Vector3(13.0, 2.4, -92.0),
			"player": Vector3(24.0, 0.0, -86.0),
		},
	],
	"school": [
		{
			"name": "doors",
			# The School's south front, from the south-east and 4.6 m up. Higher than the
			# Gymnasium's pose because this building's sight lines are cluttered: a swing frame
			# stands in the playground 5 m in front of the doors, its top at 3.54 m, and the School's
			# own signboard hangs across the middle of the same approach, so the only line that
			# reaches the doors with neither of them in it passes above both.
			"eye": Vector3(15.0, 4.6, -129.0),
			"look": Vector3(11.0, 1.6, -136.0),
			"player": Vector3(20.0, 0.0, -126.0),
		},
	],
	"libuacan_cold_spring": [
		{
			"name": "overview",
			# High-angle overview showing the whole sloping landform: the raised forest ring
			# around the lower spring basin, the outflow stream and the access side.
			"eye": Vector3(4.0, 17.0, -140.0),
			"look": Vector3(-13.0, 0.0, -118.0),
			"player": Vector3(2.0, 0.0, -140.0),
		},
		{
			"name": "approach",
			# Player-level approach from elevated ground south-east of the spring, looking down
			# the slope to the basin.
			"eye": Vector3(-23.0, 4.2, -108.0),
			"look": Vector3(-12.0, -0.3, -117.5),
			"player": Vector3(1.5, 0.0, -101.0),
		},
		{
			"name": "bank",
			# Side view from the high west forest bank, showing the descending bank and the
			# basin sitting below the surrounding ground.
			"eye": Vector3(-33.0, 9.2, -112.5),
			"look": Vector3(-12.0, -0.6, -118.8),
			"player": Vector3(2.0, 0.0, -100.0),
		},
		{
			"name": "cave",
			# Close-up of the submerged rock overhang and dark spring source opening.
			"eye": Vector3(-10.3, 1.35, -117.2),
			"look": Vector3(-14.5, -0.45, -121.3),
			"player": Vector3(2.0, 0.0, -100.0),
		},
		{
			"name": "water",
			# Water-level view across the shallow turquoise shelf into the dark source water.
			"eye": Vector3(-7.2, 1.0, -114.8),
			"look": Vector3(-14.2, -0.45, -120.8),
			"player": Vector3(2.0, 0.0, -100.0),
		},
		{
			"name": "bridge",
			# The connected outflow stream and wooden pedestrian bridge below the banks.
			"eye": Vector3(-11.8, 5.8, -108.2),
			"look": Vector3(-21.5, 0.5, -116.5),
			"player": Vector3(2.0, 0.0, -100.0),
		},
	],
	"farm": [
		{
			# Vegetable garden from its south-east corner: the bed rows run away to
			# the trellis on the path side, with the squash patch in the foreground.
			"name": "garden",
			"eye": Vector3(-16.5, 3.0, -63.0),
			"look": Vector3(-29.0, 0.5, -66.5),
			"player": Vector3(2.0, 0.0, -60.0),
		},
		{
			# Fruit orchard from the road side: mango, papaya and calamansi around
			# the barn, shot from the east so the barn does not hide the trees.
			"name": "orchard",
			"eye": Vector3(-3.5, 4.2, -70.0),
			"look": Vector3(-12.0, 1.0, -84.0),
			"player": Vector3(2.0, 0.0, -84.0),
		},
		{
			# Traditional block: coconut row, nipa shelter, corn and pineapple,
			# from the east-west path looking north-west across all of it.
			"name": "traditional",
			"eye": Vector3(-17.5, 3.6, -72.5),
			"look": Vector3(-24.5, 1.0, -85.5),
			"player": Vector3(2.0, 0.0, -66.0),
		},
		{
			"name": "eggplant_tomato",
			"eye": Vector3(-25.5, 1.7, -65.6),
			"look": Vector3(-32.0, 0.5, -67.5),
			"player": Vector3(2.0, 0.0, -62.0),
		},
		{
			"name": "okra_pechay",
			"eye": Vector3(-26.0, 1.5, -60.8),
			"look": Vector3(-31.0, 0.5, -59.3),
			"player": Vector3(2.0, 0.0, -58.0),
		},
		{
			"name": "trellis",
			"eye": Vector3(-25.5, 1.8, -67.8),
			"look": Vector3(-31.0, 1.1, -70.2),
			"player": Vector3(2.0, 0.0, -66.0),
		},
		{
			"name": "roots",
			"eye": Vector3(-26.5, 2.5, -74.8),
			"look": Vector3(-34.0, 0.3, -80.5),
			"player": Vector3(2.0, 0.0, -76.0),
		},
		{
			"name": "mango_papaya",
			"eye": Vector3(-5.2, 2.8, -83.5),
			"look": Vector3(-11.0, 1.6, -85.0),
			"player": Vector3(2.0, 0.0, -82.0),
		},
		{
			# Lanzones from the north-south path west of the barn (the barn hides
			# it from the road side); rambutan clusters are heroed in the
			# mango_papaya view above.
			"name": "lanzones",
			"eye": Vector3(-23.0, 2.8, -71.0),
			"look": Vector3(-18.5, 2.2, -77.5),
			"player": Vector3(2.0, 0.0, -74.0),
		},
		{
			"name": "coconut_banana",
			"eye": Vector3(-18.5, 2.6, -74.5),
			"look": Vector3(-24.0, 2.0, -82.0),
			"player": Vector3(2.0, 0.0, -78.0),
		},
		{
			"name": "pineapple_close",
			"eye": Vector3(-24.5, 1.3, -73.8),
			"look": Vector3(-25.5, 0.5, -77.5),
			"player": Vector3(2.0, 0.0, -72.0),
		},
		{
			"name": "cassava_close",
			"eye": Vector3(-29.5, 1.8, -81.0),
			"look": Vector3(-32.5, 1.0, -83.0),
			"player": Vector3(2.0, 0.0, -80.0),
		},
		{
			"name": "gabi_close",
			"eye": Vector3(-31.5, 1.6, -74.2),
			"look": Vector3(-34.8, 0.5, -76.8),
			"player": Vector3(2.0, 0.0, -73.0),
		},
		{
			"name": "papaya_front",
			"eye": Vector3(-7.6, 2.7, -75.4),
			"look": Vector3(-7.6, 2.6, -80.0),
			"player": Vector3(2.0, 0.0, -76.0),
		},
		{
			"name": "papaya_side",
			"eye": Vector3(-3.2, 2.4, -80.0),
			"look": Vector3(-7.6, 2.2, -80.0),
			"player": Vector3(2.0, 0.0, -82.0),
		},
		{
			"name": "papaya_threequarter",
			"eye": Vector3(-4.6, 3.2, -76.2),
			"look": Vector3(-7.6, 2.4, -80.0),
			"player": Vector3(2.0, 0.0, -76.0),
		},
		{
			"name": "squash_close",
			"eye": Vector3(-19.8, 1.7, -61.5),
			"look": Vector3(-22.8, 0.4, -64.8),
			"player": Vector3(2.0, 0.0, -60.0),
		},
		{
			"name": "mango_orchard",
			"eye": Vector3(-4.8, 3.0, -82.5),
			"look": Vector3(-8.6, 2.6, -85.5),
			"player": Vector3(2.0, 0.0, -82.0),
		},
		{
			"name": "calamansi_orchard",
			"eye": Vector3(-9.8, 2.2, -84.8),
			"look": Vector3(-12.4, 1.6, -87.2),
			"player": Vector3(2.0, 0.0, -84.0),
		},
		{
			"name": "rambutan_orchard",
			"eye": Vector3(-6.2, 2.6, -79.8),
			"look": Vector3(-9.3, 2.4, -82.6),
			"player": Vector3(2.0, 0.0, -80.0),
		},
		{
			"name": "lanzones_orchard",
			"eye": Vector3(-15.2, 2.6, -73.8),
			"look": Vector3(-18.1, 2.4, -76.8),
			"player": Vector3(2.0, 0.0, -74.0),
		},
		{
			"name": "jackfruit_orchard",
			"eye": Vector3(-8.2, 2.8, -80.8),
			"look": Vector3(-11.4, 2.4, -84.2),
			"player": Vector3(2.0, 0.0, -81.0),
		},
		{
			"name": "pechay_close",
			"eye": Vector3(-28.0, 1.4, -61.2),
			"look": Vector3(-30.5, 0.5, -59.5),
			"player": Vector3(2.0, 0.0, -58.0),
		},
		{
			"name": "kamote_overhead",
			"eye": Vector3(-34.5, 5.5, -79.0),
			"look": Vector3(-34.5, 0.0, -83.0),
			"player": Vector3(2.0, 0.0, -78.0),
		},
		{
			"name": "pineapple_side",
			"eye": Vector3(-21.5, 1.1, -77.5),
			"look": Vector3(-25.5, 0.5, -77.5),
			"player": Vector3(2.0, 0.0, -74.0),
		},
		{
			"name": "pineapple_overhead",
			"eye": Vector3(-25.5, 4.6, -75.6),
			"look": Vector3(-25.5, 0.0, -78.2),
			"player": Vector3(2.0, 0.0, -74.0),
		},
	],
	"sari_sari_store": [
		{
			"name": "doors",
			# The Store's west front, from the south-west and low, because the thing under review is
			# the threshold course at the foot of the wall rather than the facade above it. Pushed
			# south of the marker's own sight line: the signpost stands at (7, -54) between an eye
			# due west and the door, and the apron fences and the produce counter are south-west of
			# the doorway, so this line passes over the fences and clear of both.
			#
			# The marker's board still reaches the top right of the frame -- the post is clear of the
			# doorway but its 2 m board is not -- and it covers the shop sign above the door. The
			# doorway, frame, leaf and threshold, which is what this pose is for, are all unobstructed;
			# the shop sign is verified by measurement in `verify_store.gd` instead.
			"eye": Vector3(5.6, 1.9, -57.6),
			"look": Vector3(10.9, 0.9, -54.3),
			"player": Vector3(2.0, 0.0, -60.5),
		},
	],
}

## The street's own z span as built, read from the `Road` mesh rather than from a duplicated copy of
## the world's layout constants. Returns `(north, south)`, i.e. `(low z, high z)`.
const STREET_SPAN_FALLBACK: Vector2 = Vector2(-190.0, 26.0)

## Typed `Node3D` with a dynamic `marker_anchor()` call on purpose. A static reference to
## `village_world.gd` makes this tool depend on it at compile time, and in `--script` mode the
## autoloads that file names as globals are not registered, so the tool fails to compile with
## "Identifier not found: GameState". `capture_world.gd` documents the same trap.
var _world: Node3D = null
var _written: int = 0
var _blank: int = 0
var _out_dir: String = ReviewPaths.world_screens()
var _location_id: String = ""

## The capture tool only reads the profile, but it drives the production world and the world
## can reach `GameState` on an interaction. A disposable save makes "captures never touch the
## player's profile" a property of the tool rather than an argument about which code paths
## happen to run. Created before the world, so a build failure cannot write the real save.
var _save: TestSaveGuard = null


## Every exit goes through here so the guard is finished (and the inherited save re-measured)
## even when the run bails out before capturing anything.
func _finish(code: int) -> void:
	if _save != null and not _save.finish():
		quit(1)
		return
	quit(code)


func _initialize() -> void:
	_save = TestSaveGuard.new("capture_location")
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 2 or args[0].is_empty() or args[1].is_empty():
		push_error("capture_location: usage is -- <location_id> <out_dir>.")
		_finish(1)
		return
	_location_id = args[0].strip_edges()
	_out_dir = "%s/%s" % [_out_base, args[1].strip_edges().trim_prefix("res://").trim_suffix("/")]
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	if packed == null:
		push_error("capture_location: cannot load '%s'." % WORLD_SCENE)
		_finish(1)
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_world = packed.instantiate() as Node3D
	root.add_child(_world)
	print("capture_location: capturing '%s' into %s" % [_location_id, _out_dir])
	# Started, not awaited: a coroutine resumed from this frame on's `process_frame`.
	_run()


func _run() -> void:
	if not await _wait_for_world():
		push_error("capture_location: world never became ready; aborting captures.")
		_finish(1)
		return
	if _world == null:
		push_error("capture_location: world node went away before capture.")
		_finish(1)
		return
	for settle: int in SETTLE_FRAMES:
		await process_frame
	await _warm_up_read()
	var anchor: Vector3 = _world.call("marker_anchor", _location_id)
	if anchor == Vector3.ZERO:
		push_error("capture_location: '%s' has no marker anchor." % _location_id)
		_finish(1)
		return
	await _capture_arrival(anchor)
	await _capture_approach(anchor)
	await _capture_detail_views()
	print("capture_location: %d written, %d blank/invalid." % [_written, _blank])
	var expected: int = 2
	for view: Dictionary in _detail_views():
		expected += 1
	if _written != expected:
		push_error("capture_location: wrote %d of %d expected shots." % [_written, expected])
	_finish(0 if _blank == 0 and _written == expected else 1)


## One frame read that is thrown away, before the first shot is taken.
##
## The shots are clean because they are taken over world frames with the HUD drawn once, not because of
## this read: it stays because it costs one frame and keeps the very first drawn frame out of shot 01.
func _warm_up_read() -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image()


## The HUD's own layer, or null while the world has not built it yet.
func _hud_layer() -> CanvasLayer:
	if _world == null:
		return null
	return _world.get_node_or_null(HUD_NODE) as CanvasLayer


## Shows or hides the HUD. Silent when the layer is not there, because the wait below runs on frames in
## which the world has not built its HUD yet.
func _set_hud_visible(shown: bool) -> void:
	var hud: CanvasLayer = _hud_layer()
	if hud != null:
		hud.visible = shown


## Hides the HUD and waits for a frame that actually contains the world, then shows the HUD again.
## See `WORLD_READY_SPREAD` for why the wait is ended on evidence rather than on a frame count.
func _wait_for_world() -> bool:
	# Authoritative readiness first: build steps AND static batching complete.
	# Progress alone is not enough in hub-deferred mode (it reports 1.0 while
	# the deferred batch is still pending), hence the pending check alongside.
	var build_frames: int = 0
	var built: bool = false
	while build_frames < WORLD_READY_MAX_FRAMES:
		_set_hud_visible(false)
		await process_frame
		build_frames += 1
		var progress: float = float(_world.call("get_loading_progress"))
		var batch_pending: bool = bool(_world.call("is_pending_batch_active"))
		if progress >= 1.0 and not batch_pending:
			built = true
			break
	if not built:
		push_error("capture_location: build not finished after %d frames." % WORLD_READY_MAX_FRAMES)
		_set_hud_visible(true)
		return false
	print("capture_location: build ready after %d frames." % build_frames)
	var frames: int = 0
	while frames < WORLD_READY_MAX_FRAMES:
		# Re-hidden every frame: the layer is created by the world's own first frame, so the frame
		# after that is the earliest it can be hidden.
		_set_hud_visible(false)
		await process_frame
		frames += 1
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		if image == null:
			continue
		if _pixel_spread(image) > WORLD_READY_SPREAD:
			_set_hud_visible(true)
			print("capture_location: world on screen after %d frames." % frames)
			return true
	push_error("capture_location: no rendered world frame after %d frames." % WORLD_READY_MAX_FRAMES)
	_set_hud_visible(true)
	return false


func _detail_views() -> Array:
	var declared: Variant = DETAIL_VIEWS.get(_location_id, [])
	return declared if declared is Array else []


## The learner's arrival view: the avatar stood on the location's marker, with the real follow rig
## snapped behind it. This is the shot that decides whether the entrance reads from where the learner
## is told to interact.
func _capture_arrival(anchor: Vector3) -> void:
	var player: Node3D = _world.get_node_or_null("Player") as Node3D
	var rig: Node3D = _world.get_node_or_null("CameraRig") as Node3D
	if player == null or rig == null:
		push_error("capture_location: no Player/CameraRig; arrival skipped.")
		_blank += 1
		return
	player.global_position = anchor
	# The shot has to use the location's own framing, or it would show the default stance and
	# disagree with what the learner sees. The world owns the table; this only asks it to apply
	# the entry for this marker.
	_world.call("apply_camera_framing", _location_id)
	# Snap rather than let the rig lerp, then freeze it so its own _process cannot drag it off the
	# pose again before the frame is drawn.
	rig.call("snap_to_target")
	rig.set("follow_paused", true)
	await _settle_and_write("01_%s_arrival" % _location_id)


## The learner walking in: on the road at the same distance up-street `capture_world.gd` uses, so the
## before/after pair shows the location as it appears on approach. Clamped to the street so the
## stance never leaves the road at either end of the journey.
func _capture_approach(anchor: Vector3) -> void:
	var player: Node3D = _world.get_node_or_null("Player") as Node3D
	var rig: Node3D = _world.get_node_or_null("CameraRig") as Node3D
	if player == null or rig == null:
		push_error("capture_location: no Player/CameraRig; approach skipped.")
		_blank += 1
		return
	var street: Vector2 = _street_span()
	var start_z: float = clampf(
		anchor.z + APPROACH_DISTANCE,
		street.x + 2.0,
		street.y - 2.0
	)
	player.global_position = Vector3(0.0, 0.0, start_z)
	# The approach stance is outside the interaction ring, so it uses the journey default.
	_world.call("apply_camera_framing", "")
	rig.call("snap_to_target")
	rig.set("follow_paused", true)
	await _settle_and_write("02_%s_approach" % _location_id)


func _capture_detail_views() -> void:
	var rig: Node3D = _world.get_node_or_null("CameraRig") as Node3D
	if rig == null:
		push_error("capture_location: no CameraRig; detail views skipped.")
		_blank += _detail_views().size()
		return
	# Detail views are free camera poses, not learner stances: clear any marker framing before
	# the first one so a stale look bias cannot leak into them.
	_world.call("apply_camera_framing", "")
	var player: Node3D = _world.get_node_or_null("Player") as Node3D
	var index: int = 0
	for view: Dictionary in _detail_views():
		index += 1
		if player != null:
			player.global_position = view["player"]
		rig.set("follow_paused", true)
		rig.global_position = view["eye"]
		rig.look_at(view["look"], Vector3.UP)
		await _settle_and_write("0%d_%s_%s" % [index + 2, _location_id, view["name"]])


func _street_span() -> Vector2:
	var road: MeshInstance3D = _world.get_node_or_null("Road") as MeshInstance3D
	if road == null or road.mesh == null:
		push_warning("capture_location: no Road mesh; using the recorded street span.")
		return STREET_SPAN_FALLBACK
	var box: AABB = road.global_transform * road.get_aabb()
	return Vector2(box.position.z, box.end.z)


func _settle_and_write(shot_name: String) -> void:
	for settle: int in SHOT_SETTLE_FRAMES:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image == null:
		push_error("capture_location: no viewport image for '%s' (was this run --headless?)." % shot_name)
		_blank += 1
		return
	var path: String = "%s/%s.png" % [_out_dir, shot_name]
	if image.save_png(path) != OK:
		push_error("capture_location: could not write '%s'." % path)
		_blank += 1
		return
	# A blank or single-colour buffer still writes a perfectly valid PNG, so success is decided by
	# the pixels, not by the file existing.
	var spread: int = _pixel_spread(image)
	if spread < 8:
		push_error("capture_location: '%s' looks blank (channel spread %d)." % [shot_name, spread])
		_blank += 1
		return
	var center_spread: int = _center_spread(image)
	print("capture_location: %s centre spread %d" % [shot_name, center_spread])
	if center_spread < CENTER_SPREAD_MIN:
		push_error("capture_location: '%s' centre looks empty (centre spread %d)." % [shot_name, center_spread])
		_blank += 1
		return
	print("capture_location: wrote %s  (%dx%d, channel spread %d)" % [
		path, image.get_width(), image.get_height(), spread,
	])
	_written += 1


## Difference between the darkest and brightest channel value sampled across the frame. A blank or
## cleared buffer has a spread near zero however large the PNG is.
func _pixel_spread(image: Image) -> int:
	var min_v: int = 255
	var max_v: int = 0
	var step_x: int = maxi(1, image.get_width() / 32)
	var step_y: int = maxi(1, image.get_height() / 18)
	for y: int in range(0, image.get_height(), step_y):
		for x: int in range(0, image.get_width(), step_x):
			var c: Color = image.get_pixel(x, y)
			for channel: float in [c.r, c.g, c.b]:
				var value: int = int(channel * 255.0)
				min_v = mini(min_v, value)
				max_v = maxi(max_v, value)
	return max_v - min_v


## Same sampling as `_pixel_spread`, restricted to the central region
## (x 25%-75%, y 35%-75%) where every declared pose frames its subject.
## Secondary content check only: build readiness above is authoritative.
func _center_spread(image: Image) -> int:
	var min_v: int = 255
	var max_v: int = 0
	var x0: int = image.get_width() / 4
	var x1: int = image.get_width() * 3 / 4
	var y0: int = int(image.get_height() * 0.35)
	var y1: int = int(image.get_height() * 0.75)
	var step_x: int = maxi(1, (x1 - x0) / 16)
	var step_y: int = maxi(1, (y1 - y0) / 12)
	for y: int in range(y0, y1, step_y):
		for x: int in range(x0, x1, step_x):
			var c: Color = image.get_pixel(x, y)
			for channel: float in [c.r, c.g, c.b]:
				var value: int = int(channel * 255.0)
				min_v = mini(min_v, value)
				max_v = maxi(max_v, value)
	return max_v - min_v
