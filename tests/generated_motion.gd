extends SceneTree

var failed := false

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true

func _init() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("RelayClient").queue_free()
	root.add_child(main)
	await process_frame
	var cc: CharacterController = main.get_node("CharacterController")
	var motion: MotionService = cc.get_node("MotionService")
	var rig: VRMRig = cc.get_node("VRMRig")
	var expression: ExpressionService = cc.get_node("ExpressionService")
	var player := KeyframePlayer.new()
	player.play([
		{"time": 0, "bones": {"Chest": [0, 0, 0]}},
		{"time": 1, "bones": {"Chest": [10, 0, 0]}},
		{"time": 2, "bones": {"Chest": [20, 0, 0]}},
	])
	var before: Vector3 = player.sample(0.99).overrides.Chest
	var after: Vector3 = player.sample(0.02).overrides.Chest
	check(rad_to_deg(after.x - before.x) > 0.19, "Motion stalled at intermediate keyframe")
	player.free()
	for model in CharacterController.MODELS:
		if not ResourceLoader.exists(CharacterController.MODELS[model]):
			continue
		check(cc.switch_model(model), "Failed to load " + model)
		motion._generator._rng.seed = 281
		for mode in ["dance", "cry"]:
			var generator := motion._generator
			var first: Dictionary = generator.sample(motion._gesture, 0.4, mode, 0.5, 1.0)
			generator.reset()
			var second: Dictionary = generator.sample(motion._gesture, 0.4, mode, 0.5, 1.0)
			check(first.overrides.LeftUpperArm != second.overrides.LeftUpperArm, "Repeated " + mode)
			generator.reset()
		motion._generator._rng.seed = 281
		for fps in [30, 60, 120]:
			test_dance(motion, rig, fps)
		for side in ["Left", "Right"]:
			test_leg_lift(cc.get_node("CommandRouter"), motion, rig, side)
			test_straight_lift(motion, rig, side)
		motion.play_motion("cry", 2.0)
		for i in 60:
			motion._process(1.0 / 60)
		check(expression.sadness() > 0 and rig.head_bias.x > 0.1, "Cry should lower the head")
		motion.stop_motion()
		motion.set_speaking(true)
		motion.set_speech_level(0.9)
		for i in 60:
			motion._process(1.0 / 60)
		check(motion.is_busy() and rig.head_bias.x > 0.06, "Missing speech emphasis")
		expression.set_expression("sad", 0.9)
		motion.begin_phrase("I miss you.", "sad", 0.9)
		for i in 60:
			motion._process(1.0 / 60)
		check(rig.head_bias.x > 0.16 and motion._generator._mode == "", "Sad speech lost body movement")
		motion.set_pose({"LeftLowerLeg": [45, 0, 0]})
		for i in 60:
			motion._process(1.0 / 60)
		check(absf(motion._current_offsets.LeftLowerLeg.x - PI / 4) < 0.02, "Pose must take priority")
		motion.set_speaking(false)
		expression.clear_expression()
		motion.stop_motion()
		check(not motion.is_busy(), "Failed to return to idle")
	quit(1 if failed else 0)

func test_dance(motion: MotionService, rig: VRMRig, fps: int) -> void:
	var dt := 1.0 / fps
	var skel := rig.skeleton
	var previous := {}
	var peak := 0.0
	var lift := [0.0, 0.0]
	var drift := 0.0
	var ground_error := 0.0
	motion.play_motion("dance", 5.0)
	for frame in range(fps * 6):
		motion._process(dt)
		for bone in MotionService.BODY_BONES:
			var idx := rig.get_bone_idx(bone)
			if idx < 0:
				continue
			var q := skel.get_bone_pose_rotation(idx)
			check(q.is_finite(), "Invalid rotation " + bone)
			if previous.has(bone):
				peak = maxf(peak, rad_to_deg(q.angle_to(previous[bone])) * fps)
			previous[bone] = q
		if frame >= fps * 5:
			continue
		var ground := INF
		for i in 2:
			var idx := rig.get_bone_idx(["LeftFoot", "RightFoot"][i])
			var offset := skel.get_bone_global_pose(idx).origin + motion._current_root_offset - skel.get_bone_global_rest(idx).origin
			ground = minf(ground, offset.y)
			lift[i] = maxf(lift[i], offset.y)
			if offset.y < 0.005:
				drift = maxf(drift, Vector2(offset.x, offset.z).length())
		ground_error = maxf(ground_error, absf(ground))
	print(fps, " fps, lift ", lift, " ground ", ground_error, " drift ", drift, " peak deg/s ", peak)
	check(minf(lift[0], lift[1]) > 0.035, "Both feet should lift")
	check(peak < 800, "Joint snapped during dance")
	check(drift < 0.03, "Excessive foot sliding")
	check(ground_error < 0.005, "Lost ground contact")
	check(not motion.is_busy(), "Dance did not end")

func test_leg_lift(router: CommandRouter, motion: MotionService, rig: VRMRig, side: String) -> void:
	var skel := rig.skeleton
	var foot := rig.get_bone_idx(side + "Foot")
	var support := rig.get_bone_idx(("Right" if side == "Left" else "Left") + "Foot")
	var rest := skel.get_bone_global_rest(foot).origin
	var support_rest := skel.get_bone_global_rest(support).origin
	var frames := [
		{"time": 0.0, "feet": {side.to_lower(): [0, 0, 0]}},
		{"time": 0.7, "feet": {side.to_lower(): [0, 0.43, 0.34]}},
		{"time": 2.6},
	]
	if side == "Left":
		router.dispatch(CommandEvent.from_raw("animation", {"name": "custom", "plant_feet": true, "keyframes": frames}))
	else:
		router._on_speech_actions_triggered({"motion": "high_right_leg_lift", "plant_feet": true, "keyframes": frames})
	for frame in 80:
		motion._process(1.0 / 60)
	var offset := skel.get_bone_global_pose(foot).origin + motion._current_root_offset - rest
	var planted := skel.get_bone_global_pose(support).origin + motion._current_root_offset - support_rest
	print(side, " lift offset ", offset, " support ", planted)
	check(offset.y > 0.35 and offset.z > absf(offset.x) and offset.z > 0.18, side + " lift should travel up and forward")
	check(absf(planted.y) < 0.01, "Support foot left the floor")
	motion.stop_motion()


func test_straight_lift(motion: MotionService, rig: VRMRig, side: String) -> void:
	var skel := rig.skeleton
	var ankle := rig.get_bone_idx(side + "Foot")
	var knee := rig.get_bone_idx(side + "LowerLeg")
	var hip := rig.get_bone_idx(side + "UpperLeg")
	motion.play_motion("high_straight_" + side.to_lower() + "_leg_lift", 3.0)
	for frame in 99:
		motion._process(1.0 / 60)
	var thigh := skel.get_bone_global_pose(knee).origin - skel.get_bone_global_pose(hip).origin
	var calf := skel.get_bone_global_pose(ankle).origin - skel.get_bone_global_pose(knee).origin
	var reach := thigh + calf
	check(thigh.angle_to(calf) < deg_to_rad(14), "Straight lift should extend the knee")
	check(reach.y > 0.2 and reach.z > 0.28 and absf(reach.x) < 0.18, "Straight lift should point high and forward")
	motion.stop_motion()
