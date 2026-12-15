class_name SchoolStoryScene
extends Node3D
## The 3D miniature scenes used by the Session 8 SIMULATE story panel and the
## three illustrated answers.
##
## Everything here is assembled from the SAME production pieces so the four
## images read as one art-directed set:
##   * the real Player3D school rigs (Jelian + classmates), posed with the
##     looping Idle plus persistent ArmPose aims (the StudentVignette pattern);
##   * the shipped Quaternius purse and open-book story props already used by
##     the Libuacan activities (CC0, see docs/ASSET_INVENTORY.md);
##   * one code-built stylized trash bin, platform and reading table, all using
##     the same rounded low-poly language and warm material palette.
##
## Scene meanings:
##   story  Jelian reads her story to two classmates; the purse sits on the
##          reading table.
##   share  Jelian presents the purse to two classmates (the correct answer:
##          she shared her story and returned the purse).
##   keep   Jelian hugs the purse to herself, alone (she kept it).
##   throw  Jelian tosses the purse into the trash bin (she threw it away).
##
## The node only builds the stage; the capture tool owns the SubViewport,
## camera and lights. `camera_setup()` returns the matching framing so all
## scenes keep the same lens language.

const PURSE_MODEL: PackedScene = preload("res://assets/models/story_props/purse_bag_quaternius.glb")
const BOOK_MODEL: PackedScene = preload("res://assets/models/story_props/book2_open_quaternius.glb")
## Adult shopkeeper figure (Quaternius Casual2, CC0 — the same casting
## Libuacan Word Quest uses for its shopkeeper, apron + counter included).
const SHOPKEEPER_MODEL: PackedScene = preload("res://assets/models/story_props/casual2_quaternius.glb")
## Lola Nena: adult-proportioned Quaternius woman (CC0 via Poly Pizza)
## dressed as a grandmother in code — grey hair cap + bun, muted mauve
## dress palette, held cane, gentle hunch (see docs/SESSION8_STEP4_ASSET_MANIFEST.md).
## Rigged (Female_Idle); arms aimed with ArmPose bone-name overrides.
## (Replaces the Phase-5 Aya Kawa chibi figure, rejected for its toy
## proportions; that file was removed with this change.)
const LOLA_MODEL: PackedScene = preload("res://assets/models/story_props/quaternius_woman.glb")

const SCENE_STORY: String = "story"
const SCENE_SHARE: String = "share"
const SCENE_KEEP: String = "keep"
const SCENE_THROW: String = "throw"
## PLAY additions (additive; the four kinds above are untouched):
## return = Jelian hands the purse to Lola Nena, who receives it with both
## hands; lola = Lola alone holding the returned purse; ball = Jelian holds
## a ball up high; bookscene = Jelian presents an open book on the table;
## shop = an adult shopkeeper figure behind the counter with goods.
const SCENE_RETURN: String = "return"
const SCENE_LOLA: String = "lola"
const SCENE_BALL: String = "ball"
const SCENE_BOOK: String = "bookscene"
const SCENE_SHOP: String = "shop"
## speak = Jelian talking with a classmate (quoted-speech chunks/questions);
## throwbook = Jelian tossing a book toward the bin (book-away distractor).
const SCENE_SPEAK: String = "speak"
const SCENE_THROWBOOK: String = "throwbook"

const SCENE_KINDS: Array[String] = [
	SCENE_STORY, SCENE_SHARE, SCENE_KEEP, SCENE_THROW,
	SCENE_RETURN, SCENE_LOLA, SCENE_BALL, SCENE_BOOK, SCENE_SHOP,
	SCENE_SPEAK, SCENE_THROWBOOK,
]

## Platform palette shared by every scene.
const PLATFORM_TOP: Color = Color(0.98, 0.93, 0.80)
const PLATFORM_EDGE: Color = Color(0.20, 0.52, 0.50)
const PLATFORM_RIM: Color = Color(0.94, 0.72, 0.25)
const BIN_BODY: Color = Color(0.20, 0.55, 0.52)
const BIN_DARK: Color = Color(0.12, 0.38, 0.36)
const BIN_LID: Color = Color(0.30, 0.68, 0.62)
const TABLE_WOOD: Color = Color(0.62, 0.40, 0.20)

var current_scene: String = ""
var purse_visible: bool = false
var bin_visible: bool = false
var book_visible: bool = false
var table_visible: bool = false
var ball_visible: bool = false
var cane_visible: bool = false

var _rigs: Array[Player3D] = []
var _anim_players: Array[AnimationPlayer] = []
## rig index -> {"Left": ArmPose, "Right": ArmPose}
var _arm_poses: Array[Dictionary] = []
var _purse: Node3D = null
var _book: Node3D = null
var _ball: Node3D = null
var _cane: Node3D = null
var _shop_fig: Node3D = null
var _lola_fig: Node3D = null
var _lola_arm_left: ArmPose = null
var _lola_arm_right: ArmPose = null
var _goods: Node3D = null
var _bin: Node3D = null
var _table: Node3D = null
var _motion: Node3D = null
var _platform: Node3D = null
var _wide: bool = false
var _built: bool = false


## Builds the whole stage once. `wide` grows the platform for the story panel.
func build(wide: bool = false) -> void:
	_wide = wide
	_build_platform()
	_build_purse()
	_build_book()
	_build_ball()
	_build_cane()
	_build_shopkeeper()
	_build_lola()
	_build_goods()
	_build_bin()
	_build_table()
	_build_motion()
	_build_cast()
	_built = true
	apply(SCENE_STORY)


