extends Node
## TEST-ONLY. Guards the two-character selection contract and the 3D spawn mapping.
##
## WHAT THIS PROVES
##   * CharacterProfiles offers exactly Boy and Girl. Ranger and Mage are not selectable,
##     and legacy/unknown saved ids resolve to a valid playable character.
##   * CharacterSelect restores a legacy id onto the Boy card instead of leaving both
##     cards unselected, and exposes no Ranger/Mage control.
##   * The production VillageWorld spawns the correct Kenney skin for each choice.
##   * Both choices load the same shared 58-bone rig, the idle/run/jump clips, the same
##     collision capsule and the same Player3D movement path.
##   * The Girl has a separate, non-empty 3D hair mesh attached to the Head bone, reaches
##     below the head to the upper back, and keeps tracking that bone while moving and
##     jumping. The Boy has no added hair geometry.
##
## WHAT THIS DOES NOT PROVE
##   A human visual review of the face or outfit, or exact clipping against every animated
##   pose. The capture tool and the inspected PNGs cover that separately. It also does not
##   prove Android touch hardware behaviour; the synthetic touch suite and APK checks are
##   reported separately.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest \
##       res://scenes/ui/test_character_harness.tscn

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const CHARACTER_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"

var _checks: int = 0
var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	Engine.max_fps = 60
	_save = TestSaveGuard.new("test_character_selection")
	print("== character selection: roster, legacy fallback and 3D spawn ==")
	await get_tree().process_frame

	_test_roster()
	await _test_character_select_legacy()
	await _test_spawn("boy", "kenney_school_boy_v2", "")
	await _test_spawn("girl", "kenney_school_girl_v2", "girl_long")
	_finish()


func _test_roster() -> void:
	print("")
	print("-- roster and resolution --")
	var ids: Array[String] = []
	for entry: Dictionary in CharacterProfiles.ROSTER:
		ids.append(str(entry["id"]))
	_check(ids.size() == 2, "the roster has exactly two characters (got %s)" % str(ids))
	_check(ids.has("boy"), "Boy is in the roster")
	_check(ids.has("girl"), "Girl is in the roster")
	_check(not ids.has("kaykit_ranger") and not ids.has("ranger"), "Ranger is not selectable")
	_check(not ids.has("kaykit_mage") and not ids.has("mage"), "Mage is not selectable")

	_check(CharacterProfiles.normalize_id("boy") == "boy", "boy resolves to boy")
	_check(CharacterProfiles.normalize_id("Girl") == "girl", "Girl resolves case-insensitively")
	_check(CharacterProfiles.normalize_id("kaykit_ranger") == "boy", "Ranger saves fall back to Boy")
	_check(CharacterProfiles.normalize_id("kaykit_mage") == "boy", "Mage saves fall back to Boy")
	_check(CharacterProfiles.normalize_id("girl_1") == "girl", "legacy girl_1 resolves to Girl")
	_check(CharacterProfiles.normalize_id("not-a-character") == "boy", "unknown ids fall back to Boy")
	_check(not CharacterProfiles.is_playable("kaykit_ranger"), "is_playable rejects Ranger")
	_check(not CharacterProfiles.is_playable("kaykit_mage"), "is_playable rejects Mage")

	var boy: Dictionary = CharacterProfiles.appearance("boy")
	var girl: Dictionary = CharacterProfiles.appearance("girl")
	_check(str(boy["model"]) == "kenney_medium", "Boy uses the shared Kenney mesh")
	_check(str(girl["model"]) == "kenney_medium", "Girl uses the shared Kenney mesh")
	_check(str(boy["skin"]) == "kenney_school_boy_v2", "Boy uses the School Uniform V2 skin")
	_check(str(girl["skin"]) == "kenney_school_girl_v2", "Girl uses the School Uniform V2 skin")
	_check(str(boy["hair"]) == "", "Boy adds no separate hair geometry")
	_check(str(girl["hair"]) == "girl_long", "Girl requests the long 3D hair layer")
	_check(is_equal_approx(float(boy["scale"]), 0.45), "Boy keeps the measured 0.45 scale")
	_check(is_equal_approx(float(girl["scale"]), 0.45), "Girl keeps the measured 0.45 scale")

	_check(ModelLibrary.character(str(boy["model"])) != null, "the Boy model loads")
	_check(ModelLibrary.character(str(girl["model"])) != null, "the Girl model loads")
	_check(ModelLibrary.skin(str(boy["skin"])) != null, "the Boy skin loads")
	_check(ModelLibrary.skin(str(girl["skin"])) != null, "the Girl skin loads")
	# The earlier Kenney skins stay registered when the profiles switch to the uniform:
	# a profile that wants the plain skater look back must not break on a missing key.
	_check(ModelLibrary.skin("kenney_skater_male") != null, "the original male skin is still registered")
	_check(ModelLibrary.skin("kenney_skater_girl") != null, "the original girl skin is still registered")
	_check(
		ModelLibrary.skin(str(boy["skin"])) != ModelLibrary.skin(str(girl["skin"])),
		"Boy and Girl use different skin textures"
	)
	_check(
		ModelLibrary.animation_sources("kenney_medium").size() == 3,
		"the shared rig ships idle, run and jump animation sources"
	)


