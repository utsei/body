extends SceneTree

var failed := false

func _init() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("RelayClient").queue_free()
	root.add_child(main)
	await process_frame
	var cc: CharacterController = main.get_node("CharacterController")
	var motion: MotionService = cc.get_node("MotionService")
	var rig: VRMRig = cc.get_node("VRMRig")
	for model in CharacterController.MODELS:
		if not ResourceLoader.exists(CharacterController.MODELS[model]):
			continue
		if not cc.switch_model(model):
			quit(1)
			return
		for fps in [30, 60, 120]:
			run_dialogue(motion, rig, fps)
	quit(1 if failed else 0)

func run_dialogue(motion: MotionService, rig: VRMRig, fps: int) -> void:
	var dt := 1.0 / fps
	motion._speech_motion._rng.seed = 118
	var last := {}
	var peak := 0.0
	var wrist_angle := 0.0
	var lift := 0.0
	var asymmetry := 0.0
	var variation := 0.0
	var first := Vector3.ZERO
	var joint := ""
	var skel := rig.skeleton
	motion.set_speaking(true)
	for frame in range(4 * fps):
		if frame % (fps * 2) == 0:
			motion.begin_phrase("Really?", "happy", 0.85)
		var phase := float(frame % (fps * 2)) / fps
		motion.set_speech_level(0.82 if phase < 0.23 or (phase > 0.42 and phase < 0.7) else 0.0)
		motion._process(dt)
		var l := skel.get_bone_global_pose(rig.get_bone_idx("LeftHand")).origin
		var r := skel.get_bone_global_pose(rig.get_bone_idx("RightHand")).origin
		if frame == 0:
			first = l
		lift = maxf(lift, maxf(l.y, r.y) - first.y)
		asymmetry = maxf(asymmetry, absf(l.y-r.y))
		if frame == int(fps * 0.5):
			variation = l.y
		if frame == int(fps * 2.5):
			variation = absf(variation-l.y)
		if phase > 1.92 and rig.head_bias.length() > 0.01:
			push_error("Speech did not settle during the pause")
			failed = true
		for bone in ["LeftHand", "RightHand", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm"]:
			var q := skel.get_bone_pose_rotation(rig.get_bone_idx(bone))
			if bone.ends_with("Hand"):
				wrist_angle = maxf(wrist_angle, rad_to_deg(Quaternion.from_euler(motion._current_offsets[bone]).get_angle()))
			if last.has(bone):
				var speed := rad_to_deg(q.angle_to(last[bone])) * fps
				if speed > peak:
					peak = speed
					joint = bone
			last[bone] = q
	print(fps, " fps lift ",lift," asymmetry ",asymmetry," variation ",variation," peak ",peak," ",joint," wrist ",wrist_angle)
	if peak > 400.0 or wrist_angle > 49.0:
		push_error("Speech exceeded the arm speed or wrist angle limit")
		failed = true
	if lift < 0.1 or asymmetry < 0.05 or variation < 0.02:
		push_error("Repeated phrases should produce distinct, asymmetric reaches")
		failed = true
	motion.set_speaking(false)
	for i in fps:
		motion._process(dt)
