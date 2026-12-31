extends Camera3D
class_name OrbitCamera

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

var _target: Vector3
var _distance: float
var _yaw_deg: float
var _pitch_deg: float
var _dragging_orbit: bool = false
var _dragging_pan: bool = false

func _ready() -> void:
	reset_view()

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
