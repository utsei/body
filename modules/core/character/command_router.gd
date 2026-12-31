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
				_motion_service.set_pose(
					bones_dict,
					event.get_string("left_hand", ""),
					event.get_string("right_hand", ""),
					event.get_float("duration", 3.0)
				)
		"animation":
			if _motion_service != null:
				var raw_frames = event.payload.get("keyframes", [])
				var frames: Array = raw_frames if raw_frames is Array else []
				_motion_service.play_animation(
					frames,
					bool(event.payload.get("loop", false)),
					event.get_string("name", "custom")
				)
		"look_at":
			if _look_at_service != null:
				_look_at_service.set_target(event.get_vector3(Vector3(0.0, 1.4, 1.0)))
		"speak":
			if _speech_service != null:
				_speech_service.speak(
					event.get_string("text", ""),
					event.get_string("emotion", ""),
					event.get_float("intensity", 1.0)
				)
		_:
			print("utsei/body: unhandled event '%s' -> %s" % [event.event_type, event.payload])
