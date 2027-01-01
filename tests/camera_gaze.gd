extends SceneTree

func _init() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("RelayClient").queue_free()
	root.add_child(main)
	await process_frame
	var character := main.get_node("CharacterController") as CharacterController
	var gaze := character.get_node("LookAtService") as LookAtService
	var rig := character.get_node("VRMRig") as VRMRig
	var camera := main.get_node("Camera3D") as Camera3D
	rig.head_bias = Vector3.ZERO
	var rest := rig.head_rest_rotation
	var head := rig.skeleton.get_bone_global_pose(rig.head_bone_idx).origin
	var failed := false
	for direction in [Vector3(0.8, 0, 1.5), Vector3(0.8, 0, -1.5), Vector3(0.5, -3, 0.7)]:
		camera.global_position = rig.skeleton.to_global(head + direction)
		for i in range(120):
			gaze._process(1.0 / 60.0)
		var current := rig.skeleton.get_bone_pose_rotation(rig.head_bone_idx)
		var angle := rad_to_deg(rest.angle_to(current))
		if direction.z < 0.0:
			failed = failed or angle > 0.5
		elif direction.y < -1.0:
			var delta := (Basis(current) * Basis(rest).inverse()).get_euler()
			failed = failed or angle > 46.0 or absf(rad_to_deg(delta.x)) > 18.0
		else:
			failed = failed or angle < 12.0 or angle > 46.0
		print("Camera offset ", direction, " head turned ", angle, " degrees")
	quit(1 if failed else 0)
