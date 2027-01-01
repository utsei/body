extends Node
class_name MotionService

@export var blend_speed: float = 9.0

var _rig: VRMRig
var _expression_service: ExpressionService
var _idle_breathing: IdleBreathing
var _generator := preload("res://modules/core/motion/movement_generator.gd").new()
const SpeechMotion := preload("res://modules/core/motion/speech_motion.gd")
var _speech_motion := SpeechMotion.new()
var _generated := ""
var _lift_duration := 0.0
var _follow := {}
var _gesture: ProceduralGesture
var _hand_pose: HandPose
var _keyframe_player: KeyframePlayer
var _leg_physics: LegPhysics
var _remaining_duration: float = 0.0
var _active_motion: String = "idle"
var _current_offsets: Dictionary = {} # bone_name -> Vector3 euler rad
var _current_root_offset: Vector3 = Vector3.ZERO
var _current_root_rot: Vector3 = Vector3.ZERO
var _managed_bones: Array[String] = []
var _custom_pose_bones: Dictionary = {} # bone_name -> Vector3 euler rad
var _custom_root_offset: Vector3 = Vector3.ZERO
var _custom_root_rot: Vector3 = Vector3.ZERO
var _custom_plant_feet: bool = false
var _custom_left_hand: String = ""
var _custom_right_hand: String = ""
var _custom_pose_timer: float = -1.0
var _speaking: bool = false
var _speech_level: float = 0.0
var _interaction_bones: Dictionary = {} # bone_name -> Vector3 euler rad
var _interaction_head_bias: Vector3 = Vector3.ZERO


const BODY_BONES := [
	"Hips", "Spine", "Chest", "UpperChest", "Neck",
	"LeftShoulder", "RightShoulder",
	"LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes",
	"RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes"
]

func setup(rig: VRMRig, expression_service: ExpressionService = null) -> void:
	_rig = rig
	_expression_service = expression_service
	_idle_breathing = get_node_or_null("IdleBreathing") as IdleBreathing
	_gesture = get_node_or_null("ProceduralGesture") as ProceduralGesture
	if _gesture != null:
		_gesture.setup(rig)
	_hand_pose = get_node_or_null("HandPose") as HandPose
	_keyframe_player = get_node_or_null("KeyframePlayer") as KeyframePlayer
	_leg_physics = get_node_or_null("LegPhysics") as LegPhysics
	if _leg_physics == null:
		_leg_physics = LegPhysics.new()
		_leg_physics.name = "LegPhysics"
		add_child(_leg_physics)
	_leg_physics.reset()
	_speech_motion = SpeechMotion.new()
	_generator.reset()
	_generated = ""
	_rig.head_bias = Vector3.ZERO
	_managed_bones.clear()
	_managed_bones.append_array(BODY_BONES)
	if _hand_pose != null:
		_managed_bones.append_array(HandPose.get_bone_names())
	_remaining_duration = 0.0
	_active_motion = "idle"
	_current_offsets.clear()
	_follow.clear()
	_current_root_offset = Vector3.ZERO
	_current_root_rot = Vector3.ZERO
	_custom_pose_bones.clear()
	_custom_root_offset = Vector3.ZERO
	_custom_root_rot = Vector3.ZERO
	_custom_plant_feet = false
	_custom_left_hand = ""
	_custom_right_hand = ""
	_custom_pose_timer = -1.0
	_speaking = false
	_speech_level = 0.0
	_interaction_bones.clear()
	_interaction_head_bias = Vector3.ZERO
	# Apply the resting arms and fingers before the first frame is displayed.
	_process(0.0)

func set_local_velocity(local_vel: Vector3) -> void:
	if _leg_physics != null:
		_leg_physics.set_local_velocity(local_vel)

func set_interaction_offsets(bones: Dictionary, head_bias: Vector3) -> void:
	_interaction_bones = bones
	_interaction_head_bias = head_bias

func clear_interaction_offsets() -> void:
	_interaction_bones.clear()
	_interaction_head_bias = Vector3.ZERO

func set_speaking(active: bool) -> void:
	_speaking = active
	if not active:
		_speech_level = 0.0

func begin_phrase(text: String, emotion: String, intensity: float) -> void:
	_speech_motion.begin_phrase(text, emotion, intensity)

func set_speech_level(level: float) -> void:
	_speech_level = clampf(level, 0.0, 1.0)

func is_speaking() -> bool:
	return _speaking

func get_speech_level() -> float:
	return _speech_level

