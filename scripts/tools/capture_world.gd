extends SceneTree
## Captures production screenshots of VillageWorld.tscn.
##
##   Godot.exe --path <project> --script res://scripts/tools/capture_world.gd
##
## Deliberately a separate tool rather than a `--capture` branch inside VillageWorld: the shipped
## scene keeps no capture code, no dead cmdline flags and no test-only node paths. (The missing
## handler is why `VillageWorld.tscn -- --capture` used to launch the game loop and hang forever.)
##
## Every frame here is the view a learner actually gets on arrival: the avatar is stood on the
## location's own marker anchor, read back through the public `VillageWorld.marker_anchor()`, and
## the real follow rig is snapped onto it. No invented camera poses, so a shot that looks wrong
## means the world is wrong rather than the capture.
##
## MUST run windowed. Under `--headless` the dummy display driver returns an empty viewport
## texture, so every PNG would be blank -- the one failure mode that looks exactly like success.
## Each image is therefore checked for non-uniform pixels before it is accepted, and the tool
## exits non-zero if it wrote nothing.
##
## Frame stepping is done by awaiting this tree's own `process_frame` signal. Neither
## `MainLoop._process` nor a temporary driver Node works here: `_process` is not dispatched to a
## script that extends SceneTree, and a node added during `_initialize` has no tree yet, so
## `get_tree()` on it returns null.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"

## Where the twenty shots are written: outside `res://`, so Godot never imports them (see
## `review_paths.gd`). It was `res://docs/world_screens` until review images stopped living inside the
## project; the paths already shot there are preserved in the review tree.
var _out_dir: String = ReviewPaths.world_screens()

## Journey order, matching `data/locations/locations.json`.
const LOCATION_ORDER: Array[String] = [
	"home",
	"road",
	"church",
	"sari_sari_store",
	"farm",
	"gymnasium",
	"libuacan_cold_spring",
	"school",
]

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
## nothing is kept against it: the tool stays at the value the accepted sets were shot at, the last run
## here is clean, and a run that comes back carrying the blend has to be re-shot. `capture_farm.gd`,
## older than any of this (removed 2026-10-21), showed it too.
const SHOT_SETTLE_FRAMES: int = 6

## The world's own 2D HUD layer, built at runtime by `VillageWorld._setup_hud()`.
const HUD_NODE: String = "HUD"

## The tiled-HUD artifact `06_gymnasium.png` carried in the first production set, and what is done
## about it.
##
## A read taken while the window's buffer holds no world yet comes back with the HUD alone, drawn many
## times over a blank frame at every scale the canvas passed through. The world is *built across the
## first frames of a run*, so those are the frames the first shot used to be taken in; the same read
## taken after the world has been on screen is clean. The earlier theory -- that it was the first read
## being early, or the settle length -- was wrong, and measuring it is what showed that.
##
## So the HUD is hidden while the world is still arriving and the wait ends on evidence rather than on a
## frame count: with the HUD out of the frame a worldless frame is one flat colour and a frame with the
## world in it is not, which is the measure this tool already uses to reject a blank shot. Once a world
## frame has been seen the HUD is shown again, over frames that belong to the world, and the shots are
## taken `SETTLE_FRAMES` later. `capture_location.gd` carries the same code.
const WORLD_READY_SPREAD: int = 24
const WORLD_READY_MAX_FRAMES: int = 900

## Deliberately typed as `Node3D` with a dynamic `call("marker_anchor", ...)` rather than typed as
## `VillageWorld`. A static reference to that class makes this tool depend on `village_world.gd` at
## *compile* time, and in `--script` mode the autoloads that file names as globals (`GameState`) are
## not registered yet, so the tool fails to compile: "Identifier not found: GameState". The earlier
## version instead typed this as `Node3D` and called `marker_anchor()` directly on it, which does not
## resolve either -- it raised "Nonexistent function 'marker_anchor' in base 'Node3D'" on every
## per-location shot and quietly wrote only the four detail views. Both traps produce a plausible
## green-looking run, which is why the shot count is now checked against an expected total.
var _world: Node3D = null
var _written: int = 0
var _blank: int = 0

