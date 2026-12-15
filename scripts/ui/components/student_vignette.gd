class_name StudentVignette
extends SubViewportContainer
## One answer-card student vignette: a persistent miniature 3D stage showing
## school students posing by the card's OWN printed word. Built once per slot
## at screen entry; per question the host re-parents this container into the
## freshly built choice card and calls apply_word(choice_word) — rigs, meshes,
## viewport and world are never rebuilt. Switching is visibility/position/
## yaw/prop/arm-pose only.
##
## Word scenes (educationally reviewed, Phase 3): each word shows its own
## contextual student scene, identical wherever the word appears (any slot,
## main or practice), so pictures reinforce the printed word's meaning
## without ever being keyed to the target, answer slot, or question number:
##   i    solo child pointing to own chest
##   a    solo child cradling a book at chest
##   the  solo child pointing at a specific book on a stand
##   we   pair facing viewer, jointly holding a shared book at centre
##   can  solo child holding a ball up high in one raised hand
##   help helper child reaching to a classmate's book
##   said speaking pair facing each other, book low (host adds empty bubble)
##   they observer child pointing at a background group of two
##   is   solo child presenting a book on a tall stand (forearm gesture)
##   it   solo child cradling a ball at chest
## Poses are the looping Idle plus persistent arm-aim nodes (`ArmPose`)
## composing over it, following the Gym guide precedent. Hidden rigs have
## their AnimationPlayer paused (`active=false`) so they cost no skinning.

const UIKit = preload("res://scripts/ui/ui_kit.gd")

const RT_SIZE: Vector2i = Vector2i(256, 202)

const LAYOUT_1: Array[Vector3] = [Vector3(0.0, 0.0, 0.0)]
const LAYOUT_2: Array[Vector3] = [Vector3(-0.38, 0.0, 0.05), Vector3(0.38, 0.0, 0.05)]
## "help": the pair stands closer than LAYOUT_2 so the helper's reach can
## land on the recipient's book corners (Phase 4 pose audit), with depth
## separation (helper forward, recipient back) so their heads do not merge
## in projection (blind-QA correction: the flat ±0.25 row overlapped heads).
const LAYOUT_HELP: Array[Vector3] = [Vector3(-0.28, 0.0, 0.14), Vector3(0.28, 0.0, -0.08)]
const LAYOUT_THEY: Array[Vector3] = [Vector3(0.32, 0.0, 0.38), Vector3(-0.52, 0.0, -0.30), Vector3(-0.06, 0.0, -0.42)]

var _viewport: SubViewport = null
var _camera: Camera3D = null
var _stage: Node3D = null
var _rigs: Array[Player3D] = []
var _anim_players: Array[AnimationPlayer] = []
## rig index -> {"Left": ArmPose, "Right": ArmPose}
var _arm_poses: Array[Dictionary] = []
var _book: Node3D = null
var _ball: Node3D = null
var _stand: Node3D = null
var _slot: int = 0
var _word: String = ""
var _count: int = 1
var _prop: String = "none"
var _built: bool = false
## Change-guarded viewport-update state. Default true preserves the at-load UPDATE_ALWAYS;
## parked (hidden) vignettes switch to UPDATE_DISABLED so their idle rigs stop costing a
## render per frame while invisible. See _set_viewport_active.
var _viewport_active: bool = true


