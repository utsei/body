extends Node
class_name LookAtService

@export var config: LookAtConfig

var _head_solver: HeadSolver
var _active: bool = false
var _target_world: Vector3 = Vector3(0.0, 1.4, 1.0)

func setup(rig: VRMRig) -> void:
	if config == null:
		config = LookAtConfig.new()
	_head_solver = get_node_or_null("HeadSolver") as HeadSolver
	if _head_solver != null:
		_head_solver.setup(rig, config)

func set_target(target: Vector3) -> void:
	print("utsei/body: look_at=%s" % [target])
	_target_world = target
	_active = true

func clear_target() -> void:
	_active = false

func _process(delta: float) -> void:
	if _head_solver != null:
		_head_solver.update(delta, _active, _target_world)
