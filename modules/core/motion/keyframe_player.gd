extends Node
class_name KeyframePlayer

signal finished()

var _keyframes: Array[Dictionary] = []
var _total_duration: float = 0.0
var _elapsed: float = 0.0
var _loop: bool = false
var _plant_feet: bool = false
var _active: bool = false
var _last_expr_frame: int = -1

func play(raw_keyframes: Array, loop: bool = false, plant_feet: bool = false) -> bool:
	_keyframes.clear()
	_elapsed = 0.0
	_loop = loop
	_plant_feet = plant_feet
	_last_expr_frame = -1
	var ordered: Array[Dictionary] = []
	for frame in raw_keyframes:
		if frame is Dictionary:
			ordered.append(frame)
	ordered.sort_custom(func(a, b): return float(a.get("time", 0)) < float(b.get("time", 0)))
	var position_offset := Vector3.ZERO
	var root_rot_deg := Vector3.ZERO
	var left_hand := "relaxed"
	var right_hand := "relaxed"
	var bones := {}
	var feet := {}
	for item in ordered:
		var t := maxf(float(item.get("time", 0.0)), 0.0)
		var raw_bones = item.get("bones", {})
		if raw_bones is Dictionary:
			for bn in raw_bones.keys():
				var vec := _to_vec3(raw_bones[bn], Vector3.ZERO)
				bones[str(bn)] = Vector3(deg_to_rad(vec.x), deg_to_rad(vec.y), deg_to_rad(vec.z))
		var targets = item.get("feet", {})
		if targets is Dictionary:
			for side in ["left", "right"]:
				if targets.has(side):
					var offset := _to_vec3(targets[side], Vector3.ZERO)
					if offset.is_finite():
						feet[side] = offset
		position_offset = _to_vec3(item.get("position"), position_offset)
		root_rot_deg = _to_vec3(item.get("rotation"), root_rot_deg)
		left_hand = str(item.get("left_hand", left_hand))
		right_hand = str(item.get("right_hand", right_hand))
		_keyframes.append({
			"time": t,
			"bones": bones.duplicate(),
			"feet": feet.duplicate(),
			"position": position_offset,
			"rotation": Vector3(deg_to_rad(root_rot_deg.x), deg_to_rad(root_rot_deg.y), deg_to_rad(root_rot_deg.z)),
			"left_hand": left_hand,
			"right_hand": right_hand,
			"expression": str(item.get("expression", "")),
		})
	if _keyframes.size() < 2 or _keyframes[-1]["time"] <= 0.0:
		_active = false
		return false
	_compute_tangents()
	_total_duration = maxf(float(_keyframes[-1]["time"]), 0.05)
	_active = true
	return true

# Monotone cubic Hermite interpolation keeps motion flowing through a
# waypoint while preserving holds and stopping at changes of direction.
func _tangent(a: Vector3, b: Vector3, c: Vector3, before: float, after: float) -> Vector3:
	if before <= 0.0001 or after <= 0.0001:
		return Vector3.ZERO
	var incoming := (b - a) / before
	var outgoing := (c - b) / after
	var velocity := Vector3.ZERO
	for axis in 3:
		if incoming[axis] * outgoing[axis] > 0:
			velocity[axis] = 2 * incoming[axis] * outgoing[axis] / (incoming[axis] + outgoing[axis])
	return velocity

func _compute_tangents() -> void:
	for i in _keyframes.size():
		var a := _keyframes[maxi(0, i - 1)]
		var b := _keyframes[i]
		var c := _keyframes[mini(i + 1, _keyframes.size() - 1)]
		var before := float(b.time) - float(a.time)
		var after := float(c.time) - float(b.time)
		b.velocity = _tangent(a.position, b.position, c.position, before, after)
		b.spin = _tangent(a.rotation, b.rotation, c.rotation, before, after)
		b.joints = {}
		for bone in b.bones:
			b.joints[bone] = _tangent(a.bones.get(bone, Vector3.ZERO), b.bones[bone], c.bones[bone], before, after)

func stop() -> void:
	_active = false
	_keyframes.clear()
	_elapsed = 0.0
	_loop = false
	_plant_feet = false
	_last_expr_frame = -1

func is_active() -> bool:
	return _active

func sample(delta: float) -> Dictionary:
	if not _active or _keyframes.is_empty():
		return {}
	_elapsed += delta
	if _elapsed >= _total_duration:
		if _loop:
			_elapsed = fmod(_elapsed, _total_duration)
			_last_expr_frame = -1
		else:
			_elapsed = _total_duration

	var idx_a := 0
	for i in range(_keyframes.size()):
		if float(_keyframes[i]["time"]) <= _elapsed:
			idx_a = i
	var idx_b := mini(idx_a + 1, _keyframes.size() - 1)
	var kf_a: Dictionary = _keyframes[idx_a]
	var kf_b: Dictionary = _keyframes[idx_b]
	var span := float(kf_b["time"]) - float(kf_a["time"])
	var raw_u := clampf((_elapsed - float(kf_a["time"])) / span, 0.0, 1.0) if span > 0.0001 else 0.0
	var u := smoothstep(0.0, 1.0, raw_u)

	var tangent_a := span * raw_u * (1.0 - raw_u) ** 2
	var tangent_b := span * (raw_u - 1.0) * raw_u ** 2
	var bones_out := {}
	var bones_a: Dictionary = kf_a["bones"]
	var bones_b: Dictionary = kf_b["bones"]
	for bn in bones_b:
		var va: Vector3 = bones_a.get(bn, Vector3.ZERO)
		var vb: Vector3 = bones_b.get(bn, va)
		var start: Vector3 = kf_a.joints.get(bn, Vector3.ZERO)
		bones_out[bn] = va.lerp(vb, u) + start * tangent_a + kf_b.joints[bn] * tangent_b

	var feet_out := {}
	for side in kf_b.feet:
		var a: Vector3 = kf_a.feet.get(side, Vector3.ZERO)
		feet_out[side] = a.lerp(kf_b.feet[side], u)

	var out := {
		"feet": feet_out,
		"weight": 1.0,
		"overrides": bones_out,
		"additive": {},
		"root_offset": (kf_a["position"] as Vector3).lerp(kf_b["position"] as Vector3, u) + kf_a.velocity * tangent_a + kf_b.velocity * tangent_b,
		"root_rotation": (kf_a["rotation"] as Vector3).lerp(kf_b["rotation"] as Vector3, u) + kf_a.spin * tangent_a + kf_b.spin * tangent_b,
		"plant_feet": _plant_feet,
		"left_hand": str(kf_b["left_hand"]) if u > 0.5 and not str(kf_b["left_hand"]).is_empty() else str(kf_a["left_hand"]),
		"right_hand": str(kf_b["right_hand"]) if u > 0.5 and not str(kf_b["right_hand"]).is_empty() else str(kf_a["right_hand"]),
	}
	if idx_a != _last_expr_frame:
		_last_expr_frame = idx_a
		var expr := str(kf_a["expression"])
		if not expr.is_empty():
			out["expression"] = expr
	if not _loop and _elapsed >= _total_duration:
		stop()
		finished.emit()
	return out

func _to_vec3(val, fallback: Vector3) -> Vector3:
	if val is Vector3:
		return val
	if val is Array and val.size() >= 3:
		return Vector3(float(val[0]), float(val[1]), float(val[2]))
	return fallback
