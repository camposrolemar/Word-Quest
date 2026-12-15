class_name ArmPose
extends Node
## Holds one arm aimed at a world-space target over the looping Idle
## animation. Generalized from the Gym Word Hunt guide pose
## (`gym_word_hunt.gd` GuideArmPose): Idle keys the whole arm chain every
## frame, so this node runs after the AnimationPlayer (process_priority 1)
## and re-aims the chain by composing a local delta onto the running pose.
## Reads the shared rig and writes bone poses only; no model/clip changes.
## The target is converted world -> skeleton space each frame, so close
## targets (own chest, a held book) stay correct under avatar yaw/scale.

## Set before or after entering the tree; bones resolve in _ready.
var skeleton: Skeleton3D = null
## "Left" or "Right" — resolves <side>Arm / <side>ForeArm / <side>Hand.
var side: String = "Left"
## Optional full bone-name overrides for non-Kenney rigs (e.g. Quaternius:
## "UpperArm.L" / "LowerArm.L" / "MiddleHand.L"). Empty = legacy Kenney
## names derived from `side`, so existing consumers are unchanged.
var arm_bone_name: String = ""
var forearm_bone_name: String = ""
var hand_bone_name: String = ""
## World-space aim target for the hand chain.
var target_world: Vector3 = Vector3.ZERO
## Master switch: when false the node does nothing (Idle pose shows through).
var active_pose: bool = true
## When true, only the forearm→hand segment is aimed (gesture poses where the
## upper arm should stay in its idle position).
var forearm_only: bool = false

var _arm: int = -1
var _forearm: int = -1
var _hand: int = -1


func _ready() -> void:
	process_priority = 1
	if skeleton != null:
		_arm = skeleton.find_bone(arm_bone_name) if not arm_bone_name.is_empty() else skeleton.find_bone(side + "Arm")
		_forearm = skeleton.find_bone(forearm_bone_name) if not forearm_bone_name.is_empty() else skeleton.find_bone(side + "ForeArm")
		_hand = skeleton.find_bone(hand_bone_name) if not hand_bone_name.is_empty() else skeleton.find_bone(side + "Hand")


func _process(_delta: float) -> void:
	if not active_pose:
		return
	if skeleton == null or not is_instance_valid(skeleton):
		return
	if _arm < 0 or _forearm < 0 or _hand < 0:
		return
	if not forearm_only:
		_aim(_arm, _forearm)
		skeleton.force_update_all_bone_transforms()
	_aim(_forearm, _hand)


## Rotates one bone so the segment toward `child` points at the target,
## expressed as a local delta so it composes with the running Idle pose.
func _aim(bone: int, child: int) -> void:
	var bone_global: Transform3D = skeleton.get_bone_global_pose(bone)
	var dir_now: Vector3 = (skeleton.get_bone_global_pose(child).origin
		- bone_global.origin).normalized()
	var target_skel: Vector3 = skeleton.global_transform.affine_inverse() * target_world
	var dir_want: Vector3 = (target_skel - bone_global.origin).normalized()
	if dir_now.is_zero_approx() or dir_want.is_zero_approx():
		return
	var world_delta: Quaternion = Quaternion(dir_now, dir_want)
	var local_delta: Quaternion = (bone_global.basis.inverse()
		* Basis(world_delta) * bone_global.basis).get_rotation_quaternion()
	var pose: Quaternion = skeleton.get_bone_pose_rotation(bone)
	skeleton.set_bone_pose_rotation(bone, (pose * local_delta).normalized())
