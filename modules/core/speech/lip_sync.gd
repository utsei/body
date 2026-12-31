extends Node
class_name LipSync

signal finished()

@export var vowel_duration: float = 0.085
@export var consonant_duration: float = 0.035
@export var space_pause: float = 0.075
@export var sentence_pause: float = 0.19
# Tuned for VRoid Fcl_MTH_* shapes: subtle, natural mouth opening instead of wide jaw drop.
@export var mouth_open_scale: float = 0.36

var _expression_service: ExpressionService
var _frames: Array[Dictionary] = [] # {viseme, weight, duration}
var _frame_index: int = -1
var _elapsed: float = 0.0
var _active: bool = false

func setup(expression_service: ExpressionService) -> void:
	_expression_service = expression_service
	stop()

func speak(text: String) -> void:
	_frames.clear()
	_frame_index = -1
	_elapsed = 0.0
	var lower := text.to_lower()
	for i in range(lower.length()):
		var ch := lower[i]
		match ch:
			"a":
				_frames.append({"viseme": "aa", "weight": mouth_open_scale, "duration": vowel_duration})
			"i", "y":
				_frames.append({"viseme": "ih", "weight": mouth_open_scale * 0.68, "duration": vowel_duration})
			"u", "w":
				_frames.append({"viseme": "ou", "weight": mouth_open_scale * 0.72, "duration": vowel_duration})
			"e":
				_frames.append({"viseme": "ee", "weight": mouth_open_scale * 0.78, "duration": vowel_duration})
			"o":
				_frames.append({"viseme": "oh", "weight": mouth_open_scale * 0.88, "duration": vowel_duration})
			" ", ",", ";", ":":
				_frames.append({"viseme": "", "weight": 0.0, "duration": space_pause})
			".", "!", "?", "\n":
				_frames.append({"viseme": "", "weight": 0.0, "duration": sentence_pause})
			_:
				if ch >= "a" and ch <= "z":
					_frames.append({"viseme": "", "weight": 0.0, "duration": consonant_duration})

	if _frames.is_empty():
		stop()
		finished.emit()
		return
	_active = true
	_advance_frame()

func stop() -> void:
	_active = false
	_frames.clear()
	_frame_index = -1
	_elapsed = 0.0
	if _expression_service != null:
		_expression_service.set_viseme("", 0.0)

func is_speaking() -> bool:
	return _active

func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	var current: Dictionary = _frames[_frame_index]
	if _elapsed >= float(current["duration"]):
		_elapsed -= float(current["duration"])
		_advance_frame()

func _advance_frame() -> void:
	_frame_index += 1
	if _frame_index >= _frames.size():
		stop()
		finished.emit()
		return
	if _expression_service != null:
		var frame: Dictionary = _frames[_frame_index]
		var weight := float(frame["weight"])
		var emotion_weight := _expression_service.get_active_mouth_emotion_weight()
		if emotion_weight > 0.0 and weight > 0.0:
			weight *= clampf(1.0 - emotion_weight * 0.45, 0.55, 1.0)
		_expression_service.set_viseme(str(frame["viseme"]), weight)
