extends Node
class_name VoiceInputService

signal listening_changed(enabled: bool)
signal speech_detected()
signal transcript_received(text: String)
signal reply_received(text: String)

const MIC_BUS_NAME := "UtseiMic"
const TARGET_SAMPLE_RATE := 16000
const MAX_HISTORY_MESSAGES := 20

enum State {
	IDLE,
	RECORDING,
	TRANSCRIBING,
	THINKING,
}

@export var enabled: bool = true
@export var vad_threshold: float = 0.018
@export var onset_seconds: float = 0.06
@export var silence_seconds: float = 1.50
@export var min_speech_seconds: float = 0.25
@export var max_record_seconds: float = 20.0
@export var preroll_seconds: float = 0.45
@export var post_speech_cooldown: float = 0.55
@export var calibration_seconds: float = 0.40

var _speech_service: SpeechService
var _idle_behavior: IdleBehavior
var _stt_url: String = ""
var _chat_url: String = ""

var _mic_player: AudioStreamPlayer
var _capture: AudioEffectCapture
var _sample_rate: int = 48000
var _mic_ready: bool = false

var _state: State = State.IDLE
var _noise_floor: float = 0.008
var _calibration_elapsed: float = 0.0
var _calibrated: bool = false
var _hp_prev_in: float = 0.0
var _hp_prev_out: float = 0.0

var _preroll: PackedFloat32Array = PackedFloat32Array()
var _recorded_samples: PackedFloat32Array = PackedFloat32Array()
var _onset_elapsed: float = 0.0
var _silence_elapsed: float = 0.0
var _record_elapsed: float = 0.0
var _peak_rms: float = 0.0
var _cooldown_remaining: float = 0.0

var _stt_request: HTTPRequest
var _chat_request: HTTPRequest
var _history: Array[Dictionary] = []

func setup(
	speech_service: SpeechService,
	idle_behavior: IdleBehavior,
	stt_url: String,
	chat_url: String,
	voice_enabled: bool = true,
	threshold: float = 0.018,
	end_silence_seconds: float = 1.50
) -> void:
	if _speech_service != null and _speech_service.speech_finished.is_connected(_on_speech_finished):
		_speech_service.speech_finished.disconnect(_on_speech_finished)

	_speech_service = speech_service
	_idle_behavior = idle_behavior
	_stt_url = stt_url
	_chat_url = chat_url
	enabled = voice_enabled
	vad_threshold = clampf(threshold, 0.003, 0.25)
	silence_seconds = clampf(end_silence_seconds, 0.4, 5.0)

	if _speech_service != null and not _speech_service.speech_finished.is_connected(_on_speech_finished):
		_speech_service.speech_finished.connect(_on_speech_finished)

	_sync_microphone()

func set_enabled(value: bool) -> void:
	if enabled == value:
		return
	enabled = value
	_sync_microphone()
	listening_changed.emit(enabled)
	print("utsei/body: voice input %s" % ("enabled (auto VAD)" if enabled else "muted"))

func toggle_enabled() -> bool:
	set_enabled(not enabled)
	return enabled

func is_enabled() -> bool:
	return enabled

func get_state() -> State:
	return _state

func _sync_microphone() -> void:
	if enabled:
		if not _mic_ready:
			_setup_microphone()
		return

	if _mic_player != null:
		_mic_player.stop()
	if _capture != null:
		_capture.clear_buffer()
	_mic_ready = false
	_reset_capture_state()
	_cancel_requests()
	_state = State.IDLE
	_cooldown_remaining = 0.0