## Builds the vignette world + cast once. Must be called after the host has
## added this node to the tree (rigs configure before their own tree entry).
func build(slot: int) -> void:
	_slot = clampi(slot, 0, 2)
	var letter: String = ["A", "B", "C"][_slot]
	name = "StudentVignette_%s" % letter
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = true

	_viewport = SubViewport.new()
	_viewport.name = "StudentVignetteViewport_%s" % letter
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.handle_input_locally = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_viewport.size = RT_SIZE

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.92, 0.98)
	env.ambient_light_energy = 0.85
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.name = "StudentWorldEnvironment_%s" % letter
	world_env.environment = env
	_viewport.add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "StudentSun_%s" % letter
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 0.85
	sun.shadow_enabled = false
	_viewport.add_child(sun)

	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.name = "StudentFill_%s" % letter
	fill.rotation_degrees = Vector3(-18.0, 140.0, 0.0)
	fill.light_energy = 0.32
	fill.light_color = Color(0.88, 0.95, 1.0)
	fill.shadow_enabled = false
	_viewport.add_child(fill)

	var face_light: OmniLight3D = OmniLight3D.new()
	face_light.name = "StudentFaceLight_%s" % letter
	face_light.position = Vector3(0.0, 2.0, 1.8)
	face_light.light_color = Color(1.0, 0.90, 0.72)
	face_light.light_energy = 0.5
	face_light.omni_range = 6.0
	face_light.shadow_enabled = false
	_viewport.add_child(face_light)

	_stage = Node3D.new()
	_stage.name = "StudentStage_%s" % letter
	_viewport.add_child(_stage)

	_camera = Camera3D.new()
	_camera.name = "StudentCamera_%s" % letter
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.fov = 40.0
	_camera.near = 0.2
	_camera.far = 20.0
	_camera.look_at_from_position(Vector3(0.05, 1.10, 2.75), Vector3(0.0, 0.95, 0.0), Vector3.UP)
	_camera.current = true
	_viewport.add_child(_camera)

	_add_ground_disc()
	_book = _build_book_prop()
	_ball = _build_ball_prop()
	_stand = _build_stand_prop()
	_build_cast()
	_built = true
	if not visibility_changed.is_connected(_on_visibility_changed):
		visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()
	apply_word("i")


## Change-guarded SubViewport update lifecycle. The host parks unused pool vignettes
## hidden under the holder; while hidden the viewport must not render (UPDATE_DISABLED --
## the render target keeps its last frame), and on show it resumes at UPDATE_ALWAYS
## directly (never UPDATE_ONCE: the rigs idle-animate, and node processing continues
## while disabled, so the next drawn frame is already current). Toggling is guarded so
## reparent/hide/show churn assigns the mode at most once per state change.
func _set_viewport_active(active: bool) -> void:
	if _viewport == null or _viewport_active == active:
		return
	_viewport_active = active
	var target: int = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if _viewport.render_target_update_mode != target:
		_viewport.render_target_update_mode = target


func _on_visibility_changed() -> void:
	if is_inside_tree():
		_set_viewport_active(is_visible_in_tree())


func _enter_tree() -> void:
	_on_visibility_changed()


func _exit_tree() -> void:
	_set_viewport_active(false)


## Switches this vignette to the scene for one printed word (key lower-cased
## here for safety). O(1) writes only: rig visibility/animation, positions/
## yaws, prop placement, arm-pose targets, camera bucket from count. Unknown
## words fall back to the solo "i" scene so a card never goes blank.
func apply_word(word: String) -> void:
	if not _built:
		return
	var key: String = word.strip_edges().to_lower()
	_word = key
	match key:
		"a":
			_apply_solo_book(Vector3(0.0, 0.95, 0.34), 0.0)
		"the":
			_apply_the()
		"we":
			_apply_we()
		"can":
			_apply_can()
		"help":
			_apply_help()
		"said":
			_apply_said()
		"they":
			_apply_they()
		"is":
			_apply_is()
		"it":
			_apply_it()
		_:
			_apply_i()


func current_config() -> Dictionary:
	return {"word": _word, "count": _count, "prop": _prop}


func rig_count() -> int:
	return _rigs.size()


func rig_visible(index: int) -> bool:
	if index < 0 or index >= _rigs.size():
		return false
	return _rigs[index].visible


