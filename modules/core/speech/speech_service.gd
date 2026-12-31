extends Node
class_name SpeechService

signal speech_started(text: String, emotion: String)
signal speech_actions_triggered(actions: Dictionary)
signal speech_level_changed(level: float)
signal speech_finished()

const SPEECH_BUS_NAME := "UtseiSpeech"

# Set this only when Core's HTTP endpoint differs from the relay URL.
@export var tts_url: String = ""

var _expression_service: ExpressionService
var _lip_sync: LipSync
var _player: AudioStreamPlayer
var _pitch_shift: AudioEffectPitchShift
var _pitch_effect_idx: int = -1
var _spectrum: AudioEffectSpectrumAnalyzerInstance
var _request: HTTPRequest
var _endpoint: String
var _is_playing: bool = false

func setup(expression_service: ExpressionService, relay_tts_url: String = "") -> void:
	_expression_service = expression_service
	_endpoint = tts_url if not tts_url.is_empty() else relay_tts_url
	_lip_sync = get_node_or_null("LipSync") as LipSync
	if _lip_sync != null:
		_lip_sync.setup(_expression_service)
		if not _lip_sync.finished.is_connected(_on_lip_sync_finished):
			_lip_sync.finished.connect(_on_lip_sync_finished)
	_ensure_speech_bus()
	if _player == null:
		_player = AudioStreamPlayer.new()
		_player.bus = SPEECH_BUS_NAME if AudioServer.get_bus_index(SPEECH_BUS_NAME) >= 0 else "Master"
		add_child(_player)
		_player.finished.connect(_finish_speech)

func _ensure_speech_bus() -> void:
	var bus_idx := AudioServer.get_bus_index(SPEECH_BUS_NAME)
	if bus_idx < 0:
		bus_idx = AudioServer.get_bus_count()
		AudioServer.add_bus(bus_idx)
		AudioServer.set_bus_name(bus_idx, SPEECH_BUS_NAME)
		AudioServer.set_bus_send(bus_idx, "Master")
	_pitch_effect_idx = -1
	var spectrum_idx := -1
	for i in range(AudioServer.get_bus_effect_count(bus_idx)):
		var effect := AudioServer.get_bus_effect(bus_idx, i)
		if effect is AudioEffectPitchShift:
			_pitch_effect_idx = i
			_pitch_shift = effect as AudioEffectPitchShift
		elif effect is AudioEffectSpectrumAnalyzer:
			spectrum_idx = i
	if _pitch_effect_idx < 0:
		_pitch_shift = AudioEffectPitchShift.new()
		_pitch_shift.pitch_scale = 1.0
		AudioServer.add_bus_effect(bus_idx, _pitch_shift, 0)
		_pitch_effect_idx = 0
		if spectrum_idx >= 0:
			spectrum_idx += 1
	AudioServer.set_bus_effect_enabled(bus_idx, _pitch_effect_idx, false)
	if spectrum_idx < 0:
		var analyzer := AudioEffectSpectrumAnalyzer.new()
		analyzer.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_1024
		analyzer.buffer_length = 0.25
		AudioServer.add_bus_effect(bus_idx, analyzer)
		spectrum_idx = AudioServer.get_bus_effect_count(bus_idx) - 1
	_spectrum = AudioServer.get_bus_effect_instance(bus_idx, spectrum_idx) as AudioEffectSpectrumAnalyzerInstance

func speak(text: String, emotion: String = "", intensity: float = 1.0, actions: Dictionary = {}) -> void:
	stop()
	if text.strip_edges().is_empty():
		if not actions.is_empty():
			speech_actions_triggered.emit(actions)
		return
	if _endpoint.is_empty():
		_begin_speech(text, emotion, intensity, null, actions)
		return
	var request := HTTPRequest.new()
	_request = request
	add_child(request)
	request.timeout = 48.0
	request.body_size_limit = 4 * 1024 * 1024
	request.request_completed.connect(_on_tts_received.bind(request, text, emotion, intensity, actions))
	var payload := {"text": text}
	if not emotion.is_empty():
		payload["emotion"] = emotion
		payload["intensity"] = clampf(intensity, 0.0, 1.0)
	var error := request.request(_endpoint, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(payload))
	if error != OK:
		_on_tts_received(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray(), request, text, emotion, intensity, actions)

func stop() -> void:
	if _request != null:
		_request.cancel_request()
		_request.queue_free()
		_request = null
	_is_playing = false
	if _player != null:
		_player.stop()
		_player.stream = null
	_apply_audio_prosody(0.0, 0.0)
	speech_level_changed.emit(0.0)
	_reset_pose()

func _process(delta: float) -> void:
	if not _is_playing or _lip_sync == null:
		return
	if _player != null and _player.stream != null and _player.playing and _spectrum != null:
		var pos := _player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
		var low := _spectrum.get_magnitude_for_frequency_range(120.0, 450.0, AudioEffectSpectrumAnalyzerInstance.MAGNITUDE_AVERAGE).length()
		var mid := _spectrum.get_magnitude_for_frequency_range(450.0, 1800.0, AudioEffectSpectrumAnalyzerInstance.MAGNITUDE_AVERAGE).length()
		var high := _spectrum.get_magnitude_for_frequency_range(1800.0, 4200.0, AudioEffectSpectrumAnalyzerInstance.MAGNITUDE_AVERAGE).length()
		_lip_sync.update_audio(maxf(pos, 0.0), low, mid, high, delta)
	speech_level_changed.emit(_lip_sync.get_speech_level())