## Switches to one of SCENE_KINDS. Unknown kinds fall back to the story.
func apply(kind: String) -> void:
	if not _built:
		return
	var key: String = kind if SCENE_KINDS.has(kind) else SCENE_STORY
	current_scene = key
	match key:
		SCENE_SHARE:
			_apply_share()
		SCENE_KEEP:
			_apply_keep()
		SCENE_THROW:
			_apply_throw()
		SCENE_RETURN:
			_apply_return()
		SCENE_LOLA:
			_apply_lola()
		SCENE_BALL:
			_apply_ball()
		SCENE_BOOK:
			_apply_bookscene()
		SCENE_SHOP:
			_apply_shop()
		SCENE_SPEAK:
			_apply_speak()
		SCENE_THROWBOOK:
			_apply_throwbook()
		_:
			_apply_story()


## Camera framing for the current scene: {position, look, fov}.
func camera_setup() -> Dictionary:
	# Distances are chosen so a 1.7 m student fits the 4:3 frame with margin
	# (visible height at distance d is 2*d*tan(19 deg)).
	match current_scene:
		SCENE_KEEP, SCENE_LOLA:
			return {"position": Vector3(0.02, 1.12, 3.00), "look": Vector3(0.02, 0.88, 0.0), "fov": 38.0}
		SCENE_BALL:
			return {"position": Vector3(0.05, 1.15, 2.95), "look": Vector3(0.0, 0.95, 0.0), "fov": 38.0}
		SCENE_BOOK, SCENE_SHOP:
			return {"position": Vector3(0.05, 1.12, 3.00), "look": Vector3(0.0, 0.86, 0.0), "fov": 38.0}
		SCENE_THROW:
			return {"position": Vector3(0.10, 1.14, 3.10), "look": Vector3(0.10, 0.84, 0.0), "fov": 38.0}
		SCENE_SHARE, SCENE_RETURN:
			return {"position": Vector3(0.02, 1.18, 3.30), "look": Vector3(0.02, 0.90, 0.0), "fov": 38.0}
		_:
			return {"position": Vector3(0.02, 1.20, 3.35), "look": Vector3(0.02, 0.92, 0.0), "fov": 38.0}


func visible_rig_count() -> int:
	var count: int = 0
	for rig: Player3D in _rigs:
		if rig.visible:
			count += 1
	return count


# -----------------------------------------------------------------------------
# Scene direction
# -----------------------------------------------------------------------------

## The story panel: Jelian reads to two classmates, purse on the table.
func _apply_story() -> void:
	_place_cast(3,
		[Vector3(-0.12, 0.0, 0.16), Vector3(0.58, 0.0, -0.02), Vector3(-0.66, 0.0, -0.08)],
		[0.18, -0.48, 0.52])
	_hide_props()
	_show_table(Vector3(0.56, 0.0, 0.18))
	var book_pos: Vector3 = _rig_local(0, Vector3(0.0, 0.98, 0.34))
	_place_book(book_pos, 0.10)
	_place_purse(Vector3(0.52, 0.58, 0.22), Vector3(0.0, 0.55, 0.0))
	_aim_arm(0, "Left", book_pos + Vector3(-0.15, -0.02, 0.02))
	_aim_arm(0, "Right", book_pos + Vector3(0.15, -0.02, 0.02))
	_aim_arm(1, "Left", _rig_local(1, Vector3(-0.16, 0.92, 0.32)), true)
	_aim_arm(2, "Right", _rig_local(2, Vector3(0.18, 0.92, 0.32)), true)
	_aim_arm(2, "Left", _rig_local(2, Vector3(-0.18, 0.86, 0.30)))


## A: Jelian presents the purse to classmates - she shared her story and
## returned the purse.
func _apply_share() -> void:
	_place_cast(3,
		[Vector3(-0.52, 0.0, 0.12), Vector3(0.20, 0.0, 0.02), Vector3(0.64, 0.0, -0.20)],
		[0.30, -0.38, -0.52])
	_hide_props()
	var purse_pos: Vector3 = Vector3(-0.24, 1.02, 0.38)
	_place_purse(purse_pos, Vector3(0.0, 0.35, -0.10))
	var book_pos: Vector3 = _rig_local(2, Vector3(0.0, 0.86, 0.30))
	_place_book(book_pos, -0.35)
	_aim_arm(0, "Left", purse_pos + Vector3(-0.11, -0.03, 0.0))
	_aim_arm(0, "Right", purse_pos + Vector3(0.11, -0.03, 0.0))
	_aim_arm(1, "Right", purse_pos + Vector3(0.04, 0.0, 0.0), true)
	_aim_arm(1, "Left", _rig_local(1, Vector3(-0.16, 0.90, 0.30)), true)
	_aim_arm(2, "Left", book_pos + Vector3(-0.13, 0.0, 0.02))
	_aim_arm(2, "Right", book_pos + Vector3(0.13, 0.0, 0.02))


## B: Jelian hugs the purse close to herself, alone - she kept it.
func _apply_keep() -> void:
	_place_cast(1, [Vector3(0.0, 0.0, 0.0)], [0.24])
	_hide_props()
	var purse_pos: Vector3 = Vector3(0.06, 0.96, 0.30)
	_place_purse(purse_pos, Vector3(0.05, -0.30, -0.18))
	_aim_arm(0, "Left", purse_pos + Vector3(-0.10, -0.02, 0.0))
	_aim_arm(0, "Right", purse_pos + Vector3(0.10, -0.02, 0.0))


## C: Jelian tosses the purse into the bin - she threw it away.
func _apply_throw() -> void:
	_place_cast(1, [Vector3(-0.38, 0.0, 0.06)], [-0.58])
	_hide_props()
	_show_bin(Vector3(0.62, 0.0, 0.12))
	var purse_pos: Vector3 = Vector3(0.56, 0.46, 0.10)
	_place_purse(purse_pos, Vector3(0.55, -0.60, -0.55))
	_show_motion(Vector3(-0.10, 1.00, 0.24), purse_pos)
	_aim_arm(0, "Right", purse_pos + Vector3(-0.10, 0.03, 0.0), true)
	_aim_arm(0, "Left", _rig_local(0, Vector3(-0.18, 0.62, 0.12)))


