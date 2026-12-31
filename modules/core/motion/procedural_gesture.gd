extends Node
class_name ProceduralGesture

var _active: String = "idle"
var _elapsed: float = 0.0
var _duration: float = 0.0

func play(gesture_name: String, duration: float = 0.0) -> bool:
	var lower := gesture_name.to_lower()
	if not ["idle", "nod", "shake", "wave", "bow", "tilt"].has(lower):
		return false
	_active = lower
	_elapsed = 0.0
	if duration > 0.0:
		_duration = duration
	else:
		match lower:
			"nod": _duration = 1.1
			"shake": _duration = 1.2
			"wave": _duration = 2.4
			"bow": _duration = 1.8
			"tilt": _duration = 2.0
			_: _duration = 0.0
	return true

func stop() -> void:
	_active = "idle"
	_elapsed = 0.0
	_duration = 0.0

func sample(delta: float) -> Dictionary:
	if _active == "idle":
		return {}
	_elapsed += delta
	if _duration > 0.0 and _elapsed >= _duration:
		stop()
		return {}

	var t := _elapsed
	var env := _envelope(t, _duration)
	match _active:
		"nod":
			return {
				"Neck": Vector3(deg_to_rad(14.0 * sin(t * TAU * 1.8) * env), 0.0, 0.0),
			}
		"shake":
			return {
				"Neck": Vector3(0.0, deg_to_rad(18.0 * sin(t * TAU * 2.0) * env), 0.0),
			}
		"tilt":
			return {
				"Neck": Vector3(0.0, 0.0, deg_to_rad(16.0 * env)),
			}
		"bow":
			return {
				"Chest": Vector3(deg_to_rad(24.0 * env), 0.0, 0.0),
				"Neck": Vector3(deg_to_rad(10.0 * env), 0.0, 0.0),
			}
		"wave":
			var swing := sin(t * TAU * 2.2) * 16.0
			return {
				"RightUpperArm": Vector3(0.0, deg_to_rad(-10.0 * env), deg_to_rad(-88.0 * env)),
				"RightLowerArm": Vector3(0.0, 0.0, deg_to_rad((-85.0 + swing) * env)),
			}
	return {}

func _envelope(t: float, total: float) -> float:
	if total <= 0.0:
		return 1.0
	var fade := minf(0.25, total * 0.25)
	if t < fade:
		return smoothstep(0.0, fade, t)
	if t > total - fade:
		return smoothstep(total, total - fade, t)
	return 1.0
