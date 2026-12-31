extends Node
class_name HandPose

@export var relax_breath_speed: float = 1.5

var _time: float = 0.0

const SEGMENTS := ["Proximal", "Intermediate", "Distal"]
const FINGERS := ["Index", "Middle", "Ring", "Little"]

# Per-finger curls (proximal, intermediate, distal) in degrees + thumb (meta, prox, dist) + splay (Y deg).
const PRESETS := {
	"relaxed": {
		"Index": Vector3(13.0, 15.0, 10.0),
		"Middle": Vector3(17.0, 19.0, 12.0),
		"Ring": Vector3(21.0, 23.0, 14.0),
		"Little": Vector3(25.0, 26.0, 16.0),
		"Thumb": Vector3(5.5, 6.5, 5.0),
		"thumb_x": 0.25,
		"splay": {},
		"breath": 1.6,
	},
	"clap": {
		"Index": Vector3(1, 1, 1),
		"Middle": Vector3(1, 1, 1),
		"Ring": Vector3(2, 1, 1),
		"Little": Vector3(2, 2, 1),
		"Thumb": Vector3(-18, 3, 2),
		"thumb_x": 0.0,
		"splay": {"Index": 2.0, "Little": -3.0},
		"breath": 0.0,
	},
	"open": {
		"Index": Vector3(4.0, 5.0, 3.0),
		"Middle": Vector3(5.0, 6.0, 4.0),
		"Ring": Vector3(7.0, 8.0, 5.0),
		"Little": Vector3(9.0, 10.0, 6.0),
		"Thumb": Vector3(2.0, 2.0, 2.0),
		"thumb_x": 0.0,
		"splay": {"Index": 6.0, "Ring": -3.0, "Little": -8.0},
		"breath": 0.8,
	},
	"fist": {
		"Index": Vector3(78.0, 86.0, 62.0),
		"Middle": Vector3(82.0, 90.0, 64.0),
		"Ring": Vector3(84.0, 92.0, 66.0),
		"Little": Vector3(86.0, 92.0, 68.0),
		"Thumb": Vector3(28.0, 34.0, 26.0),
		"thumb_x": 1.0,
		"splay": {},
		"breath": 0.3,
	},
	"thumbs_up": {
		"Index": Vector3(82.0, 90.0, 65.0),
		"Middle": Vector3(84.0, 92.0, 66.0),
		"Ring": Vector3(86.0, 92.0, 68.0),
		"Little": Vector3(88.0, 94.0, 70.0),
		"Thumb": Vector3(0, 3, 2),
		"thumb_x": -0.3,
		"splay": {},
		"breath": 0.4,
	},
	"peace": {
		"Index": Vector3(2.0, 3.0, 2.0),
		"Middle": Vector3(2.0, 3.0, 2.0),
		"Ring": Vector3(82.0, 90.0, 65.0),
		"Little": Vector3(85.0, 92.0, 68.0),
		"Thumb": Vector3(24.0, 30.0, 22.0),
		"thumb_x": 1.1,
		"splay": {"Index": 12.0, "Middle": -10.0},
		"breath": 0.4,
	},
	"point": {
		"Index": Vector3(2.0, 2.0, 1.0),
		"Middle": Vector3(82.0, 90.0, 64.0),
		"Ring": Vector3(84.0, 92.0, 66.0),
		"Little": Vector3(86.0, 92.0, 68.0),
		"Thumb": Vector3(22.0, 28.0, 20.0),
		"thumb_x": 1.0,
		"splay": {},
		"breath": 0.3,
	},
}

static func get_bone_names() -> Array[String]:
	var names: Array[String] = []
	for side in ["Left", "Right"]:
		names.append("%sThumbMetacarpal" % side)
		names.append("%sThumbProximal" % side)
		names.append("%sThumbDistal" % side)
		for finger in FINGERS:
			for seg in SEGMENTS:
				names.append("%s%s%s" % [side, finger, seg])
	return names

static func is_valid_preset(preset_name: String) -> bool:
	return PRESETS.has(preset_name.to_lower())

func sample(delta: float, left_preset: String = "relaxed", right_preset: String = "relaxed") -> Dictionary:
	_time += delta
	var out: Dictionary = {}
	_fill_hand(out, "Left", -1.0, left_preset.to_lower())
	_fill_hand(out, "Right", 1.0, right_preset.to_lower())
	return out

func _fill_hand(out: Dictionary, side: String, curl_sign: float, preset_name: String) -> void:
	var preset: Dictionary = PRESETS.get(preset_name, PRESETS["relaxed"])
	var phase := _time * relax_breath_speed + curl_sign * 0.3
	var splay_map: Dictionary = preset["splay"]

	for finger in FINGERS:
		var curl: Vector3 = preset[finger]
		var splay_deg := float(splay_map.get(finger, 0.0)) * curl_sign
		for i in range(3):
			var bone_name := "%s%s%s" % [side, finger, SEGMENTS[i]]
			var ripple := sin(phase - FINGERS.find(finger) * 0.27 - i * 0.16)
			var deg := (curl[i] + ripple * float(preset["breath"])) * curl_sign
			var y_rad := deg_to_rad(splay_deg) if i == 0 else 0.0
			out[bone_name] = Vector3(0.0, y_rad, deg_to_rad(deg))

	var thumb: Vector3 = preset["Thumb"]
	var thumb_x := float(preset["thumb_x"])
	var opposition := 45.0 if preset_name == "thumbs_up" else -thumb_x * 36.0
	out["%sThumbMetacarpal" % side] = Vector3(deg_to_rad(thumb.x * thumb_x), deg_to_rad(opposition * curl_sign), deg_to_rad(thumb.x * curl_sign))
	out["%sThumbProximal" % side] = Vector3(0.0, 0.0, deg_to_rad(thumb.y * curl_sign))
	out["%sThumbDistal" % side] = Vector3(0.0, 0.0, deg_to_rad(thumb.z * curl_sign))