func _on_tts_received(result: int, status: int, headers: PackedStringArray, body: PackedByteArray, request: HTTPRequest, text: String, emotion: String, intensity: float, actions: Dictionary) -> void:
	if request != _request:
		return
	_request = null
	request.queue_free()
	var audio: AudioStream
	var pitch_semitones := 0.0
	var volume_db := 0.0
	if result == HTTPRequest.RESULT_SUCCESS and status == 200 and not body.is_empty():
		audio = _decode_tts_audio(headers, body)
		pitch_semitones = clampf(_parse_float_header(headers, "x-utsei-tts-pitch-semitones"), -4.0, 4.0)
		volume_db = clampf(_parse_float_header(headers, "x-utsei-tts-volume-db"), -12.0, 6.0)
		for header in headers:
			if header.to_lower() == "x-utsei-tts-partial: true":
				push_warning("utsei/body: TTS could only synthesize part of the reply")
				break
	if audio == null:
		push_warning("utsei/body: speech audio unavailable (HTTP %d, result %d)" % [status, result])
	_begin_speech(text, emotion, intensity, audio, actions, pitch_semitones, volume_db)

func _parse_float_header(headers: PackedStringArray, name: String) -> float:
	var prefix := name.to_lower() + ":"
	for header in headers:
		var lower := header.to_lower()
		if lower.begins_with(prefix):
			var raw := lower.substr(prefix.length()).strip_edges()
			if raw.is_valid_float():
				return raw.to_float()
			return 0.0
	return 0.0

func _apply_audio_prosody(pitch_semitones: float, volume_db: float) -> void:
	if _player != null:
		_player.volume_db = volume_db
	var bus_idx := AudioServer.get_bus_index(SPEECH_BUS_NAME)
	if bus_idx < 0 or _pitch_effect_idx < 0 or _pitch_shift == null:
		return
	var active := absf(pitch_semitones) > 0.01
	_pitch_shift.pitch_scale = pow(2.0, pitch_semitones / 12.0) if active else 1.0
	AudioServer.set_bus_effect_enabled(bus_idx, _pitch_effect_idx, active)

func _decode_tts_audio(headers: PackedStringArray, body: PackedByteArray) -> AudioStream:
	var content_type := ""
	for header in headers:
		var lower := header.to_lower()
		if lower.begins_with("content-type:"):
			content_type = lower.substr("content-type:".length()).strip_edges()
			break
	var is_wav := (
		content_type.begins_with("audio/wav")
		or content_type.begins_with("audio/x-wav")
		or content_type.begins_with("audio/wave")
		or (
			body.size() >= 12
			and body.slice(0, 4).get_string_from_ascii() == "RIFF"
			and body.slice(8, 12).get_string_from_ascii() == "WAVE"
		)
	)
	if is_wav:
		return AudioStreamWAV.load_from_buffer(body, {"compress/mode": 0})
	return AudioStreamMP3.load_from_buffer(body)

func _begin_speech(text: String, emotion: String, intensity: float, audio: AudioStream = null, actions: Dictionary = {}, pitch_semitones: float = 0.0, volume_db: float = 0.0) -> void:
	# Fire deferred look_at/expression/motion/animation at the exact same frame audio begins.
	if not actions.is_empty():
		speech_actions_triggered.emit(actions)
	if _expression_service != null:
		if not emotion.is_empty():
			_expression_service.set_expression(emotion, intensity)
		_expression_service.set_speaking(true)
		_expression_service.set_hold_locked(_lip_sync != null or audio != null)
	var use_audio_envelope := audio != null and _spectrum != null
	if audio != null:
		_apply_audio_prosody(pitch_semitones, volume_db)
		_player.stream = audio
		_player.play()
		_is_playing = true
	else:
		_apply_audio_prosody(0.0, 0.0)
		_is_playing = _lip_sync != null
	speech_started.emit(text, emotion)
	if _lip_sync != null:
		_lip_sync.speak(text, audio.get_length() if audio != null else 0.0, use_audio_envelope)
	elif audio == null:
		_finish_speech()

func _on_lip_sync_finished() -> void:
	if _player == null or _player.stream == null:
		_finish_speech()

func _finish_speech() -> void:
	_is_playing = false
	if _player != null:
		_player.stream = null
	_apply_audio_prosody(0.0, 0.0)
	speech_level_changed.emit(0.0)
	_reset_pose()
	speech_finished.emit()

func _reset_pose() -> void:
	if _lip_sync != null:
		_lip_sync.stop()
	if _expression_service != null:
		_expression_service.set_speaking(false)
		_expression_service.set_hold_locked(false)
		_expression_service.schedule_reset()
