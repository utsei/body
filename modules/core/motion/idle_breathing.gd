extends Node
class_name IdleBreathing

@export var arm_drop_deg: float = 73.0
@export var breath_speed: float = 1.5
@export var breath_amount_deg: float = 2.0
@export var hip_sway_roll_deg: float = 0.9
@export var hip_sway_yaw_deg: float = 1.4

var _time: float = 0.0

func sample(delta: float) -> Dictionary:
	_time += delta
	var breath := sin(_time * breath_speed)
	var deep_breath := maxf(0.0, sin(_time * 0.38)) * 0.55
	var chest_rise := breath + deep_breath
	var sway_slow := sin(_time * 0.55)
	var sway_lag := sin(_time * 0.55 - 0.55)
	var turn_slow := sin(_time * 0.34 + 0.7)
	var drop_rad := deg_to_rad(arm_drop_deg)
	var breath_arm_rad := deg_to_rad(chest_rise * 1.25)

	var hip_pitch := deg_to_rad(chest_rise * 0.45)
	var hip_yaw := deg_to_rad(turn_slow * hip_sway_yaw_deg)
	var hip_roll := deg_to_rad(sway_slow * hip_sway_roll_deg)

	# Keep arms hanging cleanly along the sides while hips and torso gently breathe and shift weight.
	return {
		"Hips": Vector3(hip_pitch, hip_yaw, hip_roll),
		"LeftUpperLeg": Vector3(-hip_pitch * 0.5, -hip_yaw * 0.55, -hip_roll * 0.6),
		"RightUpperLeg": Vector3(-hip_pitch * 0.5, -hip_yaw * 0.55, -hip_roll * 0.6),
		"Spine": Vector3(deg_to_rad(chest_rise * 0.9), deg_to_rad(turn_slow * 0.7), deg_to_rad(sway_slow * 1.1)),
		"Chest": Vector3(deg_to_rad(chest_rise * breath_amount_deg), deg_to_rad(-turn_slow * 0.9), deg_to_rad(-sway_lag * 0.9)),
		"Neck": Vector3(deg_to_rad(sin(_time * breath_speed - 0.5) * 1.2), deg_to_rad(turn_slow * 0.6), deg_to_rad(-sway_lag * 0.8)),
		"LeftShoulder": Vector3(0.0, 0.0, deg_to_rad(chest_rise * 1.15)),
		"RightShoulder": Vector3(0.0, 0.0, deg_to_rad(-chest_rise * 1.15)),
		"LeftUpperArm": Vector3(deg_to_rad(sway_lag * 0.7), 0.0, -(drop_rad - breath_arm_rad)),
		"LeftLowerArm": Vector3.ZERO,
		"LeftHand": Vector3.ZERO,
		"RightUpperArm": Vector3(deg_to_rad(-sway_lag * 0.7), 0.0, drop_rad - breath_arm_rad),
		"RightLowerArm": Vector3.ZERO,
		"RightHand": Vector3.ZERO,
	}
