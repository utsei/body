extends Node
class_name ProceduralGesture

var _active: String = "idle"
var _elapsed: float = 0.0
var _duration: float = 0.0

const SUPPORTED := [
	"idle", "nod", "shake", "wave", "bow", "tilt",
	"thumbs_up", "peace", "clap", "raise_hand",
	"shrug", "cheer", "think", "point", "hips", "cross_arms",
	"hug", "salto", "frontflip", "jump", "spin", "dance"
]

func play(gesture_name: String, duration: float = 0.0) -> bool:
	var lower := gesture_name.to_lower()
	match lower:
		"thumb_up", "thumbsup", "like", "jempol": lower = "thumbs_up"
		"v", "victory": lower = "peace"
		"hand_on_hip", "hands_on_hips": lower = "hips"
		"arms_crossed": lower = "cross_arms"
		"peluk", "embrace": lower = "hug"
		"backflip", "flip", "salto_belakang": lower = "salto"
		"salto_depan": lower = "frontflip"
		"lompat", "hop": lower = "jump"
		"putar", "twirl": lower = "spin"
		"joget", "menari": lower = "dance"
	if not SUPPORTED.has(lower):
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
			"thumbs_up": _duration = 2.8
			"peace": _duration = 2.8
			"clap": _duration = 2.4
			"raise_hand": _duration = 2.6
			"shrug": _duration = 2.2
			"cheer": _duration = 2.6
			"think": _duration = 3.0
			"point": _duration = 2.5
			"hips": _duration = 3.2
			"cross_arms": _duration = 3.2
			"hug": _duration = 3.2
			"salto": _duration = 1.6
			"frontflip": _duration = 1.6
			"jump": _duration = 1.15
			"spin": _duration = 1.5
			"dance": _duration = 3.6
			_: _duration = 0.0
	return true

func stop() -> void:
	_active = "idle"
	_elapsed = 0.0
	_duration = 0.0

func get_active() -> String:
	return _active

