extends Node
class_name KeyframePlayer

signal finished()

var _keyframes: Array[Dictionary] = []
var _total_duration: float = 0.0
var _elapsed: float = 0.0
var _loop: bool = false
var _active: bool = false
var _last_expr_frame: int = -1

func play(raw_keyframes: Array, loop: bool = false) -> bool:
	_keyframes.clear()
	_elapsed = 0.0
	_loop = loop
	_last_expr_frame = -1
	for item in raw_keyframes:
		if not (item is Dictionary):
			continue
		var t := maxf(float(item.get("time", 0.0)), 0.0)
		var bones := {}
		var raw_bones = item.get("bones", {})
		if raw_bones is Dictionary:
			for bn in raw_bones.keys():
				var vec := _to_vec3(raw_bones[bn], Vector3.ZERO)
				bones[str(bn)] = Vector3(deg_to_rad(vec.x), deg_to_rad(vec.y), deg_to_rad(vec.z))
		var root_rot_deg := _to_vec3(item.get("rotation", []), Vector3.ZERO)
		_keyframes.append({
			"time": t,
			"bones": bones,
			"position": _to_vec3(item.get("position", []), Vector3.ZERO),
			"rotation": Vector3(deg_to_rad(root_rot_deg.x), deg_to_rad(root_rot_deg.y), deg_to_rad(root_rot_deg.z)),
			"left_hand": str(item.get("left_hand", "")),
			"right_hand": str(item.get("right_hand", "")),
			"expression": str(item.get("expression", "")),
		})
	_keyframes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["time"]) < float(b["time"]))
	if _keyframes.is_empty():
		_active = false
		return false
	_total_duration = maxf(float(_keyframes[-1]["time"]), 0.05)
	_active = true
	return true

func stop() -> void:
	_active = false
	_keyframes.clear()
	_elapsed = 0.0
	_loop = false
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
			stop()
			finished.emit()
			return {}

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

	var bones_out := {}
	var bones_a: Dictionary = kf_a["bones"]
	var bones_b: Dictionary = kf_b["bones"]
	var all_keys := {}
	for k in bones_a.keys():
		all_keys[k] = true
	for k in bones_b.keys():
		all_keys[k] = true
	for bn in all_keys.keys():
		var va: Vector3 = bones_a.get(bn, Vector3.ZERO)
		var vb: Vector3 = bones_b.get(bn, va)
		bones_out[bn] = va.lerp(vb, u)

	var out := {
		"weight": 1.0,
		"overrides": bones_out,
		"additive": {},
		"root_offset": (kf_a["position"] as Vector3).lerp(kf_b["position"] as Vector3, u),
		"root_rotation": (kf_a["rotation"] as Vector3).lerp(kf_b["rotation"] as Vector3, u),
		"left_hand": str(kf_b["left_hand"]) if u > 0.5 and not str(kf_b["left_hand"]).is_empty() else str(kf_a["left_hand"]),
		"right_hand": str(kf_b["right_hand"]) if u > 0.5 and not str(kf_b["right_hand"]).is_empty() else str(kf_a["right_hand"]),
	}
	if idx_a != _last_expr_frame:
		_last_expr_frame = idx_a
		var expr := str(kf_a["expression"])
		if not expr.is_empty():
			out["expression"] = expr
	return out

func _to_vec3(val, fallback: Vector3) -> Vector3:
	if val is Vector3:
		return val
	if val is Array and val.size() >= 3:
		return Vector3(float(val[0]), float(val[1]), float(val[2]))
	return fallback