## The capture tool only reads the profile, but it drives the production world and the world
## can reach `GameState` on an interaction. Keeping the run on a disposable save costs one
## file and makes "captures never touch the player's profile" a property of the tool rather
## than an argument about which code paths happen to run. The guard is created before the
## world, so even a failure while it builds cannot write the real save.
var _save: TestSaveGuard = null


## Every exit goes through here so the guard is finished (and the inherited save re-measured)
## even when the run bails out before capturing anything.
func _finish(code: int) -> void:
	if _save != null and not _save.finish():
		quit(1)
		return
	quit(code)


func _initialize() -> void:
	_save = TestSaveGuard.new("capture_world")
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	if packed == null:
		push_error("capture_world: cannot load '%s'." % WORLD_SCENE)
		_finish(1)
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_world = packed.instantiate() as Node3D
	root.add_child(_world)
	print("capture_world: driving %s into %s" % [WORLD_SCENE, _out_dir])
	# Started, not awaited: a coroutine resumed from this frame on's `process_frame`.
	_run()


func _run() -> void:
	await _wait_for_world()
	if _world == null:
		push_error("capture_world: world node went away before capture.")
		_finish(1)
		return
	for settle: int in SETTLE_FRAMES:
		await process_frame
	await _warm_up_read()
	for location_id: String in LOCATION_ORDER:
		await _capture_location(location_id)
	await _capture_overview()
	for location_id: String in LOCATION_ORDER:
		await _capture_approach(location_id)
	await _capture_church_facade()
	await _capture_cottage_gable()
	print("capture_world: %d written, %d blank/invalid." % [_written, _blank])
	# Every shot is named and every name is expected, so a run that silently skipped one would
	# otherwise still print a green summary. An arrival and an approach shot for each of the eight
	# stops, one overview, and the three detail views.
	var expected: int = LOCATION_ORDER.size() * 2 + 4
	if _written != expected:
		push_error("capture_world: wrote %d of %d expected shots." % [_written, expected])
	_finish(0 if _blank == 0 and _written == expected else 1)


func _capture_location(location_id: String) -> void:
	var player: Node3D = _world.get_node_or_null("Player") as Node3D
	var rig: Node3D = _world.get_node_or_null("CameraRig") as Node3D
	var anchor: Vector3 = _world.call("marker_anchor", location_id)
	if anchor == Vector3.ZERO:
		push_error("capture_world: '%s' has no marker anchor; skipped." % location_id)
		_blank += 1
		return
	if player == null:
		push_error("capture_world: no Player node; '%s' skipped." % location_id)
		return
	if rig == null:
		push_error("capture_world: no CameraRig node; '%s' skipped." % location_id)
		return
	player.global_position = anchor
	# The shot has to use the location's own framing, or it would show the default stance and
	# disagree with what the learner sees. The world owns the table; this only asks it to apply
	# the entry for this marker.
	_world.call("apply_camera_framing", location_id)
	# Snap rather than let the rig lerp, so the shot is not taken mid-interpolation, then freeze it
	# so the rig's own _process cannot drag it off the pose again before the frame is drawn.
	rig.call("snap_to_target")
	rig.set("follow_paused", true)
	await _settle_and_write("%02d_%s" % [_written + 1, location_id])


## How far back up the street the learner stands for an approach shot. Long enough that a whole
## building plus its signpost fits in frame, short enough that the destination is still clearly
## *ahead* rather than half a field away.
const APPROACH_DISTANCE: float = 16.0


