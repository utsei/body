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
			"nod": _duration = 1.2
			"shake": _duration = 1.3
			"wave": _duration = 2.6
			"bow": _duration = 1.9
			"tilt": _duration = 2.2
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
			var nod_wave := sin(t * TAU * 1.65)
			var follow := sin(t * TAU * 1.65 - 0.45)
			return {
				"overrides": {},
				"additive": {
					"Chest": Vector3(deg_to_rad(3.5 * follow * env), 0.0, 0.0),
					"Neck": Vector3(deg_to_rad(13.0 * nod_wave * env), 0.0, 0.0),
				},
			}
		"shake":
			var shake_wave := sin(t * TAU * 1.8)
			return {
				"overrides": {},
				"additive": {
					"Chest": Vector3(0.0, deg_to_rad(-3.0 * shake_wave * env), 0.0),
					"Neck": Vector3(0.0, deg_to_rad(17.0 * shake_wave * env), 0.0),
				},
			}
		"tilt":
			return {
				"overrides": {},
				"additive": {
					"Chest": Vector3(0.0, 0.0, deg_to_rad(-3.0 * env)),
					"Neck": Vector3(deg_to_rad(3.0 * env), 0.0, deg_to_rad(15.0 * env)),
				},
			}
		"bow":
			return {
				"overrides": {},
				"additive": {
					"Spine": Vector3(deg_to_rad(12.0 * env), 0.0, 0.0),
					"Chest": Vector3(deg_to_rad(18.0 * env), 0.0, 0.0),
					"Neck": Vector3(deg_to_rad(10.0 * env), 0.0, 0.0),
				},
			}
		"wave":
			# Natural friendly wave: elbow sits comfortably near shoulder height and slightly forward,
			# forearm waves side-to-side with lagging wrist follow-through, soft torso lean & head tilt.
			var phase := t * TAU * 1.9
			var forearm_swing := sin(phase) * 20.0
			var wrist_swing := sin(phase - 0.55) * 18.0
			var body_bob := sin(phase * 0.5) * 1.8
			return {
				"weight": env,
				"overrides": {
					"RightShoulder": Vector3(0.0, deg_to_rad(8.0), deg_to_rad(-5.0)),
					"RightUpperArm": Vector3(deg_to_rad(-4.0), deg_to_rad(38.0), deg_to_rad(14.0)),
					"RightLowerArm": Vector3(deg_to_rad(-8.0), deg_to_rad(12.0), deg_to_rad(-102.0 + forearm_swing)),
					"RightHand": Vector3(0.0, 0.0, deg_to_rad(wrist_swing)),
				},
				"additive": {
					"Spine": Vector3(deg_to_rad(2.0 * env), 0.0, deg_to_rad(3.2 * env)),
					"Chest": Vector3(deg_to_rad(2.5 * env), deg_to_rad(-5.0 * env), deg_to_rad((2.8 + body_bob * 0.4) * env)),
					"Neck": Vector3(deg_to_rad(-2.0 * env), deg_to_rad(3.0 * env), deg_to_rad(-7.5 * env)),
					"LeftUpperArm": Vector3(0.0, 0.0, deg_to_rad(-4.0 * env)),
				},
			}
	return {}

func _envelope(t: float, total: float) -> float:
	if total <= 0.0:
		return 1.0
	var fade_in := minf(0.42, total * 0.3)
	var fade_out := minf(0.55, total * 0.35)
	if t < fade_in:
		return smoothstep(0.0, fade_in, t)
	if t > total - fade_out:
		return smoothstep(total, total - fade_out, t)
	return 1.0
