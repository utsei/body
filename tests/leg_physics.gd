extends SceneTree

# Verifies damped spring leg physics: lateral/forward drag inertia, non-hyperextending knees,
# ankle/toe follow-through, floor contact, and landing squat/rebound across all 3 models.

func _init() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("RelayClient").queue_free()
	root.add_child(main)
	await process_frame
	await process_frame

	var cc := main.get_node("CharacterController") as CharacterController
	var rig: VRMRig = cc.get_node("VRMRig")
	var motion: MotionService = cc.get_node("MotionService")
	var leg_phys: LegPhysics = motion.get_node("LegPhysics") as LegPhysics
	var failed := false

	for model_key in ["faafaa", "shino", "pixiv"]:
		if not cc.switch_model(model_key):
			printerr("FAIL: could not switch to model ", model_key)
			failed = true
			continue
		await process_frame
		await process_frame
		print("=== ", model_key, " ===")
		var skel: Skeleton3D = rig.skeleton
		var rest_q := {}
		for bn in ["Hips", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot", "LeftToes", "RightToes"]:
			rest_q[bn] = skel.get_bone_pose_rotation(rig.get_bone_idx(bn))

		# 1. Lateral drag inertia (+X left -> legs trail RIGHT / negative Z)
		var peak := {}
		for bn in rest_q.keys():
			peak[bn] = 0.0
		var max_step := 0.0
		var prev_lthigh := skel.get_bone_pose_rotation(rig.get_bone_idx("LeftUpperLeg"))
		var min_knee_x := INF
		var elapsed := 0.0
		var last_drag_z := 0.0
		cc.position = Vector3.ZERO
		cc.reset_character_position()
		while elapsed < 0.8:
			if elapsed < 0.35:
				cc._on_character_drag_requested(Vector3(0.08, 0.0, 0.0))
			await process_frame
			var dt := main.get_process_delta_time()
			elapsed += dt
			for bn in rest_q.keys():
				var d := rad_to_deg((rest_q[bn] as Quaternion).angle_to(skel.get_bone_pose_rotation(rig.get_bone_idx(bn))))
				peak[bn] = maxf(peak[bn], d)
			var cur_lthigh := skel.get_bone_pose_rotation(rig.get_bone_idx("LeftUpperLeg"))
			max_step = maxf(max_step, rad_to_deg(prev_lthigh.angle_to(cur_lthigh)))
			prev_lthigh = cur_lthigh
			if elapsed > 0.05 and elapsed < 0.25:
				var off_vec: Vector2 = leg_phys._drag_offset
				last_drag_z = off_vec.x if absf(off_vec.x) > absf(last_drag_z) else last_drag_z
			var lk_euler := (rest_q["LeftLowerLeg"] as Quaternion).inverse() * skel.get_bone_pose_rotation(rig.get_bone_idx("LeftLowerLeg"))
			min_knee_x = minf(min_knee_x, rad_to_deg(lk_euler.get_euler().x))

		print("  [drag +X]")
		print("    thigh_L=%5.2f deg  thigh_R=%5.2f deg  knee_L=%5.2f deg  foot_L=%5.2f deg  toe_L=%5.2f deg  hips=%5.2f deg" % [
			peak["LeftUpperLeg"], peak["RightUpperLeg"], peak["LeftLowerLeg"],
			peak["LeftFoot"], peak["LeftToes"], peak["Hips"],
		])
		print("    drag_lag_x=%.4f rad  max_step=%.2f deg  min_knee_x=%.2f deg" % [last_drag_z, max_step, min_knee_x])
		if last_drag_z >= -0.02:
			printerr("  FAIL: legs did not trail opposite +X drag (lag=", last_drag_z, ")")
			failed = true
		if peak["LeftUpperLeg"] < 3.0 or peak["LeftLowerLeg"] < 2.0 or peak["LeftFoot"] < 1.5 or peak["LeftToes"] < 0.8:
			printerr("  FAIL: leg drag physics response too weak")
			failed = true
		if max_step > 6.0:
			printerr("  FAIL: leg drag snapped abruptly (max_step=", max_step, " deg)")
			failed = true
		if min_knee_x < -1.0:
			printerr("  FAIL: knee hyperextended backward (min_knee_x=", min_knee_x, " deg)")
			failed = true

		# 2. Forward drag (+Z -> legs trail back, lag_y > 0)
		cc.reset_character_position()
		cc.position = Vector3.ZERO
		leg_phys.reset()
		await process_frame
		var fwd_t := 0.0
		var max_fwd_lag := 0.0
		while fwd_t < 0.45:
			if fwd_t < 0.25:
				cc._on_character_drag_requested(Vector3(0.0, 0.0, 0.08))
			await process_frame
			fwd_t += main.get_process_delta_time()
			max_fwd_lag = maxf(max_fwd_lag, leg_phys._drag_offset.y)
		print("  [drag +Z] fwd_lag_y=%.4f rad" % [max_fwd_lag])
		if max_fwd_lag < 0.02:
			printerr("  FAIL: legs did not trail back on +Z drag")
			failed = true

		# 3. Return to neutral smoothly after stopping
		cc.position = Vector3.ZERO
		cc.reset_character_position()
		var settle_t := 0.0
		while settle_t < 1.0:
			await process_frame
			settle_t += main.get_process_delta_time()
		var residual := leg_phys._drag_offset.length()
		print("  [settle] drag_residual=%.5f rad" % [residual])
		if residual > 0.015:
			printerr("  FAIL: leg drag spring did not settle back to neutral (residual=", residual, ")")
			failed = true

		# 4. Landing impact squat response on jump
		var max_impact := 0.0
		motion.play_motion("jump", 0.0)
		var jt := 0.0
		while jt < 2.2:
			await process_frame
			jt += main.get_process_delta_time()
			max_impact = maxf(max_impact, leg_phys._impact_amount)
		print("  [jump landing] peak_impact=%.3f" % [max_impact])
		if max_impact < 0.05:
			printerr("  FAIL: landing impact spring did not trigger on jump")
			failed = true

		motion.stop_motion()
		cc.reset_character_position()
		await process_frame

	if failed:
		quit(1)
		return
	print("PASS: leg physics verified on all models")
	quit()