## Jelian hands the purse to Lola Nena (the grandmother figure), who
## receives it at her hands; a classmate behind Jelian raises a hand
## proudly ("they are proud of her"). Lola's cane rests beside her.
func _apply_return() -> void:
	_place_cast(0, [], [])
	_show_rig_only(0, Vector3(-0.46, 0.0, 0.10), 0.72)
	_show_rig_only(2, Vector3(-0.92, 0.0, -0.30), 0.45, false)
	_hide_props()
	_show_lola(Vector3(0.46, 0.0, 0.10), -0.72)
	var purse_pos: Vector3 = Vector3(0.05, 0.95, 0.32)
	_place_purse(purse_pos, Vector3(0.0, 0.20, -0.08))
	_aim_arm(0, "Right", purse_pos + Vector3(-0.10, -0.03, 0.0))
	_aim_arm(0, "Left", purse_pos + Vector3(-0.14, -0.06, 0.0), true)
	_aim_arm(2, "Right", Vector3(-1.15, 1.62, 0.05), true)
	# Lola receives with her left hand and rests her right hand on her cane.
	_aim_lola_arm("Left", purse_pos + Vector3(0.12, -0.04, 0.0))
	_aim_lola_arm("Right", Vector3(0.74, 0.84, 0.30), true)
	_show_cane(Vector3(0.78, 0.0, 0.30), 0.20)


## Lola Nena alone, happily holding the returned purse at her hands with
## her cane beside her.
func _apply_lola() -> void:
	_place_cast(0, [], [])
	_hide_props()
	_show_lola(Vector3(0.0, 0.0, 0.05), 0.15)
	var purse_pos: Vector3 = Vector3(0.02, 0.84, 0.30)
	_place_purse(purse_pos, Vector3(0.0, -0.15, 0.10))
	_aim_lola_arm("Left", purse_pos + Vector3(-0.10, -0.02, 0.0))
	_aim_lola_arm("Right", Vector3(0.34, 0.84, 0.34), true)
	_show_cane(Vector3(0.34, 0.0, 0.34), 0.15)


## Jelian clutches a ball to her chest (the "kept a ball" distractor: held
## onto, not held up in play).
func _apply_ball() -> void:
	_place_cast(1, [Vector3(0.0, 0.0, 0.0)], [0.10])
	_hide_props()
	var ball_pos: Vector3 = Vector3(0.03, 0.98, 0.32)
	_place_ball(ball_pos, 0.3)
	_aim_arm(0, "Left", ball_pos + Vector3(-0.14, -0.02, 0.02))
	_aim_arm(0, "Right", ball_pos + Vector3(0.14, -0.02, 0.02))


## Jelian speaks with a classmate: she gestures mid-sentence, the classmate
## listens holding a book low (the quoted-speech chunk / "Who said?" card).
func _apply_speak() -> void:
	_place_cast(0, [], [])
	_show_rig_only(0, Vector3(-0.30, 0.0, 0.08), 0.55)
	_show_rig_only(2, Vector3(0.34, 0.0, 0.02), -0.50, false)
	_hide_props()
	var book_pos: Vector3 = _rig_local(2, Vector3(0.0, 0.66, 0.30))
	_place_book(book_pos, -0.45)
	_aim_arm(0, "Right", Vector3(0.05, 1.28, 0.38), true)
	_aim_arm(0, "Left", _rig_local(0, Vector3(-0.16, 0.62, 0.24)), true)
	_aim_arm(2, "Left", book_pos + Vector3(-0.13, 0.0, 0.02))
	_aim_arm(2, "Right", book_pos + Vector3(0.13, 0.0, 0.02))


## Jelian tosses a book into the bin (the "threw a book away" distractor).
func _apply_throwbook() -> void:
	_place_cast(1, [Vector3(-0.38, 0.0, 0.06)], [-0.58])
	_hide_props()
	_show_bin(Vector3(0.62, 0.0, 0.12))
	var book_pos: Vector3 = Vector3(0.54, 0.48, 0.10)
	_place_book(book_pos, -0.6)
	_book.rotation = Vector3(0.55, -0.60, -0.55)
	_show_motion(Vector3(-0.10, 1.00, 0.24), book_pos)
	_aim_arm(0, "Right", book_pos + Vector3(-0.10, 0.03, 0.0), true)
	_aim_arm(0, "Left", _rig_local(0, Vector3(-0.18, 0.62, 0.12)))


## Jelian presents an open book on the reading table.
func _apply_bookscene() -> void:
	_place_cast(1, [Vector3(-0.08, 0.0, -0.05)], [0.25])
	_hide_props()
	_show_table(Vector3(0.10, 0.0, 0.30))
	var book_pos: Vector3 = Vector3(0.10, 0.56, 0.32)
	_place_book(book_pos, 0.15)
	_aim_arm(0, "Left", _rig_local(0, Vector3(-0.16, 0.80, 0.34)), true)
	_aim_arm(0, "Right", book_pos + Vector3(0.16, 0.02, 0.0), true)


## An adult shopkeeper (Quaternius Casual2 figure, apron + counter goods)
## behind the store table with a book on the counter.
func _apply_shop() -> void:
	_place_cast(0, [], [])
	_hide_props()
	_show_shopkeeper(Vector3(0.0, 0.0, -0.02), 0.10)
	_show_table(Vector3(0.0, 0.0, 0.28))
	if _goods != null:
		_goods.visible = true
	var book_pos: Vector3 = Vector3(-0.16, 0.56, 0.30)
	_place_book(book_pos, 0.0)