func play_motion(motion_name: String, duration: float = 0.0) -> void:
	print("utsei/body: motion=%s duration=%.2f" % [motion_name, duration])
	clear_pose()
	if _keyframe_player != null:
		_keyframe_player.stop()
	_end_generated()
	if _gesture != null:
		_gesture.stop()
	match motion_name.strip_edges().to_lower():
		"dance", "dancing":
			_generated = "dance"
		"cry", "crying":
			_generated = "cry"
		"leg_lift", "left_leg_lift", "right_leg_lift", "high_leg_lift", "high_left_leg_lift", "high_right_leg_lift", "straight_left_leg_lift", "straight_right_leg_lift", "high_straight_left_leg_lift", "high_straight_right_leg_lift", "straight_leg_lift", "high_straight_leg_lift":
			_generated = motion_name.strip_edges().to_lower()
			_lift_duration = clampf(duration, 1.2, 12.0) if duration > 0 else 2.6
	if not _generated.is_empty():
		_active_motion = _generated
		_remaining_duration = duration if duration > 0 else (8.0 if _generated == "dance" else 4.0)
		if _generated.ends_with("leg_lift"):
			_remaining_duration = _lift_duration
		if _generated == "cry" and _expression_service != null:
			_expression_service.set_expression("sad", 1.0, _remaining_duration)
		return
	_active_motion = motion_name
	_remaining_duration = maxf(duration, 0.0)
	if _rig != null and _rig.has_animation(motion_name):
		_rig.animation_player.play(motion_name)
		return
	if _gesture != null:
		_gesture.play(motion_name, duration)

func play_animation(keyframes: Array, loop: bool = false, anim_name: String = "custom", plant_feet: bool = false) -> void:
	print("utsei/body: animation='%s' keyframes=%d loop=%s plant_feet=%s" % [anim_name, keyframes.size(), loop, plant_feet])
	clear_pose()
	if _gesture != null:
		_gesture.stop()
	_end_generated()
	_active_motion = anim_name
	_remaining_duration = 0.0
	if _keyframe_player != null:
		_keyframe_player.play(keyframes, loop, plant_feet)

func set_pose(
	bones_deg: Dictionary,
	left_hand: String = "",
	right_hand: String = "",
	duration: float = 3.0,
	root_offset: Vector3 = Vector3.ZERO,
	root_rotation_deg: Vector3 = Vector3.ZERO,
	plant_feet: bool = false
) -> void:
	print("utsei/body: pose bones=%d left=%s right=%s duration=%.2f" % [bones_deg.size(), left_hand, right_hand, duration])
	if _gesture != null:
		_gesture.stop()
	if _keyframe_player != null:
		_keyframe_player.stop()
	_end_generated()
	_remaining_duration = 0.0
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
	_custom_root_offset = root_offset
	_custom_root_rot = Vector3(
		deg_to_rad(root_rotation_deg.x),
		deg_to_rad(root_rotation_deg.y),
		deg_to_rad(root_rotation_deg.z)
	)
	_custom_plant_feet = plant_feet
	_custom_left_hand = left_hand if HandPose.is_valid_preset(left_hand) else ""
	_custom_right_hand = right_hand if HandPose.is_valid_preset(right_hand) else ""
	_custom_pose_timer = duration if duration > 0.0 else 3.0

func clear_pose() -> void:
	_custom_pose_bones.clear()
	_custom_root_offset = Vector3.ZERO
	_custom_root_rot = Vector3.ZERO
	_custom_plant_feet = false
	_custom_left_hand = ""
	_custom_right_hand = ""
	_custom_pose_timer = -1.0
	if _rig != null:
		_rig.head_pose_override = false

func is_busy() -> bool:
	if _speaking or (_expression_service != null and _expression_service.sadness() > 0):
		return true
	return _custom_pose_timer > 0.0 or _remaining_duration > 0.0 or (
		_keyframe_player != null and _keyframe_player.is_active()
	) or (_gesture != null and _gesture.get_active() != "idle")

func _end_generated() -> void:
	if _generated == "cry" and _expression_service != null and _expression_service.sadness() > 0:
		_expression_service.clear_expression()
	_generated = ""
	_generator.reset()

func stop_motion() -> void:
	_end_generated()
	_active_motion = "idle"
	_remaining_duration = 0.0
	clear_pose()
	if _keyframe_player != null:
		_keyframe_player.stop()
	if _rig != null and _rig.has_animation("idle"):
		_rig.animation_player.play("idle")
	if _gesture != null:
		_gesture.stop()