## Places the first `count` rigs at `positions` with `yaws`; hides + pauses
## the rest; clears all arm poses and props; sets the camera bucket.
func _place_cast(count: int, positions: Array[Vector3], yaws: Array[float]) -> void:
	_count = count
	_prop = "none"
	if _book != null:
		_book.visible = false
	if _ball != null:
		_ball.visible = false
	if _stand != null:
		_stand.visible = false
	for index: int in _rigs.size():
		var shown: bool = index < count and index < positions.size()
		_rigs[index].visible = shown
		if index < _anim_players.size() and _anim_players[index] != null:
			_anim_players[index].active = shown
		if shown:
			_rigs[index].position = positions[index]
			_rigs[index].rotation.y = yaws[min(index, yaws.size() - 1)] if not yaws.is_empty() else 0.0
		_clear_rig_arms(index)
	# Phase 4 framing repair: the old solo bucket (z=2.1, look 0.88) put the
	# frame top at ~1.63 m on the rig plane — below the sombrero dome top
	# (1.755 m) and cap crown (1.706 m) — clipping every solo hat to a strip
	# and cutting the shoes. Solo bucket now frames y -0.07..1.94 m: hats,
	# heads and feet all fit with margin. Pair/trio buckets were already
	# correct (hats rendered complete there) and are unchanged.
	var cam_x: float = 0.05 if count == 1 else (0.30 if count == 2 else 0.15)
	var cam_y: float = 1.10 if count == 1 else 1.05
	var cam_z: float = 2.75 if count == 1 else (2.5 if count == 2 else 3.2)
	var look_y: float = 0.95 if count == 1 else 0.92
	_camera.look_at_from_position(Vector3(cam_x, cam_y, cam_z), Vector3(0.0, look_y, 0.0), Vector3.UP)


## "i": solo child pointing to own chest (forearm-only, hand lands on chest).
func _apply_i() -> void:
	_place_cast(1, LAYOUT_1, [0.0])
	_aim_arm(0, "Right", _rig_local(0, Vector3(-0.05, 1.00, 0.26)), true)


## "a": solo child cradling an upright book at chest height ("a book").
## Book pitch -72° (held upright, Phase 4); hands grip the lower corners.
func _apply_solo_book(book_offset: Vector3, yaw: float) -> void:
	_place_cast(1, LAYOUT_1, [yaw])
	var book_pos: Vector3 = _rig_local(0, book_offset)
	_place_book(book_pos, yaw, -72.0)
	_prop = "book"
	_aim_arm(0, "Left", _rig_local(0, Vector3(-0.15, 0.85, 0.37)))
	_aim_arm(0, "Right", _rig_local(0, Vector3(0.15, 0.85, 0.37)))


## "the": solo child pointing at a particular book on a low stand beside them.
## Stand moved in (Phase 4) so the pointing hand actually reaches the book's
## left edge (was 0.149 m over reach); book upright at -60° on the crate.
func _apply_the() -> void:
	_place_cast(1, LAYOUT_1, [0.18])
	_place_stand(_rig_local(0, Vector3(0.42, 0.0, 0.28)), 0.18, 1.0)
	var book_pos: Vector3 = _rig_local(0, Vector3(0.42, 0.72, 0.28))
	_place_book(book_pos, 0.18, -60.0)
	_prop = "book"
	_aim_arm(0, "Left", _rig_local(0, Vector3(0.26, 0.72, 0.30)))


## "we": pair facing the viewer, both inner arms to the shared book's lower
## corners; left child's outer arm points to own chest (speaker included).
func _apply_we() -> void:
	_place_cast(2, LAYOUT_2, [0.25, -0.25])
	var book_pos: Vector3 = Vector3(0.0, 0.95, 0.36)
	_place_book(book_pos, 0.0, -72.0)
	_prop = "book"
	_aim_arm(0, "Left", Vector3(-0.10, 0.85, 0.38))
	_aim_arm(1, "Right", Vector3(0.10, 0.85, 0.38))
	_aim_arm(0, "Right", _rig_local(0, Vector3(-0.05, 1.00, 0.26)), true)


## "can": solo child holding a ball up high in one raised hand. Ball sits at
## the landed hand (Phase 4): aim at its underside so the palm shows beneath
## it instead of the fist vanishing inside the ball.
func _apply_can() -> void:
	_place_cast(1, LAYOUT_1, [0.0])
	var ball_pos: Vector3 = _rig_local(0, Vector3(-0.37, 1.42, 0.24))
	_place_ball(ball_pos, 0.0)
	_prop = "ball"
	_aim_arm(0, "Right", _rig_local(0, Vector3(-0.36, 1.26, 0.22)))


## "help": helper (rig0) reaches to the recipient's (rig1) upright book.
## Phase 4: closer layout + stronger helper yaw so every hand lands within
## reach on the book's lower corners (was 0.36 m over reach for the helper).
func _apply_help() -> void:
	_place_cast(2, LAYOUT_HELP, [0.75, -0.30])
	var recipient: int = 1
	var book_pos: Vector3 = _rig_local(recipient, Vector3(0.0, 0.95, 0.30))
	_place_book(book_pos, _rigs[recipient].rotation.y, -72.0)
	_prop = "book"
	_aim_arm(0, "Right", _rig_local(recipient, Vector3(-0.12, 0.85, 0.32)))
	_aim_arm(1, "Left", _rig_local(1, Vector3(-0.12, 0.85, 0.32)))
	_aim_arm(1, "Right", _rig_local(1, Vector3(0.12, 0.85, 0.32)))


