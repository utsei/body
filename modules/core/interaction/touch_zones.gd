extends RefCounted
class_name TouchZones

var _rig: VRMRig
var _height: float = 1.55

func setup(rig: VRMRig) -> void:
	_rig = rig
	_height = _measure_height()

func get_height() -> float:
	return _height

func hit_test(camera: Camera3D, screen_pos: Vector2) -> Dictionary:
	if _rig == null or _rig.skeleton == null or camera == null:
		return {}
	var ray_origin := camera.project_ray_origin(screen_pos)
	var ray_dir := camera.project_ray_normal(screen_pos)
	return hit_test_ray(ray_origin, ray_dir)

func hit_test_ray(ray_origin: Vector3, ray_dir: Vector3) -> Dictionary:
	if _rig == null or _rig.skeleton == null:
		return {}
	var dir := ray_dir.normalized()
	if dir.length_squared() < 0.5:
		return {}

	var best_t := INF
	var best_hit: Dictionary = {}
	for shape in _build_shapes():
		var t := -1.0
		var center: Vector3 = shape["center"]
		if shape["type"] == "sphere":
			t = _intersect_ray_sphere(ray_origin, dir, center, float(shape["radius"]))
		else:
			t = _intersect_ray_capsule(ray_origin, dir, shape["a"], shape["b"], float(shape["radius"]))
		if t >= 0.0 and t < best_t:
			best_t = t
			var hit_point := ray_origin + dir * t
			best_hit = {
				"zone": str(shape["zone"]),
				"side": str(shape.get("side", "center")),
				"point": hit_point,
				"center": center,
				"distance": t,
			}
	return best_hit

func get_zone_world_center(zone_name: String) -> Vector3:
	for shape in _build_shapes():
		if str(shape["zone"]) == zone_name:
			return shape["center"]
	return Vector3.ZERO

func _measure_height() -> float:
	if _rig == null or _rig.skeleton == null:
		return 1.55
	var skel := _rig.skeleton
	var head_idx := _rig.get_bone_idx("Head")
	var foot_idx := _rig.get_bone_idx("LeftFoot")
	if foot_idx < 0:
		foot_idx = _rig.get_bone_idx("RightFoot")
	if head_idx >= 0 and foot_idx >= 0:
		var head_y := skel.get_bone_global_rest(head_idx).origin.y
		var foot_y := skel.get_bone_global_rest(foot_idx).origin.y
		var span := head_y - foot_y
		if span > 0.4:
			return clampf(span * 1.15, 0.85, 2.3)
	return 1.55

func _bone_world_pos(bone_name: String) -> Variant:
	if _rig == null or _rig.skeleton == null:
		return null
	var idx := _rig.get_bone_idx(bone_name)
	if idx < 0:
		idx = _rig.skeleton.find_bone(bone_name)
	if idx < 0:
		return null
	return _rig.skeleton.global_transform * _rig.skeleton.get_bone_global_pose(idx).origin

func _bone_world_axes(bone_name: String) -> Dictionary:
	var skel := _rig.skeleton
	var idx := _rig.get_bone_idx(bone_name)
	if idx < 0:
		idx = skel.find_bone(bone_name)
	var root_basis := skel.global_transform.basis.orthonormalized()
	if idx < 0:
		return {
			"right": root_basis * Vector3(-1.0, 0.0, 0.0),
			"up": root_basis * Vector3(0.0, 1.0, 0.0),
			"forward": root_basis * Vector3(0.0, 0.0, 1.0),
		}
	var rest_basis := skel.get_bone_global_rest(idx).basis.orthonormalized()
	var pose_basis := skel.get_bone_global_pose(idx).basis.orthonormalized()
	var delta_basis := (pose_basis * rest_basis.inverse()).orthonormalized()
	return {
		# VRM character space: +X is character-left, +Y is up, +Z is forward.
		"left": (root_basis * (delta_basis * Vector3(1.0, 0.0, 0.0))).normalized(),
		"up": (root_basis * (delta_basis * Vector3(0.0, 1.0, 0.0))).normalized(),
		"forward": (root_basis * (delta_basis * Vector3(0.0, 0.0, 1.0))).normalized(),
	}

