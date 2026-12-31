extends Node
class_name IdleBreathing

# Organic idle breathing and subtle wandering contrapposto weight shifts.
# Replaces constant left-right sine rocking with asymmetric inhale/exhale cycles,
# irregular stance holds, multi-axis micro-drift, and phase-lagged upper-body follow-through.

@export var arm_drop_deg: float = 73.0
@export var breath_period_min: float = 3.6
@export var breath_period_max: float = 4.9
@export var breath_amount_deg: float = 2.2
@export var hip_sway_roll_deg: float = 1.6
@export var hip_sway_yaw_deg: float = 2.2
@export var hip_sway_pitch_deg: float = 0.9
@export var root_sway_x: float = 0.013
@export var root_sway_z: float = 0.010

var _time: float = 0.0
var _rng := RandomNumberGenerator.new()
var _rng_ready: bool = false

# Asymmetric breathing state
var _breath_phase: float = 0.0
var _breath_period: float = 4.1
var _breath_depth: float = 1.0
var _target_breath_depth: float = 1.0

# Wandering natural stance (hold & drift across X/Z/yaw/head, not periodic left-right)
var _stance_timer: float = 0.0
var _stance_target := Vector2.ZERO       # (x_norm, z_norm) in [-1, 1]
var _stance_pos := Vector2.ZERO
var _stance_vel := Vector2.ZERO

var _yaw_target: float = 0.0
var _yaw_pos: float = 0.0
var _yaw_vel: float = 0.0

var _torso_follow := Vector2.ZERO        # lagged (x, z) torso counter-balance
var _torso_follow_vel := Vector2.ZERO

var _head_timer: float = 0.0
var _head_target := Vector3.ZERO         # (pitch, yaw, roll) in degrees
var _head_pos := Vector3.ZERO
var _head_vel := Vector3.ZERO

var _arm_timer: float = 0.0
var _arm_drift := Vector2.ZERO           # subtle left/right asymmetry offsets
var _arm_drift_target := Vector2.ZERO

func _ensure_rng() -> void:
	if not _rng_ready:
		_rng.randomize()
		_rng_ready = true
		_pick_next_stance(true)
		_pick_next_head_drift()
		_pick_next_arm_drift()

func _ready() -> void:
	_ensure_rng()

func sample_root_offset() -> Vector3:
	# Combine wandering stance with subtle multi-axis micro-drift (no pure left-right sine).
	var micro_x := (sin(_time * 0.37 + 0.4) * 0.14 + sin(_time * 0.89 + 2.1) * 0.08) * root_sway_x
	var micro_z := (cos(_time * 0.43 + 1.3) * 0.18 + sin(_time * 0.71 + 0.6) * 0.10) * root_sway_z
	return Vector3(
		_stance_pos.x * root_sway_x + micro_x,
		0.0,
		_stance_pos.y * root_sway_z + micro_z
	)

