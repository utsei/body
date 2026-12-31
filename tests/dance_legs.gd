extends SceneTree

# Verifies full-body dance footwork, toe/leg/head pose control, and grounded support feet
# across faafaa, shino, and pixiv.

const CHECK_BONES := [
	"Hips", "Spine", "Chest",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes",
	"RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes",
]

func _init() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("RelayClient").queue_free()
	root.add_child(main)
	await process_frame
	await process_frame

	var cc := main.get_node("CharacterController") as CharacterController
	var rig: VRMRig = cc.get_node("VRMRig")
	var motion: MotionService = cc.get_node("MotionService")
	var failed := false

	for model_key in ["faafaa", "shino", "pixiv"]:
		if not cc.switch_model(model_key):
			printerr("FAIL: could not switch to model ", model_key)
			failed = true
			continue
		await process_frame
		await process_frame
		print("=== ", model_key, " ===")

		# 1. Verify LeftToes / RightToes are indexed on the rig
		for toe in ["LeftToes", "RightToes"]:
			if rig.get_bone_idx(toe) < 0:
				printerr("  FAIL: missing toe bone ", toe)
				failed = true

		# 1b. Confirm dance is NOT hardcoded in ProceduralGesture (MCP owns creative choreography)
		if motion._gesture.play("dance"):
			printerr("  FAIL: 'dance' should not be a hardcoded ProceduralGesture preset")
			failed = true
		if not motion._gesture.play("hi"):
			printerr("  FAIL: 'hi' alias for 'wave' should be supported")
			failed = true
		motion.stop_motion()

		# 2. Run MCP-style dance keyframes via CommandRouter and record bone rotation ranges + ground contact + foot lift
		var skel: Skeleton3D = rig.skeleton
		var rest_foot_min_y := minf(
			skel.get_bone_global_rest(rig.get_bone_idx("LeftFoot")).origin.y,
			skel.get_bone_global_rest(rig.get_bone_idx("RightFoot")).origin.y
		)
		var rest_q := {}
		var peak_deg := {}
		for bn in CHECK_BONES:
			var idx := rig.get_bone_idx(bn)
			if idx >= 0:
				rest_q[bn] = skel.get_bone_pose_rotation(idx)
				peak_deg[bn] = 0.0

		var max_asym_deg := 0.0
		var max_foot_lift := 0.0
		var max_foot_sep := 0.0
		var max_ground_err := 0.0
		var elapsed := 0.0
		var router: CommandRouter = cc.get_node("CommandRouter")
		var anim_ev := CommandEvent.new()
		anim_ev.event_type = "animation"
		anim_ev.payload = {
			"name": "mcp_dance",
			"loop": true,
			"plant_feet": true,
			"keyframes": [
				{
					"time": 0.0,
					"position": [0.0, 0.0, 0.0],
					"bones": {
						"Hips": [0, 0, 0],
						"Spine": [0, 0, 0],
						"Chest": [0, 0, 0],
						"LeftUpperLeg": [0, 0, 0],
						"LeftLowerLeg": [0, 0, 0],
						"LeftFoot": [0, 0, 0],
						"LeftToes": [0, 0, 0],
						"RightUpperLeg": [0, 0, 0],
						"RightLowerLeg": [0, 0, 0],
						"RightFoot": [0, 0, 0],
						"RightToes": [0, 0, 0],
					},
				},
				{
					"time": 0.45,
					"position": [0.05, 0.0, 0.0],
					"bones": {
						"Hips": [4, 12, 7],
						"Spine": [3, -8, -5],
						"Chest": [5, -4, -5],
						"LeftUpperLeg": [-38, 8, 12],
						"LeftLowerLeg": [64, 0, 0],
						"LeftFoot": [14, 6, -4],
						"LeftToes": [14, 0, 0],
						"RightUpperLeg": [-12, 8, -4],
						"RightLowerLeg": [22, 0, 0],
						"RightFoot": [-10, 0, -4],
						"RightToes": [-4, 0, 0],
					},
				},
				{
					"time": 0.9,
					"position": [-0.05, 0.0, 0.0],
					"bones": {
						"Hips": [4, -12, -7],
						"Spine": [3, 8, 5],
						"Chest": [5, 4, 5],
						"LeftUpperLeg": [-12, -8, 4],
						"LeftLowerLeg": [22, 0, 0],
						"LeftFoot": [-10, 0, 4],
						"LeftToes": [-4, 0, 0],
						"RightUpperLeg": [-38, -8, -12],
						"RightLowerLeg": [64, 0, 0],
						"RightFoot": [14, -6, 4],
						"RightToes": [14, 0, 0],
					},
				},
				{
					"time": 1.35,
					"position": [0.0, 0.0, 0.0],
					"bones": {
						"Hips": [0, 0, 0],
						"Spine": [0, 0, 0],
						"Chest": [0, 0, 0],
						"LeftUpperLeg": [0, 0, 0],
						"LeftLowerLeg": [0, 0, 0],
						"LeftFoot": [0, 0, 0],
						"LeftToes": [0, 0, 0],
						"RightUpperLeg": [0, 0, 0],
						"RightLowerLeg": [0, 0, 0],
						"RightFoot": [0, 0, 0],
						"RightToes": [0, 0, 0],
					},
				},
			],
		}
		router.dispatch(anim_ev)

		while elapsed < 2.2:
			await process_frame
			var dt := main.get_process_delta_time()
			elapsed += dt
			for bn in rest_q.keys():
				var idx := rig.get_bone_idx(bn)
				var d := rad_to_deg((rest_q[bn] as Quaternion).angle_to(skel.get_bone_pose_rotation(idx)))
				peak_deg[bn] = maxf(peak_deg[bn], d)
			var l_knee := rad_to_deg((rest_q["LeftLowerLeg"] as Quaternion).angle_to(skel.get_bone_pose_rotation(rig.get_bone_idx("LeftLowerLeg"))))
			var r_knee := rad_to_deg((rest_q["RightLowerLeg"] as Quaternion).angle_to(skel.get_bone_pose_rotation(rig.get_bone_idx("RightLowerLeg"))))
			max_asym_deg = maxf(max_asym_deg, absf(l_knee - r_knee))

			var model_xf := rig.model_root.transform
			var l_foot_y := (model_xf * skel.get_bone_global_pose(rig.get_bone_idx("LeftFoot")).origin).y
			var r_foot_y := (model_xf * skel.get_bone_global_pose(rig.get_bone_idx("RightFoot")).origin).y
			max_foot_sep = maxf(max_foot_sep, absf(l_foot_y - r_foot_y))
			var lowest_y := INF
			var highest_foot_y := maxf(l_foot_y, r_foot_y)
			for foot in ["LeftFoot", "RightFoot", "LeftToes", "RightToes"]:
				var idx := rig.get_bone_idx(foot)
				if idx >= 0:
					var y := (model_xf * skel.get_bone_global_pose(idx).origin).y
					lowest_y = minf(lowest_y, y)
			# Grounded lowest contact should stay near rest floor (no deep sinking or floating)
			var rest_low := INF
			for foot in ["LeftFoot", "RightFoot", "LeftToes", "RightToes"]:
				var idx := rig.get_bone_idx(foot)
				if idx >= 0:
					rest_low = minf(rest_low, skel.get_bone_global_rest(idx).origin.y)
			max_ground_err = maxf(max_ground_err, absf(lowest_y - rest_low))
			max_foot_lift = maxf(max_foot_lift, highest_foot_y - rest_foot_min_y)

		print("  [dance 2.2s]")
		for bn in CHECK_BONES:
			if peak_deg.has(bn):
				print("    %-16s peak=%5.2f deg" % [bn, peak_deg[bn]])
		print("    knee_asym=%.2f deg  foot_sep=%.4f m  foot_lift=%.4f m  ground_err=%.4f m" % [max_asym_deg, max_foot_sep, max_foot_lift, max_ground_err])

		for req in ["Hips", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot", "LeftToes", "RightToes"]:
			if float(peak_deg.get(req, 0.0)) < 5.0:
				printerr("  FAIL: ", req, " barely moved during dance (", peak_deg.get(req, 0.0), " deg)")
				failed = true
		if max_asym_deg < 10.0:
			printerr("  FAIL: dance knees stayed symmetric/stiff (asym=", max_asym_deg, " deg)")
			failed = true
		if max_foot_lift < 0.02 or max_foot_sep < 0.04:
			printerr("  FAIL: dance feet did not step/lift alternately (lift=", max_foot_lift, " sep=", max_foot_sep, " m)")
			failed = true
		if max_ground_err > 0.025:
			printerr("  FAIL: supporting foot drifted from floor (err=", max_ground_err, " m)")
			failed = true

		# 3. Verify set_pose controls LeftToes, RightToes, Head, root offset, and plant_feet
		var ev := CommandEvent.new()
		ev.event_type = "pose"
		ev.payload = {
			"bones": {
				"Head": [12, 20, 0],
				"LeftUpperLeg": [-35, 0, 12],
				"LeftLowerLeg": [55, 0, 0],
				"LeftFoot": [20, 0, 0],
				"LeftToes": [-18, 0, 0],
				"RightToes": [15, 0, 0],
			},
			"plant_feet": true,
			"duration": 2.0,
		}
		router.dispatch(ev)
		var pose_t := 0.0
		while pose_t < 0.55:
			await process_frame
			pose_t += main.get_process_delta_time()
		var head_delta := rad_to_deg(rig.get_bone_rest_rotation(rig.head_bone_idx).angle_to(skel.get_bone_pose_rotation(rig.head_bone_idx)))
		var ltoe_delta := rad_to_deg(rig.get_bone_rest_rotation(rig.get_bone_idx("LeftToes")).angle_to(skel.get_bone_pose_rotation(rig.get_bone_idx("LeftToes"))))
		print("  [pose] Head=%.2f deg  LeftToes=%.2f deg  head_override=%s" % [head_delta, ltoe_delta, rig.head_pose_override])
		if head_delta < 12.0 or ltoe_delta < 10.0 or not rig.head_pose_override:
			printerr("  FAIL: set_pose did not apply Head/LeftToes override cleanly")
			failed = true

		motion.stop_motion()
		await process_frame
		if rig.head_pose_override:
			printerr("  FAIL: head_pose_override stayed stuck after stop_motion()")
			failed = true

	if failed:
		quit(1)
		return
	print("PASS: dance legs, toes, grounding, and full-body pose verified on all models")
	quit()