func _sample_leg_lift() -> Dictionary:
	var progress := 1.0 - _remaining_duration / _lift_duration
	var alternating := _generated in ["leg_lift", "high_leg_lift", "straight_leg_lift", "high_straight_leg_lift"]
	var left := _generated.contains("left") or (alternating and progress < 0.5)
	var phase := fmod(progress * 2.0, 1.0) if alternating else progress
	var lift := smoothstep(0.10, 0.48, phase) * (1.0 - smoothstep(0.60, 0.97, phase))
	var support := smoothstep(0.0, 0.28, phase) * (1.0 - smoothstep(0.68, 1.0, phase))
	var side := 1.0 if left else -1.0
	var lead := "Left" if left else "Right"
	var planted := "Right" if left else "Left"
	var high := _generated.begins_with("high")
	var hip_pitch := -deg_to_rad(12.0) * lift
	var hip_roll := side * support * 0.09
	var hips := Vector3(hip_pitch, 0, hip_roll)
	var straight := _generated.contains("straight")
	var thigh := -deg_to_rad((123.0 if high else 62.0) if straight else (115.0 if high else 68.0)) * lift
	var knee := deg_to_rad(20.0 if straight else (104.0 if high else 77.0)) * lift
	if straight:
		knee *= 1.0 - 0.82 * smoothstep(0.5, 1.0, lift)
	var brace := 0.12 * support
	var bones := {
		"Hips": hips,
		lead + "UpperLeg": (Basis.from_euler(hips).inverse() * Basis.from_euler(Vector3(thigh, 0, side * lift * 0.035))).get_euler(),
		lead + "LowerLeg": Vector3(knee, 0, 0),
		lead + "Foot": Vector3(-0.15 * lift, 0, 0),
		planted + "UpperLeg": (Basis.from_euler(hips).inverse() * Basis.from_euler(Vector3(-brace * 0.5, 0, 0))).get_euler(),
		planted + "LowerLeg": Vector3(brace, 0, 0),
		planted + "Foot": Vector3(-brace * 0.5, 0, 0),
	}
	for arm_side in [-1, 1]:
		var wrist := Vector3(0.23 + 0.11 * support, -0.35 + 0.12 * lift, 0.14)
		_gesture.solve_arm(bones, arm_side, wrist, Vector3(-arm_side * 0.15, -0.55, 0.8), Vector3(-arm_side, 0.3, 0))
	return {
		"overrides": bones,
		"weight": support,
		"additive": {"Chest": Vector3(0.18 * lift, 0, -hip_roll * 0.6)},
		"anchor_feet": true,
		"plant_feet": true,
	}

