extends Node
class_name HeadSolver

var _rig: VRMRig
var _config: LookAtConfig
var _current_rotation: Quaternion = Quaternion.IDENTITY

func setup(rig: VRMRig, config: LookAtConfig) -> void:
	_rig = rig
	_config = config
	if _rig != null and _rig.head_bone_idx >= 0:
		_current_rotation = _rig.head_rest_rotation
	else:
		_current_rotation = Quaternion.IDENTITY

func update(delta: float, active: bool, target_world: Vector3, camera_tracking: bool = false) -> void:
	if _rig == null or _rig.skeleton == null or _rig.head_bone_idx < 0:
		return
	if _rig.head_pose_override:
		_current_rotation = _rig.skeleton.get_bone_pose_rotation(_rig.head_bone_idx)
		return

	var goal_rot := _rig.head_rest_rotation
	if active:
		goal_rot = _compute_target_rotation(target_world, camera_tracking)

	var speed := _config.damping_speed if _config != null else 6.0
	var angle := _current_rotation.angle_to(goal_rot)
	var alpha := minf(1.0 - exp(-delta * speed), deg_to_rad(140.0) * delta / maxf(angle, 0.0001))
	_current_rotation = _current_rotation.slerp(goal_rot, alpha)
	_rig.skeleton.set_bone_pose_rotation(_rig.head_bone_idx, _current_rotation)

func _compute_target_rotation(target_world: Vector3, camera_tracking: bool) -> Quaternion:
	var skel := _rig.skeleton
	var head := _rig.head_bone_idx
	var dir := skel.to_local(target_world) - skel.get_bone_global_pose(head).origin
	if dir.length_squared() < 0.0001:
		return _rig.head_rest_rotation

	# Prevent the camera from pulling the head around the back. Fade the
	# tracking weight out before reaching the side of the character.
	var horizontal := Vector2(dir.x, dir.z)
	var weight := 1.0
	if camera_tracking:
		weight = smoothstep(0.0, 0.47, horizontal.normalized().y)

	var parent := skel.get_bone_parent(head)
	var parent_rest := Basis.IDENTITY
	var parent_pose := Basis.IDENTITY
	if parent >= 0:
		parent_rest = skel.get_bone_global_rest(parent).basis.orthonormalized()
		parent_pose = skel.get_bone_global_pose(parent).basis.orthonormalized()
	var parent_delta := parent_pose * parent_rest.inverse()
	var relative := parent_delta.inverse() * dir

	var max_yaw := deg_to_rad(_config.max_yaw_deg if _config != null else 45.0)
	var max_pitch := deg_to_rad(_config.max_pitch_deg if _config != null else 25.0)
	var yaw := clampf(atan2(relative.x, relative.z), -max_yaw, max_yaw) * weight
	var pitch := -atan2(relative.y, Vector2(relative.x, relative.z).length()) * weight
	var bias := _rig.head_bias
	var yaw_limit := maxf(0.001, max_yaw)
	var pitch_limit := maxf(0.001, max_pitch * (0.70 if pitch + bias.x > 0.0 else 1.0))
	# Reduce upward/downward travel at large yaw and limit roll so the
	# chin and side of the head do not fold into the chest or shoulder.
	var swing := Vector2((yaw + bias.y) / yaw_limit, (pitch + bias.x) / pitch_limit).limit_length()
	var roll := clampf(bias.z, -0.14, 0.14) * (1.0 - 0.65 * absf(swing.x))
	var offset := Basis.from_euler(Vector3(swing.y * pitch_limit, swing.x * yaw_limit, roll))
	var rest := Basis(_rig.head_rest_rotation)
	return (parent_rest.inverse() * offset * parent_rest * rest).get_rotation_quaternion()
