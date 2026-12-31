extends Node
class_name MotionService

@export var blend_speed: float = 9.0

var _rig: VRMRig
var _expression_service: ExpressionService
var _idle_breathing: IdleBreathing
var _gesture: ProceduralGesture
var _hand_pose: HandPose
var _keyframe_player: KeyframePlayer
var _remaining_duration: float = 0.0
var _active_motion: String = "idle"
var _current_offsets: Dictionary = {} # bone_name -> Vector3 euler
var _current_root_offset: Vector3 = Vector3.ZERO
var _current_root_rot: Vector3 = Vector3.ZERO
var _managed_bones: Array[String] = []
var _custom_pose_bones: Dictionary = {} # bone_name -> Vector3 euler rad
var _custom_left_hand: String = ""
var _custom_right_hand: String = ""
var _custom_pose_timer: float = -1.0

const BODY_BONES := [
	"Hips", "Spine", "Chest", "UpperChest", "Neck",
	"LeftShoulder", "RightShoulder",
	"LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
	"RightUpperLeg", "RightLowerLeg", "RightFoot"
]

func setup(rig: VRMRig, expression_service: ExpressionService = null) -> void:
	_rig = rig
	_expression_service = expression_service
	_idle_breathing = get_node_or_null("IdleBreathing") as IdleBreathing
	_gesture = get_node_or_null("ProceduralGesture") as ProceduralGesture
	_hand_pose = get_node_or_null("HandPose") as HandPose
	_keyframe_player = get_node_or_null("KeyframePlayer") as KeyframePlayer
	_managed_bones.clear()
	_managed_bones.append_array(BODY_BONES)
	if _hand_pose != null:
		_managed_bones.append_array(HandPose.get_bone_names())
	_remaining_duration = 0.0
	_active_motion = "idle"
	_current_offsets.clear()
	_current_root_offset = Vector3.ZERO
	_current_root_rot = Vector3.ZERO
	_custom_pose_bones.clear()
	_custom_left_hand = ""
	_custom_right_hand = ""
	_custom_pose_timer = -1.0

func play_motion(motion_name: String, duration: float = 0.0) -> void:
	print("utsei/body: motion=%s duration=%.2f" % [motion_name, duration])
	clear_pose()
	if _keyframe_player != null:
		_keyframe_player.stop()
	_active_motion = motion_name
	_remaining_duration = maxf(duration, 0.0)
	if _rig != null and _rig.has_animation(motion_name):
		_rig.animation_player.play(motion_name)
		if _gesture != null:
			_gesture.stop()
		return
	if _gesture != null:
		_gesture.play(motion_name, duration)

func play_animation(keyframes: Array, loop: bool = false, anim_name: String = "custom") -> void:
	print("utsei/body: animation='%s' keyframes=%d loop=%s" % [anim_name, keyframes.size(), loop])
	clear_pose()
	if _gesture != null:
		_gesture.stop()
	_active_motion = anim_name
	_remaining_duration = 0.0
	if _keyframe_player != null:
		_keyframe_player.play(keyframes, loop)

func set_pose(bones_deg: Dictionary, left_hand: String = "", right_hand: String = "", duration: float = 3.0) -> void:
	print("utsei/body: pose bones=%d left=%s right=%s duration=%.2f" % [bones_deg.size(), left_hand, right_hand, duration])
	if _gesture != null:
		_gesture.stop()
	if _keyframe_player != null:
		_keyframe_player.stop()
	_active_motion = "custom_pose"
	_custom_pose_bones.clear()
	for bone_name in bones_deg.keys():
		var val = bones_deg[bone_name]
		if val is Array and val.size() >= 3:
			_custom_pose_bones[str(bone_name)] = Vector3(
				deg_to_rad(float(val[0])),
				deg_to_rad(float(val[1])),
				deg_to_rad(float(val[2]))
			)
		elif val is Vector3:
			_custom_pose_bones[str(bone_name)] = Vector3(
				deg_to_rad(val.x),
				deg_to_rad(val.y),
				deg_to_rad(val.z)
			)
	_custom_left_hand = left_hand if HandPose.is_valid_preset(left_hand) else ""
	_custom_right_hand = right_hand if HandPose.is_valid_preset(right_hand) else ""
	_custom_pose_timer = duration if duration > 0.0 else 3.0

