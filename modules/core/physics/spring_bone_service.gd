extends Node
class_name SpringBoneService

@export var enabled: bool = true
@export var anchor_follow_speed: float = 14.0
@export var max_inertia_lag: float = 0.045

@export_group("Tuning Floors")
@export var min_ear_stiffness: float = 2.2
@export var min_hair_stiffness: float = 0.85
@export var min_cloth_stiffness: float = 0.75
@export var ear_drag_range: Vector2 = Vector2(0.45, 0.65)
@export var hair_drag_range: Vector2 = Vector2(0.35, 0.60)
@export var cloth_drag_range: Vector2 = Vector2(0.30, 0.55)
@export var min_hair_gravity: float = 0.08
@export var min_tail_gravity: float = 0.08
@export var min_cloth_gravity: float = 0.14

@export_group("Secondary Sway")
@export var idle_sway_force: float = 0.145
@export var idle_sway_speed: float = 0.90
@export var speech_sway_boost: float = 0.21
@export var speech_sway_speed_mult: float = 1.65
@export var speech_level_smooth_speed: float = 6.0
@export var speech_blend_in_speed: float = 4.2
@export var speech_blend_out_speed: float = 2.6
@export var max_sway_force: float = 0.34
@export var sway_gravity_bias: float = 0.032

var _character_root: Node3D
var _anchor: Node3D
var _secondary: Node3D
var _vrm_root: Node3D
var _has_anchor_pos: bool = false
var _speaking: bool = false
var _raw_speech_level: float = 0.0
var _smooth_speech_level: float = 0.0
var _speech_blend: float = 0.0
var _sway_time: float = 0.0
var _sway_force: Vector3 = Vector3.ZERO
var _sway_vel: Vector3 = Vector3.ZERO

# Organic 3D ambient drift/gust state (replaces constant left-right sine oscillation).
var _rng := RandomNumberGenerator.new()
var _rng_ready: bool = false
var _wind_timer: float = 0.0
var _wind_dir: Vector3 = Vector3(0.35, -0.15, 0.55)
var _wind_dir_target: Vector3 = Vector3(0.35, -0.15, 0.55)
var _gust_strength: float = 0.55
var _gust_target: float = 0.55
var _gust_env: float = 0.0
var _gust_phase: float = 0.0
var _gust_duration: float = 2.4

func _ensure_rng() -> void:
	if not _rng_ready:
		_rng.randomize()
		_rng_ready = true
		_pick_next_gust(true)

func _pick_next_gust(initial: bool) -> void:
	var roll := _rng.randf()
	if not initial and roll < 0.28:
		# Brief calm lull so gravity lets hair, ears, and cloth settle naturally.
		_gust_target = _rng.randf_range(0.18, 0.38)
		_gust_duration = _rng.randf_range(1.6, 3.0)
	else:
		_gust_target = _rng.randf_range(0.58, 1.05) if not initial else _rng.randf_range(0.48, 0.85)
		_gust_duration = _rng.randf_range(2.0, 4.2)
	# Balanced 3D azimuth & slight vertical component so drift swirls organically instead of X left-right.
	var az := _rng.randf_range(0.0, TAU)
	var el := _rng.randf_range(-0.42, 0.36)
	var horiz := cos(el)
	_wind_dir_target = Vector3(cos(az) * horiz, sin(el), sin(az) * horiz).normalized()
	_gust_phase = 0.0
	_wind_timer = _gust_duration

func setup(rig: VRMRig, character_root: Node3D) -> void:
	_ensure_rng()
	_character_root = character_root
	_secondary = null
	_vrm_root = null
	_has_anchor_pos = false
	_sway_force = Vector3.ZERO
	_sway_vel = Vector3.ZERO

	if not enabled or rig == null or rig.model_root == null or _character_root == null:
		return

	_vrm_root = rig.model_root
	_secondary = _find_secondary(_vrm_root)
	if _secondary == null:
		return

	_ensure_anchor()
	_snap_anchor()
	_apply_world_inertia_center()
	_tune_spring_bones()
	_apply_sway_force(Vector3.ZERO)

func set_speech_state(active: bool, level: float) -> void:
	_speaking = active
	_raw_speech_level = clampf(level, 0.0, 1.0) if active else 0.0