func sample(delta: float) -> Dictionary:
	_ensure_rng()
	var dt := clampf(delta, 0.0, 0.05)
	_time += dt

	# 1. Advance asymmetric breathing cycle (faster inhale, softer slower exhale, brief rest).
	if dt > 0.0:
		_breath_phase += dt / maxf(_breath_period, 1.5)
		if _breath_phase >= 1.0:
			_breath_phase = fmod(_breath_phase, 1.0)
			_breath_period = _rng.randf_range(breath_period_min, breath_period_max)
			# Occasional gentle deeper breath/sigh for organic pacing.
			_target_breath_depth = _rng.randf_range(1.22, 1.48) if _rng.randf() < 0.22 else _rng.randf_range(0.84, 1.12)
		_breath_depth = lerpf(_breath_depth, _target_breath_depth, 1.0 - exp(-dt * 2.2))

	var chest_rise := _breath_curve(_breath_phase) * _breath_depth
	var chest_lag := _breath_curve(fposmod(_breath_phase - 0.07, 1.0)) * _breath_depth

	# 2. Advance wandering stance / head / arm micro-drift targets.
	if dt > 0.0:
		_stance_timer -= dt
		if _stance_timer <= 0.0:
			_pick_next_stance(false)
		_head_timer -= dt
		if _head_timer <= 0.0:
			_pick_next_head_drift()
		_arm_timer -= dt
		if _arm_timer <= 0.0:
			_pick_next_arm_drift()

		_step_stance_spring(3.6, 3.4, dt)
		_step_torso_spring(5.2, 4.0, dt)
		var yaw_state := _step_spring1(_yaw_pos, _yaw_vel, _yaw_target, 3.2, 3.3, dt)
		_yaw_pos = yaw_state.x
		_yaw_vel = yaw_state.y
		_step_head_spring(2.8, 3.1, dt)
		_arm_drift = _arm_drift.lerp(_arm_drift_target, 1.0 - exp(-dt * 1.4))

	# Subtle balanced micro-motion so resting holds still feel alive without metronomic sway.
	var micro_lat := sin(_time * 0.41 + 0.5) * 0.08 + sin(_time * 0.97 + 1.8) * 0.05
	var micro_fwd := cos(_time * 0.33 + 1.1) * 0.10 + sin(_time * 0.79 + 2.4) * 0.06
	var micro_yaw := sin(_time * 0.29 + 0.9) * 0.18 + cos(_time * 0.67 + 0.2) * 0.10

	var shift_x := _stance_pos.x + micro_lat
	var shift_z := _stance_pos.y + micro_fwd
	var follow_x := _torso_follow.x + micro_lat * 0.7
	var follow_z := _torso_follow.y + micro_fwd * 0.7

	var hip_pitch := deg_to_rad(shift_z * hip_sway_pitch_deg + chest_rise * 0.38)
	var hip_yaw := deg_to_rad(_yaw_pos * hip_sway_yaw_deg + micro_yaw * 1.4)
	var hip_roll := deg_to_rad(shift_x * hip_sway_roll_deg)

	# Contrapposto leg loading: the unloaded leg relaxes with a tiny knee soften (always >= 0).
	var right_unload := maxf(0.0, shift_x)
	var left_unload := maxf(0.0, -shift_x)
	var left_knee_relax := deg_to_rad(left_unload * 4.2 + maxf(0.0, shift_z) * 1.8)
	var right_knee_relax := deg_to_rad(right_unload * 4.2 + maxf(0.0, shift_z) * 1.8)

	var drop_rad := deg_to_rad(arm_drop_deg)
	var breath_arm_rad := deg_to_rad(chest_rise * 1.15)
	var left_arm_fwd := deg_to_rad(follow_z * 1.4 + _arm_drift.x * 2.2 + chest_lag * 0.55)
	var right_arm_fwd := deg_to_rad(follow_z * 1.4 + _arm_drift.y * 2.2 + chest_lag * 0.45)

	return {
		"Hips": Vector3(hip_pitch, hip_yaw, hip_roll),
		"LeftUpperLeg": Vector3(-hip_pitch * 0.52 - left_knee_relax * 0.55, -hip_yaw * 0.58, -hip_roll * 0.65),
		"LeftLowerLeg": Vector3(left_knee_relax, 0.0, 0.0),
		"LeftFoot": Vector3(-left_knee_relax * 0.42, 0.0, hip_roll * 0.28),
		"RightUpperLeg": Vector3(-hip_pitch * 0.52 - right_knee_relax * 0.55, -hip_yaw * 0.58, -hip_roll * 0.65),
		"RightLowerLeg": Vector3(right_knee_relax, 0.0, 0.0),
		"RightFoot": Vector3(-right_knee_relax * 0.42, 0.0, hip_roll * 0.28),
		"Spine": Vector3(
			deg_to_rad(chest_rise * 0.78 - follow_z * 0.85),
			deg_to_rad((_yaw_pos * -0.9) + micro_yaw * 0.5),
			deg_to_rad(-follow_x * 1.15)
		),
		"Chest": Vector3(
			deg_to_rad(chest_rise * breath_amount_deg + follow_z * 0.55),
			deg_to_rad((_yaw_pos * -0.75) - micro_yaw * 0.4),
			deg_to_rad(-follow_x * 0.75)
		),
		"Neck": Vector3(
			deg_to_rad(_head_pos.x - chest_lag * 1.15),
			deg_to_rad(_head_pos.y + _yaw_pos * 0.65),
			deg_to_rad(_head_pos.z + follow_x * 0.55)
		),
		"LeftShoulder": Vector3(0.0, deg_to_rad(_arm_drift.x * 0.6), deg_to_rad(chest_rise * 1.15 + maxf(0.0, -follow_x) * 0.7)),
		"RightShoulder": Vector3(0.0, deg_to_rad(-_arm_drift.y * 0.6), deg_to_rad(-chest_rise * 1.10 - maxf(0.0, follow_x) * 0.7)),
		"LeftUpperArm": Vector3(left_arm_fwd, deg_to_rad(_arm_drift.x * 1.1), -(drop_rad - breath_arm_rad - deg_to_rad(maxf(0.0, follow_x) * 0.9))),
		"LeftLowerArm": Vector3(0.0, 0.0, 0.0),
		"LeftHand": Vector3.ZERO,
		"RightUpperArm": Vector3(right_arm_fwd, deg_to_rad(-_arm_drift.y * 1.1), drop_rad - breath_arm_rad * 0.95 + deg_to_rad(maxf(0.0, -follow_x) * 0.9)),
		"RightLowerArm": Vector3(0.0, 0.0, 0.0),
		"RightHand": Vector3.ZERO,
	}