func _setup_microphone() -> void:
	if DisplayServer.get_name() == "headless" or AudioServer.get_driver_name() == "Dummy":
		return
	if not bool(ProjectSettings.get_setting("audio/driver/enable_input", false)):
		push_warning("utsei/body: audio/driver/enable_input is disabled; voice input unavailable")
		return

	_sample_rate = maxi(int(AudioServer.get_mix_rate()), 8000)

	var bus_idx := AudioServer.get_bus_index(MIC_BUS_NAME)
	if bus_idx < 0:
		AudioServer.add_bus()
		bus_idx = AudioServer.get_bus_count() - 1
		AudioServer.set_bus_name(bus_idx, MIC_BUS_NAME)
		AudioServer.set_bus_send(bus_idx, "Master")

	# Keep bus unmuted so Godot runs AudioEffectCapture, then silence output
	# after capture so mic audio never echoes to speakers.
	AudioServer.set_bus_mute(bus_idx, false)
	AudioServer.set_bus_volume_db(bus_idx, -80.0)

	_capture = null
	var has_silencer := false
	for i in range(AudioServer.get_bus_effect_count(bus_idx)):
		var fx := AudioServer.get_bus_effect(bus_idx, i)
		if fx is AudioEffectCapture and _capture == null:
			_capture = fx as AudioEffectCapture
		elif fx is AudioEffectAmplify:
			(fx as AudioEffectAmplify).volume_db = -80.0
			has_silencer = true

	if _capture == null:
		_capture = AudioEffectCapture.new()
		_capture.buffer_length = 2.0
		AudioServer.add_bus_effect(bus_idx, _capture, 0)

	if not has_silencer:
		var silencer := AudioEffectAmplify.new()
		silencer.volume_db = -80.0
		AudioServer.add_bus_effect(bus_idx, silencer)

	if _mic_player == null:
		_mic_player = AudioStreamPlayer.new()
		_mic_player.name = "MicStreamPlayer"
		_mic_player.stream = AudioStreamMicrophone.new()
		_mic_player.bus = MIC_BUS_NAME
		add_child(_mic_player)

	if not _mic_player.playing:
		_mic_player.play()

	_mic_ready = true
	_calibrated = false
	_calibration_elapsed = 0.0
	_hp_prev_in = 0.0
	_hp_prev_out = 0.0
	print("utsei/body: voice input ready (auto VAD, mix_rate=%dHz, press V to toggle)" % _sample_rate)

func _process(delta: float) -> void:
	if _cooldown_remaining > 0.0:
		_cooldown_remaining = maxf(0.0, _cooldown_remaining - delta)

	if not _mic_ready or _capture == null:
		return

	var available := _capture.get_frames_available()
	if available <= 0:
		return

	var frames := _capture.get_buffer(available)

	if not enabled or _stt_url.is_empty() or _chat_url.is_empty():
		_reset_capture_state()
		return

	if _speech_service != null and _speech_service.is_speaking():
		_cooldown_remaining = post_speech_cooldown
		if _state == State.RECORDING:
			_reset_capture_state()
		return

	if _cooldown_remaining > 0.0 or _state == State.TRANSCRIBING or _state == State.THINKING:
		return

	var mono := _stereo_to_mono(frames)
	var utterance := feed_mono_samples(mono, _sample_rate)
	if not utterance.is_empty():
		var sec := float(utterance.size()) / float(_sample_rate)
		print("utsei/body: voice captured %.2fs (peak=%.3f, floor=%.3f)" % [sec, _peak_rms, _noise_floor])
		_send_utterance(utterance)

