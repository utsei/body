extends Node
class_name CommandRouter

var _expression_service: ExpressionService
var _motion_service: MotionService
var _look_at_service: LookAtService
var _speech_service: SpeechService

func setup(
	expression_service: ExpressionService,
	motion_service: MotionService,
	look_at_service: LookAtService,
	speech_service: SpeechService
) -> void:
	_expression_service = expression_service
	_motion_service = motion_service
	_look_at_service = look_at_service
	_speech_service = speech_service
	if _speech_service != null and not _speech_service.speech_actions_triggered.is_connected(_on_speech_actions_triggered):
		_speech_service.speech_actions_triggered.connect(_on_speech_actions_triggered)

func dispatch(event: CommandEvent) -> void:
	match event.event_type:
		"expression":
			if _expression_service != null:
				_expression_service.set_expression(
					event.get_string("name", "neutral"),
					event.get_float("intensity", 1.0)
				)
		"motion":
			if _motion_service != null:
				_motion_service.play_motion(
					event.get_string("name", "idle"),
					event.get_float("duration", 0.0)
				)
		"pose":
			if _motion_service != null:
				var raw_bones = event.payload.get("bones", {})
				var bones_dict: Dictionary = raw_bones if raw_bones is Dictionary else {}
				var raw_pos = event.payload.get("position", [])
				var root_offset := Vector3.ZERO
				if raw_pos is Array and raw_pos.size() >= 3:
					root_offset = Vector3(float(raw_pos[0]), float(raw_pos[1]), float(raw_pos[2]))
				var raw_rot = event.payload.get("rotation", [])
				var root_rot := Vector3.ZERO
				if raw_rot is Array and raw_rot.size() >= 3:
					root_rot = Vector3(float(raw_rot[0]), float(raw_rot[1]), float(raw_rot[2]))
				_motion_service.set_pose(
					bones_dict,
					event.get_string("left_hand", ""),
					event.get_string("right_hand", ""),
					event.get_float("duration", 3.0),
					root_offset,
					root_rot,
					bool(event.payload.get("plant_feet", false))
				)
		"animation":
			if _motion_service != null:
				var name := event.get_string("name", "custom")
				var raw_frames = event.payload.get("keyframes", [])
				var frames: Array = raw_frames if raw_frames is Array else []
				_motion_service.play_animation(
					frames,
					bool(event.payload.get("loop", false)),
					name,
					bool(event.payload.get("plant_feet", false))
				)
		"look_at":
			if _look_at_service != null:
				_look_at_service.set_target(event.get_vector3(Vector3(0.0, 1.4, 1.0)))
		"speak":
			if _speech_service != null:
				var actions: Dictionary = {}
				for key in ["look_at", "motion", "duration", "keyframes", "loop", "plant_feet"]:
					if event.payload.has(key):
						actions[key] = event.payload[key]
				_speech_service.speak(
					event.get_string("text", ""),
					event.get_string("emotion", ""),
					event.get_float("intensity", 1.0),
					actions
				)
		"state":
			pass
		_:
			print("utsei/body: unhandled event '%s' -> %s" % [event.event_type, event.payload])

func _on_speech_actions_triggered(actions: Dictionary) -> void:
	if _look_at_service != null and actions.has("look_at"):
		var raw_look = actions["look_at"]
		if raw_look is Dictionary:
			_look_at_service.set_target(Vector3(
				float(raw_look.get("x", 0.0)),
				float(raw_look.get("y", 1.4)),
				float(raw_look.get("z", 1.0))
			))
	if _motion_service != null:
		var motion := str(actions.get("motion", "custom"))
		if actions.has("keyframes") and actions["keyframes"] is Array:
			_motion_service.play_animation(
				actions["keyframes"],
				bool(actions.get("loop", false)),
				str(actions.get("motion", "custom")),
				bool(actions.get("plant_feet", false))
			)
		elif actions.has("motion"):
			_motion_service.play_motion(
				str(actions["motion"]),
				float(actions.get("duration", 0.0))
			)
