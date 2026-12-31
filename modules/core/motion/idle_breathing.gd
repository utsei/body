extends Node
class_name IdleBreathing

@export var arm_drop_deg: float = 68.0
@export var breath_speed: float = 1.6
@export var breath_amount_deg: float = 1.8

var _time: float = 0.0

func sample(delta: float) -> Dictionary:
	_time += delta
	var breath := sin(_time * breath_speed)
	var drop_rad := deg_to_rad(arm_drop_deg)
	var breath_arm_rad := deg_to_rad(breath * 1.2)
	return {
		"Chest": Vector3(deg_to_rad(breath * breath_amount_deg), 0.0, 0.0),
		"LeftUpperArm": Vector3(0.0, 0.0, -(drop_rad - breath_arm_rad)),
		"RightUpperArm": Vector3(0.0, 0.0, drop_rad - breath_arm_rad),
	}
