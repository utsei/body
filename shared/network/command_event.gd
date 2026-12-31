extends RefCounted
class_name CommandEvent

var event_type: String = ""
var payload: Dictionary = {}

static func from_raw(type: String, data: Dictionary) -> CommandEvent:
	var ev := CommandEvent.new()
	ev.event_type = type
	ev.payload = data
	return ev

func get_string(key: String, default_value: String = "") -> String:
	return str(payload.get(key, default_value))

func get_float(key: String, default_value: float = 0.0) -> float:
	return float(payload.get(key, default_value))

func get_vector3(default_value: Vector3 = Vector3.ZERO) -> Vector3:
	return Vector3(
		get_float("x", default_value.x),
		get_float("y", default_value.y),
		get_float("z", default_value.z)
	)
