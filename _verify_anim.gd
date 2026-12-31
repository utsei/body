extends SceneTree

func _init() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	var main := scene.instantiate()
	root.add_child(main)
	await process_frame

	var cc := main.get_node("CharacterController")
	var rig: VRMRig = cc.get_node("VRMRig")
	var router: CommandRouter = cc.get_node("CommandRouter")
	var motion_svc: MotionService = cc.get_node("MotionService")
	var expr_svc: ExpressionService = cc.get_node("ExpressionService")

	# 1. salto mid-air peak check (must rise high AND rotate upside-down around center of mass!)
	router.dispatch(CommandEvent.from_raw("motion", {"name": "salto"}))
	var max_y := 0.0
	var min_head_rel_y := 99.0
	for i in range(60):
		motion_svc._process(0.03)
		var y := rig.model_root.position.y
		if y > max_y: max_y = y
		var rot_x_deg := rad_to_deg(motion_svc._current_root_rot.x)
		if absf(rot_x_deg + 180.0) < 25.0:
			min_head_rel_y = minf(min_head_rel_y, rot_x_deg)
	print("SALTO max_root_y=", snappedf(max_y, 0.02), " passed_upside_down_deg=", snappedf(min_head_rel_y, 1.0), " landed_y=", snappedf(rig.model_root.position.y, 0.02))

	# 2. hug check (both arms come forward toward +Z!)
	router.dispatch(CommandEvent.from_raw("motion", {"name": "peluk"}))
	for i in range(55):
		motion_svc._process(0.03)
	var lh := rig.skeleton.get_bone_global_pose(rig.get_bone_idx("LeftHand")).origin
	var rh := rig.skeleton.get_bone_global_pose(rig.get_bone_idx("RightHand")).origin
	print("HUG left_hand=", lh.snapped(Vector3.ONE * 0.01), " right_hand=", rh.snapped(Vector3.ONE * 0.01))

	# 3. AI-invented custom keyframe animation (play_animation!)
	router.dispatch(CommandEvent.from_raw("animation", {
		"name": "ai_happy_hop_spin",
		"loop": false,
		"keyframes": [
			{"time": 0.0, "position": [0, 0, 0], "rotation": [0, 0, 0], "expression": "surprised"},
			{"time": 0.5, "position": [0, 0.65, 0], "rotation": [0, 180, 0], "bones": {"LeftUpperArm": [0, 0, 60], "RightUpperArm": [0, 0, -60]}, "left_hand": "open", "right_hand": "open"},
			{"time": 1.0, "position": [0, 0, 0], "rotation": [0, 360, 0], "expression": "happy", "left_hand": "peace", "right_hand": "thumbs_up"}
		]
	}))
	var custom_max_y := 0.0
	for i in range(25):
		motion_svc._process(0.03)
		custom_max_y = maxf(custom_max_y, rig.model_root.position.y)
	print("CUSTOM_ANIM peak_y=", snappedf(custom_max_y, 0.02), " rot_y_deg=", snappedf(rad_to_deg(motion_svc._current_root_rot.y), 1.0), " expr=", expr_svc._current_expression)

	main.queue_free()
	quit(0)