func add_impulse(force: Vector3) -> void:
	if not enabled or _secondary == null:
		return
	_sway_vel += force
	if _sway_vel.length() > 1.8:
		_sway_vel = _sway_vel.normalized() * 1.8


func update_anchor(delta: float) -> void:
	if not enabled or _anchor == null or _character_root == null:
		return
	var dt := clampf(delta, 0.0, 1.0 / 30.0)
	_update_sway_force(dt)

	var target_pos := _character_root.global_position
	if not _has_anchor_pos:
		_anchor.global_position = target_pos
		_has_anchor_pos = true
		return

	var alpha := 1.0 - exp(-dt * anchor_follow_speed)
	var next_pos := _anchor.global_position.lerp(target_pos, alpha)
	# Cap lag so rapid drags create smooth sway instead of flipping short bones backwards.
	var lag := next_pos - target_pos
	if lag.length() > max_inertia_lag:
		next_pos = target_pos + lag.normalized() * max_inertia_lag
	_anchor.global_position = next_pos

func reset_anchor() -> void:
	_snap_anchor()

func _update_sway_force(dt: float) -> void:
	if _secondary == null or dt <= 0.0:
		return
	_ensure_rng()
	var blend_speed := speech_blend_in_speed if _speaking else speech_blend_out_speed
	var target_blend := 1.0 if _speaking else 0.0
	_speech_blend = lerpf(_speech_blend, target_blend, 1.0 - exp(-dt * blend_speed))
	_smooth_speech_level = lerpf(_smooth_speech_level, _raw_speech_level, 1.0 - exp(-dt * speech_level_smooth_speed))

	var speed_mult := lerpf(1.0, speech_sway_speed_mult * (0.88 + 0.35 * _smooth_speech_level), _speech_blend)
	_sway_time += dt * idle_sway_speed * speed_mult
	_wind_timer -= dt
	if _wind_timer <= 0.0:
		_pick_next_gust(false)

	# Smooth directional drift + irregular bell-shaped gust swell.
	_gust_phase = clampf(_gust_phase + dt / maxf(_gust_duration, 0.5), 0.0, 1.0)
	_gust_env = 0.35 + 0.65 * sin(_gust_phase * PI)
	var dir_alpha := 1.0 - exp(-dt * 1.45)
	_wind_dir = _wind_dir.lerp(_wind_dir_target, dir_alpha).normalized()
	_gust_strength = lerpf(_gust_strength, _gust_target, 1.0 - exp(-dt * 1.8))

	var t := _sway_time
	# Subtle multi-axis curling turbulence (balanced X/Y/Z so nothing oscillates purely left-right).
	var curl := Vector3(
		sin(t * 0.67 + 0.5) * 0.28 + cos(t * 1.43 + 1.9) * 0.16,
		sin(t * 0.83 + 1.2) * 0.26 + sin(t * 1.71 + 0.3) * 0.14,
		cos(t * 0.59 + 0.8) * 0.32 + sin(t * 1.31 + 2.2) * 0.18
	)
	var ambient_dir := _wind_dir * (_gust_strength * _gust_env) + curl * 0.42
	var target_force := ambient_dir * idle_sway_force

	# Add expressive multi-axis bounce and forward/back cadence while speaking.
	if _speech_blend > 0.001:
		var speech_dir := Vector3(
			sin(t * 1.13 + 0.4) * 0.52 + cos(t * 2.17 + 1.3) * 0.28,
			-0.18 + sin(t * 1.67 + 0.7) * 0.44,
			cos(t * 0.91 + 0.2) * 0.58 + sin(t * 1.89 + 2.1) * 0.32
		)
		var speech_amp := _speech_blend * (0.55 + 0.45 * _smooth_speech_level) * speech_sway_boost
		target_force += speech_dir * speech_amp

	target_force += Vector3(0.0, -sway_gravity_bias * (1.0 + _speech_blend * 0.5), 0.0)
	if target_force.length() > max_sway_force:
		target_force = target_force.normalized() * max_sway_force

	# Second-order damped spring smoothing gives gusts natural inertia and soft settle.
	var k := 26.0
	var c := 8.6
	var acc := (target_force - _sway_force) * k - _sway_vel * c
	_sway_vel += acc * dt
	_sway_force += _sway_vel * dt
	_apply_sway_force(_sway_force)

