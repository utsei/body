extends RefCounted

# Generate successive movement goals in shoulder space. Only the current and
# next goal are retained, even during a long conversation or dance.
var _rng := RandomNumberGenerator.new()
var _mode := ""
var _phase := 0.0
var _period := 0.0
var _lead := 1
var _from := {}
var _to := {}
var _voice := 0.0
var _weight := 0.0
var _last_voice := 0.0

func reset() -> void:
	_mode = ""
	_voice = 0.0
	_last_voice = 0.0
	_weight = 0.0

func _goal() -> Dictionary:
	var goal := {
		"turn": _rng.randf_range(-1, 1),
		"lean": _rng.randf_range(-1, 1),
		"stride": _rng.randf_range(-0.11, 0.29),
		"spread": _rng.randf_range(0.015, 0.24),
		"lift": _rng.randf_range(0.55, 1.0),
	}
	var dominant := 1 if _rng.randf() < 0.5 else -1
	for side in [-1, 1]:
		var reach := _rng.randf()
		var high := _rng.randf()
		var forward := _rng.randf()
		var emphasis := 1.0 if side == dominant else _rng.randf_range(0.1, 0.85)
		match _mode:
			"dance":
				goal[side] = Vector3(0.13 + reach * 0.28, -0.22 + high * 0.52, 0.14 + forward * 0.19)
			"cry":
				# Travel between the sternum and the cheek on a sob.
				goal[side] = Vector3(0.055 + reach * 0.055, -0.23 + emphasis * (0.21 + high * 0.09), 0.155 + forward * 0.055)
			_:
				goal[side] = Vector3(0.13 + reach * 0.18, -0.32 + high * emphasis * 0.20, 0.16 + forward * emphasis * 0.18)
	return goal

func sample(arms: ProceduralGesture, delta: float, mode: String, level: float, intensity: float) -> Dictionary:
	if mode.is_empty():
		reset()
		return {}
	if mode != _mode:
		_mode = mode
		_phase = 0.0
		_lead = 1 if _rng.randf() < 0.5 else -1
		_period = _rng.randf_range(0.46, 0.69) if mode == "dance" else _rng.randf_range(0.68, 1.24)
		_from = _goal()
		_to = _goal()
		_weight = 0.0
	var dance := mode == "dance"
	var crying := mode == "cry"
	_voice = lerpf(_voice, level, 1.0 - exp(-delta * (15.0 if level > _voice else 5.0)))
	# Emphasize syllable onsets and relax again on a sustained vowel.
	_last_voice = lerpf(_last_voice, _voice, 1.0 - exp(-delta * 3.5))
	var onset := maxf(0, _voice - _last_voice)
	_weight = minf(1.0, _weight + delta * 2.6)
	var weight := smoothstep(0.0, 1.0, _weight) * intensity
	_phase += delta * (1.0 + 0.44 * _voice) / _period
	while _phase >= 1.0:
		_phase -= 1.0
		_lead *= -1
		_from = _to
		_to = _goal()
		if not dance:
			_period = _rng.randf_range(0.55, 1.25)
	var u := smoothstep(0.0, 1.0, _phase)
	var turn := lerpf(_from.turn, _to.turn, u)
	var lean := lerpf(_from.lean, _to.lean, u)
	var beat := sin(PI * _phase) ** 2
	var accent := beat * float(_from.lift)
	var sob := accent * (0.6 + 0.4 * cos(TAU * _phase * 2.0)) if crying else 0.0
	var drive := 1.0 if dance else (0.3 + 0.7 * _voice)
	var shift := _lead * sin(PI * _phase) if dance else lean * 0.36
	var roll := -shift * (0.075 if dance else 0.042)
	var twist := turn * (0.15 if dance else 0.055)
	var curl := 0.15 + sob * 0.068 if crying else 0.025 * drive * beat
	var bones := {
		"Hips": Vector3(0, twist, roll),
		"Spine": Vector3(curl * 0.45, -twist * 0.6, -roll * 0.7),
		"Chest": Vector3(curl + drive * 0.04, -twist, -roll),
		"UpperChest": Vector3(sob * 0.045, -twist * 0.35, lean * 0.035),
		"Neck": Vector3(curl * 0.55 + _voice * 0.045, twist * 0.4, lean * 0.06),
	}
	var fingers := {}
	var hip := Basis.from_euler(bones.Hips)
	for side in [-1, 1]:
		var prefix := "Left" if side > 0 else "Right"
		var wrist := (_from[side] as Vector3).lerp(_to[side], u)
		var pulse := accent * drive
		wrist.y += 0.055 * pulse + 0.045 * _voice + 0.045 * onset + 0.024 * sob
		wrist.z += 0.04 * _voice
		var direction := Vector3(-side * 0.22, 0.32 + wrist.y * 1.6, 1)
		var palm := Vector3(-side, 0.45 + turn * 0.22, 0.1)
		if crying:
			direction = Vector3(-side * 0.25, 1, -0.15)
			palm = Vector3(-side * 0.5, 0.1, -1)
		arms.solve_arm(bones, side, wrist, direction, palm)
		bones[prefix + "Shoulder"] = Vector3(0, -side * curl * 0.5, side * (0.18 * wrist.y + sob * 0.10 + pulse * 0.06))
		for finger in HandPose.FINGERS:
			for segment in HandPose.SEGMENTS:
				fingers[prefix + finger + segment] = Vector3(0, 0, side * weight * (pulse * 0.14 - sob * 0.18 + wrist.y * 0.21))

		# Shift onto the support leg before lifting the opposite knee.
		var lift := accent * beat if dance and side != _lead else 0.0
		var bend := (0.18 + beat * 0.22 if dance else 0.075 + 0.09 * (sob + pulse)) + lift * 0.88
		# Counter the forward/back displacement from pelvic yaw at each hip.
		var thigh := Vector3(
			-bend * 0.51 - lift * float(_from.stride) - side * twist * 0.11,
			0, -shift * 0.085 + side * lift * float(_from.spread)
		)
		bones[prefix + "UpperLeg"] = (hip.inverse() * Basis.from_euler(thigh)).get_euler()
		bones[prefix + "LowerLeg"] = Vector3(bend, 0, 0)
		bones[prefix + "Foot"] = Vector3(-bend - thigh.x + lift * 0.36, 0, -thigh.z)
		bones[prefix + "Toes"] = Vector3(-lift * 0.28 - pulse * 0.04, 0, 0)
	return {
		"weight": weight, "overrides": bones, "additive": fingers,
		"plant_feet": true, "anchor_feet": true,
		"head_bias": Vector3(curl + _voice * 0.08 + onset * 0.075 + (accent * 0.1 if dance else 0.0), twist * 0.5, lean * 0.09) * weight,
	}