func clear_pose() -> void:
	_custom_pose_bones.clear()
	_custom_left_hand = ""
	_custom_right_hand = ""
	_custom_pose_timer = -1.0

func stop_motion() -> void:
	_active_motion = "idle"
	_remaining_duration = 0.0
	clear_pose()
	if _keyframe_player != null:
		_keyframe_player.stop()
	if _rig != null and _rig.has_animation("idle"):
		_rig.animation_player.play("idle")
	if _gesture != null:
		_gesture.stop()

func _process(delta: float) -> void:
	if _custom_pose_timer >= 0.0:
		_custom_pose_timer -= delta
		if _custom_pose_timer <= 0.0:
			stop_motion()
	elif _remaining_duration > 0.0:
		_remaining_duration -= delta
		if _remaining_duration <= 0.0:
			stop_motion()

	if _rig == null or _rig.skeleton == null:
		return

	var base_offsets := _idle_breathing.sample(delta) if _idle_breathing != null else {}
	var motion_data := {}
	if _keyframe_player != null and _keyframe_player.is_active():
		motion_data = _keyframe_player.sample(delta)
	elif _gesture != null:
		motion_data = _gesture.sample(delta)

	var expr_trigger := str(motion_data.get("expression", ""))
	if not expr_trigger.is_empty() and _expression_service != null:
		_expression_service.set_expression(expr_trigger, 0.9)

	var gesture_weight: float = float(motion_data.get("weight", 1.0))
	var overrides: Dictionary = motion_data.get("overrides", {})
	var additive: Dictionary = motion_data.get("additive", {})
	var left_hand_preset := _custom_left_hand if not _custom_left_hand.is_empty() else str(motion_data.get("left_hand", "relaxed"))
	var right_hand_preset := _custom_right_hand if not _custom_right_hand.is_empty() else str(motion_data.get("right_hand", "relaxed"))
	var hand_offsets := _hand_pose.sample(delta, left_hand_preset, right_hand_preset) if _hand_pose != null else {}
	var alpha := clampf(delta * blend_speed, 0.0, 1.0)

	for bone_name in _managed_bones:
		var bone_idx := _rig.get_bone_idx(bone_name)
		if bone_idx < 0:
			continue
		var target_euler: Vector3 = base_offsets.get(bone_name, hand_offsets.get(bone_name, Vector3.ZERO))
		if _custom_pose_bones.has(bone_name):
			target_euler = _custom_pose_bones[bone_name]
		else:
			if overrides.has(bone_name):
				target_euler = target_euler.lerp(overrides[bone_name], gesture_weight)
			if additive.has(bone_name):
				target_euler += additive[bone_name]
		var prev_euler: Vector3 = _current_offsets.get(bone_name, target_euler)
		var next_euler := prev_euler.lerp(target_euler, alpha)
		_current_offsets[bone_name] = next_euler
		_rig.set_bone_skeleton_offset(bone_idx, next_euler)

	var target_root_offset: Vector3 = motion_data.get("root_offset", Vector3.ZERO)
	var target_root_rot: Vector3 = motion_data.get("root_rotation", Vector3.ZERO)
	# Snappier blend for airborne flips/jumps so 360-degree spins feel crisp and athletic.
	var root_alpha := clampf(delta * 18.0, 0.0, 1.0)
	_current_root_offset = _current_root_offset.lerp(target_root_offset, root_alpha)
	_current_root_rot = _current_root_rot.lerp(target_root_rot, root_alpha)
	_rig.set_root_motion(_current_root_offset, _current_root_rot)