func _build_shapes() -> Array[Dictionary]:
	var shapes: Array[Dictionary] = []
	var h := _height

	var head_pos = _bone_world_pos("Head")
	if head_pos is Vector3:
		var axes := _bone_world_axes("Head")
		var head_left: Vector3 = axes["left"]
		var head_up: Vector3 = axes["up"]
		var head_fwd: Vector3 = axes["forward"]
		var left_eye = _bone_world_pos("LeftEye")
		var right_eye = _bone_world_pos("RightEye")
		var eye_mid: Vector3 = (left_eye + right_eye) * 0.5 if (left_eye is Vector3 and right_eye is Vector3) else head_pos + head_up * (h * 0.048)

		# Cheeks sit slightly below and forward of eye level on either side of the face.
		for side_sign: float in [-1.0, 1.0]:
			var cheek_center: Vector3 = eye_mid - head_up * (h * 0.022) + head_fwd * (h * 0.036) + head_left * (side_sign * h * 0.038)
			shapes.append({
				"zone": "cheek",
				"side": "left" if side_sign > 0.0 else "right",
				"type": "sphere",
				"center": cheek_center,
				"radius": h * 0.036,
			})

		# Crown / hair / top of head for tapping, pat-patting, and petting.
		var crown_center: Vector3 = eye_mid + head_up * (h * 0.056) - head_fwd * (h * 0.010)
		shapes.append({
			"zone": "head",
			"side": "center",
			"type": "sphere",
			"center": crown_center,
			"radius": h * 0.095,
		})

	var hips_pos = _bone_world_pos("Hips")
	var spine_pos = _bone_world_pos("Spine")
	var chest_pos = _bone_world_pos("Chest")
	var upper_chest_pos = _bone_world_pos("UpperChest")
	var neck_pos = _bone_world_pos("Neck")

	if hips_pos is Vector3 and spine_pos is Vector3:
		var torso_axes := _bone_world_axes("Spine")
		var torso_fwd: Vector3 = torso_axes["forward"]
		var belly_low: Vector3 = (hips_pos as Vector3).lerp(spine_pos as Vector3, 0.30) + torso_fwd * (h * 0.016)
		var belly_high: Vector3 = ((spine_pos as Vector3).lerp(chest_pos as Vector3, 0.42) if chest_pos is Vector3 else (spine_pos as Vector3) + (torso_axes["up"] as Vector3) * (h * 0.08)) + torso_fwd * (h * 0.016)
		shapes.append({
			"zone": "belly",
			"side": "center",
			"type": "capsule",
			"a": belly_low,
			"b": belly_high,
			"center": (belly_low + belly_high) * 0.5,
			"radius": h * 0.076,
		})

	if chest_pos is Vector3:
		var chest_axes := _bone_world_axes("Chest")
		var chest_fwd: Vector3 = chest_axes["forward"]
		var chest_low: Vector3 = ((spine_pos as Vector3).lerp(chest_pos as Vector3, 0.72) if spine_pos is Vector3 else (chest_pos as Vector3) - (chest_axes["up"] as Vector3) * (h * 0.03)) + chest_fwd * (h * 0.014)
		var chest_high: Vector3
		if upper_chest_pos is Vector3:
			chest_high = (upper_chest_pos as Vector3) + chest_fwd * (h * 0.012)
		elif neck_pos is Vector3:
			chest_high = (chest_pos as Vector3).lerp(neck_pos as Vector3, 0.55) + chest_fwd * (h * 0.012)
		else:
			chest_high = (chest_pos as Vector3) + (chest_axes["up"] as Vector3) * (h * 0.07) + chest_fwd * (h * 0.012)
		shapes.append({
			"zone": "chest",
			"side": "center",
			"type": "capsule",
			"a": chest_low,
			"b": chest_high,
			"center": (chest_low + chest_high) * 0.5,
			"radius": h * 0.074,
		})

	for prefix: String in ["Left", "Right"]:
		var side_name: String = prefix.to_lower()
		var upper_arm = _bone_world_pos(prefix + "UpperArm")
		var shoulder = _bone_world_pos(prefix + "Shoulder")
		if upper_arm is Vector3:
			var sh_center: Vector3 = (upper_arm as Vector3).lerp(shoulder as Vector3, 0.35) if shoulder is Vector3 else (upper_arm as Vector3)
			shapes.append({
				"zone": "shoulder",
				"side": side_name,
				"type": "sphere",
				"center": sh_center,
				"radius": h * 0.052,
			})

		var lower_arm = _bone_world_pos(prefix + "LowerArm")
		var hand = _bone_world_pos(prefix + "Hand")
		if lower_arm is Vector3 and hand is Vector3:
			var lower_v: Vector3 = lower_arm as Vector3
			var hand_v: Vector3 = hand as Vector3
			var forearm_dir: Vector3 = (hand_v - lower_v).normalized()
			var hand_start: Vector3 = lower_v.lerp(hand_v, 0.45)
			var hand_tip: Vector3 = hand_v + forearm_dir * (h * 0.065)
			shapes.append({
				"zone": "hand",
				"side": side_name,
				"type": "capsule",
				"a": hand_start,
				"b": hand_tip,
				"center": (hand_start + hand_tip) * 0.5,
				"radius": h * 0.046,
			})

	return shapes