func _test_character_select_legacy() -> void:
	print("")
	print("-- CharacterSelect with a legacy Ranger save --")
	GameState.reset_progress()
	GameState.set_profile("Legacy", "kaykit_ranger")
	var screen: Control = (load(CHARACTER_SELECT_SCENE) as PackedScene).instantiate() as Control
	_check(screen != null, "CharacterSelect.tscn loads")
	if screen == null:
		return
	add_child(screen)
	await _frames(3)

	_check(str(screen.get("_selected_id")) == "boy", "the legacy Ranger id restores onto Boy")
	var states: Dictionary = screen.get("_selection_state") as Dictionary
	_check(bool(states.get("boy", false)), "Boy is visibly selected")
	_check(not bool(states.get("girl", false)), "Girl is not selected")
	_check(
		screen.find_child("RangerButton", true, false) == null,
		"CharacterSelect has no Ranger button"
	)
	_check(
		screen.find_child("MageButton", true, false) == null,
		"CharacterSelect has no Mage button"
	)
	_check(screen.find_child("BoyButton", true, false) != null, "CharacterSelect has a Boy button")
	_check(screen.find_child("GirlButton", true, false) != null, "CharacterSelect has a Girl button")
	screen.queue_free()
	await _frames(3)


func _test_spawn(character_id: String, expected_skin: String, expected_hair: String) -> void:
	print("")
	print("-- production VillageWorld spawns %s --" % CharacterProfiles.display_name(character_id))
	GameState.reset_progress()
	GameState.set_profile("Tester", character_id)
	var packed: PackedScene = load(VILLAGE_SCENE) as PackedScene
	_check(packed != null, "VillageWorld.tscn loads")
	if packed == null:
		return
	var world: VillageWorld = packed.instantiate() as VillageWorld
	_check(world != null, "the scene root is a VillageWorld")
	if world == null:
		return
	add_child(world)
	# Long enough to finish the world build, land from the 1 m spawn drop and resolve idle.
	await _frames(45)

	var player: Player3D = world.get_node_or_null("Player") as Player3D
	_check(player != null, "the production Player exists")
	if player == null:
		world.queue_free()
		await _frames(3)
		return

	_check(player.character_key == "kenney_medium", "%s uses the shared Kenney model" % character_id)
	_check(player.skin_key == expected_skin, "%s uses skin '%s' (got '%s')" % [
		character_id, expected_skin, player.skin_key,
	])
	_check(player.hair_style == expected_hair, "%s uses hair '%s' (got '%s')" % [
		character_id, expected_hair, player.hair_style,
	])
	_check(is_equal_approx(player.model_scale, 0.45), "%s keeps the 0.45 scale" % character_id)

	var expected_texture: Texture2D = ModelLibrary.skin(expected_skin)
	var textured: int = 0
	var meshes: Array[Node] = player.find_children("*", "MeshInstance3D", true, false)
	for node: Node in meshes:
		var mesh: MeshInstance3D = node as MeshInstance3D
		var material: StandardMaterial3D = null
		if mesh != null:
			material = mesh.material_override as StandardMaterial3D
		if material != null and material.albedo_texture == expected_texture:
			textured += 1
	_check(textured > 0, "%s applies the expected skin to %d mesh(es)" % [character_id, textured])

	var skeleton: Skeleton3D = ModelLibrary.find_node_of_class(player, "Skeleton3D") as Skeleton3D
	var hair_attachment: BoneAttachment3D = player.find_child(
		"HairAttachment", true, false
	) as BoneAttachment3D
	if expected_hair == "":
		_check(hair_attachment == null, "%s has no Head hair attachment" % character_id)
		_check(
			player.find_child("GirlHair", true, false) == null,
			"%s has no separate Girl hair node" % character_id
		)
	else:
		_check(hair_attachment != null, "%s has a Head hair attachment" % character_id)
	if hair_attachment != null:
		_check(hair_attachment.bone_name == "Head", "%s hair is bound to the Head bone" % character_id)
		var hair: Node3D = hair_attachment.find_child("GirlHair", false, false) as Node3D
		_check(hair != null, "%s has the separate GirlHair scene" % character_id)
		var hair_mesh: MeshInstance3D = hair_attachment.find_child(
			"HairMesh", true, false
		) as MeshInstance3D
		_check(hair_mesh != null, "%s has a real hair MeshInstance3D" % character_id)
		if hair_mesh != null and hair_mesh.mesh != null:
			_check(hair_mesh.mesh.get_surface_count() > 0, "%s hair mesh has geometry" % character_id)
			if skeleton != null:
				var head_world: Vector3 = _head_world(skeleton)
				var hair_bounds: AABB = hair_mesh.global_transform * hair_mesh.get_aabb()
				_check(
					hair_bounds.size.y > 0.50,
					"%s hair spans more than half a metre (%.2f m)" % [
						character_id, hair_bounds.size.y,
					]
				)
				_check(
					hair_bounds.end.y > head_world.y + 0.30,
					"%s hair covers the crown (top %.2f, head %.2f)" % [
						character_id, hair_bounds.end.y, head_world.y,
					]
				)
				_check(
					hair_bounds.position.y < head_world.y - 0.20,
					"%s hair reaches the upper back (bottom %.2f, head %.2f)" % [
						character_id, hair_bounds.position.y, head_world.y,
					]
				)
				_check(
					hair_attachment.global_position.distance_to(head_world) < 0.02,
					"%s hair attachment sits on the measured head joint (%.3f m)" % [
						character_id,
						hair_attachment.global_position.distance_to(head_world),
					]
				)

	var backpack_attachment: BoneAttachment3D = player.find_child(
		"BackpackAttachment", true, false
	) as BoneAttachment3D
	_check(backpack_attachment != null, "%s has a backpack attachment" % character_id)
	if backpack_attachment != null:
		_check(
			backpack_attachment.bone_name == "UpperChest",
			"%s backpack is bound to the UpperChest bone" % character_id
		)
		var backpack: Node3D = backpack_attachment.find_child(
			"CharacterBackpack", false, false
		) as Node3D
		_check(backpack != null, "%s has the shared backpack scene" % character_id)
		if backpack != null:
			var pack_mesh: MeshInstance3D = backpack.find_child(
				"PackBody", true, false
			) as MeshInstance3D
			_check(pack_mesh != null and pack_mesh.mesh != null, "%s has a real backpack mesh" % character_id)
			var strap: MeshInstance3D = backpack.find_child(
				"StrapLeft", true, false
			) as MeshInstance3D
			_check(strap != null and strap.mesh != null, "%s has a backpack shoulder strap" % character_id)

	if character_id == "girl":
		var sombrero_attachment: BoneAttachment3D = player.find_child(
			"SombreroAttachment", true, false
		) as BoneAttachment3D
		_check(sombrero_attachment != null, "%s has a sombrero attachment" % character_id)
		if sombrero_attachment != null:
			_check(
				sombrero_attachment.bone_name == "Head",
				"%s sombrero is bound to the Head bone" % character_id
			)
			var sombrero: Node3D = sombrero_attachment.find_child(
				"CharacterSombrero", false, false
			) as Node3D
			_check(sombrero != null, "%s has the shared sombrero scene" % character_id)
			if sombrero != null:
				var brim: MeshInstance3D = sombrero.find_child("Brim", true, false) as MeshInstance3D
				var crown: MeshInstance3D = sombrero.find_child("Crown", true, false) as MeshInstance3D
				_check(brim != null and brim.mesh != null, "%s has a sombrero brim" % character_id)
				_check(crown != null and crown.mesh != null, "%s has a sombrero crown" % character_id)
	else:
		var cap_attachment: BoneAttachment3D = player.find_child(
			"BaseballCapAttachment", true, false
		) as BoneAttachment3D
		_check(cap_attachment != null, "%s has a baseball cap attachment" % character_id)
		if cap_attachment != null:
			_check(
				cap_attachment.bone_name == "Head",
				"%s baseball cap is bound to the Head bone" % character_id
			)
			var cap: Node3D = cap_attachment.find_child(
				"CharacterBaseballCap", false, false
			) as Node3D
			_check(cap != null, "%s has the baseball cap scene" % character_id)
			if cap != null:
				var cap_crown: MeshInstance3D = cap.find_child("Crown", true, false) as MeshInstance3D
				var cap_brim: MeshInstance3D = cap.find_child("Brim", true, false) as MeshInstance3D
				var cap_emblem: MeshInstance3D = cap.find_child("Emblem", true, false) as MeshInstance3D
				_check(cap_crown != null and cap_crown.mesh != null, "%s has a cap crown" % character_id)
				_check(cap_brim != null and cap_brim.mesh != null, "%s has a cap brim" % character_id)
				_check(cap_emblem != null and cap_emblem.mesh != null, "%s has a cap emblem" % character_id)
	var anim: AnimationPlayer = player.find_child("PrototypeAnimPlayer", true, false) as AnimationPlayer
	_check(anim != null, "%s has an AnimationPlayer" % character_id)
	if anim != null:
		_check(_has_clip(anim, "Idle"), "%s has an idle clip" % character_id)
		_check(_has_clip(anim, "Run"), "%s has a run clip" % character_id)
		_check(_has_clip(anim, "Jump"), "%s has a jump clip" % character_id)
		_check(_has_clip(anim, "Walk"), "%s has the synthesized walk clip" % character_id)
	var resolution: Dictionary = player.clip_resolution()
	_check(str(resolution["idle"]) != "-", "%s resolves its idle state" % character_id)
	_check(str(resolution["run"]) != "-", "%s resolves its run state" % character_id)
	_check(str(resolution["jump"]) != "-", "%s resolves its jump state" % character_id)

	var capsule: CapsuleShape3D = null
	var shape_node: CollisionShape3D = player.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node != null:
		capsule = shape_node.shape as CapsuleShape3D
	_check(capsule != null, "%s keeps the shared collision shape" % character_id)
	if capsule != null:
		_check(is_equal_approx(capsule.radius, 0.35), "%s keeps the 0.35 m capsule radius" % character_id)
		_check(is_equal_approx(capsule.height, 1.7), "%s keeps the 1.7 m capsule height" % character_id)

	# The shared Player3D movement path must work for both characters. Drive the real
	# move_up action: VillageWorld rebuilds external_direction from its touch pad every
	# physics frame, so writing that field directly here would be overwritten immediately.
	var start: Vector3 = player.global_position
	Input.action_press("move_up")
	await _frames(24)
	var moving_speed: float = player.planar_speed()
	var moving_clip: String = player.current_clip()
	var travelled: float = player.global_position.distance_to(start)
	Input.action_release("move_up")
	_check(moving_speed > 1.0, "%s moves through the shared controller (%.2f m/s)" % [
		character_id, moving_speed,
	])
	_check(travelled > 0.2, "%s changed position (%.2f m)" % [character_id, travelled])
	_check(
		not _short_clip(moving_clip).contains("Idle"),
		"%s swaps out of idle while moving (clip '%s')" % [character_id, moving_clip]
	)
	await _frames(40)
	_check(player.planar_speed() < 0.2, "%s comes to rest after release" % character_id)

	if hair_attachment != null and skeleton != null:
		var moving_error: float = hair_attachment.global_position.distance_to(_head_world(skeleton))
		_check(
			moving_error < 0.02,
			"%s hair still tracks the Head joint after moving (%.3f m)" % [
				character_id, moving_error,
			]
		)
		var before_turn: Vector3 = hair_attachment.global_transform.basis.z
		player.rotation.y += PI * 0.5
		await _frames(3)
		var turned: float = before_turn.angle_to(hair_attachment.global_transform.basis.z)
		_check(turned > 0.5, "%s hair turns with the avatar (%.2f rad)" % [character_id, turned])

		player.request_jump()
		await _frames(6)
		_check(player.is_airborne(), "%s can jump while wearing the hair layer" % character_id)
		var jump_error: float = hair_attachment.global_position.distance_to(_head_world(skeleton))
		_check(
			jump_error < 0.02,
			"%s hair still tracks the Head joint in mid-air (%.3f m)" % [
				character_id, jump_error,
			]
		)
		await _frames(70)

	world.queue_free()
	await _frames(4)


func _head_world(skeleton: Skeleton3D) -> Vector3:
	var head: int = skeleton.find_bone("Head")
	if head < 0:
		return Vector3.ZERO
	return skeleton.global_transform * skeleton.get_bone_global_pose(head).origin


func _has_clip(player: AnimationPlayer, short_name: String) -> bool:
	for clip: StringName in player.get_animation_list():
		if _short_clip(String(clip)) == short_name:
			return true
	return false


func _short_clip(clip: String) -> String:
	var separator: int = clip.rfind("|")
	return clip if separator < 0 else clip.substr(separator + 1)


func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().process_frame


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % message)
		return
	_failures += 1
	print("  FAIL  %s" % message)


func _finish() -> void:
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	print("test_character_selection: %d check(s), %d failure(s)." % [_checks, _failures])
	get_tree().quit(0 if _failures == 0 else 1)