# Processes a chunk of mono float samples in [-1, 1]. Returns the captured
# utterance when an end-of-speech pause (or max duration) completes.
func feed_mono_samples(mono: PackedFloat32Array, sample_rate: int) -> PackedFloat32Array:
	if mono.is_empty() or sample_rate <= 0:
		return PackedFloat32Array()

	var chunk_seconds := float(mono.size()) / float(sample_rate)
	var rms := _compute_speech_rms(mono, sample_rate)

	# Calibrate ambient noise floor briefly before allowing recording triggers.
	if not _calibrated and calibration_seconds > 0.0:
		if _calibration_elapsed == 0.0:
			_noise_floor = rms
		else:
			_noise_floor = lerpf(_noise_floor, rms, 0.35)
		_noise_floor = clampf(_noise_floor, 0.002, 0.18)
		_calibration_elapsed += chunk_seconds
		_append_preroll(mono, int(preroll_seconds * float(sample_rate)))
		if _calibration_elapsed >= calibration_seconds:
			_calibrated = true
		return PackedFloat32Array()

	var start_thresh := maxf(vad_threshold, _noise_floor * 2.5 + 0.004)
	var keep_thresh := maxf(
		vad_threshold * 0.60,
		maxf(_noise_floor * 1.6 + 0.002, minf(_peak_rms * 0.10, vad_threshold * 1.5))
	)

	if _state == State.IDLE:
		_append_preroll(mono, int(preroll_seconds * float(sample_rate)))
		if rms >= start_thresh:
			_onset_elapsed += chunk_seconds
			if _onset_elapsed >= onset_seconds:
				_state = State.RECORDING
				_recorded_samples = _preroll.duplicate()
				_record_elapsed = float(_recorded_samples.size()) / float(sample_rate)
				_silence_elapsed = 0.0
				_onset_elapsed = 0.0
				_peak_rms = rms
				speech_detected.emit()
				if _idle_behavior != null:
					_idle_behavior.notify_interaction()
				print("utsei/body: voice listening...")
		else:
			_onset_elapsed = 0.0
			# Adapt ambient noise floor continuously while idle so fan/room noise never falsely triggers.
			var adapt := clampf(chunk_seconds * 2.5, 0.0, 0.35)
			_noise_floor = clampf(lerpf(_noise_floor, rms, adapt), 0.002, 0.18)
		return PackedFloat32Array()

	if _state == State.RECORDING:
		_recorded_samples.append_array(mono)
		_record_elapsed += chunk_seconds
		if rms > _peak_rms:
			_peak_rms = rms
		if rms >= keep_thresh:
			_silence_elapsed = 0.0
		else:
			_silence_elapsed += chunk_seconds
			# Gently track the quiet tail floor so rising background noise still stops cleanly.
			_noise_floor = clampf(lerpf(_noise_floor, rms, clampf(chunk_seconds * 0.8, 0.0, 0.15)), 0.002, 0.18)

		if _silence_elapsed >= silence_seconds or _record_elapsed >= max_record_seconds:
			var captured := _recorded_samples
			var spoken_seconds := maxf(0.0, _record_elapsed - _silence_elapsed)
			var trim_seconds := maxf(0.0, _silence_elapsed - 0.25)
			var peak := _peak_rms
			_reset_capture_state()
			_peak_rms = peak
			if spoken_seconds < min_speech_seconds:
				return PackedFloat32Array()
			var trim_samples := int(trim_seconds * float(sample_rate))
			if trim_samples > 0 and trim_samples < captured.size():
				captured = captured.slice(0, captured.size() - trim_samples)
			return captured

	return PackedFloat32Array()

func _send_utterance(samples: PackedFloat32Array) -> void:
	var wav := encode_wav_16k_mono(samples, _sample_rate)
	if wav.size() <= 44:
		return

	_state = State.TRANSCRIBING
	_cancel_requests()

	var req := HTTPRequest.new()
	req.timeout = 45.0
	add_child(req)
	_stt_request = req
	req.request_completed.connect(_on_stt_completed.bind(req))

	var headers := PackedStringArray(["Content-Type: audio/wav"])
	var err := req.request_raw(_stt_url, headers, HTTPClient.METHOD_POST, wav)
	if err != OK:
		push_warning("utsei/body: failed to send STT request (err=%d)" % err)
		_stt_request = null
		req.queue_free()
		_state = State.IDLE

func _on_stt_completed(
	result: int,
	status: int,
	_headers: PackedStringArray,
	body: PackedByteArray,
	req: HTTPRequest
) -> void:
	if req != _stt_request:
		req.queue_free()
		return
	_stt_request = null
	req.queue_free()

	if result != HTTPRequest.RESULT_SUCCESS or status != 200 or body.is_empty():
		push_warning("utsei/body: STT failed (HTTP %d, result %d)" % [status, result])
		_state = State.IDLE
		return

	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		_state = State.IDLE
		return

	var raw_text := str((parsed as Dictionary).get("text", ""))
	var text := sanitize_transcript(raw_text)
	if text.is_empty():
		_state = State.IDLE
		return

	print("utsei/body: heard -> %s" % text)
	transcript_received.emit(text)
	_send_chat(text)