func sample(delta: float) -> Dictionary:
	if _active == "idle":
		return {}
	_elapsed += delta
	if _duration > 0.0 and _elapsed >= _duration:
		stop()
		return {}

	var t := _elapsed
	var p := clampf(t / _duration, 0.0, 1.0) if _duration > 0.0 else 0.5
	var env := _envelope(t, _duration)
	match _active:
		"nod":
			var nod_wave := sin(t * TAU * 1.65)
			var follow := sin(t * TAU * 1.65 - 0.45)
			return {
				"weight": env,
				"overrides": {},
				"additive": {
					"Chest": Vector3(deg_to_rad(3.5 * follow * env), 0.0, 0.0),
					"Neck": Vector3(deg_to_rad(13.0 * nod_wave * env), 0.0, 0.0),
				},
			}
		"shake":
			var shake_wave := sin(t * TAU * 1.8)
			return {
				"weight": env,
				"overrides": {},
				"additive": {
					"Chest": Vector3(0.0, deg_to_rad(-3.0 * shake_wave * env), 0.0),
					"Neck": Vector3(0.0, deg_to_rad(17.0 * shake_wave * env), 0.0),
				},
			}
		"tilt":
			return {
				"weight": env,
				"overrides": {},
				"additive": {
					"Chest": Vector3(0.0, 0.0, deg_to_rad(-3.0 * env)),
					"Neck": Vector3(deg_to_rad(3.0 * env), 0.0, deg_to_rad(15.0 * env)),
				},
			}
		"bow":
			return {
				"weight": env,
				"overrides": {},
				"additive": {
					"Spine": Vector3(deg_to_rad(12.0 * env), 0.0, 0.0),
					"Chest": Vector3(deg_to_rad(18.0 * env), 0.0, 0.0),
					"Neck": Vector3(deg_to_rad(10.0 * env), 0.0, 0.0),
				},
			}
		"wave":
			var phase := t * TAU * 1.9
			var forearm_swing := sin(phase) * 20.0
			var wrist_swing := sin(phase - 0.55) * 18.0
			var body_bob := sin(phase * 0.5) * 1.8
			return {
				"weight": env,
				"right_hand": "open",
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
		"thumbs_up":
			var bounce := sin(t * TAU * 0.9) * 2.5
			return {
				"weight": env,
				"right_hand": "thumbs_up",
				"overrides": {
					"RightShoulder": Vector3(0.0, deg_to_rad(10.0), deg_to_rad(-4.0)),
					"RightUpperArm": Vector3(deg_to_rad(6.0), deg_to_rad(52.0), deg_to_rad(32.0)),
					"RightLowerArm": Vector3(deg_to_rad(-8.0), deg_to_rad(22.0), deg_to_rad(-88.0 + bounce)),
					"RightHand": Vector3(deg_to_rad(-78.0), deg_to_rad(18.0), deg_to_rad(6.0)),
				},
				"additive": {
					"Chest": Vector3(deg_to_rad(-2.0 * env), deg_to_rad(-6.0 * env), deg_to_rad(2.5 * env)),
					"Neck": Vector3(deg_to_rad(3.0 * env), deg_to_rad(4.0 * env), deg_to_rad(-5.5 * env)),
				},
			}
		"peace":
			var sway := sin(t * TAU * 0.7) * 3.0
			return {
				"weight": env,
				"right_hand": "peace",
				"overrides": {
					"RightShoulder": Vector3(0.0, deg_to_rad(8.0), deg_to_rad(-6.0)),
					"RightUpperArm": Vector3(deg_to_rad(-4.0), deg_to_rad(42.0), deg_to_rad(12.0)),
					"RightLowerArm": Vector3(deg_to_rad(-10.0), deg_to_rad(18.0), deg_to_rad(-108.0 + sway)),
					"RightHand": Vector3(deg_to_rad(-14.0), deg_to_rad(-68.0), deg_to_rad(8.0)),
				},
				"additive": {
					"Spine": Vector3(0.0, 0.0, deg_to_rad(3.5 * env)),
					"Chest": Vector3(deg_to_rad(2.0 * env), deg_to_rad(-6.0 * env), deg_to_rad(3.0 * env)),
					"Neck": Vector3(deg_to_rad(2.0 * env), deg_to_rad(4.0 * env), deg_to_rad(-9.0 * env)),
				},
			}
		"clap":
			var clap_wave := absf(sin(t * TAU * 2.2))
			var arm_spread := clap_wave * 18.0
			return {
				"weight": env,
				"left_hand": "open",
				"right_hand": "open",
				"overrides": {
					"LeftUpperArm": Vector3(deg_to_rad(8.0), deg_to_rad(-64.0 + arm_spread), deg_to_rad(-38.0)),
					"LeftLowerArm": Vector3(deg_to_rad(-12.0), deg_to_rad(-28.0 + arm_spread * 0.5), deg_to_rad(42.0)),
					"LeftHand": Vector3(deg_to_rad(75.0), 0.0, deg_to_rad(-8.0)),
					"RightUpperArm": Vector3(deg_to_rad(8.0), deg_to_rad(64.0 - arm_spread), deg_to_rad(38.0)),
					"RightLowerArm": Vector3(deg_to_rad(-12.0), deg_to_rad(28.0 - arm_spread * 0.5), deg_to_rad(-42.0)),
					"RightHand": Vector3(deg_to_rad(-75.0), 0.0, deg_to_rad(8.0)),
				},
				"additive": {
					"Chest": Vector3(deg_to_rad(3.0 * env), 0.0, 0.0),
				},
			}
		"raise_hand":
			return {
				"weight": env,
				"right_hand": "open",
				"overrides": {
					"RightShoulder": Vector3(0.0, 0.0, deg_to_rad(-14.0)),
					"RightUpperArm": Vector3(0.0, deg_to_rad(18.0), deg_to_rad(-72.0)),
					"RightLowerArm": Vector3(0.0, deg_to_rad(8.0), deg_to_rad(-10.0)),
					"RightHand": Vector3(0.0, 0.0, deg_to_rad(-6.0)),
				},
				"additive": {
					"Chest": Vector3(deg_to_rad(-3.0 * env), deg_to_rad(-4.0 * env), deg_to_rad(3.0 * env)),
				},
			}
		"shrug":
			return {
				"weight": env,
				"left_hand": "open",
				"right_hand": "open",
				"overrides": {
					"LeftShoulder": Vector3(0.0, 0.0, deg_to_rad(16.0)),
					"RightShoulder": Vector3(0.0, 0.0, deg_to_rad(-16.0)),
					"LeftUpperArm": Vector3(0.0, deg_to_rad(-20.0), deg_to_rad(-52.0)),
					"LeftLowerArm": Vector3(0.0, deg_to_rad(-32.0), deg_to_rad(72.0)),
					"LeftHand": Vector3(deg_to_rad(-70.0), 0.0, deg_to_rad(-10.0)),
					"RightUpperArm": Vector3(0.0, deg_to_rad(20.0), deg_to_rad(52.0)),
					"RightLowerArm": Vector3(0.0, deg_to_rad(32.0), deg_to_rad(-72.0)),
					"RightHand": Vector3(deg_to_rad(70.0), 0.0, deg_to_rad(10.0)),
				},
				"additive": {
					"Neck": Vector3(0.0, 0.0, deg_to_rad(10.0 * env)),
				},
			}
		"cheer":
			var hop := sin(t * TAU * 2.2) * 8.0
			return {
				"weight": env,
				"left_hand": "fist",
				"right_hand": "fist",
				"overrides": {
					"LeftShoulder": Vector3(0.0, 0.0, deg_to_rad(14.0)),
					"RightShoulder": Vector3(0.0, 0.0, deg_to_rad(-14.0)),
					"LeftUpperArm": Vector3(0.0, deg_to_rad(-14.0), deg_to_rad(64.0 + hop)),
					"LeftLowerArm": Vector3(0.0, 0.0, deg_to_rad(18.0)),
					"RightUpperArm": Vector3(0.0, deg_to_rad(14.0), deg_to_rad(-64.0 - hop)),
					"RightLowerArm": Vector3(0.0, 0.0, deg_to_rad(-18.0)),
				},
				"additive": {
					"Spine": Vector3(deg_to_rad(-4.0 * env), 0.0, 0.0),
					"Chest": Vector3(deg_to_rad(-5.0 * env), 0.0, 0.0),
				},
			}
		"think":
			return {
				"weight": env,
				"right_hand": "relaxed",
				"overrides": {
					"RightShoulder": Vector3(0.0, deg_to_rad(8.0), deg_to_rad(-4.0)),
					"RightUpperArm": Vector3(deg_to_rad(10.0), deg_to_rad(56.0), deg_to_rad(32.0)),
					"RightLowerArm": Vector3(deg_to_rad(-12.0), deg_to_rad(32.0), deg_to_rad(-118.0)),
					"RightHand": Vector3(deg_to_rad(20.0), 0.0, deg_to_rad(10.0)),
				},
				"additive": {
					"Neck": Vector3(deg_to_rad(-4.0 * env), deg_to_rad(6.0 * env), deg_to_rad(11.0 * env)),
					"Chest": Vector3(deg_to_rad(2.0 * env), 0.0, deg_to_rad(-2.5 * env)),
				},
			}
		"point":
			return {
				"weight": env,
				"right_hand": "point",
				"overrides": {
					"RightShoulder": Vector3(0.0, deg_to_rad(8.0), 0.0),
					"RightUpperArm": Vector3(0.0, deg_to_rad(80.0), deg_to_rad(8.0)),
					"RightLowerArm": Vector3(0.0, deg_to_rad(10.0), deg_to_rad(-6.0)),
					"RightHand": Vector3(0.0, 0.0, 0.0),
				},
				"additive": {
					"Chest": Vector3(deg_to_rad(3.0 * env), deg_to_rad(-8.0 * env), 0.0),
				},
			}
		"hips":
			return {
				"weight": env,
				"left_hand": "fist",
				"right_hand": "fist",
				"overrides": {
					"LeftUpperArm": Vector3(0.0, deg_to_rad(-10.0), deg_to_rad(-46.0)),
					"LeftLowerArm": Vector3(0.0, deg_to_rad(-60.0), deg_to_rad(88.0)),
					"RightUpperArm": Vector3(0.0, deg_to_rad(10.0), deg_to_rad(46.0)),
					"RightLowerArm": Vector3(0.0, deg_to_rad(60.0), deg_to_rad(-88.0)),
				},
				"additive": {
					"Chest": Vector3(deg_to_rad(-3.0 * env), 0.0, 0.0),
				},
			}
		"cross_arms":
			return {
				"weight": env,
				"left_hand": "relaxed",
				"right_hand": "relaxed",
				"overrides": {
					"LeftUpperArm": Vector3(deg_to_rad(14.0), deg_to_rad(-52.0), deg_to_rad(-48.0)),
					"LeftLowerArm": Vector3(deg_to_rad(-10.0), deg_to_rad(-82.0), deg_to_rad(28.0)),
					"RightUpperArm": Vector3(deg_to_rad(18.0), deg_to_rad(56.0), deg_to_rad(44.0)),
					"RightLowerArm": Vector3(deg_to_rad(-10.0), deg_to_rad(86.0), deg_to_rad(-28.0)),
				},
				"additive": {
					"Chest": Vector3(deg_to_rad(-2.0 * env), 0.0, 0.0),
				},
			}
		"hug":
			# Warm open-arm welcome -> gentle wrap inward embrace.
			var wrap := smoothstep(0.18, 0.55, p)
			var arm_fwd := lerpf(-40.0, -78.0, wrap)
			var elbow_wrap := lerpf(-12.0, -68.0, wrap)
			return {
				"weight": env,
				"left_hand": "open" if wrap < 0.5 else "relaxed",
				"right_hand": "open" if wrap < 0.5 else "relaxed",
				"overrides": {
					"LeftUpperArm": Vector3(deg_to_rad(8.0), deg_to_rad(arm_fwd), deg_to_rad(-14.0)),
					"LeftLowerArm": Vector3(0.0, deg_to_rad(elbow_wrap), deg_to_rad(16.0 * wrap)),
					"RightUpperArm": Vector3(deg_to_rad(8.0), deg_to_rad(-arm_fwd), deg_to_rad(14.0)),
					"RightLowerArm": Vector3(0.0, deg_to_rad(-elbow_wrap), deg_to_rad(-16.0 * wrap)),
				},
				"additive": {
					"Spine": Vector3(deg_to_rad(5.0 * wrap * env), 0.0, 0.0),
					"Chest": Vector3(deg_to_rad(6.0 * wrap * env), 0.0, 0.0),
					"Neck": Vector3(deg_to_rad(4.0 * wrap * env), 0.0, deg_to_rad(6.0 * wrap * env)),
				},
				"root_offset": Vector3(0.0, 0.0, 0.14 * wrap * env),
			}
		"salto", "frontflip":
			var dir := -1.0 if _active == "salto" else 1.0
			var height := 0.0
			var rot_x := 0.0
			var tuck := 0.0
			if p < 0.18:
				# Crouch anticipation
				var c := sin((p / 0.18) * PI * 0.5)
				height = -0.18 * c
				tuck = 0.55 * c
			elif p < 0.82:
				# Airborne 360-degree flip
				var a := (p - 0.18) / 0.64
				height = sin(a * PI) * 0.92
				rot_x = smoothstep(0.0, 1.0, a) * TAU * dir
				tuck = sin(a * PI)
			else:
				# Soft cushioned landing
				var l := (p - 0.82) / 0.18
				var absorb := sin(l * PI)
				height = -0.14 * absorb
				rot_x = TAU * dir
				tuck = 0.45 * absorb
			return {
				"weight": 1.0,
				"left_hand": "fist",
				"right_hand": "fist",
				"overrides": {
					"LeftUpperLeg": Vector3(deg_to_rad(-72.0 * tuck), 0.0, 0.0),
					"LeftLowerLeg": Vector3(deg_to_rad(95.0 * tuck), 0.0, 0.0),
					"RightUpperLeg": Vector3(deg_to_rad(-72.0 * tuck), 0.0, 0.0),
					"RightLowerLeg": Vector3(deg_to_rad(95.0 * tuck), 0.0, 0.0),
					"Spine": Vector3(deg_to_rad(28.0 * tuck * dir), 0.0, 0.0),
					"LeftUpperArm": Vector3(0.0, deg_to_rad(-38.0 * tuck), deg_to_rad(-42.0 + 30.0 * tuck)),
					"LeftLowerArm": Vector3(0.0, deg_to_rad(-55.0 * tuck), 0.0),
					"RightUpperArm": Vector3(0.0, deg_to_rad(38.0 * tuck), deg_to_rad(42.0 - 30.0 * tuck)),
					"RightLowerArm": Vector3(0.0, deg_to_rad(55.0 * tuck), 0.0),
				},
				"additive": {},
				"root_offset": Vector3(0.0, height, 0.0),
				"root_rotation": Vector3(rot_x, 0.0, 0.0),
			}
		"jump":
			var height := 0.0
			var knee := 0.0
			var arm_lift := 0.0
			if p < 0.2:
				var c := sin((p / 0.2) * PI * 0.5)
				height = -0.14 * c
				knee = c
			elif p < 0.78:
				var a := (p - 0.2) / 0.58
				height = sin(a * PI) * 0.52
				arm_lift = sin(a * PI)
				knee = 0.35 * sin(a * PI)
			else:
				var l := (p - 0.78) / 0.22
				var absorb := sin(l * PI)
				height = -0.12 * absorb
				knee = 0.7 * absorb
			return {
				"weight": 1.0,
				"left_hand": "open",
				"right_hand": "open",
				"overrides": {
					"LeftUpperLeg": Vector3(deg_to_rad(-36.0 * knee), 0.0, 0.0),
					"LeftLowerLeg": Vector3(deg_to_rad(55.0 * knee), 0.0, 0.0),
					"RightUpperLeg": Vector3(deg_to_rad(-36.0 * knee), 0.0, 0.0),
					"RightLowerLeg": Vector3(deg_to_rad(55.0 * knee), 0.0, 0.0),
					"LeftUpperArm": Vector3(0.0, 0.0, deg_to_rad(lerpf(-70.0, 58.0, arm_lift))),
					"RightUpperArm": Vector3(0.0, 0.0, deg_to_rad(lerpf(70.0, -58.0, arm_lift))),
				},
				"additive": {},
				"root_offset": Vector3(0.0, height, 0.0),
			}
		"spin":
			var rot_y := smoothstep(0.0, 1.0, p) * TAU
			var lift := sin(p * PI) * 0.1
			return {
				"weight": env,
				"left_hand": "open",
				"right_hand": "open",
				"overrides": {
					"LeftUpperArm": Vector3(0.0, 0.0, deg_to_rad(-36.0)),
					"RightUpperArm": Vector3(0.0, 0.0, deg_to_rad(36.0)),
				},
				"additive": {
					"Chest": Vector3(0.0, 0.0, deg_to_rad(6.0 * sin(p * PI))),
				},
				"root_offset": Vector3(0.0, lift, 0.0),
				"root_rotation": Vector3(0.0, rot_y, 0.0),
			}
		"dance":
			var beat := t * TAU * 1.45
			var sway := sin(beat)
			var bounce := absf(sin(beat))
			return {
				"weight": env,
				"left_hand": "open",
				"right_hand": "open",
				"overrides": {
					"LeftUpperArm": Vector3(deg_to_rad(-18.0 * sway), deg_to_rad(-24.0), deg_to_rad(-28.0 + 38.0 * maxf(0.0, sway))),
					"LeftLowerArm": Vector3(0.0, deg_to_rad(-22.0), deg_to_rad(36.0 + 22.0 * sway)),
					"RightUpperArm": Vector3(deg_to_rad(18.0 * sway), deg_to_rad(24.0), deg_to_rad(28.0 - 38.0 * maxf(0.0, -sway))),
					"RightLowerArm": Vector3(0.0, deg_to_rad(22.0), deg_to_rad(-36.0 + 22.0 * sway)),
					"LeftUpperLeg": Vector3(deg_to_rad(-14.0 * bounce), 0.0, 0.0),
					"LeftLowerLeg": Vector3(deg_to_rad(24.0 * bounce), 0.0, 0.0),
					"RightUpperLeg": Vector3(deg_to_rad(-14.0 * bounce), 0.0, 0.0),
					"RightLowerLeg": Vector3(deg_to_rad(24.0 * bounce), 0.0, 0.0),
				},
				"additive": {
					"Hips": Vector3(0.0, deg_to_rad(10.0 * sway * env), deg_to_rad(6.0 * sway * env)),
					"Spine": Vector3(0.0, deg_to_rad(-8.0 * sway * env), deg_to_rad(-4.0 * sway * env)),
					"Chest": Vector3(deg_to_rad(4.0 * bounce * env), 0.0, deg_to_rad(-5.0 * sway * env)),
					"Neck": Vector3(0.0, 0.0, deg_to_rad(8.0 * sway * env)),
				},
				"root_offset": Vector3(0.08 * sway * env, 0.06 * bounce * env, 0.0),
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
