extends Node
class_name LookAtService

@export var config: LookAtConfig
@export var default_target: Vector3 = Vector3(0.0, 1.45, 1.5)
@export var command_hold_duration: float = 6.0

var _camera: Camera3D
var _head_solver: HeadSolver
var _active: bool = true
var _hold_timer: float = -1.0
var _target_world: Vector3 = Vector3(0.0, 1.45, 1.5)

func setup(rig: VRMRig, camera: Camera3D = null) -> void:
	_camera = camera
	if config == null:
		config = LookAtConfig.new()
	_head_solver = get_node_or_null("HeadSolver") as HeadSolver
	if _head_solver != null:
		_head_solver.setup(rig, config)
	_target_world = default_target
	_active = true
	_hold_timer = -1.0

func set_target(target: Vector3) -> void:
	print("utsei/body: look_at=%s" % [target])
	_target_world = target
	_active = true
	_hold_timer = command_hold_duration

func set_ambient_target(target: Vector3, hold_duration: float = 3.0) -> void:
	if is_instance_valid(_camera) or _hold_timer > 0.0:
		return
	_target_world = target
	_active = true
	_hold_timer = hold_duration

func clear_target() -> void:
	_target_world = default_target
	_hold_timer = -1.0
	_active = true

func _process(delta: float) -> void:
	if _hold_timer >= 0.0:
		_hold_timer -= delta
		if _hold_timer <= 0.0:
			clear_target()
	if _head_solver != null:
		if _hold_timer <= 0.0 and is_instance_valid(_camera):
			_head_solver.update(delta, true, _camera.global_position, true)
		else:
			_head_solver.update(delta, _active, _target_world)