## Shows one rig at a stage spot. With hide_others (default) every other rig
## is hidden and paused; pass false to add this rig to the currently shown
## cast (the return scene). `pitch` leans the figure forward from the feet
## (Lola's gentle hunch).
func _show_rig_only(index: int, pos: Vector3, yaw: float, hide_others: bool = true, pitch: float = 0.0) -> void:
	for i: int in _rigs.size():
		var shown: bool = i == index or (not hide_others and _rigs[i].visible)
		_rigs[i].visible = shown
		if i < _anim_players.size() and _anim_players[i] != null:
			_anim_players[i].active = shown
		if i == index:
			_rigs[i].position = pos
			_rigs[i].rotation = Vector3(pitch, yaw, 0.0)
		_clear_rig_arms(i)


# -----------------------------------------------------------------------------
# Cast
# -----------------------------------------------------------------------------

func _place_cast(count: int, positions: Array[Vector3], yaws: Array[float]) -> void:
	for index: int in _rigs.size():
		var shown: bool = index < count and index < positions.size()
		_rigs[index].visible = shown
		if index < _anim_players.size() and _anim_players[index] != null:
			_anim_players[index].active = shown
		if shown:
			_rigs[index].position = positions[index]
			_rigs[index].rotation.y = yaws[min(index, yaws.size() - 1)] if not yaws.is_empty() else 0.0
		_clear_rig_arms(index)


func _build_cast() -> void:
	var cast: Array = [
		{"name": "Jelian", "id": "girl"},
		{"name": "Classmate1", "id": "boy"},
		{"name": "Classmate2", "id": "girl"},
		# Lola Nena is the separate grandmother GLB figure (_lola_fig), not a
		# Player3D rig — no student-model substitutes for her.
	]
	for entry: Dictionary in cast:
		var rig: Player3D = Player3D.new()
		rig.name = str(entry.get("name", "Student"))
		VillageWorld.configure_avatar(rig, str(entry.get("id", "girl")))
		_apply_accessories(rig, str(entry.get("name", "")))
		rig.control_enabled = false
		rig.face_movement = false
		rig.simulate_physics = false
		rig.analyze_gait = false
		add_child(rig)
		rig.position = Vector3(0.0, 0.0, -6.0)
		_add_contact_shadow(rig)
		if rig.has_method("play_idle"):
			rig.play_idle()
		if str(entry.get("name", "")) == "Lola":
			# Grey hair: override the hair sheet's material after entry (the
			# mesh/material are built in Player3D._build_model).
			var hair_mesh: MeshInstance3D = rig.find_child("HairMesh", true, false) as MeshInstance3D
			if hair_mesh != null:
				hair_mesh.material_override = WorldBuildingKit.flat_material(Color(0.82, 0.83, 0.87))
		_rigs.append(rig)
		_anim_players.append(rig.find_child("PrototypeAnimPlayer", true, false) as AnimationPlayer)
		_arm_poses.append(_attach_arm_poses(rig))


func _apply_accessories(rig: Player3D, rig_name: String) -> void:
	match rig_name:
		"Jelian":
			rig.wear_sombrero = false
			rig.backpack_color = Color(0.92, 0.38, 0.58)
			rig.backpack_accent_color = Color(0.66, 0.20, 0.36)
		"Classmate1":
			rig.cap_crown_color = Color(0.78, 0.18, 0.18)
			rig.cap_panel_color = Color(0.22, 0.42, 0.76)
			rig.backpack_color = Color(0.85, 0.45, 0.15)
			rig.backpack_accent_color = Color(0.65, 0.32, 0.10)
		"Classmate2":
			rig.wear_sombrero = false
			rig.backpack_color = Color(0.55, 0.40, 0.80)
			rig.backpack_accent_color = Color(0.40, 0.28, 0.62)
		"Lola":
			# Elder read: shorter and broader adult proportions (never
			# model_scale, which is part of the animation cache key), skirt
			# kept as a dress read, no school accessories at all. Grey hair
			# (post-entry override in _build_cast), a forward hunch (pitch
			# at placement) and a held cane complete the grandmother read.
			rig.scale = Vector3(1.06, 0.86, 1.06)
			rig.wear_backpack = false
			rig.wear_sombrero = false
			rig.wear_baseball_cap = false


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


func _rig_local(rig_index: int, offset: Vector3) -> Vector3:
	if rig_index < 0 or rig_index >= _rigs.size():
		return offset
	return _rigs[rig_index].position + offset.rotated(Vector3.UP, _rigs[rig_index].rotation.y)