## "said": pair facing each other; rig0 speaks with a full-arm gesture toward
## the listener (Phase 4: the old forearm-only pose read identically to "i"),
## rig1 listens holding an upright book with both hands. Host adds the bubble.
func _apply_said() -> void:
	# Yaws softened from [0.95, -0.55] (Phase 4 blind-QA correction): near-
	# profile staging hid the speaker's sombrero edge-on; 3/4 turns keep the
	# facing-each-other read while both hats stay legible.
	_place_cast(2, LAYOUT_2, [0.65, -0.45])
	var book_pos: Vector3 = _rig_local(1, Vector3(0.0, 0.88, 0.26))
	_place_book(book_pos, _rigs[1].rotation.y, -72.0)
	_prop = "book"
	# Gesture lands mid-gap (Phase 4 blind-QA correction): the previous
	# target read as the speaker's hand reaching the listener's face.
	_aim_arm(0, "Right", Vector3(-0.20, 1.12, 0.30))
	_aim_arm(1, "Left", _rig_local(1, Vector3(-0.10, 0.79, 0.26)))
	_aim_arm(1, "Right", _rig_local(1, Vector3(0.10, 0.79, 0.26)))


## "they": observer (rig0, foreground right) points toward a background group
## of two (rig1 centre holding an upright book, rig2 waving). Phase 4: every
## target brought within reach (observer point, book grip both hands, and
## rig2's wave switched to its outer Right arm where the hand stays visible).
func _apply_they() -> void:
	_place_cast(3, LAYOUT_THEY, [-0.15, 0.20, -0.05])
	var book_pos: Vector3 = _rig_local(1, Vector3(0.0, 0.88, 0.24))
	_place_book(book_pos, _rigs[1].rotation.y, -72.0)
	_prop = "book"
	_aim_arm(0, "Right", Vector3(-0.18, 1.04, 0.10))
	_aim_arm(1, "Left", _rig_local(1, Vector3(-0.10, 0.78, 0.26)))
	_aim_arm(1, "Right", _rig_local(1, Vector3(0.10, 0.78, 0.26)))
	_aim_arm(2, "Right", _rig_local(2, Vector3(-0.34, 1.36, 0.15)))


## "is": solo child presenting an upright book on a tall stand. Phase 4: the
## forearm-only gesture floated ~0.28 m from the book; now a full-arm reach
## to the book's left edge at chest height — still distinct from "the"'s
## downward straight point at a low stand.
func _apply_is() -> void:
	_place_cast(1, LAYOUT_1, [0.18])
	_place_stand(_rig_local(0, Vector3(0.46, 0.0, 0.28)), 0.18, 1.48)
	var book_pos: Vector3 = _rig_local(0, Vector3(0.46, 0.98, 0.28))
	_place_book(book_pos, 0.18, -60.0)
	_prop = "book"
	_aim_arm(0, "Left", _rig_local(0, Vector3(0.30, 0.98, 0.30)))


## "it": solo child cradling a ball at chest with both arms.
func _apply_it() -> void:
	_place_cast(1, LAYOUT_1, [0.0])
	var ball_pos: Vector3 = _rig_local(0, Vector3(0.0, 0.95, 0.34))
	_place_ball(ball_pos, 0.0)
	_prop = "ball"
	_aim_arm(0, "Left", _rig_local(0, Vector3(-0.18, 0.95, 0.36)))
	_aim_arm(0, "Right", _rig_local(0, Vector3(0.18, 0.95, 0.36)))


## Stage-space point for a rig-local offset (rigs sit at stage positions with
## yaw rotations; the stage itself is identity in the vignette world).
func _rig_local(rig_index: int, offset: Vector3) -> Vector3:
	if rig_index < 0 or rig_index >= _rigs.size():
		return offset
	return _rigs[rig_index].position + offset.rotated(Vector3.UP, _rigs[rig_index].rotation.y)


