extends Node
class_name ExpressionBlender

var _rig: VRMRig
var _blend_speed: float = 8.0
var _viseme_blend_speed: float = 28.0
var _target_layers: Dictionary = {} # layer_name -> {expression_name: weight}
var _current_weights: Dictionary = {} # "mesh_id:shape_idx" -> float
var _shape_refs: Dictionary = {} # "mesh_id:shape_idx" -> {mesh, shape_idx, is_viseme}

func setup(rig: VRMRig, blend_speed: float = 8.0, viseme_blend_speed: float = 28.0) -> void:
	_rig = rig
	_blend_speed = maxf(blend_speed, 0.1)
	_viseme_blend_speed = maxf(viseme_blend_speed, _blend_speed)
	_target_layers.clear()
	_current_weights.clear()
	_shape_refs.clear()

func set_layer_weight(layer: String, expression_name: String, weight: float) -> void:
	var clamped := clampf(weight, 0.0, 1.0)
	if clamped <= 0.0 or expression_name.is_empty():
		_target_layers.erase(layer)
		return
	if _rig == null or not _rig.has_expression(expression_name):
		_target_layers.erase(layer)
		return
	_target_layers[layer] = {expression_name: clamped}

func clear_layer(layer: String) -> void:
	_target_layers.erase(layer)

func update(delta: float) -> void:
	if _rig == null:
		return

	var desired: Dictionary = {}
	var active_viseme_keys: Dictionary = {}
	for layer_name in _target_layers.keys():
		var is_viseme_layer: bool = (layer_name == "viseme")
		var layer: Dictionary = _target_layers[layer_name]
		for expr_name in layer.keys():
			var expr_weight: float = layer[expr_name]
			for binding in _rig.get_expression_bindings(expr_name):
				var mesh: MeshInstance3D = binding["mesh"]
				var shape_idx: int = binding["shape_idx"]
				var base_weight: float = binding["weight"]
				var key := "%d:%d" % [mesh.get_instance_id(), shape_idx]
				var prev_ref: Dictionary = _shape_refs.get(key, {})
				_shape_refs[key] = {
					"mesh": mesh,
					"shape_idx": shape_idx,
					"is_viseme": bool(prev_ref.get("is_viseme", false)) or is_viseme_layer,
				}
				if is_viseme_layer:
					active_viseme_keys[key] = true
				desired[key] = clampf(float(desired.get(key, 0.0)) + base_weight * expr_weight, 0.0, 1.0)

	var alpha := clampf(delta * _blend_speed, 0.0, 1.0)
	var viseme_alpha := clampf(delta * _viseme_blend_speed, 0.0, 1.0)
	var keys_to_remove: Array[String] = []
	for key in _shape_refs.keys():
		var ref: Dictionary = _shape_refs[key]
		var mesh: MeshInstance3D = ref["mesh"]
		if not is_instance_valid(mesh):
			keys_to_remove.append(key)
			continue
		var shape_idx: int = ref["shape_idx"]
		var current := float(_current_weights.get(key, 0.0))
		var target := float(desired.get(key, 0.0))
		var step := viseme_alpha if (bool(ref.get("is_viseme", false)) or active_viseme_keys.has(key)) else alpha
		var next := lerpf(current, target, step)
		if absf(next - target) < 0.002:
			next = target
		mesh.set_blend_shape_value(shape_idx, next)
		_current_weights[key] = next
		if next == 0.0 and not desired.has(key):
			keys_to_remove.append(key)

	for key in keys_to_remove:
		_current_weights.erase(key)
		_shape_refs.erase(key)
