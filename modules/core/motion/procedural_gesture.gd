extends Node
class_name ProceduralGesture

var _active: String = "idle"
var _arms := {}
var _elapsed: float = 0.0
var _duration: float = 0.0

const SUPPORTED := [
	"idle", "nod", "shake", "wave", "bow", "tilt",
	"thumbs_up", "peace", "clap", "raise_hand",
	"shrug", "cheer", "think", "point", "hips", "cross_arms",
	"hug", "salto", "frontflip", "jump", "spin"
]

func play(gesture_name: String, duration: float = 0.0) -> bool:
	var lower := gesture_name.to_lower()
	match lower:
		"hi", "hello", "hai", "halo": lower = "wave"
		"thumb_up", "thumbsup", "like", "jempol": lower = "thumbs_up"
		"v", "victory": lower = "peace"
		"hand_on_hip", "hands_on_hips": lower = "hips"
		"arms_crossed": lower = "cross_arms"
		"peluk", "embrace": lower = "hug"
		"backflip", "flip", "salto_belakang": lower = "salto"
		"salto_depan": lower = "frontflip"
		"lompat", "hop": lower = "jump"
		"putar", "twirl": lower = "spin"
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
			var nod_wave := 0.25 + 0.75 * sin(t * TAU * 1.65)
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
					"Neck": Vector3(0.0, deg_to_rad(15.0 * shake_wave * env), 0.0),
				},
			}
		"tilt":
			return {
				"weight": env,
				"overrides": {},
				"additive": {
					"Chest": Vector3(0.0, 0.0, deg_to_rad(-3.0 * env)),
					"Neck": Vector3(deg_to_rad(3.0 * env), 0.0, deg_to_rad((14.0 + 1.5 * sin(t * PI)) * env)),
				},
			}
		"bow":
			var bow_bones := {}
			var bow_pitch := deg_to_rad(30.0 * env)
			for side in [-1, 1]:
				var world_wrist := Vector3(0.18, -0.37, 0.09)
				var local_wrist := Vector3(
					world_wrist.x,
					world_wrist.y * cos(bow_pitch) + world_wrist.z * sin(bow_pitch),
					-world_wrist.y * sin(bow_pitch) + world_wrist.z * cos(bow_pitch)
				)
				var fingers := Vector3(side * -0.15, -0.88, 0.45).normalized()
				var palm := Vector3(side * -0.90, 0.10, -0.42).normalized()
				solve_arm(bow_bones, side, local_wrist, fingers, palm)
			return {
				"weight": env,
				"overrides": bow_bones,
				"left_hand": "open",
				"right_hand": "open",
				"additive": {
					"Spine": Vector3(deg_to_rad(12.0 * env), 0.0, 0.0),
					"Chest": Vector3(deg_to_rad(18.0 * env), 0.0, 0.0),
					"Neck": Vector3(deg_to_rad(9.0 * env), 0.0, 0.0),
				},
			}
		"wave", "peace", "thumbs_up", "point", "think", "raise_hand":
			var phase := t * TAU * 1.65
			var sway := sin(phase)
			var bones := {}
			var preset := "open"
			var tilt := -5.0
			match _active:
				"wave":
					solve_arm(bones, -1, Vector3(0.31 + 0.055 * sway, 0.16, 0.17), Vector3(0.48 * sin(phase - 0.45), 1, 0.08), Vector3.BACK)
				"peace":
					preset = "peace"
					solve_arm(bones, -1, Vector3(0.17, 0.09 + 0.01 * sway, 0.18), Vector3(-0.26, 1, 0.1), Vector3.BACK)
				"thumbs_up":
					preset = "thumbs_up"
					solve_arm(bones, -1, Vector3(0.14, -0.04 + 0.015 * sway, 0.35), Vector3.BACK, Vector3.RIGHT)
				"point":
					preset = "point"
					solve_arm(bones, -1, Vector3(0.09, -0.035, 0.43), Vector3(0.05, 0.03, 1), Vector3.DOWN)
				"think":
					preset = "relaxed"
					tilt = 9.0
					solve_arm(bones, -1, Vector3(0.07, 0.005, 0.14), Vector3(0.4, 1, -0.25), Vector3.FORWARD)
				"raise_hand":
					solve_arm(bones, -1, Vector3(0.22, 0.40, 0.08), Vector3(0.08, 1, 0.08), Vector3.BACK)
			return {
				"weight": env, "overrides": bones, "right_hand": preset,
				"additive": {
					"Chest": Vector3(0, deg_to_rad(-4.0 * env), deg_to_rad(2.0 * env)),
					"Neck": Vector3(deg_to_rad(2.0 * env), 0, deg_to_rad(tilt * env)),
				},
			}
		"clap", "shrug", "cheer", "hips", "cross_arms", "hug":
			var bones := {}
			var preset := "open"
			var beat := sin(t * TAU * 2.0)
			var wrap := smoothstep(0.16, 0.58, p)
			var lean := 0.0
			for side in [-1, 1]:
				var inward: Vector3 = Vector3.LEFT * side
				match _active:
					"clap":
						# Keep idle shoulder drift from moving the palms through each other.
						bones["LeftShoulder" if side > 0 else "RightShoulder"] = Vector3.ZERO
						# Briefly hold contact, then release from the wrists.
						var spread := smoothstep(-0.65, 1.0, cos((t - 0.38) * TAU * 2.5))
						preset = "clap"
						lean = 2.0 + 1.5 * (1.0 - spread)
						solve_arm(bones, side, Vector3(0.014 + 0.101 * spread, -0.085 + 0.012 * spread, 0.31), Vector3(side * (0.20 * spread - 0.08), 1, 0.48), inward)
					"shrug":
						var lift_bob := 0.015 * sin(t * TAU * 0.9)
						solve_arm(bones, side, Vector3(0.32, -0.15 + lift_bob, 0.21), Vector3(side * 0.68, 0.22, 0.70).normalized(), Vector3(-side * 0.15, 0.95, 0.28).normalized())
						bones["LeftShoulder" if side > 0 else "RightShoulder"] = Vector3(0, 0, side * 0.28)
						lean = -2.0
					"cheer":
						preset = "fist"
						solve_arm(bones, side, Vector3(0.29, 0.32 + 0.042 * beat, 0.08), Vector3(side * 0.18, 1, 0), Vector3.BACK)
						lean = -5.0
					"hips":
						preset = "relaxed"
						solve_arm(bones, side, Vector3(0.15, -0.28, 0.055), Vector3(-0.4 * side, -1, 0.2), inward)
					"cross_arms":
						preset = "relaxed"
						solve_arm(bones, side, Vector3(-0.105, -0.13 + side * 0.045, 0.17), inward, Vector3.FORWARD)
					"hug":
						preset = "relaxed" if wrap > 0.55 else "open"
						lean = 8.0 * wrap
						solve_arm(bones, side, Vector3(0.405 - 0.325 * wrap, -0.08 + side * 0.06 * wrap, 0.26 + 0.06 * wrap), inward * wrap + Vector3.BACK * (1.0 - wrap), inward + Vector3.FORWARD * wrap)
			return {
				"weight": env, "overrides": bones, "left_hand": preset, "right_hand": preset,
				"additive": {
					"Chest": Vector3(deg_to_rad(lean * env), 0, 0),
					"Neck": Vector3(deg_to_rad(-lean * 0.4 * env), 0, deg_to_rad(8.0 * env if _active == "shrug" else 0.0)),
				},
			}
		"salto", "frontflip":
			var dir := -1.0 if _active == "salto" else 1.0
			var height := 0.0
			var rot_x := 0.0
			var tuck := 0.0
			var arm_tuck := 0.0
			var arm_land := 0.0
			if p < 0.18:
				# Crouch anticipation
				var c := sin((p / 0.18) * PI)
				tuck = 0.55 * c
			elif p < 0.82:
				# Airborne 360-degree flip
				var a := (p - 0.18) / 0.64
				height = 4.0 * a * (1.0 - a) * 0.92
				rot_x = smoothstep(0.0, 1.0, a) * TAU * dir
				tuck = sin(a * PI)
				arm_tuck = smoothstep(0.0, 0.25, a) * smoothstep(1.0, 0.72, a)
			else:
				# Soft cushioned landing
				var l := (p - 0.82) / 0.18
				var absorb := sin(l * PI)
				rot_x = TAU * dir
				tuck = 0.45 * absorb
				arm_land = absorb
			var flip_bones := {
				"LeftUpperLeg": Vector3(deg_to_rad(-72.0 * tuck), 0.0, 0.0),
				"LeftFoot": Vector3(deg_to_rad(-23.0 * tuck), 0, 0),
				"LeftLowerLeg": Vector3(deg_to_rad(95.0 * tuck), 0.0, 0.0),
				"RightUpperLeg": Vector3(deg_to_rad(-72.0 * tuck), 0.0, 0.0),
				"RightFoot": Vector3(deg_to_rad(-23.0 * tuck), 0, 0),
				"RightLowerLeg": Vector3(deg_to_rad(95.0 * tuck), 0.0, 0.0),
				"Spine": Vector3(deg_to_rad(28.0 * tuck), 0.0, 0.0),
			}
			for side in [-1, 1]:
				var crouch_wrist := Vector3(0.21, -0.32, 0.14)
				var tuck_wrist := Vector3(0.15, -0.16, 0.28)
				var land_wrist := Vector3(0.27, -0.20, 0.24)
				var wrist := crouch_wrist.lerp(tuck_wrist, arm_tuck).lerp(land_wrist, arm_land)
				var fingers := Vector3(-side * 0.25 * arm_tuck, lerpf(-0.35, 0.25, arm_tuck), 0.92).normalized()
				var palm := Vector3(-side * 0.85, 0.35, 0.25).normalized()
				solve_arm(flip_bones, side, wrist, fingers, palm)
			return {
				"weight": smoothstep(0.0, 0.12, p) * smoothstep(1.0, 0.88, p),
				"left_hand": "fist" if arm_land < 0.35 else "open",
				"right_hand": "fist" if arm_land < 0.35 else "open",
				"overrides": flip_bones,
				"additive": {},
				"root_offset": Vector3(0.0, height, 0.0),
				"plant_feet": height == 0.0,
				"root_rotation": Vector3(rot_x, 0.0, 0.0),
			}
		"jump":
			var height := 0.0
			var knee := 0.0
			var arm_air := 0.0
			var arm_land := 0.0
			if p < 0.2:
				var c := sin((p / 0.2) * PI)
				knee = c
			elif p < 0.78:
				var a := (p - 0.2) / 0.58
				height = 4.0 * a * (1.0 - a) * 0.52
				knee = 0.35 * sin(a * PI)
				arm_air = smoothstep(0.0, 0.28, a) * smoothstep(1.0, 0.72, a)
			else:
				var l := (p - 0.78) / 0.22
				var absorb := sin(l * PI)
				knee = 0.7 * absorb
				arm_land = absorb
			var jump_bones := {
				"LeftUpperLeg": Vector3(deg_to_rad(-36.0 * knee), 0.0, 0.0),
				"LeftFoot": Vector3(deg_to_rad(-19.0 * knee), 0, 0),
				"LeftLowerLeg": Vector3(deg_to_rad(55.0 * knee), 0.0, 0.0),
				"RightUpperLeg": Vector3(deg_to_rad(-36.0 * knee), 0.0, 0.0),
				"RightFoot": Vector3(deg_to_rad(-19.0 * knee), 0, 0),
				"RightLowerLeg": Vector3(deg_to_rad(55.0 * knee), 0.0, 0.0),
				"Spine": Vector3(deg_to_rad(16.0 * knee - 6.0 * arm_air), 0, 0),
			}
			for side in [-1, 1]:
				var crouch_wrist := Vector3(0.22, -0.33, 0.13)
				var air_wrist := Vector3(0.26, 0.25, 0.23)
				var land_wrist := Vector3(0.23, -0.25, 0.22)
				var wrist := crouch_wrist.lerp(air_wrist, arm_air).lerp(land_wrist, arm_land)
				var fingers := Vector3(side * 0.18 * arm_air, lerpf(-0.25, 0.90, arm_air), lerpf(0.95, 0.38, arm_air)).normalized()
				var palm := Vector3(-side * 0.78, lerpf(0.15, 0.30, arm_air), 0.52).normalized()
				solve_arm(jump_bones, side, wrist, fingers, palm)
			return {
				"weight": smoothstep(0.0, 0.12, p) * smoothstep(1.0, 0.88, p),
				"left_hand": "open",
				"right_hand": "open",
				"overrides": jump_bones,
				"additive": {},
				"root_offset": Vector3(0.0, height, 0.0),
				"plant_feet": height == 0.0,
			}
		"spin":
			var rot_y := smoothstep(0.0, 1.0, p) * TAU
			var turn := sin(p * PI)
			var spin_bones := {}
			for side in [-1, 1]:
				var wrist := Vector3(0.32 - 0.11 * turn, -0.17 + 0.06 * turn, 0.20 + 0.07 * turn)
				var fingers := Vector3(side * (0.28 - 0.20 * turn), 0.38, 0.88).normalized()
				var palm := Vector3(-side * 0.65, 0.45, 0.60).normalized()
				solve_arm(spin_bones, side, wrist, fingers, palm)
			return {
				"weight": env,
				"left_hand": "open",
				"right_hand": "open",
				"overrides": spin_bones,
				"additive": {
					"Chest": Vector3(0.0, 0.0, deg_to_rad(6.0 * turn * env)),
				},
				"plant_feet": true,
				"root_rotation": Vector3(0.0, rot_y, 0.0),
			}
	return {}