func _send_chat(message: String) -> void:
	_state = State.THINKING
	var req := HTTPRequest.new()
	req.timeout = 60.0
	add_child(req)
	_chat_request = req
	req.request_completed.connect(_on_chat_completed.bind(req, message))

	var payload := {
		"message": message,
		"history": _history,
		"speak": true,
	}
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err := req.request(_chat_url, headers, HTTPClient.METHOD_POST, JSON.stringify(payload))
	if err != OK:
		push_warning("utsei/body: failed to send chat request (err=%d)" % err)
		_chat_request = null
		req.queue_free()
		_state = State.IDLE

func _on_chat_completed(
	result: int,
	status: int,
	_headers: PackedStringArray,
	body: PackedByteArray,
	req: HTTPRequest,
	user_message: String
) -> void:
	if req != _chat_request:
		req.queue_free()
		return
	_chat_request = null
	req.queue_free()
	_state = State.IDLE

	if result != HTTPRequest.RESULT_SUCCESS or status != 200 or body.is_empty():
		push_warning("utsei/body: chat failed (HTTP %d, result %d)" % [status, result])
		return

	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		return

	var data := parsed as Dictionary
	var reply := str(data.get("reply", "")).strip_edges()
	if reply.is_empty():
		return

	_append_history(user_message, reply)
	print("utsei/body: reply -> %s" % reply)
	reply_received.emit(reply)

	# Core broadcasts the speak event over WebSocket when delivered > 0.
	# Fall back to local speech if WebSocket was momentarily disconnected.
	var delivered := int(data.get("delivered", 0))
	if delivered <= 0 and _speech_service != null:
		_speech_service.speak(reply)

func _append_history(user_message: String, assistant_reply: String) -> void:
	_history.append({"role": "user", "content": user_message})
	_history.append({"role": "assistant", "content": assistant_reply})
	while _history.size() > MAX_HISTORY_MESSAGES:
		_history.pop_front()

func _on_speech_finished() -> void:
	_cooldown_remaining = post_speech_cooldown
	if _capture != null:
		_capture.clear_buffer()

func _reset_capture_state() -> void:
	if _state == State.RECORDING:
		_state = State.IDLE
	_recorded_samples = PackedFloat32Array()
	_preroll = PackedFloat32Array()
	_onset_elapsed = 0.0
	_silence_elapsed = 0.0
	_record_elapsed = 0.0
	_peak_rms = 0.0

func _cancel_requests() -> void:
	if _stt_request != null and is_instance_valid(_stt_request):
		_stt_request.cancel_request()
		_stt_request.queue_free()
	_stt_request = null
	if _chat_request != null and is_instance_valid(_chat_request):
		_chat_request.cancel_request()
		_chat_request.queue_free()
	_chat_request = null

func _append_preroll(mono: PackedFloat32Array, max_samples: int) -> void:
	if max_samples <= 0:
		_preroll = PackedFloat32Array()
		return
	_preroll.append_array(mono)
	if _preroll.size() > max_samples:
		_preroll = _preroll.slice(_preroll.size() - max_samples)

# One-pole high-pass (~120 Hz) removes mic DC offset and low-frequency fan hum
# before computing VAD energy, so room noise cannot keep recording stuck open.
func _compute_speech_rms(samples: PackedFloat32Array, sample_rate: int) -> float:
	var n := samples.size()
	if n == 0:
		return 0.0
	var rc := 1.0 / (TAU * 120.0)
	var dt := 1.0 / float(maxi(sample_rate, 8000))
	var alpha := rc / (rc + dt)
	var prev_in := _hp_prev_in
	var prev_out := _hp_prev_out
	var sum_sq := 0.0
	for i in range(n):
		var x := samples[i]
		var y := alpha * (prev_out + x - prev_in)
		prev_in = x
		prev_out = y
		sum_sq += y * y
	_hp_prev_in = prev_in
	_hp_prev_out = prev_out
	return sqrt(sum_sq / float(n))

static func _stereo_to_mono(frames: PackedVector2Array) -> PackedFloat32Array:
	var n := frames.size()
	var mono := PackedFloat32Array()
	mono.resize(n)
	for i in range(n):
		var s := frames[i]
		mono[i] = (s.x + s.y) * 0.5
	return mono

