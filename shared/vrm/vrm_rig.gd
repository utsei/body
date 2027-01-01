extends Node
class_name VRMRig

var model_root: Node3D
var skeleton: Skeleton3D
var animation_player: AnimationPlayer
var head_bone_idx: int = -1
var head_rest_rotation: Quaternion = Quaternion.IDENTITY
var head_bias := Vector3.ZERO
var head_pose_override: bool = false

var _bone_indices: Dictionary = {} # String -> int
var _bone_rest_rotations: Dictionary = {} # int -> Quaternion
var _expression_bindings: Dictionary = {} # expression_name -> Array[Dictionary]
var _base_model_transform: Transform3D = Transform3D.IDENTITY
const ROOT_PIVOT := Vector3(0.0, 0.85, 0.0)

func setup(root: Node3D) -> void:
	model_root = root
	_expression_bindings.clear()
	_bone_indices.clear()
	_bone_rest_rotations.clear()
	skeleton = null
	animation_player = null
	head_bone_idx = -1
	head_rest_rotation = Quaternion.IDENTITY
	head_pose_override = false

	if model_root == null:
		return

	_base_model_transform = model_root.transform

	skeleton = model_root.find_child("GeneralSkeleton", true, false) as Skeleton3D
	if skeleton == null:
		skeleton = model_root.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton != null:
		for bn in [
			"Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
			"LeftShoulder", "RightShoulder",
			"LeftUpperArm", "LeftLowerArm", "LeftHand",
			"RightUpperArm", "RightLowerArm", "RightHand",
			"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes",
			"RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes",
			"LeftThumbMetacarpal", "LeftThumbProximal", "LeftThumbDistal",
			"LeftIndexProximal", "LeftIndexIntermediate", "LeftIndexDistal",
			"LeftMiddleProximal", "LeftMiddleIntermediate", "LeftMiddleDistal",
			"LeftRingProximal", "LeftRingIntermediate", "LeftRingDistal",
			"LeftLittleProximal", "LeftLittleIntermediate", "LeftLittleDistal",
			"RightThumbMetacarpal", "RightThumbProximal", "RightThumbDistal",
			"RightIndexProximal", "RightIndexIntermediate", "RightIndexDistal",
			"RightMiddleProximal", "RightMiddleIntermediate", "RightMiddleDistal",
			"RightRingProximal", "RightRingIntermediate", "RightRingDistal",
			"RightLittleProximal", "RightLittleIntermediate", "RightLittleDistal"
		]:
			var idx := skeleton.find_bone(bn)
			if idx >= 0:
				_bone_indices[bn] = idx
				_bone_rest_rotations[idx] = skeleton.get_bone_rest(idx).basis.get_rotation_quaternion()
		head_bone_idx = get_bone_idx("Head")
		if head_bone_idx >= 0:
			head_rest_rotation = get_bone_rest_rotation(head_bone_idx)

	animation_player = model_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_index_expressions()

func get_bone_names() -> PackedStringArray:
	var names := PackedStringArray()
	for k in _bone_indices.keys():
		names.append(str(k))
	return names

func get_bone_idx(bone_name: String) -> int:
	return int(_bone_indices.get(bone_name, -1))

func get_bone_rest_rotation(bone_idx: int) -> Quaternion:
	return _bone_rest_rotations.get(bone_idx, Quaternion.IDENTITY)

func set_bone_skeleton_offset(bone_idx: int, skel_offset_euler: Vector3) -> void:
	if skeleton == null or bone_idx < 0:
		return
	var parent_idx := skeleton.get_bone_parent(bone_idx)
	var parent_rest_basis := skeleton.get_bone_global_rest(parent_idx).basis if parent_idx >= 0 else Basis.IDENTITY
	var rest_global_basis := skeleton.get_bone_global_rest(bone_idx).basis
	var offset_basis := Basis.from_euler(skel_offset_euler)
	var target_local_basis := parent_rest_basis.inverse() * offset_basis * rest_global_basis
	skeleton.set_bone_pose_rotation(bone_idx, target_local_basis.orthonormalized().get_rotation_quaternion())

func set_root_motion(offset: Vector3, rot_euler: Vector3) -> void:
	if model_root == null:
		return
	var rot_basis := Basis.from_euler(rot_euler)
	var motion_xf := Transform3D(rot_basis, ROOT_PIVOT + offset - rot_basis * ROOT_PIVOT)
	model_root.transform = _base_model_transform * motion_xf

func reset_root_motion() -> void:
	if model_root != null:
		model_root.transform = _base_model_transform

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
			_index_split_speaking_bindings(anim_name, bindings)

func _index_split_speaking_bindings(anim_name: String, bindings: Array[Dictionary]) -> void:
	var brow_bindings: Array[Dictionary] = []
	var mouth_bindings: Array[Dictionary] = []
	for binding in bindings:
		var mesh: MeshInstance3D = binding["mesh"]
		var shape_idx: int = binding["shape_idx"]
		var weight: float = binding["weight"]
		var arr_mesh := mesh.mesh as ArrayMesh
		if arr_mesh == null:
			continue
		var shape_name := str(arr_mesh.get_blend_shape_name(shape_idx))
		if not shape_name.begins_with("Fcl_ALL_"):
			continue
		var suffix := shape_name.substr("Fcl_ALL_".length())
		var brow_idx := mesh.find_blend_shape_by_name("Fcl_BRW_" + suffix)
		if brow_idx >= 0:
			brow_bindings.append({"mesh": mesh, "shape_idx": brow_idx, "weight": weight})
		var mouth_idx := mesh.find_blend_shape_by_name("Fcl_MTH_" + suffix)
		if mouth_idx >= 0:
			mouth_bindings.append({"mesh": mesh, "shape_idx": mouth_idx, "weight": weight})
	if not brow_bindings.is_empty():
		_expression_bindings[anim_name + ":brow"] = brow_bindings
	if not mouth_bindings.is_empty():
		_expression_bindings[anim_name + ":mouth"] = mouth_bindings

func has_expression(expression_name: String) -> bool:
	return _expression_bindings.has(expression_name)

func get_expression_bindings(expression_name: String) -> Array:
	return _expression_bindings.get(expression_name, [])

func get_expression_names() -> PackedStringArray:
	var names := PackedStringArray()
	for k in _expression_bindings.keys():
		var key := str(k)
		if not key.contains(":"):
			names.append(key)
	return names

func has_animation(anim_name: String) -> bool:
	return animation_player != null and animation_player.has_animation(anim_name)
