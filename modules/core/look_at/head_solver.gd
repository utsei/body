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

func update(delta: float, active: bool, target_world: Vector3) -> void:
	if _rig == null or _rig.skeleton == null or _rig.head_bone_idx < 0:
		return
	if _rig.head_pose_override:
		_current_rotation = _rig.skeleton.get_bone_pose_rotation(_rig.head_bone_idx)
		return

	var goal_rot := _rig.head_rest_rotation
	if active:
		goal_rot = _compute_target_rotation(target_world)

	var speed := _config.damping_speed if _config != null else 6.0
	var alpha := 1.0 - exp(-delta * speed)
	_current_rotation = _current_rotation.slerp(goal_rot, alpha)
	_rig.skeleton.set_bone_pose_rotation(_rig.head_bone_idx, _current_rotation)

func _compute_target_rotation(target_world: Vector3) -> Quaternion:
	var skel := _rig.skeleton
	var target_local := skel.to_local(target_world)
	var head_origin := skel.get_bone_global_rest(_rig.head_bone_idx).origin
	var dir := target_local - head_origin
	if dir.length_squared() < 0.0001:
		return _rig.head_rest_rotation

	var max_yaw := deg_to_rad(_config.max_yaw_deg if _config != null else 45.0)
	var max_pitch := deg_to_rad(_config.max_pitch_deg if _config != null else 25.0)
	var yaw := clampf(atan2(dir.x, dir.z), -max_yaw, max_yaw)
	var horiz := maxf(Vector2(dir.x, dir.z).length(), 0.0001)
	var pitch := clampf(-atan2(dir.y, horiz), -max_pitch, max_pitch)

	var parent_idx := skel.get_bone_parent(_rig.head_bone_idx)
	var parent_basis := Basis.IDENTITY
	if parent_idx >= 0:
		parent_basis = skel.get_bone_global_pose(parent_idx).basis
	var head_global_rest := skel.get_bone_global_rest(_rig.head_bone_idx).basis
	var world_offset := Basis.from_euler(Vector3(pitch, yaw, 0.0) + _rig.head_bias)
	var target_local_basis := parent_basis.inverse() * world_offset * head_global_rest
	return target_local_basis.orthonormalized().get_rotation_quaternion()