static func sanitize_transcript(raw_text: String) -> String:
	var text := raw_text.strip_edges()
	if text.is_empty():
		return ""

	# Strip bracketed/parenthesized Whisper noise tags like [BLANK_AUDIO], (music).
	var cleaned := ""
	var depth_square := 0
	var depth_paren := 0
	for i in range(text.length()):
		var ch := text.substr(i, 1)
		if ch == "[":
			depth_square += 1
			continue
		if ch == "]":
			depth_square = maxi(0, depth_square - 1)
			continue
		if ch == "(":
			depth_paren += 1
			continue
		if ch == ")":
			depth_paren = maxi(0, depth_paren - 1)
			continue
		if depth_square == 0 and depth_paren == 0:
			cleaned += ch

	cleaned = " ".join(cleaned.strip_edges().split(" ", false))
	if cleaned.is_empty():
		return ""

	var alnum_count := 0
	for i in range(cleaned.length()):
		var code := cleaned.unicode_at(i)
		if (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or code >= 128:
			alnum_count += 1
	if alnum_count < 2:
		return ""
	return cleaned

static func encode_wav_16k_mono(samples: PackedFloat32Array, source_rate: int) -> PackedByteArray:
	if samples.is_empty() or source_rate <= 0:
		return PackedByteArray()

	var ratio := float(source_rate) / float(TARGET_SAMPLE_RATE)
	var out_count := maxi(1, int(floor(float(samples.size()) / ratio)))
	var resampled := PackedFloat32Array()
	resampled.resize(out_count)

	# Box-filter anti-aliased decimation + DC offset removal for clean 16 kHz ASR input.
	var src_size := samples.size()
	var mean := 0.0
	for i in range(out_count):
		var start_f := float(i) * ratio
		var end_f := float(i + 1) * ratio
		var start_idx := mini(int(floor(start_f)), src_size - 1)
		var end_idx := mini(maxi(start_idx + 1, int(ceil(end_f))), src_size)
		var acc := 0.0
		var count := end_idx - start_idx
		for j in range(start_idx, end_idx):
			acc += samples[j]
		var val := acc / float(count)
		resampled[i] = val
		mean += val
	mean /= float(out_count)

	var peak := 0.0
	for i in range(out_count):
		var centered := resampled[i] - mean
		resampled[i] = centered
		var a := absf(centered)
		if a > peak:
			peak = a

	# Gently normalize quiet mic captures without amplifying background silence.
	var gain := 1.0
	if peak > 0.015 and peak < 0.85:
		gain = minf(0.85 / peak, 6.0)
	elif peak > 0.98:
		gain = 0.95 / peak

	var data_size := out_count * 2
	var wav := PackedByteArray()
	wav.resize(44 + data_size)

	# RIFF header
	wav[0] = 82; wav[1] = 73; wav[2] = 70; wav[3] = 70 # "RIFF"
	wav.encode_u32(4, 36 + data_size)
	wav[8] = 87; wav[9] = 65; wav[10] = 86; wav[11] = 69 # "WAVE"
	# fmt chunk
	wav[12] = 102; wav[13] = 109; wav[14] = 116; wav[15] = 32 # "fmt "
	wav.encode_u32(16, 16) # PCM chunk size
	wav.encode_u16(20, 1)  # PCM format
	wav.encode_u16(22, 1)  # Mono
	wav.encode_u32(24, TARGET_SAMPLE_RATE)
	wav.encode_u32(28, TARGET_SAMPLE_RATE * 2) # byte rate
	wav.encode_u16(32, 2)  # block align
	wav.encode_u16(34, 16) # bits per sample
	# data chunk
	wav[36] = 100; wav[37] = 97; wav[38] = 116; wav[39] = 97 # "data"
	wav.encode_u32(40, data_size)

	for i in range(out_count):
		var sample := clampf(resampled[i] * gain, -1.0, 1.0)
		var pcm := int(round(sample * 32767.0))
		wav.encode_s16(44 + i * 2, pcm)

	return wav
