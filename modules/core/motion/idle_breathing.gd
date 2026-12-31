extends Node
class_name IdleBreathing

@export var arm_drop_deg: float = 73.0
@export var breath_speed: float = 1.5
@export var breath_amount_deg: float = 1.8

var _time: float = 0.0

func sample(delta: float) -> Dictionary:
	_time += delta
	var breath := sin(_time * breath_speed)
	var deep_breath := maxf(0.0, sin(_time * 0.38)) * 0.55
	var chest_rise := breath + deep_breath
	var drop_rad := deg_to_rad(arm_drop_deg)
	var breath_arm_rad := deg_to_rad(chest_rise * 1.1)

	# Keep arms hanging cleanly straight along the sides while idle.
	return {
		"Spine": Vector3(deg_to_rad(chest_rise * 0.6), 0.0, deg_to_rad(sin(_time * 0.55) * 0.8)),
		"Chest": Vector3(deg_to_rad(chest_rise * breath_amount_deg), 0.0, deg_to_rad(-sin(_time * 0.55) * 0.5)),
		"Neck": Vector3(deg_to_rad(sin(_time * breath_speed - 0.5) * 0.8), 0.0, 0.0),
		"LeftShoulder": Vector3(0.0, 0.0, deg_to_rad(chest_rise * 1.0)),
		"RightShoulder": Vector3(0.0, 0.0, deg_to_rad(-chest_rise * 1.0)),
		"LeftUpperArm": Vector3(0.0, 0.0, -(drop_rad - breath_arm_rad)),
		"LeftLowerArm": Vector3.ZERO,
		"LeftHand": Vector3.ZERO,
		"RightUpperArm": Vector3(0.0, 0.0, drop_rad - breath_arm_rad),
		"RightLowerArm": Vector3.ZERO,
		"RightHand": Vector3.ZERO,
	}
