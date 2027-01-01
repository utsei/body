# Run from body with godot --headless --script res://tests/clap.gd
extends SceneTree

var skeleton: Skeleton3D

func _init() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("RelayClient").queue_free()
	root.add_child(main)
	await process_frame
	var controller: CharacterController = main.get_node("CharacterController")
	if not controller.switch_model(CharacterController.Config.FALLBACK_MODEL):
		push_error("Bundled model unavailable")
		quit(1)
		return
	skeleton = main.get_node("CharacterController/VRMRig").skeleton
	var motion: MotionService = main.get_node("CharacterController/MotionService")
	for fps in [30, 60, 120]:
		if not _check_clap(motion, fps):
			push_error("Clap contact failed at %d fps" % fps)
			quit(1)
			return
	quit()

func _position(bone: String) -> Vector3:
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin

func _check_clap(motion: MotionService, fps: int) -> bool:
	motion.play_motion("clap")
	var contacts := 0
	var open := true
	for frame in range(3 * fps):
		motion._process(1.0 / fps)
		var t := float(frame) / fps
		if t < 0.52 or t > 1.82:
			continue
		var gap := _position("LeftMiddleProximal").x - _position("RightMiddleProximal").x
		if gap > 0.18:
			open = true
		if gap > 0.035:
			continue
		for side in ["Left", "Right"]:
			var fingers := _position(side + "MiddleProximal") - _position(side + "Hand")
			var across := _position(side + "IndexProximal") - _position(side + "LittleProximal")
			# Mirrored winding means both cross products point toward -X.
			if fingers.cross(across).normalized().x > -0.95 or fingers.y < 0.04:
				return false
		for finger in ["Thumb", "Index", "Middle", "Ring", "Little"]:
			if _position("Left" + finger + "Distal").x <= _position("Right" + finger + "Distal").x:
				return false
		if open:
			contacts += 1
			open = false
	print("%d fps, %d contacts" % [fps, contacts])
	return contacts >= 3