static func _intersect_ray_sphere(origin: Vector3, dir: Vector3, center: Vector3, radius: float) -> float:
	var oc := origin - center
	var b := oc.dot(dir)
	var c := oc.dot(oc) - radius * radius
	var disc := b * b - c
	if disc < 0.0:
		return -1.0
	var sqrt_d := sqrt(disc)
	var t0 := -b - sqrt_d
	if t0 >= 0.0:
		return t0
	var t1 := -b + sqrt_d
	if t1 >= 0.0:
		return 0.0
	return -1.0

static func _intersect_ray_capsule(origin: Vector3, dir: Vector3, a: Vector3, b: Vector3, radius: float) -> float:
	var ab := b - a
	var ab_len_sq := ab.length_squared()
	if ab_len_sq < 0.000001:
		return _intersect_ray_sphere(origin, dir, a, radius)

	var best_t := INF
	var ab_len := sqrt(ab_len_sq)
	var ab_dir := ab / ab_len
	var ao := origin - a
	var d_perp := dir - ab_dir * dir.dot(ab_dir)
	var ao_perp := ao - ab_dir * ao.dot(ab_dir)

	var qa := d_perp.dot(d_perp)
	var qb := 2.0 * d_perp.dot(ao_perp)
	var qc := ao_perp.dot(ao_perp) - radius * radius

	if qa > 0.000001:
		var disc := qb * qb - 4.0 * qa * qc
		if disc >= 0.0:
			var sqrt_d := sqrt(disc)
			var t_candidates: Array[float] = [(-qb - sqrt_d) / (2.0 * qa), (-qb + sqrt_d) / (2.0 * qa)]
			for t_cand: float in t_candidates:
				if t_cand >= 0.0:
					var hit: Vector3 = origin + dir * t_cand
					var proj: float = (hit - a).dot(ab_dir)
					if proj >= 0.0 and proj <= ab_len:
						best_t = minf(best_t, t_cand)

	var caps: Array[Vector3] = [a, b]
	for cap: Vector3 in caps:
		var t_cap := _intersect_ray_sphere(origin, dir, cap, radius)
		if t_cap >= 0.0:
			best_t = minf(best_t, t_cap)

	return best_t if is_finite(best_t) else -1.0
