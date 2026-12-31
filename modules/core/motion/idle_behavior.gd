extends Node
class_name IdleBehavior

@export var enabled: bool = true
@export var first_action_delay: float = 8.0
@export var interval_min: float = 10.0
@export var interval_max: float = 18.0

var _expression_service: ExpressionService
var _motion_service: MotionService
var _look_at_service: LookAtService
var _idle_timer: float = 8.0
var _rng := RandomNumberGenerator.new()

func setup(
	expression_service: ExpressionService,
	motion_service: MotionService,
	look_at_service: LookAtService
) -> void:
	_rng.randomize()
	_expression_service = expression_service
	_motion_service = motion_service
	_look_at_service = look_at_service
	_idle_timer = first_action_delay

func notify_interaction() -> void:
	_idle_timer = _rng.randf_range(interval_min, interval_max)

func _process(delta: float) -> void:
	if not enabled or (_motion_service != null and _motion_service.is_busy()):
		return
	_idle_timer -= delta
	if _idle_timer <= 0.0:
		_trigger_ambient_action()
		_idle_timer = _rng.randf_range(interval_min, interval_max)

func _trigger_ambient_action() -> void:
	var roll := _rng.randi_range(0, 4)
	match roll:
		0:
			# Curious soft head tilt with subtle relaxed smile
			if _motion_service != null:
				_motion_service.play_motion("tilt", 2.4)
			if _expression_service != null:
				_expression_service.set_expression("relaxed", 0.55, 2.4)
		1:
			# Gentle glance to the side, then naturally returns to the user
			if _look_at_service != null:
				var side := -0.45 if _rng.randf() < 0.5 else 0.45
				_look_at_service.set_ambient_target(Vector3(side, _rng.randf_range(1.36, 1.54), 1.5), 3.2)
		2:
			# Soft little attentive nod
			if _motion_service != null:
				_motion_service.play_motion("nod", 1.2)
		3:
			# Warm fleeting smile while looking at user
			if _look_at_service != null:
				_look_at_service.set_ambient_target(Vector3(0.0, 1.45, 1.5), 3.0)
			if _expression_service != null:
				_expression_service.set_expression("happy", 0.5, 2.2)
		4:
			# Slight upward thoughtful glance
			if _look_at_service != null:
				_look_at_service.set_ambient_target(Vector3(_rng.randf_range(-0.2, 0.2), 1.62, 1.5), 2.8)