func _envelope(t: float, total: float) -> float:
	if total <= 0.0:
		return 1.0
	var fade_in := minf(0.5, total * 0.3)
	var fade_out := minf(0.55, total * 0.35)
	if t < fade_in:
		return smoothstep(0.0, fade_in, t)
	if t > total - fade_out:
		return smoothstep(total, total - fade_out, t)
	return 1.0

func setup(rig: VRMRig) -> void:
	_arms.clear()
	if rig.skeleton == null:
		return
	for prefix in ["Left", "Right"]:
		var points: Array[Vector3] = []
		for bone in ["UpperArm", "LowerArm", "Hand"]:
			var idx := rig.get_bone_idx(prefix + bone)
			if idx >= 0:
				points.append(rig.skeleton.get_bone_global_rest(idx).origin)
		if points.size() == 3:
			_arms[prefix] = Vector3(absf(points[0].x), points[0].distance_to(points[1]), points[1].distance_to(points[2]))

# Wrist coordinates are measured from the shoulder midpoint, mirrored per side.
func solve_arm(bones: Dictionary, side: int, wrist: Vector3, fingers: Vector3, palm: Vector3) -> void:
	var prefix := "Left" if side > 0 else "Right"
	var lengths: Vector3 = _arms.get(prefix, Vector3(0.109, 0.22, 0.215))
	var reach := lengths.y + lengths.z
	if minf(lengths.y, lengths.z) < 0.001:
		return
	var target := wrist * (reach / 0.435)
	target.x = side * (target.x - lengths.x)
	var axis := target.normalized()
	var distance := clampf(target.length(), absf(lengths.y - lengths.z) + 0.001, reach - 0.001)
	var along := (lengths.y ** 2 - lengths.z ** 2 + distance ** 2) / (2.0 * distance)
	var pole := Vector3(side * 0.65, -1, -0.45).slide(axis).normalized()
	var elbow := axis * along + pole * sqrt(maxf(0, lengths.y ** 2 - along ** 2))
	var upper := Basis(Quaternion(Vector3.RIGHT * side, elbow.normalized()))
	var lower := _hand_frame(axis * distance - elbow, palm, side)
	var hand := _hand_frame(fingers, palm, side)
	bones[prefix + "UpperArm"] = upper.get_euler()
	bones[prefix + "LowerArm"] = (upper.inverse() * lower).get_euler()
	bones[prefix + "Hand"] = (lower.inverse() * hand).get_euler()

# In the VRM rest pose fingers extend along ±X and both palms face down.
func _hand_frame(direction: Vector3, palm: Vector3, side: int) -> Basis:
	var x := direction.normalized() * side
	var z := x.cross(-palm).normalized()
	return Basis(x, z.cross(x), z)