func _breath_curve(u: float) -> float:
	# Asymmetric physiological breath:
	# 0.00..0.38 smooth inhale, 0.38..0.86 gentle longer exhale, 0.86..1.00 calm pause.
	if u < 0.38:
		var k := u / 0.38
		return sin(k * PI * 0.5) * sin(k * PI * 0.5) * 1.0 - 0.15
	if u < 0.86:
		var k := (u - 0.38) / 0.48
		var fall := 0.5 * (1.0 + cos(k * PI))
		return fall - 0.15
	return -0.15

func _pick_next_stance(initial: bool) -> void:
	if initial:
		_stance_target = Vector2(_rng.randf_range(-0.35, 0.35), _rng.randf_range(-0.30, 0.30))
		_yaw_target = _rng.randf_range(-0.4, 0.4)
		_stance_timer = _rng.randf_range(2.2, 4.0)
		return
	var roll := _rng.randf()
	if roll < 0.25:
		# Settle softly near center.
		_stance_target = Vector2(_rng.randf_range(-0.22, 0.22), _rng.randf_range(-0.22, 0.22))
	else:
		# Pick an organic diagonal/multi-axis angle rather than alternating left/right.
		var angle := _rng.randf_range(0.0, TAU)
		var mag := _rng.randf_range(0.35, 0.95)
		_stance_target = Vector2(cos(angle) * mag, sin(angle) * mag)
	_yaw_target = _rng.randf_range(-0.95, 0.95)
	_stance_timer = _rng.randf_range(3.2, 7.2)

func _pick_next_head_drift() -> void:
	_head_target = Vector3(
		_rng.randf_range(-2.2, 1.8),
		_rng.randf_range(-2.6, 2.6),
		_rng.randf_range(-2.0, 2.0)
	)
	_head_timer = _rng.randf_range(2.8, 6.4)

func _pick_next_arm_drift() -> void:
	_arm_drift_target = Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0))
	_arm_timer = _rng.randf_range(3.5, 7.5)

func _step_spring1(pos: float, vel: float, target: float, k: float, c: float, dt: float) -> Vector2:
	var acc := (target - pos) * k - vel * c
	vel += acc * dt
	pos += vel * dt
	return Vector2(pos, vel)

func _step_stance_spring(k: float, c: float, dt: float) -> void:
	var acc := (_stance_target - _stance_pos) * k - _stance_vel * c
	_stance_vel += acc * dt
	_stance_pos += _stance_vel * dt

func _step_torso_spring(k: float, c: float, dt: float) -> void:
	var acc := (_stance_pos - _torso_follow) * k - _torso_follow_vel * c
	_torso_follow_vel += acc * dt
	_torso_follow += _torso_follow_vel * dt

func _step_head_spring(k: float, c: float, dt: float) -> void:
	var acc := (_head_target - _head_pos) * k - _head_vel * c
	_head_vel += acc * dt
	_head_pos += _head_vel * dt