## Pitch is the book's lean: held books stand upright at -72 deg (Phase 4 —
## the old -12 deg flat pitch read as a serving tray in every scene); books
## resting on the stand/crate lean at -60 deg like a lectern copy.
func _place_book(pos: Vector3, yaw: float, pitch_deg: float = -72.0) -> void:
	if _book == null:
		return
	_book.visible = true
	_book.position = pos
	_book.rotation = Vector3(deg_to_rad(pitch_deg), yaw, 0.0)


func _place_ball(pos: Vector3, yaw: float) -> void:
	if _ball == null:
		return
	_ball.visible = true
	_ball.position = pos
	_ball.rotation = Vector3(0.0, yaw, 0.0)


func _place_stand(pos: Vector3, yaw: float, scale_y: float) -> void:
	if _stand == null:
		return
	_stand.visible = true
	_stand.position = pos
	_stand.rotation = Vector3(0.0, yaw, 0.0)
	_stand.scale = Vector3(1.0, scale_y, 1.0)


func _clear_rig_arms(index: int) -> void:
	if index < 0 or index >= _arm_poses.size():
		return
	for pose: ArmPose in _arm_poses[index].values():
		pose.active_pose = false


func _aim_arm(rig_index: int, side: String, target_world: Vector3, forearm_only: bool = false) -> void:
	if rig_index < 0 or rig_index >= _arm_poses.size():
		return
	var pose: ArmPose = _arm_poses[rig_index].get(side, null) as ArmPose
	if pose == null:
		return
	pose.target_world = target_world
	pose.forearm_only = forearm_only
	pose.active_pose = true


