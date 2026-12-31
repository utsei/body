# Run with godot --headless --script res://tests/landing.gd
extends SceneTree

func _init() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("RelayClient").queue_free()
	root.add_child(main)
	await process_frame
	var motion: MotionService = main.get_node("CharacterController/MotionService")
	var rig: VRMRig = main.get_node("CharacterController/VRMRig")
	var foot := rig.get_bone_idx("LeftFoot")
	var rest := rig.skeleton.get_bone_global_rest(foot).origin
	for action in ["jump", "salto", "frontflip"]:
		motion.play_motion(action)
		var duration := motion._gesture._duration
		var worst := 0.0
		for frame in range(1, int(duration * 60) + 1):
			motion._process(1.0 / 60)
			var phase := frame / (60.0 * duration)
			if phase < 0.16 or phase > 0.85:
				var ankle := rig.skeleton.get_bone_global_pose(foot).origin
				var offset := rig.model_root.transform * ankle - rig._base_model_transform * rest
				worst = maxf(worst, absf(offset.y))
		print(action, " grounded ankle deviation (m): ", worst)
		if worst > 0.01:
			quit(1)
			return
	quit()