# Resolve an ankle target in character space after the pelvis pose is applied.
func _solve_foot(side: String, offset: Vector3, overrides: Dictionary) -> void:
	var skel := _rig.skeleton
	var upper := _rig.get_bone_idx(side + "UpperLeg")
	var lower := _rig.get_bone_idx(side + "LowerLeg")
	var ankle := _rig.get_bone_idx(side + "Foot")
	if mini(upper, mini(lower, ankle)) < 0:
		return
	var rest_hip := skel.get_bone_global_rest(upper).origin
	var rest_knee := skel.get_bone_global_rest(lower).origin
	var rest_ankle := skel.get_bone_global_rest(ankle).origin
	var thigh := rest_knee - rest_hip
	var shin := rest_ankle - rest_knee
	var a := thigh.length()
	var b := shin.length()
	if minf(a, b) < 0.001:
		return
	var parent := skel.get_bone_parent(upper)
	var parent_delta := Basis.IDENTITY
	if parent >= 0:
		parent_delta = (skel.get_bone_global_pose(parent).basis * skel.get_bone_global_rest(parent).basis.inverse()).orthonormalized()
	var reach := parent_delta.inverse() * (rest_ankle + offset - skel.get_bone_global_pose(upper).origin)
	var axis := reach.normalized() if reach.length_squared() > 0.000001 else Vector3.DOWN
	var distance := clampf(reach.length(), absf(a - b) + 0.002, a + b - 0.0005)
	# Rotate the knee plane with the ankle so crossing hip height does not flip it.
	var pole := axis.cross(parent_delta.inverse() * Vector3.RIGHT)
	if pole.length_squared() < 0.0025:
		pole = (parent_delta.inverse() * Vector3.UP).slide(axis)
	var along := (a * a - b * b + distance * distance) / (2.0 * distance)
	var knee := axis * along + pole.normalized() * sqrt(maxf(0.0, a * a - along * along))
	var calf := axis * distance - knee
	var bend_axis := knee.cross(calf).normalized()
	var up := -knee.normalized()
	var rest_up := -thigh.normalized()
	var rest_x := Vector3.RIGHT.slide(rest_up).normalized()
	var upper_basis := Basis(bend_axis, up, bend_axis.cross(up)) * Basis(rest_x, rest_up, rest_x.cross(rest_up)).inverse()
	overrides[side + "UpperLeg"] = upper_basis.get_euler()
	overrides[side + "LowerLeg"] = Basis(Quaternion(shin.normalized(), upper_basis.inverse() * calf.normalized())).get_euler()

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
	var conversational := false
	var animated := _keyframe_player != null and _keyframe_player.is_active()
	if animated:
		motion_data = _keyframe_player.sample(delta)
	elif _gesture != null:
		motion_data = _gesture.sample(delta)
		if motion_data.is_empty() and _custom_pose_timer < 0.0:
			if _generated.ends_with("leg_lift"):
				motion_data = _sample_leg_lift()
			elif not _generated.is_empty():
				var strength := smoothstep(0.0, 0.38, _remaining_duration)
				motion_data = _generator.sample(_gesture, delta, _generated, _speech_level, strength)
			else:
				motion_data = _speech_motion.sample(_gesture, delta, _speaking, _speech_level)
				conversational = not motion_data.is_empty()
				if not _speaking and motion_data.is_empty():
					var sadness := _expression_service.sadness() if _expression_service != null else 0.0
					if sadness > 0:
						motion_data = _generator.sample(_gesture, delta, "cry", 0.0, sadness)
					else:
						_generator.reset()
	_rig.head_bias = motion_data.get("head_bias", Vector3.ZERO) + _interaction_head_bias

	var expr_trigger := str(motion_data.get("expression", ""))
	if not expr_trigger.is_empty() and _expression_service != null:
		_expression_service.set_expression(expr_trigger, 0.9)

	var use_idle_root := motion_data.is_empty() and _custom_pose_timer < 0.0 and _idle_breathing != null
	var target_root_offset: Vector3 = _idle_breathing.sample_root_offset() if use_idle_root else (_custom_root_offset if _custom_pose_timer >= 0.0 else motion_data.get("root_offset", Vector3.ZERO))
	var target_root_rot: Vector3 = _custom_root_rot if _custom_pose_timer >= 0.0 else motion_data.get("root_rotation", Vector3.ZERO)
	var should_plant: bool = use_idle_root or (_custom_plant_feet if _custom_pose_timer >= 0.0 else bool(motion_data.get("plant_feet", false)))

	var phys_dt := clampf(delta, 0.0, 0.1)
	var phys_offsets := _leg_physics.sample_offsets(phys_dt, target_root_offset.y) if _leg_physics != null else {}

	var gesture_weight: float = float(motion_data.get("weight", 1.0))
	var overrides: Dictionary = motion_data.get("overrides", {})
	var foot_targets: Dictionary = motion_data.get("feet", {})
	var additive: Dictionary = motion_data.get("additive", {})
	var left_hand_preset := _custom_left_hand if not _custom_left_hand.is_empty() else str(motion_data.get("left_hand", "relaxed"))
	var right_hand_preset := _custom_right_hand if not _custom_right_hand.is_empty() else str(motion_data.get("right_hand", "relaxed"))
	var hand_offsets := _hand_pose.sample(delta, left_hand_preset, right_hand_preset) if _hand_pose != null else {}
	var alpha := 1.0 - exp(-delta * blend_speed)
	var generated := motion_data.has("anchor_feet")
	var tracking := 1.0 - exp(-delta * (30.0 if generated else 45.0))
	if not generated:
		_follow.clear()

	for bone_name in _managed_bones:
		var bone_idx := _rig.get_bone_idx(bone_name)
		if bone_idx < 0:
			continue
		if bone_name.ends_with("UpperLeg"):
			var side := bone_name.trim_suffix("UpperLeg")
			if foot_targets.has(side.to_lower()):
				_solve_foot(side, foot_targets[side.to_lower()], overrides)
		var target_euler: Vector3 = base_offsets.get(bone_name, hand_offsets.get(bone_name, Vector3.ZERO))
		if _custom_pose_bones.has(bone_name):
			target_euler = _custom_pose_bones[bone_name]
		else:
			if overrides.has(bone_name):
				target_euler = Basis.from_euler(target_euler).slerp(Basis.from_euler(overrides[bone_name]), gesture_weight).get_euler()
			if additive.has(bone_name):
				target_euler += additive[bone_name]
		if _interaction_bones.has(bone_name):
			target_euler += _interaction_bones[bone_name]
		if phys_offsets.has(bone_name):
			target_euler += phys_offsets[bone_name]
		var prev_euler: Vector3 = _current_offsets.get(bone_name, target_euler)
		var next_euler: Vector3
		if _leg_physics != null and LegPhysics.is_leg_joint(bone_name):
			# Second-order spring gives legs, knees, feet, and toes organic inertia and follow-through.
			next_euler = _leg_physics.step_joint(bone_name, target_euler, phys_dt, overrides.has(bone_name))
		else:
			var speed := tracking if overrides.has(bone_name) else alpha
			var goal := Basis.from_euler(target_euler)
			if generated and overrides.has(bone_name):
				# Two damped stages preserve momentum when a wrist changes direction.
				var prior: Basis = _follow.get(bone_name, Basis.from_euler(prev_euler))
				var response := 19.0 if bone_name.ends_with("Hand") else 28.0
				goal = prior.slerp(goal, 1.0 - exp(-delta * response))
				_follow[bone_name] = goal
			var previous := Basis.from_euler(prev_euler)
			if conversational and (bone_name.ends_with("Arm") or bone_name.ends_with("Hand")):
				var angle := previous.get_rotation_quaternion().angle_to(goal.get_rotation_quaternion())
				speed = minf(speed, deg_to_rad(380.0) * delta / maxf(angle, 0.0001))
			next_euler = previous.slerp(goal, speed).get_euler()
		_current_offsets[bone_name] = next_euler
		_rig.set_bone_skeleton_offset(bone_idx, next_euler)

	var head_override := _custom_pose_bones.has("Head") or overrides.has("Head")
	_rig.head_pose_override = head_override
	if head_override and _rig.head_bone_idx >= 0:
		var head_target: Vector3 = _custom_pose_bones["Head"] if _custom_pose_bones.has("Head") else overrides["Head"]
		var prev_head: Vector3 = _current_offsets.get("Head", Vector3.ZERO)
		var head_speed := tracking if overrides.has("Head") else alpha
		var next_head := Basis.from_euler(prev_head).slerp(Basis.from_euler(head_target), head_speed).get_euler()
		_current_offsets["Head"] = next_head
		_rig.set_bone_skeleton_offset(_rig.head_bone_idx, next_head)

	# Use gentler root damping for idle/speech sway, snappier tracking for athletic jumps/flips.
	var root_speed := 10.0 if (use_idle_root or generated) else 45.0
	var root_alpha := 1.0 - exp(-delta * root_speed)
	_current_root_offset = _current_root_offset.lerp(target_root_offset, root_alpha)
	_current_root_rot = Vector3(
		lerp_angle(_current_root_rot.x, target_root_rot.x, root_alpha),
		lerp_angle(_current_root_rot.y, target_root_rot.y, root_alpha),
		lerp_angle(_current_root_rot.z, target_root_rot.z, root_alpha)
	)
	var has_leg_override := overrides.has("LeftUpperLeg") or overrides.has("RightUpperLeg")
	var has_toe_override := (
		overrides.has("LeftToes")
		or overrides.has("RightToes")
		or _custom_pose_bones.has("LeftToes")
		or _custom_pose_bones.has("RightToes")
	)
	var grounded_phys := (
		_leg_physics != null
		and _leg_physics.has_active_offset()
		and target_root_offset.y <= 0.005
		and target_root_rot.length_squared() < 0.0001
	)
	if should_plant or grounded_phys:
		# Use the actual blended/spring-driven leg pose so the supporting foot (or toe) stays on the floor.
		var include_toes := has_toe_override or (should_plant and (animated or _custom_pose_timer >= 0.0))
		var check_bones := ["LeftFoot", "RightFoot", "LeftToes", "RightToes"] if include_toes else ["LeftFoot", "RightFoot"]
		var correction := -INF
		var anchors: Array[Vector3] = []
		for foot in check_bones:
			var idx := _rig.get_bone_idx(foot)
			if idx >= 0:
				var rest := _rig.skeleton.get_bone_global_rest(idx).origin
				var posed := _rig.skeleton.get_bone_global_pose(idx).origin
				correction = maxf(correction, rest.y - posed.y)
				if generated and foot.ends_with("Foot"):
					anchors.append(rest - posed)
		if anchors.size() == 2:
			# Follow the actual spring-delayed contact, including double support.
			var right_weight := smoothstep(-0.009, 0.009, anchors[1].y - anchors[0].y)
			var anchor := anchors[0].lerp(anchors[1], right_weight)
			_current_root_offset.x = lerpf(_current_root_offset.x, anchor.x, gesture_weight)
			_current_root_offset.z = lerpf(_current_root_offset.z, anchor.z, gesture_weight)
		if is_finite(correction):
			_current_root_offset.y = correction if (should_plant or not has_leg_override) else maxf(_current_root_offset.y, correction)
	_rig.set_root_motion(_current_root_offset, _current_root_rot)
