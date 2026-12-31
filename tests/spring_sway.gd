# Run with godot --headless --script res://tests/spring_sway.gd
extends SceneTree

func _init() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("RelayClient").queue_free()
	root.add_child(main)
	await process_frame
	await process_frame

	var cc := main.get_node("CharacterController") as CharacterController
	var cam := main.get_node("Camera3D") as OrbitCamera
	var rig: VRMRig = cc.get_node("VRMRig")

	var checks := {
		"faafaa": ["L_Ear_01", "F.Hair_3-1", "L_Outer_1-1", "Tail_02", "Tail_03"],
		"shino": ["J_Sec_L_SkirtBack1_01", "J_Sec_L_CoatSkirtBack_01", "J_Sec_Hair1_01"],
		"pixiv": ["J_Sec_L_TopsUpperLegBack", "J_Sec_Hair1_01"],
	}

	var failed := false
	for model_key in ["faafaa", "shino", "pixiv"]:
		if not cc.switch_model(model_key):
			print("SKIP ", model_key)
			continue
		for _i in range(3):
			await process_frame

		var skel: Skeleton3D = rig.skeleton
		var bones: Array = checks[model_key]
		var ids := {}
		var peak := {}
		var prev_q := {}
		var max_step := {}
		var parent_ids := {}
		var rest_rel := {}

		for bn in bones:
			var idx := skel.find_bone(bn)
			if idx < 0:
				push_error("Missing bone %s on %s" % [bn, model_key])
				quit(1)
				return
			ids[bn] = idx
			parent_ids[bn] = skel.get_bone_parent(idx)
			rest_rel[bn] = skel.get_bone_rest(idx).basis.get_rotation_quaternion()
			peak[bn] = 0.0
			max_step[bn] = 0.0

		var sample := func() -> void:
			for bn in bones:
				var idx: int = ids[bn]
				var p_idx: int = parent_ids[bn]
				var gq := skel.get_bone_global_pose(idx).basis.get_rotation_quaternion()
				var pq := skel.get_bone_global_pose(p_idx).basis.get_rotation_quaternion() if p_idx >= 0 else Quaternion.IDENTITY
				var rel_q := (pq.inverse() * gq).normalized()
				var ang := rad_to_deg(rest_rel[bn].angle_to(rel_q))
				peak[bn] = maxf(peak[bn], ang)
				if prev_q.has(bn):
					max_step[bn] = maxf(max_step[bn], rad_to_deg(prev_q[bn].angle_to(rel_q)))
				prev_q[bn] = rel_q

		skel.skeleton_updated.connect(sample)

		# Simulate dragging character right then left through OrbitCamera signal.
		for f in range(60):
			var dx := 0.04 if f < 30 else -0.04
			cam.character_drag_requested.emit(Vector3(dx, 0.0, 0.0))
			await process_frame

		skel.skeleton_updated.disconnect(sample)

		print("=== ", model_key, " ===")
		for bn in bones:
			print("  %-26s peak=%5.2f deg  max_step=%5.2f deg" % [bn, peak[bn], max_step[bn]])
			if peak[bn] < 1.0:
				push_error("%s.%s barely moved (%.2f deg)" % [model_key, bn, peak[bn]])
				failed = true
			if peak[bn] > 70.0:
				push_error("%s.%s over-deflected (%.2f deg)" % [model_key, bn, peak[bn]])
				failed = true

		# Reset character position via OrbitCamera signal and check target reset.
		cam.reset_requested.emit()
		for f in range(40):
			await process_frame
		print("  pos after reset: ", cc.position)

		# Verify smooth ambient idle sway and stronger speaking sway.
		var motion: MotionService = cc.get_node("MotionService")
		for mode in ["idle", "speaking"]:
			motion.set_speaking(mode == "speaking")
			for f in range(25):
				if mode == "speaking":
					motion.set_speech_level(0.55 + 0.35 * sin(f * 0.35))
				await process_frame
			var first_q := {}
			var range_deg := {}
			var mode_max_step := {}
			var mode_prev_q := {}
			for bn in bones:
				range_deg[bn] = 0.0
				mode_max_step[bn] = 0.0
			var mode_sample := func() -> void:
				for bn in bones:
					var idx: int = ids[bn]
					var p_idx: int = parent_ids[bn]
					var gq := skel.get_bone_global_pose(idx).basis.get_rotation_quaternion()
					var pq := skel.get_bone_global_pose(p_idx).basis.get_rotation_quaternion() if p_idx >= 0 else Quaternion.IDENTITY
					var rel_q := (pq.inverse() * gq).normalized()
					if not first_q.has(bn):
						first_q[bn] = rel_q
					range_deg[bn] = maxf(range_deg[bn], rad_to_deg(first_q[bn].angle_to(rel_q)))
					if mode_prev_q.has(bn):
						mode_max_step[bn] = maxf(mode_max_step[bn], rad_to_deg(mode_prev_q[bn].angle_to(rel_q)))
					mode_prev_q[bn] = rel_q
			skel.skeleton_updated.connect(mode_sample)
			var elapsed := 0.0
			while elapsed < 2.2:
				elapsed += main.get_process_delta_time()
				if mode == "speaking":
					motion.set_speech_level(0.55 + 0.4 * absf(sin(elapsed * 5.0)))
				await process_frame
			skel.skeleton_updated.disconnect(mode_sample)
			motion.set_speaking(false)
			print("  [%s sway %.1fs]" % [mode, elapsed])
			for bn in bones:
				print("    %-26s range=%5.2f deg  max_step=%5.2f deg" % [bn, range_deg[bn], mode_max_step[bn]])
				var min_req := 0.1 if (bn == "Tail_02" and mode == "idle") else 0.4
				if range_deg[bn] < min_req:
					push_error("%s.%s barely swayed during %s (%.2f deg)" % [model_key, bn, mode, range_deg[bn]])
					failed = true
				if range_deg[bn] > 35.0:
					push_error("%s.%s over-swayed during %s (%.2f deg)" % [model_key, bn, mode, range_deg[bn]])
					failed = true

	if failed:
		quit(1)
		return
	quit()
