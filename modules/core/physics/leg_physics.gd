extends Node
class_name LegPhysics

# Second-order damped spring physics for lower-body inertia, knee impact absorption,
# ankle/toe follow-through, and subtle hip lean during drag, landing, and motion.

@export_group("Drag Inertia")
@export var max_thigh_tilt_deg: float = 11.0
@export var drag_velocity_gain: float = 0.085
@export var drag_stiffness: float = 55.0
@export var drag_damping: float = 9.5
@export var drag_knee_bend_deg: float = 12.0
@export var drag_ankle_droop_deg: float = 7.0
@export var hip_lean_ratio: float = 0.32

@export_group("Impact & Bounce")
@export var impact_gain: float = 1.65
@export var impact_stiffness: float = 95.0
@export var impact_damping: float = 12.0
@export var max_impact_knee_deg: float = 20.0

@export_group("Joint Follow-Through")
@export var joint_stiffness: float = 155.0
@export var joint_damping: float = 19.0
@export var override_stiffness: float = 950.0
@export var override_damping: float = 62.0
@export var toe_stiffness: float = 120.0
@export var toe_damping: float = 15.0
@export var max_joint_overshoot_deg: float = 14.0

var _prev_target_root_y: float = 0.0
var _prev_root_vel_y: float = 0.0
var _root_vel_initialized: bool = false

var _drag_vel_local: Vector3 = Vector3.ZERO
var _drag_offset: Vector2 = Vector2.ZERO # (x: lateral lag, y: forward/back lag) in radians
var _drag_offset_vel: Vector2 = Vector2.ZERO

var _impact_amount: float = 0.0 # normalized >= 0 knee squat/rebound
var _impact_vel: float = 0.0
var _impact_cooldown: float = 0.0

# Per-joint second-order spring state (stored as Euler radians)
var _joint_pos: Dictionary = {}
var _joint_vel: Dictionary = {}

const LEG_JOINTS := [
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes",
	"RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes",
]

func reset() -> void:
	_prev_target_root_y = 0.0
	_prev_root_vel_y = 0.0
	_root_vel_initialized = false
	_drag_vel_local = Vector3.ZERO
	_drag_offset = Vector2.ZERO
	_drag_offset_vel = Vector2.ZERO
	_impact_amount = 0.0
	_impact_vel = 0.0
	_impact_cooldown = 0.0
	_joint_pos.clear()
	_joint_vel.clear()

func set_local_velocity(local_vel: Vector3) -> void:
	_drag_vel_local = local_vel

func has_active_offset() -> bool:
	return _drag_offset.length_squared() > 0.00001 or absf(_impact_amount) > 0.0005

func step_joint(bone_name: String, target_euler: Vector3, dt: float, is_override: bool = false) -> Vector3:
	if not _joint_pos.has(bone_name) or dt <= 0.0:
		_joint_pos[bone_name] = target_euler
		_joint_vel[bone_name] = Vector3.ZERO
		return target_euler

	var is_toe := bone_name.ends_with("Toes")
	var k := override_stiffness if is_override else (toe_stiffness if is_toe else joint_stiffness)
	var c := override_damping if is_override else (toe_damping if is_toe else joint_damping)

	var pos: Vector3 = _joint_pos[bone_name]
	var vel: Vector3 = _joint_vel[bone_name]
	if bone_name.ends_with("UpperLeg"):
		# YXZ Euler representations can jump by 180° around a high forward lift.
		var alternate := Vector3(PI - target_euler.x, target_euler.y + PI, target_euler.z + PI)
		for axis in 3:
			target_euler[axis] = pos[axis] + wrapf(target_euler[axis] - pos[axis], -PI, PI)
			alternate[axis] = pos[axis] + wrapf(alternate[axis] - pos[axis], -PI, PI)
		if pos.distance_squared_to(alternate) < pos.distance_squared_to(target_euler):
			target_euler = alternate
	var initial_error := pos.distance_to(target_euler)
	var substeps := maxi(1, ceili(dt * 240.0))
	var h := dt / float(substeps)
	for _i in range(substeps):
		var accel := (target_euler - pos) * k - vel * c
		vel += accel * h
		pos += vel * h

	# Clamp excessive overshoot on extreme flips/snaps so limbs remain clean.
	var max_ov := maxf(initial_error, deg_to_rad(max_joint_overshoot_deg))
	var diff := pos - target_euler
	if diff.dot(vel) > 0.0 and diff.length() > max_ov:
		pos = target_euler + diff.normalized() * max_ov
		vel *= 0.5

	# Prevent knee hyperextension backward (LowerLeg X must stay >= 0 relative to rest).
	if bone_name.ends_with("LowerLeg") and pos.x < 0.0:
		pos.x = 0.0
		if vel.x < 0.0:
			vel.x = 0.0

	_joint_pos[bone_name] = pos
	_joint_vel[bone_name] = vel
	return pos

