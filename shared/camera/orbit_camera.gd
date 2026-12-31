extends Camera3D
class_name OrbitCamera

signal character_drag_requested(world_delta: Vector3)
signal reset_requested

@export var target: Vector3 = Vector3(0.0, 0.92, 0.0)
@export var closeup_target: Vector3 = Vector3(0.0, 1.46, 0.04)
@export var distance: float = 2.2
@export var min_distance: float = 0.45
@export var max_distance: float = 6.0
@export var yaw_deg: float = 0.0
@export var pitch_deg: float = 0.0
@export var min_pitch_deg: float = -75.0
@export var max_pitch_deg: float = 75.0
@export var orbit_sensitivity: float = 0.35
@export var pan_sensitivity: float = 0.002
@export var zoom_step: float = 0.12

@export var auto_fit_to_rig: bool = true
@export var pan_moves_character: bool = true

var _target: Vector3
var _distance: float
var _yaw_deg: float
var _pitch_deg: float
var _dragging_orbit: bool = false
var _dragging_pan: bool = false

func _ready() -> void:
	reset_view()

func fit_to_rig(rig: VRMRig) -> void:
	if not auto_fit_to_rig or rig == null or rig.model_root == null:
		return

	var bounds := _compute_model_bounds(rig.model_root)
	var has_bounds := bounds.size.y > 0.1
	var min_y := bounds.position.y if has_bounds else 0.0
	var max_y := bounds.end.y if has_bounds else 1.6
	var height := maxf(max_y - min_y, 0.5)
	var center_x := bounds.get_center().x if has_bounds else rig.model_root.global_position.x
	var center_z := bounds.get_center().z if has_bounds else rig.model_root.global_position.z

	var fallback_head := Vector3(center_x, min_y + height * 0.88, center_z)
	closeup_target = _find_head_focus(rig.skeleton, height, fallback_head)
	target = Vector3(center_x, min_y + height * 0.55, center_z)

	var v_fov := maxf(deg_to_rad(fov), 0.1)
	var ideal_distance := (height / 0.72) / (2.0 * tan(v_fov * 0.5))
	min_distance = clampf(height * 0.28, 0.3, 0.6)
	distance = clampf(ideal_distance, min_distance + 0.1, max_distance)
	reset_view()

func _find_head_focus(skeleton: Skeleton3D, height: float, fallback: Vector3) -> Vector3:
	if skeleton == null:
		return fallback
	var skel_xf := skeleton.global_transform
	var left_eye := skeleton.find_bone("LeftEye")
	var right_eye := skeleton.find_bone("RightEye")
	if left_eye >= 0 and right_eye >= 0:
		var le := skel_xf * skeleton.get_bone_global_rest(left_eye).origin
		var re := skel_xf * skeleton.get_bone_global_rest(right_eye).origin
		return (le + re) * 0.5
	var head := skeleton.find_bone("Head")
	if head >= 0:
		var hp := skel_xf * skeleton.get_bone_global_rest(head).origin
		var eye_offset := clampf(height * 0.045, 0.04, 0.12)
		return hp + Vector3(0.0, eye_offset, 0.0)
	return fallback

func _compute_model_bounds(root: Node3D) -> AABB:
	var combined := AABB()
	var initialized := false
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var aabb := mi.global_transform * mi.get_aabb()
		if not initialized:
			combined = aabb
			initialized = true
		else:
			combined = combined.merge(aabb)
	return combined

func reset_view() -> void:
	_target = target
	_distance = clampf(distance, min_distance, max_distance)
	_yaw_deg = yaw_deg
	_pitch_deg = clampf(pitch_deg, min_pitch_deg, max_pitch_deg)
	_update_transform()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and mb.double_click:
				reset_view()
				reset_requested.emit()
			elif mb.pressed and mb.shift_pressed:
				_dragging_pan = true
				_dragging_orbit = false
			elif mb.pressed:
				_dragging_orbit = true
				_dragging_pan = false
			else:
				_dragging_orbit = false
				_dragging_pan = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging_pan = mb.pressed
			if mb.pressed:
				_dragging_orbit = false
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(1.0 - zoom_step)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(1.0 + zoom_step)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging_orbit:
			_yaw_deg -= mm.relative.x * orbit_sensitivity
			_pitch_deg = clampf(_pitch_deg + mm.relative.y * orbit_sensitivity, min_pitch_deg, max_pitch_deg)
			_update_transform()
		elif _dragging_pan:
			if pan_moves_character:
				var horiz_right := Vector3(global_basis.x.x, 0.0, global_basis.x.z)
				if horiz_right.length_squared() < 0.0001:
					horiz_right = Vector3.RIGHT
				else:
					horiz_right = horiz_right.normalized()
				var viewport_h := maxf(get_viewport().get_visible_rect().size.y, 1.0)
				var world_per_px := (2.0 * _distance * tan(deg_to_rad(fov) * 0.5)) / viewport_h
				character_drag_requested.emit(horiz_right * mm.relative.x * world_per_px)
			else:
				var scale := pan_sensitivity * _distance
				_target += (-global_basis.x * mm.relative.x + global_basis.y * mm.relative.y) * scale
				_update_transform()
	elif event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		if mg.factor > 0.0:
			_zoom(1.0 / mg.factor)
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_R:
			reset_view()
			reset_requested.emit()

func _zoom(factor: float) -> void:
	_distance = clampf(_distance * factor, min_distance, max_distance)
	_update_transform()

func _update_transform() -> void:
	var yaw := deg_to_rad(_yaw_deg)
	var pitch := deg_to_rad(_pitch_deg)
	var offset := Vector3(
		cos(pitch) * sin(yaw),
		sin(pitch),
		cos(pitch) * cos(yaw)
	) * _distance
	var wide_distance := maxf(min_distance + 0.01, distance)
	var closeup_weight := 1.0 - smoothstep(min_distance, wide_distance, _distance)
	var focus := _target + (closeup_target - target) * closeup_weight
	global_position = focus + offset
	look_at(focus, Vector3.UP)
