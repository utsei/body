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

@export_group("Secondary Sway")
@export var idle_sway_force: float = 0.075
@export var idle_sway_speed: float = 0.65
@export var speech_sway_boost: float = 0.135
@export var speech_sway_speed: float = 1.65
@export var speech_level_smooth_speed: float = 6.0
@export var speech_blend_in_speed: float = 4.2
@export var speech_blend_out_speed: float = 2.6
@export var max_sway_force: float = 0.23
@export var sway_gravity_bias: float = 0.015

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
var _speech_sway_time: float = 0.0
var _sway_force: Vector3 = Vector3.ZERO

func setup(rig: VRMRig, character_root: Node3D) -> void:
	_character_root = character_root
	_secondary = null
	_vrm_root = null
	_has_anchor_pos = false
	_sway_force = Vector3.ZERO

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
	var blend_speed := speech_blend_in_speed if _speaking else speech_blend_out_speed
	var target_blend := 1.0 if _speaking else 0.0
	_speech_blend = lerpf(_speech_blend, target_blend, 1.0 - exp(-dt * blend_speed))
	_smooth_speech_level = lerpf(_smooth_speech_level, _raw_speech_level, 1.0 - exp(-dt * speech_level_smooth_speed))

	_sway_time += dt * idle_sway_speed
	_speech_sway_time += dt * speech_sway_speed * (0.85 + 0.5 * _smooth_speech_level)

	# Multi-harmonic slow air/weight drift keeps cloth, hair, and tail alive while idle.
	var it := _sway_time
	var idle_vec := Vector3(
		sin(it * 1.0) * 0.72 + sin(it * 0.43 + 1.1) * 0.38,
		-sway_gravity_bias + sin(it * 0.77 + 0.6) * 0.16,
		cos(it * 0.61 + 0.4) * 0.45 + sin(it * 1.29 + 2.0) * 0.25
	) * idle_sway_force

	# Speech-driven inertial cadence follows voice envelope smoothly without jitter.
	var st := _speech_sway_time
	var speech_amp := _speech_blend * (0.45 + 0.55 * _smooth_speech_level) * speech_sway_boost
	var speech_vec := Vector3(
		sin(st * 1.05 + 0.3) * 0.85 + sin(st * 0.57 + 1.7) * 0.32,
		-0.28 + sin(st * 1.62) * 0.38,
		cos(st * 0.89 + 0.8) * 0.58 + sin(st * 1.37 + 2.4) * 0.28
	) * speech_amp

	var target_force := idle_vec + speech_vec
	if target_force.length() > max_sway_force:
		target_force = target_force.normalized() * max_sway_force

	var smooth_alpha := 1.0 - exp(-dt * 7.5)
	_sway_force = _sway_force.lerp(target_force, smooth_alpha)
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
		var is_hair := ("hair" in label)
		if is_ear:
			dup.stiffness_scale = maxf(dup.stiffness_scale, min_ear_stiffness)
			dup.drag_force_scale = clampf(dup.drag_force_scale, ear_drag_range.x, ear_drag_range.y)
		elif is_hair:
			dup.stiffness_scale = maxf(dup.stiffness_scale, min_hair_stiffness)
			dup.drag_force_scale = clampf(dup.drag_force_scale, hair_drag_range.x, hair_drag_range.y)
		else:
			dup.stiffness_scale = maxf(dup.stiffness_scale, min_cloth_stiffness)
			dup.drag_force_scale = clampf(dup.drag_force_scale, cloth_drag_range.x, cloth_drag_range.y)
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