func _add_contact_shadow(avatar: Player3D) -> void:
	var disc: MeshInstance3D = MeshInstance3D.new()
	disc.name = "ContactShadow"
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 0.34
	mesh.bottom_radius = 0.34
	mesh.height = 0.02
	mesh.radial_segments = 24
	disc.mesh = mesh
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.07, 0.03, 0.24)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material_override = mat
	disc.position = Vector3(0.0, 0.03, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	avatar.add_child(disc)


# -----------------------------------------------------------------------------
# Props
# -----------------------------------------------------------------------------

func _hide_props() -> void:
	purse_visible = false
	bin_visible = false
	book_visible = false
	table_visible = false
	ball_visible = false
	cane_visible = false
	if _purse != null:
		_purse.visible = false
	if _book != null:
		_book.visible = false
	if _ball != null:
		_ball.visible = false
	if _cane != null:
		_cane.visible = false
	if _shop_fig != null:
		_shop_fig.visible = false
	if _lola_fig != null:
		_lola_fig.visible = false
	if _lola_arm_left != null:
		_lola_arm_left.active_pose = false
	if _lola_arm_right != null:
		_lola_arm_right.active_pose = false
	if _goods != null:
		_goods.visible = false
	if _bin != null:
		_bin.visible = false
	if _table != null:
		_table.visible = false
	if _motion != null:
		_motion.visible = false


func _place_ball(pos: Vector3, yaw: float) -> void:
	if _ball == null:
		return
	_ball.visible = true
	_ball.position = pos
	_ball.rotation = Vector3(0.0, yaw, 0.0)
	ball_visible = true


func _show_cane(pos: Vector3, yaw: float) -> void:
	if _cane == null:
		return
	_cane.visible = true
	_cane.position = pos
	_cane.rotation.y = yaw
	cane_visible = true


func _place_purse(pos: Vector3, rot: Vector3) -> void:
	if _purse == null:
		return
	_purse.visible = true
	_purse.position = pos
	_purse.rotation = rot
	purse_visible = true


func _place_book(pos: Vector3, yaw: float) -> void:
	if _book == null:
		return
	_book.visible = true
	_book.position = pos
	_book.rotation = Vector3(deg_to_rad(-16.0), yaw, 0.0)
	book_visible = true


func _show_bin(pos: Vector3) -> void:
	if _bin == null:
		return
	_bin.visible = true
	_bin.position = pos
	bin_visible = true


func _show_table(pos: Vector3) -> void:
	if _table == null:
		return
	_table.visible = true
	_table.position = pos
	table_visible = true


func _show_motion(from: Vector3, to: Vector3) -> void:
	if _motion == null:
		return
	_motion.visible = true
	var dots: Array = _motion.get_children()
	for index: int in dots.size():
		var t: float = float(index + 1) / float(dots.size() + 1)
		var point: Vector3 = from.lerp(to, t) + Vector3(0.0, sin(t * PI) * 0.22, 0.0)
		var dot: MeshInstance3D = dots[index] as MeshInstance3D
		if dot != null:
			dot.position = point
			dot.scale = Vector3.ONE * (0.55 + (1.0 - t) * 0.45)


func _build_purse() -> void:
	_purse = Node3D.new()
	_purse.name = "Purse"
	add_child(_purse)
	_purse.visible = false
	var inst: Node3D = PURSE_MODEL.instantiate() as Node3D
	if inst == null:
		return
	var aabb: AABB = ModelLibrary.bounds_of(PURSE_MODEL)
	var scale_value: float = 0.26 / maxf(aabb.size.y, 0.001)
	inst.scale = Vector3.ONE * scale_value
	inst.position = Vector3(-aabb.get_center().x * scale_value,
		-aabb.position.y * scale_value, -aabb.get_center().z * scale_value)
	_purse.add_child(inst)
	_recolour_surfaces(inst, {
		"Brown": Color(0.94, 0.45, 0.62),
		"DarkBrown": Color(0.72, 0.25, 0.42),
	})
	var handle: MeshInstance3D = MeshInstance3D.new()
	handle.name = "PurseHandle"
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.070
	torus.outer_radius = 0.094
	torus.rings = 20
	torus.ring_segments = 10
	handle.mesh = torus
	handle.material_override = WorldBuildingKit.flat_material(Color(0.94, 0.45, 0.62))
	handle.position = Vector3(0.0, 0.255, 0.0)
	handle.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	handle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_purse.add_child(handle)
	_add_prop_shadow(_purse, 0.16)


func _build_book() -> void:
	_book = Node3D.new()
	_book.name = "OpenBook"
	add_child(_book)
	_book.visible = false
	var inst: Node3D = BOOK_MODEL.instantiate() as Node3D
	if inst == null:
		return
	var aabb: AABB = ModelLibrary.bounds_of(BOOK_MODEL)
	var longest: float = maxf(maxf(aabb.size.x, aabb.size.y), aabb.size.z)
	var scale_value: float = 0.40 / maxf(longest, 0.001)
	inst.scale = Vector3.ONE * scale_value
	inst.position = Vector3(-aabb.get_center().x * scale_value,
		-aabb.position.y * scale_value, -aabb.get_center().z * scale_value)
	_book.add_child(inst)
	_flatten_materials(inst)


## Code-built ball (the vendored beach-ball GLB is CC BY 3.0; a two-tone
## sphere + band reads just as well at card size with no attribution burden,
## matching the StudentVignette ball precedent).
func _build_ball() -> void:
	_ball = Node3D.new()
	_ball.name = "Ball"
	add_child(_ball)
	_ball.visible = false
	var sphere: MeshInstance3D = MeshInstance3D.new()
	sphere.name = "BallSphere"
	var sphere_mesh: SphereMesh = SphereMesh.new()
	sphere_mesh.radius = 0.22
	sphere_mesh.height = 0.44
	sphere_mesh.radial_segments = 24
	sphere_mesh.rings = 12
	sphere.mesh = sphere_mesh
	sphere.material_override = WorldBuildingKit.flat_material(Color(0.92, 0.45, 0.12))
	sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ball.add_child(sphere)
	var band: MeshInstance3D = MeshInstance3D.new()
	band.name = "BallBand"
	var band_mesh: TorusMesh = TorusMesh.new()
	band_mesh.inner_radius = 0.185
	band_mesh.outer_radius = 0.225
	band_mesh.rings = 28
	band_mesh.ring_segments = 10
	band.mesh = band_mesh
	band.material_override = WorldBuildingKit.flat_material(Color(1.0, 0.97, 0.90))
	band.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ball.add_child(band)


func _build_cane() -> void:
	_cane = Node3D.new()
	_cane.name = "Cane"
	add_child(_cane)
	_cane.visible = false
	var shaft: MeshInstance3D = MeshInstance3D.new()
	shaft.name = "CaneShaft"
	var shaft_mesh: CylinderMesh = CylinderMesh.new()
	shaft_mesh.top_radius = 0.018
	shaft_mesh.bottom_radius = 0.022
	shaft_mesh.height = 0.88
	shaft_mesh.radial_segments = 10
	shaft.mesh = shaft_mesh
	shaft.material_override = WorldBuildingKit.flat_material(Color(0.45, 0.30, 0.16))
	shaft.position = Vector3(0.0, 0.44, 0.0)
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cane.add_child(shaft)
	var hook: MeshInstance3D = MeshInstance3D.new()
	hook.name = "CaneHook"
	var hook_mesh: TorusMesh = TorusMesh.new()
	hook_mesh.inner_radius = 0.055
	hook_mesh.outer_radius = 0.082
	hook_mesh.rings = 16
	hook_mesh.ring_segments = 8
	hook.mesh = hook_mesh
	hook.material_override = WorldBuildingKit.flat_material(Color(0.45, 0.30, 0.16))
	hook.position = Vector3(0.0, 0.90, 0.0)
	hook.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cane.add_child(hook)
	_add_prop_shadow(_cane, 0.09)


## Adult shopkeeper figure: the vendored Quaternius Casual2 rig (CC0, the
## same casting Libuacan Word Quest uses for its shopkeeper) scaled to adult
## height, playing its embedded Idle, with a code apron panel. Shown only by
## the shop scene; hidden by _hide_props everywhere else.
func _build_shopkeeper() -> void:
	_shop_fig = Node3D.new()
	_shop_fig.name = "ShopkeeperFigure"
	add_child(_shop_fig)
	_shop_fig.visible = false
	var inst: Node3D = SHOPKEEPER_MODEL.instantiate() as Node3D
	if inst == null:
		return
	var aabb: AABB = ModelLibrary.bounds_of(SHOPKEEPER_MODEL)
	var scale_value: float = 1.72 / maxf(aabb.size.y, 0.001)
	inst.scale = Vector3.ONE * scale_value
	inst.position = Vector3(-aabb.get_center().x * scale_value,
		-aabb.position.y * scale_value, -aabb.get_center().z * scale_value)
	_shop_fig.add_child(inst)
	_play_idle_on(inst)
	# Apron panel over the torso (Libuacan shopkeeper precedent).
	var apron: MeshInstance3D = MeshInstance3D.new()
	apron.name = "ShopApron"
	var apron_mesh: BoxMesh = BoxMesh.new()
	apron_mesh.size = Vector3(0.34, 0.44, 0.03)
	apron.mesh = apron_mesh
	apron.material_override = WorldBuildingKit.flat_material(Color(0.16, 0.40, 0.40))
	apron.position = Vector3(0.0, 0.98, 0.185)
	apron.rotation.x = deg_to_rad(-10.0)
	apron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shop_fig.add_child(apron)
	_add_prop_shadow(_shop_fig, 0.34)


func _show_shopkeeper(pos: Vector3, yaw: float) -> void:
	if _shop_fig == null:
		return
	_shop_fig.visible = true
	_shop_fig.position = pos
	_shop_fig.rotation.y = yaw


## Plays the Quaternius rig's embedded Idle clip (name-probed, Libuacan
## precedent); silently leaves the figure static when no clip matches.
func _play_idle_on(inst: Node3D) -> void:
	var player: AnimationPlayer = _find_animation_player(inst)
	if player == null:
		return
	for lib_name: String in player.get_animation_library_list():
		var lib: AnimationLibrary = player.get_animation_library(lib_name)
		for anim_name: String in lib.get_animation_list():
			var short_name: String = anim_name.split("|")[-1]
			if short_name != "Idle" and not short_name.ends_with("Idle"):
				continue
			for candidate: String in [anim_name, lib_name + "/" + "Idle", lib_name + "|" + "Idle"]:
				if player.has_animation(candidate):
					player.play(candidate)
					player.seek(0.7, true)
					return


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var found: AnimationPlayer = _find_animation_player(child)
		if found != null:
			return found
	return null


## Lola Nena: adult-proportioned Quaternius woman (CC0) dressed as a
## grandmother in code — grey hair cap + bun over the painted hairline,
## muted mauve dress palette, gentle forward hunch, cane held via aimed
## arms (ArmPose bone-name overrides for the Quaternius rig). Scaled to
## 1.42 m (shorter than the 1.66 m students). Native facing is +Z at yaw 0.
func _build_lola() -> void:
	_lola_fig = Node3D.new()
	_lola_fig.name = "LolaFigure"
	add_child(_lola_fig)
	_lola_fig.visible = false
	var inst: Node3D = LOLA_MODEL.instantiate() as Node3D
	if inst == null:
		return
	var aabb: AABB = ModelLibrary.bounds_of(LOLA_MODEL)
	var scale_value: float = 1.42 / maxf(aabb.size.y, 0.001)
	inst.scale = Vector3.ONE * scale_value
	inst.position = Vector3(-aabb.get_center().x * scale_value,
		-aabb.position.y * scale_value, -aabb.get_center().z * scale_value)
	_lola_fig.add_child(inst)
	_flatten_materials(inst)
	_play_idle_on(inst)
	_recolour_surfaces(inst, {
		"Hair": Color(0.82, 0.83, 0.87),
		"HairBase": Color(0.82, 0.83, 0.87),
		"Eyebrows": Color(0.70, 0.70, 0.72),
		"Shirt": Color(0.50, 0.38, 0.48),
		"LightJacket": Color(0.45, 0.34, 0.44),
		"Jacket": Color(0.50, 0.38, 0.48),
		"Pants": Color(0.42, 0.30, 0.36),
		"Shoes": Color(0.30, 0.22, 0.18),
	})
	# Grey hair cap + bun in the model's native units (children of the
	# instance inherit its scale): cap covers the painted hairline.
	var head_y: float = aabb.size.y * 0.925
	var cap: MeshInstance3D = MeshInstance3D.new()
	cap.name = "ElderHairCap"
	var cap_mesh: SphereMesh = SphereMesh.new()
	cap_mesh.radius = aabb.size.y * 0.072
	cap_mesh.height = aabb.size.y * 0.144
	cap_mesh.radial_segments = 16
	cap_mesh.rings = 10
	cap.mesh = cap_mesh
	cap.material_override = WorldBuildingKit.flat_material(Color(0.82, 0.83, 0.87))
	cap.scale = Vector3(1.08, 0.85, 1.08)
	cap.position = Vector3(0.0, head_y + aabb.size.y * 0.022, 0.0)
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.add_child(cap)
	var bun: MeshInstance3D = MeshInstance3D.new()
	bun.name = "ElderBun"
	var bun_mesh: SphereMesh = SphereMesh.new()
	bun_mesh.radius = aabb.size.y * 0.055
	bun_mesh.height = aabb.size.y * 0.11
	bun_mesh.radial_segments = 12
	bun_mesh.rings = 8
	bun.mesh = bun_mesh
	bun.material_override = WorldBuildingKit.flat_material(Color(0.82, 0.83, 0.87))
	bun.position = Vector3(0.0, head_y + aabb.size.y * 0.045, -aabb.size.y * 0.085)
	bun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.add_child(bun)
	_lola_arm_left = _attach_lola_arm(inst, "Left")
	_lola_arm_right = _attach_lola_arm(inst, "Right")
	_add_prop_shadow(_lola_fig, 0.30)


func _attach_lola_arm(inst: Node3D, side: String) -> ArmPose:
	var skeleton: Skeleton3D = ModelLibrary.find_node_of_class(inst, "Skeleton3D") as Skeleton3D
	if skeleton == null:
		return null
	var pose: ArmPose = ArmPose.new()
	pose.name = "LolaArmPose%s" % side
	pose.skeleton = skeleton
	pose.side = side
	var suffix: String = ".L" if side == "Left" else ".R"
	pose.arm_bone_name = "UpperArm" + suffix
	pose.forearm_bone_name = "LowerArm" + suffix
	pose.hand_bone_name = "MiddleHand" + suffix
	pose.active_pose = false
	inst.add_child(pose)
	return pose


func _aim_lola_arm(side: String, target_world: Vector3, forearm_only: bool = false) -> void:
	var pose: ArmPose = _lola_arm_left if side == "Left" else _lola_arm_right
	if pose == null:
		return
	pose.target_world = target_world
	pose.forearm_only = forearm_only
	pose.active_pose = true


func _show_lola(pos: Vector3, face_yaw: float) -> void:
	if _lola_fig == null:
		return
	_lola_fig.visible = true
	_lola_fig.position = pos
	# Gentle forward hunch from the feet (yaw applied first, then pitch).
	_lola_fig.rotation = Vector3(0.07, face_yaw, 0.0)


## Three small goods spheres sitting on the shop counter (stage-space).
func _build_goods() -> void:
	_goods = Node3D.new()
	_goods.name = "ShopGoods"
	add_child(_goods)
	_goods.visible = false
	var spots: Array = [
		[Vector3(-0.20, 0.56, 0.32), Color(0.92, 0.45, 0.12)],
		[Vector3(-0.20, 0.66, 0.32), Color(0.98, 0.75, 0.25)],
		[Vector3(0.20, 0.56, 0.34), Color(0.30, 0.68, 0.36)],
	]
	for entry: Array in spots:
		var sphere: MeshInstance3D = MeshInstance3D.new()
		sphere.name = "GoodsSphere"
		var mesh: SphereMesh = SphereMesh.new()
		mesh.radius = 0.055
		mesh.height = 0.11
		mesh.radial_segments = 14
		mesh.rings = 8
		sphere.mesh = mesh
		sphere.material_override = WorldBuildingKit.flat_material(entry[1] as Color)
		sphere.position = entry[0] as Vector3
		sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_goods.add_child(sphere)


func _build_bin() -> void:
	_bin = Node3D.new()
	_bin.name = "TrashBin"
	add_child(_bin)
	_bin.visible = false
	var body: MeshInstance3D = MeshInstance3D.new()
	body.name = "BinBody"
	var body_mesh: CylinderMesh = CylinderMesh.new()
	body_mesh.top_radius = 0.17
	body_mesh.bottom_radius = 0.13
	body_mesh.height = 0.38
	body_mesh.radial_segments = 20
	body_mesh.rings = 3
	body.mesh = body_mesh
	body.material_override = WorldBuildingKit.flat_material(BIN_BODY)
	body.position = Vector3(0.0, 0.19, 0.0)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bin.add_child(body)

	var band: MeshInstance3D = MeshInstance3D.new()
	band.name = "BinBand"
	var band_mesh: CylinderMesh = CylinderMesh.new()
	band_mesh.top_radius = 0.165
	band_mesh.bottom_radius = 0.165
	band_mesh.height = 0.05
	band_mesh.radial_segments = 20
	band.mesh = band_mesh
	band.material_override = WorldBuildingKit.flat_material(BIN_DARK)
	band.position = Vector3(0.0, 0.07, 0.0)
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bin.add_child(band)

	var rim: MeshInstance3D = MeshInstance3D.new()
	rim.name = "BinRim"
	var rim_mesh: TorusMesh = TorusMesh.new()
	rim_mesh.inner_radius = 0.145
	rim_mesh.outer_radius = 0.175
	rim_mesh.rings = 18
	rim_mesh.ring_segments = 8
	rim.mesh = rim_mesh
	rim.material_override = WorldBuildingKit.flat_material(BIN_DARK)
	rim.position = Vector3(0.0, 0.38, 0.0)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bin.add_child(rim)

	var lid: MeshInstance3D = MeshInstance3D.new()
	lid.name = "BinLid"
	var lid_mesh: CylinderMesh = CylinderMesh.new()
	lid_mesh.top_radius = 0.175
	lid_mesh.bottom_radius = 0.175
	lid_mesh.height = 0.035
	lid_mesh.radial_segments = 20
	lid.mesh = lid_mesh
	lid.material_override = WorldBuildingKit.flat_material(BIN_LID)
	lid.position = Vector3(-0.20, 0.42, 0.0)
	lid.rotation.z = deg_to_rad(-58.0)
	lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bin.add_child(lid)

	var pedal: MeshInstance3D = MeshInstance3D.new()
	pedal.name = "BinPedal"
	var pedal_mesh: BoxMesh = BoxMesh.new()
	pedal_mesh.size = Vector3(0.14, 0.035, 0.08)
	pedal.mesh = pedal_mesh
	pedal.material_override = WorldBuildingKit.flat_material(BIN_DARK)
	pedal.position = Vector3(0.0, 0.02, 0.14)
	pedal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bin.add_child(pedal)
	_add_prop_shadow(_bin, 0.20)


func _build_table() -> void:
	_table = Node3D.new()
	_table.name = "ReadingTable"
	add_child(_table)
	_table.visible = false
	var top: MeshInstance3D = MeshInstance3D.new()
	top.name = "TableTop"
	var top_mesh: BoxMesh = BoxMesh.new()
	top_mesh.size = Vector3(0.58, 0.05, 0.40)
	top.mesh = top_mesh
	top.material_override = WorldBuildingKit.flat_material(TABLE_WOOD)
	top.position = Vector3(0.0, 0.48, 0.0)
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_table.add_child(top)
	for x: float in [-0.23, 0.23]:
		for z: float in [-0.15, 0.15]:
			var leg: MeshInstance3D = MeshInstance3D.new()
			leg.name = "TableLeg"
			var leg_mesh: BoxMesh = BoxMesh.new()
			leg_mesh.size = Vector3(0.05, 0.48, 0.05)
			leg.mesh = leg_mesh
			leg.material_override = WorldBuildingKit.flat_material(TABLE_WOOD.darkened(0.18))
			leg.position = Vector3(x, 0.24, z)
			leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_table.add_child(leg)


func _build_motion() -> void:
	_motion = Node3D.new()
	_motion.name = "ThrowMotion"
	add_child(_motion)
	_motion.visible = false
	for index: int in 5:
		var dot: MeshInstance3D = MeshInstance3D.new()
		dot.name = "MotionDot%d" % (index + 1)
		var mesh: SphereMesh = SphereMesh.new()
		mesh.radius = 0.022
		mesh.height = 0.044
		mesh.radial_segments = 10
		mesh.rings = 6
		dot.mesh = mesh
		dot.material_override = WorldBuildingKit.flat_material(Color(1.0, 0.94, 0.72))
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_motion.add_child(dot)


func _add_prop_shadow(holder: Node3D, radius: float) -> void:
	var disc: MeshInstance3D = MeshInstance3D.new()
	disc.name = "PropShadow"
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.01
	mesh.radial_segments = 18
	disc.mesh = mesh
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.10, 0.06, 0.03, 0.20)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material_override = mat
	disc.position = Vector3(0.0, 0.012, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(disc)


func _build_platform() -> void:
	_platform = Node3D.new()
	_platform.name = "StagePlatform"
	add_child(_platform)
	var radius: float = 1.42 if _wide else 1.30
	var base: MeshInstance3D = MeshInstance3D.new()
	base.name = "PlatformBase"
	var base_mesh: CylinderMesh = CylinderMesh.new()
	base_mesh.top_radius = radius
	base_mesh.bottom_radius = radius * 0.94
	base_mesh.height = 0.10
	base_mesh.radial_segments = 40
	base.mesh = base_mesh
	base.material_override = WorldBuildingKit.flat_material(PLATFORM_EDGE)
	base.position = Vector3(0.0, -0.07, 0.0)
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_platform.add_child(base)

	var top: MeshInstance3D = MeshInstance3D.new()
	top.name = "PlatformTop"
	var top_mesh: CylinderMesh = CylinderMesh.new()
	top_mesh.top_radius = radius * 0.97
	top_mesh.bottom_radius = radius * 0.97
	top_mesh.height = 0.04
	top_mesh.radial_segments = 40
	top.mesh = top_mesh
	top.material_override = WorldBuildingKit.flat_material(PLATFORM_TOP)
	top.position = Vector3(0.0, -0.02, 0.0)
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_platform.add_child(top)

	var rim: MeshInstance3D = MeshInstance3D.new()
	rim.name = "PlatformRim"
	var rim_mesh: TorusMesh = TorusMesh.new()
	rim_mesh.inner_radius = radius * 0.955
	rim_mesh.outer_radius = radius * 1.005
	rim_mesh.rings = 40
	rim_mesh.ring_segments = 8
	rim.mesh = rim_mesh
	rim.material_override = WorldBuildingKit.flat_material(PLATFORM_RIM)
	rim.position = Vector3(0.0, -0.035, 0.0)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_platform.add_child(rim)


# -----------------------------------------------------------------------------
# Material helpers (instance overrides only; imported materials untouched)
# -----------------------------------------------------------------------------

func _recolour_surfaces(node: Node, mapping: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for s: int in mi.mesh.get_surface_count():
				var mat: Material = mi.mesh.surface_get_material(s)
				var mat_name: String = str(mat.get("resource_name")) if mat != null else ""
				if mapping.has(mat_name):
					var painted: StandardMaterial3D = StandardMaterial3D.new()
					painted.albedo_color = mapping[mat_name] as Color
					painted.roughness = 0.8
					painted.metallic = 0.0
					mi.set_surface_override_material(s, painted)
	for child: Node in node.get_children():
		_recolour_surfaces(child, mapping)


func _flatten_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for s: int in mi.mesh.get_surface_count():
				var mat: Material = mi.mesh.surface_get_material(s)
				if mat is StandardMaterial3D:
					var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.metallic = 0.0
					dup.roughness = 0.9
					mi.set_surface_override_material(s, dup)
	for child: Node in node.get_children():
		_flatten_materials(child)