func sample_offsets(delta: float, root_offset_y: float) -> Dictionary:
	var dt := clampf(delta, 0.0, 0.1)
	if dt <= 0.0:
		return {}

	_impact_cooldown = maxf(0.0, _impact_cooldown - dt)

	# 1. Update drag inertia spring (legs lag opposite horizontal motion direction).
	var max_tilt := deg_to_rad(max_thigh_tilt_deg)
	# Character space: +X left, +Z forward.
	# LeftUpperLeg +Z swings LEFT (+X); UpperLeg +X swings BACK (-Z).
	# Therefore trailing behind +vel.x requires -Z, trailing behind +vel.z requires +X.
	var target_drag := Vector2(
		clampf(-_drag_vel_local.x * drag_velocity_gain, -max_tilt, max_tilt),
		clampf(_drag_vel_local.z * drag_velocity_gain, -max_tilt, max_tilt)
	)
	var substeps := maxi(1, ceili(dt * 120.0))
	var h := dt / float(substeps)
	for _i in range(substeps):
		var acc := (target_drag - _drag_offset) * drag_stiffness - _drag_offset_vel * drag_damping
		_drag_offset_vel += acc * h
		_drag_offset += _drag_offset_vel * h

	# 2. Update vertical impact/landing squat spring from root vertical velocity change.
	if not _root_vel_initialized:
		_prev_target_root_y = root_offset_y
		_prev_root_vel_y = 0.0
		_root_vel_initialized = true
	else:
		var root_vel_y := clampf((root_offset_y - _prev_target_root_y) / dt, -8.0, 8.0)
		var dv := root_vel_y - _prev_root_vel_y
		# Frame-rate-independent impulse when downward fall is arrested near the floor.
		if _prev_root_vel_y < -0.35 and dv > 0.25 and root_offset_y <= 0.08 and _impact_cooldown <= 0.0:
			var imp := clampf(dv * 1.45 * impact_gain, 1.4, 6.0)
			_impact_vel += imp
			_impact_cooldown = 0.22
		elif root_offset_y < -0.02 and _impact_cooldown <= 0.0 and _impact_amount < 0.25:
			# Subtle weight-load anticipation during grounded crouch/dip.
			_impact_vel += clampf(-root_offset_y * 8.0 * dt * impact_gain, 0.0, 0.4)
		_prev_target_root_y = root_offset_y
		_prev_root_vel_y = root_vel_y

	for _i in range(substeps):
		var imp_acc := -_impact_amount * impact_stiffness - _impact_vel * impact_damping
		_impact_vel += imp_acc * h
		_impact_amount += _impact_vel * h
	_impact_amount = clampf(_impact_amount, 0.0, 1.0)

	# Compute drag speed ratio for subtle trailing knee flex & ankle droop.
	var drag_mag := clampf(_drag_offset.length() / maxf(max_tilt, 0.001), 0.0, 1.0)
	var lat := _drag_offset.x # negative = trailing right, positive = trailing left
	var fwd := _drag_offset.y # positive = trailing back

	# Asymmetric lateral spread prevents leading/trailing thighs from crossing during fast drag.
	var left_lat := lat * (1.15 if lat >= 0.0 else 0.72)
	var right_lat := lat * (1.15 if lat < 0.0 else 0.72)

	var impact_knee := deg_to_rad(max_impact_knee_deg) * _impact_amount
	var impact_thigh := -impact_knee * 0.56
	var impact_foot := -impact_knee * 0.44

	var drag_knee := deg_to_rad(drag_knee_bend_deg) * drag_mag
	var drag_foot := deg_to_rad(drag_ankle_droop_deg) * drag_mag

	# Trailing leg bends slightly more when dragged laterally.
	var left_knee_extra := drag_knee * (1.18 if lat >= 0.0 else 0.75) + impact_knee
	var right_knee_extra := drag_knee * (1.18 if lat < 0.0 else 0.75) + impact_knee

	var left_foot_x := impact_foot + drag_foot * 0.55 - fwd * 0.35
	var right_foot_x := impact_foot + drag_foot * 0.55 - fwd * 0.35

	return {
		"Hips": Vector3(-impact_knee * 0.08, 0.0, -lat * hip_lean_ratio),
		"LeftUpperLeg": Vector3(fwd + impact_thigh, 0.0, left_lat),
		"LeftLowerLeg": Vector3(left_knee_extra, 0.0, 0.0),
		"LeftFoot": Vector3(left_foot_x, 0.0, -left_lat * 0.48),
		"LeftToes": Vector3(-left_foot_x * 0.45, 0.0, 0.0),
		"RightUpperLeg": Vector3(fwd + impact_thigh, 0.0, right_lat),
		"RightLowerLeg": Vector3(right_knee_extra, 0.0, 0.0),
		"RightFoot": Vector3(right_foot_x, 0.0, -right_lat * 0.48),
		"RightToes": Vector3(-right_foot_x * 0.45, 0.0, 0.0),
	}

static func is_leg_joint(bone_name: String) -> bool:
	return bone_name in LEG_JOINTS