## The shot the layout pass is judged on: the learner on the road, still up-street of the next
## destination, with the real rig snapped behind them. The arrival shots above put the avatar *on*
## the marker, which shows the building but says nothing about whether it was visible on the way in
## -- which is exactly what the rebuild is about, because the old layout put five of the eight
## destinations behind the learner and past the end of the road.
func _capture_approach(location_id: String) -> void:
	var player: Node3D = _world.get_node_or_null("Player") as Node3D
	var rig: Node3D = _world.get_node_or_null("CameraRig") as Node3D
	var anchor: Vector3 = _world.call("marker_anchor", location_id)
	if anchor == Vector3.ZERO:
		push_error("capture_world: '%s' has no marker anchor; approach skipped." % location_id)
		_blank += 1
		return
	if player == null or rig == null:
		push_error("capture_world: no Player/CameraRig; '%s' approach skipped." % location_id)
		return
	# On the road centreline, up-street of the marker, clamped so the stance never leaves the
	# street at either end of the journey.
	var street: Vector2 = _street_span()
	var start_z: float = clampf(
		anchor.z + APPROACH_DISTANCE,
		street.x + 2.0,
		street.y - 2.0
	)
	player.global_position = Vector3(0.0, 0.0, start_z)
	# The approach stance is outside every interaction ring, so it uses the journey default.
	_world.call("apply_camera_framing", "")
	rig.call("snap_to_target")
	rig.set("follow_paused", true)
	await _settle_and_write("%02d_approach_%s" % [_written + 1, location_id])


func _capture_overview() -> void:
	var rig: Node3D = _world.get_node_or_null("CameraRig") as Node3D
	if rig == null:
		push_error("capture_world: no CameraRig node; overview skipped.")
		return
	var player: Node3D = _world.get_node_or_null("Player") as Node3D
	if player != null:
		player.global_position = Vector3(0.0, 0.0, _street_span().y - 2.0)
	rig.set("follow_paused", true)
	# High and south-east of the whole street, which now runs 216 m down -z with the eight stops
	# alternating either side of it. The pose is chosen so the entire journey is inside one frame:
	# at 225 m the vertical field covers about 250 m and the horizontal about 470 m.
	rig.global_position = Vector3(95.0, 105.0, 95.0)
	rig.look_at(Vector3(0.0, 0.0, -80.0), Vector3.UP)
	await _settle_and_write("%02d_village_overview" % (_written + 1))


## A supplementary facade view of the Church, not a learner-arrival pose.
##
## The per-location shots are the ones that decide whether the world is right, because they are the
## view a learner actually gets. But the Church is 9.5 m across and its arrival anchor stands under
## the eave, so the roof fills most of that frame and the roof-to-wall junction and gable alignment
## cannot be judged from it at all. This shot moves the same rig back and up and freezes it purely
## so those two things are visible. It is deliberately after the arrival and approach sets so those
## keep the low numbers.
func _capture_church_facade() -> void:
	var rig: Node3D = _world.get_node_or_null("CameraRig") as Node3D
	if rig == null:
		push_error("capture_world: no CameraRig node; church facade skipped.")
		return
	var player: Node3D = _world.get_node_or_null("Player") as Node3D
	if player != null:
		player.global_position = Vector3(-6.0, 0.0, -22.0)
	rig.set("follow_paused", true)
	# South-east of the church looking north-west at its entrance gable, far enough out to hold the
	# whole roof, the eave and the wall head in one frame.
	rig.global_position = Vector3(-4.0, 7.0, -19.0)
	rig.look_at(Vector3(-11.0, 3.9, -36.5), Vector3.UP)
	await _settle_and_write("%02d_church_facade" % (_written + 1))
	await _capture_church_roof()


## A raised three-quarter view of the Church roof, for the one thing the facade shot cannot show:
## whether the roof covers the whole 8 m x 8 m footprint, with the same eave on every side. The
## arrival shot is under the eave and the facade shot is at wall height, so both see one edge.
func _capture_church_roof() -> void:
	var rig: Node3D = _world.get_node_or_null("CameraRig") as Node3D
	if rig == null:
		push_error("capture_world: no CameraRig node; church roof view skipped.")
		return
	rig.set("follow_paused", true)
	rig.global_position = Vector3(5.0, 16.0, -18.0)
	rig.look_at(Vector3(-11.0, 3.0, -36.0), Vector3.UP)
	await _settle_and_write("%02d_church_roof" % (_written + 1))


