extends Node
class_name MotionService

var _rig: VRMRig
var _remaining_duration: float = 0.0
var _active_motion: String = "idle"

func setup(rig: VRMRig) -> void:
	_rig = rig
	_remaining_duration = 0.0
	_active_motion = "idle"

func play_motion(motion_name: String, duration: float = 0.0) -> void:
	print("utsei/body: motion=%s duration=%.2f" % [motion_name, duration])
	_active_motion = motion_name
	_remaining_duration = maxf(duration, 0.0)
	if _rig != null and _rig.has_animation(motion_name):
		_rig.animation_player.play(motion_name)

func stop_motion() -> void:
	_active_motion = "idle"
	_remaining_duration = 0.0
	if _rig != null and _rig.has_animation("idle"):
		_rig.animation_player.play("idle")

func _process(delta: float) -> void:
	if _remaining_duration <= 0.0:
		return
	_remaining_duration -= delta
	if _remaining_duration <= 0.0:
		stop_motion()