func _add_ground_disc() -> void:
	var disc: MeshInstance3D = MeshInstance3D.new()
	disc.name = "GroundDisc_%s" % ["A", "B", "C"][_slot]
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 1.25
	mesh.bottom_radius = 1.25
	mesh.height = 0.02
	mesh.radial_segments = 32
	disc.mesh = mesh
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.30, 0.36, 0.28, 0.28)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material_override = mat
	disc.position = Vector3(0.0, 0.005, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(disc)


func _build_book_prop() -> Node3D:
	var book: Node3D = Node3D.new()
	book.name = "BookBoxProp_%s" % ["A", "B", "C"][_slot]
	book.visible = false
	_stage.add_child(book)
	var cover: MeshInstance3D = MeshInstance3D.new()
	cover.name = "BookCover"
	var cover_mesh: BoxMesh = BoxMesh.new()
	cover_mesh.size = Vector3(0.36, 0.05, 0.26)
	cover.mesh = cover_mesh
	cover.material_override = WorldBuildingKit.flat_material(Color(0.75, 0.25, 0.22))
	cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	book.add_child(cover)
	var pages: MeshInstance3D = MeshInstance3D.new()
	pages.name = "BookPages"
	var pages_mesh: BoxMesh = BoxMesh.new()
	pages_mesh.size = Vector3(0.32, 0.035, 0.22)
	pages.mesh = pages_mesh
	pages.material_override = WorldBuildingKit.flat_material(Color(1.0, 0.98, 0.92))
	pages.position = Vector3(0.0, 0.035, 0.0)
	pages.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	book.add_child(pages)
	return book


func _build_ball_prop() -> Node3D:
	var ball_root: Node3D = Node3D.new()
	ball_root.name = "BallProp_%s" % ["A", "B", "C"][_slot]
	ball_root.visible = false
	_stage.add_child(ball_root)
	var ball: MeshInstance3D = MeshInstance3D.new()
	ball.name = "Ball"
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 0.18
	mesh.height = 0.36
	mesh.radial_segments = 24
	mesh.rings = 12
	ball.mesh = mesh
	ball.material_override = WorldBuildingKit.flat_material(Color(0.92, 0.45, 0.12))
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball_root.add_child(ball)
	return ball_root


func _build_stand_prop() -> Node3D:
	var stand: Node3D = Node3D.new()
	stand.name = "StandProp_%s" % ["A", "B", "C"][_slot]
	stand.visible = false
	_stage.add_child(stand)
	var crate: MeshInstance3D = MeshInstance3D.new()
	crate.name = "StandCrate"
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(0.46, 0.58, 0.36)
	crate.mesh = mesh
	crate.material_override = WorldBuildingKit.flat_material(Color(0.52, 0.36, 0.20))
	crate.position = Vector3(0.0, 0.29, 0.0)
	crate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stand.add_child(crate)
	return stand


## Pre-builds the fixed cast for this slot: three school-uniform rigs with
## varied accessories, idle playing, arm-pose nodes attached (inactive).
func _build_cast() -> void:
	var cast: Array = _cast_for_slot(_slot)
	for entry: Dictionary in cast:
		var rig: Player3D = Player3D.new()
		rig.name = str(entry.get("name", "Student"))
		VillageWorld.configure_avatar(rig, str(entry.get("id", "girl")))
		_apply_cast_accessories(rig, str(entry.get("name", "")))
		rig.control_enabled = false
		rig.face_movement = false
		rig.simulate_physics = false
		rig.analyze_gait = false
		_stage.add_child(rig)
		rig.position = Vector3(0.0, 0.0, -6.0)
		rig.rotation.y = 0.35
		_add_contact_shadow(rig)
		if rig.has_method("play_idle"):
			rig.play_idle()
		_rigs.append(rig)
		_anim_players.append(rig.find_child("PrototypeAnimPlayer", true, false) as AnimationPlayer)
		_arm_poses.append(_attach_arm_poses(rig))


func _cast_for_slot(slot: int) -> Array:
	match slot:
		0:
			return [
				{"name": "Student0_girl", "id": "girl"},
				{"name": "Student1_boy", "id": "boy"},
				{"name": "Student2_girl", "id": "girl"},
			]
		1:
			return [
				{"name": "Student0_boy", "id": "boy"},
				{"name": "Student1_girl", "id": "girl"},
				{"name": "Student2_boy", "id": "boy"},
			]
		_:
			return [
				{"name": "Student0_boy", "id": "boy"},
				{"name": "Student1_girl", "id": "girl"},
				{"name": "Student2_boy", "id": "boy"},
			]


## Identity variety by rig name (accessories only, set before tree entry —
## called from _build_cast before add_child via the configure order there).
func _apply_cast_accessories(rig: Player3D, rig_name: String) -> void:
	match rig_name:
		"Student2_girl":
			# Sombrero stays on (Phase 4): she is visible as rig2 in "they"
			# slot A; identity variety comes from the backpack colours.
			rig.backpack_color = Color(0.55, 0.40, 0.80)
			rig.backpack_accent_color = Color(0.40, 0.28, 0.62)
		"Student1_boy":
			rig.cap_crown_color = Color(0.78, 0.18, 0.18)
			rig.cap_panel_color = Color(0.22, 0.42, 0.76)
			rig.backpack_color = Color(0.85, 0.45, 0.15)
			rig.backpack_accent_color = Color(0.65, 0.32, 0.10)
		"Student1_girl":
			rig.backpack_color = Color(0.10, 0.55, 0.45)
			rig.backpack_accent_color = Color(0.06, 0.38, 0.32)
			rig.sombrero_band_color = Color(0.15, 0.55, 0.55)


## Attaches deactivated Left/Right arm-pose nodes to one rig (bones resolve
## in their _ready, after the rig has entered the tree).
func _attach_arm_poses(rig: Player3D) -> Dictionary:
	var skeleton: Skeleton3D = ModelLibrary.find_node_of_class(rig, "Skeleton3D") as Skeleton3D
	var poses: Dictionary = {}
	for side: String in ["Left", "Right"]:
		var pose: ArmPose = ArmPose.new()
		pose.name = "ArmPose%s" % side
		pose.skeleton = skeleton
		pose.side = side
		pose.active_pose = false
		rig.add_child(pose)
		poses[side] = pose
	return poses


func _add_contact_shadow(avatar: Player3D) -> void:
	var disc: MeshInstance3D = MeshInstance3D.new()
	disc.name = "ContactShadow"
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 0.36
	mesh.bottom_radius = 0.36
	mesh.height = 0.02
	mesh.radial_segments = 24
	disc.mesh = mesh
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.07, 0.03, 0.26)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material_override = mat
	disc.position = Vector3(0.0, 0.03, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	avatar.add_child(disc)