## A straight-on view of the cottage's south gable, for the one thing no learner-arrival shot can
## show: where the shared `BuildingKit.gable_trim` actually puts its barge boards. Measured, the
## boards sit `base_y` metres above the gable they belong to -- the helper adds the gable's base
## height to a `base_position` that is already at the base -- so on every building that uses it the
## boards hang in the air above the roof while the tie beam stays at the wall head. The Cottage is
## the smallest of the five affected buildings and therefore the easiest to read.
func _capture_cottage_gable() -> void:
	var rig: Node3D = _world.get_node_or_null("CameraRig") as Node3D
	if rig == null:
		push_error("capture_world: no CameraRig node; cottage gable skipped.")
		return
	var player: Node3D = _world.get_node_or_null("Player") as Node3D
	if player != null:
		player.global_position = Vector3(11.0, 0.0, 14.0)
	rig.set("follow_paused", true)
	# The cottage is centred at x = 9 with its south gable on z = 6, so this looks north from far
	# enough south to hold the wall head, the whole gable and anything floating above the roof.
	rig.global_position = Vector3(10.5, 7.5, 16.0)
	rig.look_at(Vector3(9.0, 4.6, 6.0), Vector3.UP)
	await _settle_and_write("%02d_cottage_gable" % (_written + 1))


## The street's own z span as built, read from the `Road` mesh rather than from a duplicated copy of
## the world's layout constants. A copy would go stale the moment the layout moved, which is the
## exact failure mode this pass exists to remove. Returns `(north, south)`, i.e. `(low z, high z)`.
##
## The fallback is reached only if the `Road` node is missing, which the arrival shots report
## separately: it is the span the layout used when this tool was written, and it is a plausible span
## rather than zero so a missing node cannot silently collapse every approach stance onto z = 0.
const STREET_SPAN_FALLBACK: Vector2 = Vector2(-190.0, 26.0)


func _street_span() -> Vector2:
	var road: MeshInstance3D = _world.get_node_or_null("Road") as MeshInstance3D
	if road == null or road.mesh == null:
		push_warning("capture_world: no Road mesh; using the recorded street span.")
		return STREET_SPAN_FALLBACK
	var box: AABB = road.global_transform * road.get_aabb()
	return Vector2(box.position.z, box.end.z)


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
func _wait_for_world() -> void:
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
			print("capture_world: world on screen after %d frames." % frames)
			return
	push_warning("capture_world: no world frame after %d frames; shooting anyway." % WORLD_READY_MAX_FRAMES)
	_set_hud_visible(true)


func _settle_and_write(shot_name: String) -> void:
	for settle: int in SHOT_SETTLE_FRAMES:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image == null:
		push_error("capture_world: no viewport image for '%s' (was this run --headless?)." % shot_name)
		_blank += 1
		return
	var path: String = "%s/%s.png" % [_out_dir, shot_name]
	if image.save_png(path) != OK:
		push_error("capture_world: could not write '%s'." % path)
		_blank += 1
		return
	# A blank or single-colour buffer still writes a perfectly valid PNG, so success is decided by
	# the pixels, not by the file existing.
	var spread: int = _pixel_spread(image)
	if spread < 8:
		push_error("capture_world: '%s' looks blank (channel spread %d)." % [shot_name, spread])
		_blank += 1
		return
	print("capture_world: wrote %s  (%dx%d, channel spread %d)" % [
		path, image.get_width(), image.get_height(), spread,
	])
	_written += 1


## Difference between the darkest and brightest channel value sampled across the frame. A blank
## or cleared buffer has a spread near zero however large the PNG is.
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
