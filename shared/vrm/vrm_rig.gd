extends Node
class_name VRMRig

var model_root: Node3D
var skeleton: Skeleton3D
var animation_player: AnimationPlayer
var head_bone_idx: int = -1
var head_rest_rotation: Quaternion = Quaternion.IDENTITY

# Maps expression_name -> Array[Dictionary] of {mesh, shape_idx, weight}
var _expression_bindings: Dictionary = {}

func setup(root: Node3D) -> void:
	model_root = root
	_expression_bindings.clear()
	skeleton = null
	animation_player = null
	head_bone_idx = -1
	head_rest_rotation = Quaternion.IDENTITY

	if model_root == null:
		return

	skeleton = model_root.find_child("GeneralSkeleton", true, false) as Skeleton3D
	if skeleton == null:
		skeleton = model_root.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton != null:
		head_bone_idx = skeleton.find_bone("Head")
		if head_bone_idx >= 0:
			head_rest_rotation = skeleton.get_bone_rest(head_bone_idx).basis.get_rotation_quaternion()

	animation_player = model_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_index_expressions()

func _index_expressions() -> void:
	if animation_player == null or model_root == null:
		return
	for anim_name in animation_player.get_animation_list():
		if anim_name == "RESET":
			continue
		var anim := animation_player.get_animation(anim_name)
		if anim == null:
			continue
		var bindings: Array[Dictionary] = []
		for i in range(anim.get_track_count()):
			if anim.track_get_type(i) != Animation.TYPE_BLEND_SHAPE:
				continue
			if anim.track_get_key_count(i) == 0:
				continue
			var track_path := anim.track_get_path(i)
			var mesh_path := NodePath(track_path.get_concatenated_names())
			var shape_name := track_path.get_concatenated_subnames()
			var mesh := model_root.get_node_or_null(mesh_path) as MeshInstance3D
			if mesh == null:
				continue
			var shape_idx := mesh.find_blend_shape_by_name(shape_name)
			if shape_idx < 0:
				continue
			bindings.append({
				"mesh": mesh,
				"shape_idx": shape_idx,
				"weight": float(anim.track_get_key_value(i, 0)),
			})
		if not bindings.is_empty():
			_expression_bindings[anim_name] = bindings

func has_expression(expression_name: String) -> bool:
	return _expression_bindings.has(expression_name)

func get_expression_bindings(expression_name: String) -> Array:
	return _expression_bindings.get(expression_name, [])

func get_expression_names() -> PackedStringArray:
	return PackedStringArray(_expression_bindings.keys())

func has_animation(anim_name: String) -> bool:
	return animation_player != null and animation_player.has_animation(anim_name)
