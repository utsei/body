extends Node
class_name ExpressionService

@export var config: ExpressionConfig

var _rig: VRMRig
var _blender: ExpressionBlender
var _auto_blink: AutoBlink
var _active_expression: String = "neutral"
var _active_intensity: float = 0.0
var _active_viseme_weight: float = 0.0
var _reset_timer: float = -1.0
var _hold_locked: bool = false
var _speaking: bool = false

func setup(rig: VRMRig) -> void:
	_rig = rig
	if config == null:
		config = ExpressionConfig.new()
	_blender = get_node_or_null("ExpressionBlender") as ExpressionBlender
	_auto_blink = get_node_or_null("AutoBlink") as AutoBlink
	if _blender != null:
		_blender.setup(_rig, config.blend_speed)
	if _auto_blink != null:
		_auto_blink.setup(config)
	_active_expression = config.default_expression
	_active_intensity = 0.0
	_active_viseme_weight = 0.0
	_reset_timer = -1.0
	_hold_locked = false
	_speaking = false

func sadness() -> float:
	return _active_intensity if _active_expression == "sad" else 0.0

func set_expression(expression_name: String, intensity: float = 1.0, hold_duration: float = -1.0) -> void:
	print("utsei/body: expression=%s intensity=%.2f" % [expression_name, intensity])
	if _blender == null:
		return
	if intensity <= 0.0 or expression_name == "neutral":
		clear_expression()
		return
	if expression_name in ["cry", "crying", "nangis", "menangis"]:
		expression_name = "sad"
	if expression_name in ["scared", "afraid", "fear", "takut"]:
		expression_name = "surprised"
		intensity *= 0.8
	var cap := 1.0
	if config != null and config.expression_intensity_caps.has(expression_name):
		cap = float(config.expression_intensity_caps[expression_name])
	_active_expression = expression_name
	_active_intensity = clampf(intensity, 0.0, 1.0) * cap
	_apply_emotion_layer()
	if hold_duration > 0.0:
		_reset_timer = hold_duration
	elif config != null and config.auto_reset_expression:
		_reset_timer = config.expression_hold_duration
	else:
		_reset_timer = -1.0

func set_hold_locked(locked: bool) -> void:
	_hold_locked = locked

func set_speaking(speaking: bool) -> void:
	if _speaking == speaking:
		return
	_speaking = speaking
	_apply_emotion_layer()

func schedule_reset(delay: float = -1.0) -> void:
	if _active_intensity <= 0.0:
		return
	if delay >= 0.0:
		_reset_timer = delay
	elif config != null and config.auto_reset_expression:
		_reset_timer = config.post_speech_expression_hold

func clear_expression() -> void:
	_active_expression = config.default_expression if config != null else "neutral"
	_active_intensity = 0.0
	_reset_timer = -1.0
	if _blender != null:
		_blender.clear_layer("emotion")
		_blender.clear_layer("emotion_brow")
		_blender.clear_layer("emotion_mouth")

func set_viseme(viseme_name: String, weight: float) -> void:
	if _blender == null:
		return
	_active_viseme_weight = clampf(weight, 0.0, 1.0)
	_blender.set_layer_weight("viseme", viseme_name, _active_viseme_weight)
	_apply_emotion_layer()

func get_active_mouth_emotion_weight() -> float:
	if config == null or _active_intensity <= 0.0:
		return 0.0
	if config.mouth_affecting_expressions.has(_active_expression):
		return _active_intensity
	return 0.0

func _apply_emotion_layer() -> void:
	if _blender == null or _active_intensity <= 0.0:
		return
	var has_split := _rig != null and (
		_rig.has_expression(_active_expression + ":brow")
		or _rig.has_expression(_active_expression + ":mouth")
	)
	if _speaking and has_split:
		# Drive brows and mouth separately during speech so Fcl_ALL_* does not shrink/squint the eyes.
		_blender.clear_layer("emotion")
		var brow_key := _active_expression + ":brow"
		if _rig.has_expression(brow_key):
			_blender.set_layer_weight("emotion_brow", brow_key, _active_intensity)
		else:
			_blender.clear_layer("emotion_brow")
		var mouth_key := _active_expression + ":mouth"
		if _rig.has_expression(mouth_key):
			var mouth_effective := _active_intensity
			if _active_viseme_weight > 0.01:
				mouth_effective *= clampf(1.0 - _active_viseme_weight * 0.72, 0.35, 1.0)
			else:
				mouth_effective *= 0.65
			_blender.set_layer_weight("emotion_mouth", mouth_key, mouth_effective)
		else:
			_blender.clear_layer("emotion_mouth")
		return

	_blender.clear_layer("emotion_brow")
	_blender.clear_layer("emotion_mouth")
	var effective := _active_intensity
	# Soften all-in-one presets while speaking/lip-syncing so the mouth articulates and eyes stay open.
	if config != null and config.mouth_affecting_expressions.has(_active_expression):
		if _speaking and config.speaking_intensity_caps.has(_active_expression):
			effective = minf(effective, float(config.speaking_intensity_caps[_active_expression]))
		if _active_viseme_weight > 0.01:
			effective *= clampf(1.0 - _active_viseme_weight * 0.72, 0.35, 1.0)
		elif _speaking:
			effective *= 0.65
	_blender.set_layer_weight("emotion", _active_expression, effective)

func _process(delta: float) -> void:
	if _blender == null:
		return
	if not _hold_locked and _reset_timer >= 0.0:
		_reset_timer -= delta
		if _reset_timer <= 0.0:
			clear_expression()
	if _auto_blink != null and config != null:
		var using_split := _speaking and _rig != null and _rig.has_expression(_active_expression + ":brow")
		var suppressed := not using_split and _active_intensity > 0.4 and config.suppress_blink_expressions.has(_active_expression)
		var blink_weight := _auto_blink.step(delta, suppressed)
		_blender.set_layer_weight("blink", "blink", blink_weight)
	_blender.update(delta)