func _apply_sway_force(force: Vector3) -> void:
	if _vrm_root != null and _is_vrm_toplevel(_vrm_root):
		_vrm_root.set("springbone_add_force", force)
	if _secondary != null:
		_secondary.set("springbone_add_force", force)

func _ensure_anchor() -> void:
	if is_instance_valid(_anchor):
		return
	_anchor = Node3D.new()
	_anchor.name = "SpringBoneInertiaAnchor"
	_anchor.top_level = true
	_character_root.add_child(_anchor)

func _snap_anchor() -> void:
	if _anchor == null or _character_root == null:
		return
	_anchor.global_position = _character_root.global_position
	_anchor.global_rotation = Vector3.ZERO
	_has_anchor_pos = true

func _apply_world_inertia_center() -> void:
	# Override per-model center_bone (e.g. Shino's Root_) so cloth/hair/skirt feel horizontal motion.
	if _is_vrm_toplevel(_vrm_root):
		_vrm_root.set("override_springbone_center", true)
		_vrm_root.set("default_springbone_center", _anchor)
	_secondary.set("override_springbone_center", true)
	_secondary.set("default_springbone_center", _anchor)

func _tune_spring_bones() -> void:
	var raw_bones = _secondary.get("spring_bones")
	if not (raw_bones is Array) or raw_bones.is_empty():
		return

	var tuned: Array[VRMSpringBone] = []
	for entry in raw_bones:
		var sb := entry as VRMSpringBone
		if sb == null:
			continue
		var dup := sb.duplicate() as VRMSpringBone
		var label := (dup.resource_name + " " + dup.comment + " " + " ".join(dup.joint_nodes)).to_lower()
		var is_ear := ("ear" in label or "mimi" in label or "neko" in label)
		var is_bust := ("bust" in label or "breast" in label)
		var is_hair := ("hair" in label)
		var is_tail := ("tail" in label)
		var target_drag_range := cloth_drag_range
		if is_ear:
			dup.stiffness_scale = maxf(dup.stiffness_scale, min_ear_stiffness)
			target_drag_range = ear_drag_range
		elif is_hair:
			dup.stiffness_scale = maxf(dup.stiffness_scale, min_hair_stiffness)
			dup.gravity_scale = maxf(dup.gravity_scale, min_hair_gravity)
			target_drag_range = hair_drag_range
		else:
			dup.stiffness_scale = maxf(dup.stiffness_scale, min_cloth_stiffness)
			if is_tail:
				dup.gravity_scale = maxf(dup.gravity_scale, min_tail_gravity)
			elif not is_bust:
				dup.gravity_scale = maxf(dup.gravity_scale, min_cloth_gravity)
		dup.drag_force_scale = clampf(dup.drag_force_scale, target_drag_range.x, target_drag_range.y)
		# Raise low per-joint drag entries (e.g. pixiv TopsUpperLeg [0.1, 1.0]) so damping stays balanced.
		if not dup.drag_force.is_empty() and dup.drag_force_scale > 0.0:
			var dr_copy := dup.drag_force.duplicate()
			var min_eff_drag := target_drag_range.x * 0.65
			for i in range(dr_copy.size()):
				var eff := dup.drag_force_scale * dr_copy[i]
				if eff < min_eff_drag:
					dr_copy[i] = min_eff_drag / dup.drag_force_scale
			dup.drag_force = dr_copy
		tuned.append(dup)

	if tuned.is_empty():
		return
	if _is_vrm_toplevel(_vrm_root):
		_vrm_root.set("spring_bones", tuned)
	_secondary.set("spring_bones", tuned)

func _find_secondary(model_root: Node3D) -> Node3D:
	var by_name := model_root.find_child("secondary", true, false) as Node3D
	if by_name != null and _is_vrm_secondary(by_name):
		return by_name
	for node in model_root.find_children("*", "Node3D", true, false):
		if _is_vrm_secondary(node):
			return node as Node3D
	return null

func _is_vrm_secondary(node: Node) -> bool:
	var s := node.get_script() as Script
	return s != null and s.resource_path.ends_with("vrm_secondary.gd")

func _is_vrm_toplevel(node: Node) -> bool:
	var s := node.get_script() as Script
	return s != null and s.resource_path.ends_with("vrm_toplevel.gd")
