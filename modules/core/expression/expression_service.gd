extends Node
class_name ExpressionService

@export var config: ExpressionConfig

var _rig: VRMRig
var _blender: ExpressionBlender
var _auto_blink: AutoBlink
var _active_expression: String = "neutral"
var _active_intensity: float = 0.0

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

func set_expression(expression_name: String, intensity: float = 1.0) -> void:
	print("utsei/body: expression=%s intensity=%.2f" % [expression_name, intensity])
	if _blender == null:
		return
	if intensity <= 0.0 or expression_name == "neutral":
		clear_expression()
		return
	_active_expression = expression_name
	_active_intensity = clampf(intensity, 0.0, 1.0)
	_blender.set_layer_weight("emotion", _active_expression, _active_intensity)

func clear_expression() -> void:
	_active_expression = config.default_expression if config != null else "neutral"
	_active_intensity = 0.0
	if _blender != null:
		_blender.clear_layer("emotion")

func set_viseme(viseme_name: String, weight: float) -> void:
	if _blender == null:
		return
	_blender.set_layer_weight("viseme", viseme_name, weight)

func _process(delta: float) -> void:
	if _blender == null:
		return
	if _auto_blink != null and config != null:
		var suppressed := _active_intensity > 0.35 and config.suppress_blink_expressions.has(_active_expression)
		var blink_weight := _auto_blink.step(delta, suppressed)
		_blender.set_layer_weight("blink", "blink", blink_weight)
	_blender.update(delta)
