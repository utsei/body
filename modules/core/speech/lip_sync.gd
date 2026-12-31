extends Node
class_name LipSync

signal finished()

@export var vowel_duration: float = 0.085
@export var consonant_duration: float = 0.035
@export var space_pause: float = 0.075
@export var sentence_pause: float = 0.19
# Tuned for VRoid Fcl_MTH_* shapes: clear articulation modulated by real audio loudness.
@export var mouth_open_scale: float = 0.62
@export var noise_gate: float = 0.14
@export var attack_speed: float = 28.0
@export var release_speed: float = 18.0

var _expression_service: ExpressionService
var _frames: Array[Dictionary] = [] # {viseme, weight, duration, start, end}
var _frame_index: int = -1
var _elapsed: float = 0.0
var _active: bool = false
var _use_audio_envelope: bool = false
var _audio_duration: float = 0.0
var _smoothed_energy: float = 0.0
var _peak_energy: float = 0.12
var _current_viseme: String = ""
var _last_speech_level: float = 0.0

func setup(expression_service: ExpressionService) -> void:
	_expression_service = expression_service
	stop()

func speak(text: String, audio_duration: float = 0.0, use_audio_envelope: bool = false) -> void:
	_frames.clear()
	_frame_index = -1
	_elapsed = 0.0
	_smoothed_energy = 0.0
	_peak_energy = 0.12
	_current_viseme = ""
	_last_speech_level = 0.0
	_audio_duration = audio_duration
	_use_audio_envelope = use_audio_envelope and audio_duration > 0.0

	var lower := text.to_lower()
	for i in range(lower.length()):
		var ch := lower[i]
		match ch:
			"a":
				_frames.append({"viseme": "aa", "weight": 1.0, "duration": vowel_duration})
			"i", "y":
				_frames.append({"viseme": "ih", "weight": 0.72, "duration": vowel_duration})
			"u", "w":
				_frames.append({"viseme": "ou", "weight": 0.76, "duration": vowel_duration})
			"e":
				_frames.append({"viseme": "ee", "weight": 0.80, "duration": vowel_duration})
			"o":
				_frames.append({"viseme": "oh", "weight": 0.90, "duration": vowel_duration})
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

	var estimated_duration := 0.0
	for frame in _frames:
		estimated_duration += float(frame["duration"])
	var duration_scale := (audio_duration / estimated_duration) if (audio_duration > 0.0 and estimated_duration > 0.0) else 1.0
	var cursor := 0.0
	for frame in _frames:
		var dur := float(frame["duration"]) * duration_scale
		frame["duration"] = dur
		frame["start"] = cursor
		cursor += dur
		frame["end"] = cursor

	_active = true
	if _use_audio_envelope:
		if _expression_service != null:
			_expression_service.set_viseme("", 0.0)
	else:
		_advance_frame()

func update_audio(playback_pos: float, low_band: float, mid_band: float, high_band: float, delta: float) -> void:
	if not _active or not _use_audio_envelope:
		return
	var raw_energy := low_band * 0.85 + mid_band * 1.35 + high_band * 0.75
	_peak_energy = maxf(maxf(_peak_energy * maxf(1.0 - delta * 0.35, 0.0), 0.06), raw_energy)
	var normalized := clampf(raw_energy / _peak_energy, 0.0, 1.0)
	var gated := 0.0 if normalized < noise_gate else clampf((normalized - noise_gate) / (1.0 - noise_gate), 0.0, 1.0)
	# Slight curve so normal syllables feel alive while quiet tails close decisively.
	var target_energy := pow(gated, 0.75)
	var speed := attack_speed if target_energy > _smoothed_energy else release_speed
	_smoothed_energy = lerpf(_smoothed_energy, target_energy, clampf(delta * speed, 0.0, 1.0))
	if _smoothed_energy < 0.03:
		_smoothed_energy = 0.0
	_last_speech_level = _smoothed_energy

	var viseme := ""
	var weight_hint := 0.0
	var frame := _frame_at(playback_pos)
	if not frame.is_empty():
		viseme = str(frame["viseme"])
		weight_hint = float(frame["weight"])

	if _smoothed_energy <= 0.0:
		_current_viseme = ""
		if _expression_service != null:
			_expression_service.set_viseme("", 0.0)
		return

	# If real audio is loud on a slightly shifted consonant frame, choose a natural vowel shape from frequency bands.
	if viseme.is_empty():
		if high_band > mid_band * 1.05 and high_band > low_band:
			viseme = "ih"
			weight_hint = 0.72
		elif low_band > mid_band * 1.25:
			viseme = "ou"
			weight_hint = 0.76
		elif mid_band > low_band * 1.15:
			viseme = "aa"
			weight_hint = 0.92
		else:
			viseme = "oh" if _current_viseme == "aa" else "ee"
			weight_hint = 0.78

	_current_viseme = viseme
	var weight := _apply_emotion_scale(mouth_open_scale * weight_hint * _smoothed_energy)
	if _expression_service != null:
		_expression_service.set_viseme(viseme, weight)

func get_speech_level() -> float:
	return _last_speech_level

func stop() -> void:
	_active = false
	_use_audio_envelope = false
	_frames.clear()
	_frame_index = -1
	_elapsed = 0.0
	_smoothed_energy = 0.0
	_last_speech_level = 0.0
	_current_viseme = ""
	if _expression_service != null:
		_expression_service.set_viseme("", 0.0)

func is_speaking() -> bool:
	return _active

func _process(delta: float) -> void:
	if not _active or _use_audio_envelope:
		return
	_elapsed += delta
	while _active and _elapsed >= float(_frames[_frame_index]["duration"]):
		_elapsed -= float(_frames[_frame_index]["duration"])
		_advance_frame()

func _frame_at(time_sec: float) -> Dictionary:
	if _frames.is_empty():
		return {}
	var t := clampf(time_sec, 0.0, _audio_duration if _audio_duration > 0.0 else float(_frames[_frames.size() - 1]["end"]))
	var lo := 0
	var hi := _frames.size() - 1
	while lo <= hi:
		var mid := (lo + hi) / 2
		var f: Dictionary = _frames[mid]
		if t < float(f["start"]):
			hi = mid - 1
		elif t >= float(f["end"]):
			lo = mid + 1
		else:
			return f
	return _frames[_frames.size() - 1]

func _apply_emotion_scale(weight: float) -> float:
	if _expression_service == null or weight <= 0.0:
		return weight
	var emotion_weight := _expression_service.get_active_mouth_emotion_weight()
	if emotion_weight > 0.0:
		weight *= clampf(1.0 - emotion_weight * 0.35, 0.65, 1.0)
	return clampf(weight, 0.0, 1.0)

func _advance_frame() -> void:
	_frame_index += 1
	if _frame_index >= _frames.size():
		stop()
		finished.emit()
		return
	if _expression_service != null:
		var frame: Dictionary = _frames[_frame_index]
		var viseme := str(frame["viseme"])
		var weight := _apply_emotion_scale(mouth_open_scale * float(frame["weight"]))
		_last_speech_level = weight / maxf(mouth_open_scale, 0.01) if not viseme.is_empty() else 0.0
		_expression_service.set_viseme(viseme, weight)
