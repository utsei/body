extends RefCounted

# Coordinates are relative to the shoulder midpoint, mirrored by solve_arm.
# A hand keeps its velocity when a new stress interrupts its previous reach.
class Hand:
	const REST := Vector3(0.204, -0.385, 0.106)
	var wrist := REST
	var velocity := Vector3.ZERO
	var target := REST
	var hold := 0.0
	var openness := 0.0
	var roll := 0.0
	var palm_target := 0.0

	func advance(dt: float, speaking: bool) -> void:
		hold -= dt
		if hold <= 0.0 or not speaking:
			target = REST
			palm_target = 0.0
		var omega := 15.0 if target != REST else 7.5
		# Exact critically damped spring for a stationary target over dt.
		var offset := wrist - target
		var impulse := velocity + omega * offset
		var decay := exp(-omega * dt)
		wrist = target + (offset + impulse * dt) * decay
		velocity = (velocity - omega * impulse * dt) * decay
		roll = lerpf(roll, palm_target, 1.0 - exp(-dt * 8.0))
		openness = lerpf(openness, smoothstep(-0.37, -0.09, wrist.y), 1.0 - exp(-dt * 10.0))

var _rng := RandomNumberGenerator.new()
var _hands: Array[Hand] = [Hand.new(), Hand.new()]
var _lead := 0
var _cooldown := 0.0
var _quiet := 1.0
var _energy := 0.0
var _baseline := 0.0
var _effort := 0.0
var _accent := 0.0
var _weight := 0.0
var _turn := 0.0
var _tilt := 0.0
var _stance := 0.0
var _mood := Vector3.ZERO
var _mood_target := Vector3.ZERO
var _question := false
var _emphasis := false

func begin_phrase(text: String, emotion: String, intensity: float) -> void:
	var phrase := text.strip_edges()
	_question = phrase.ends_with("?")
	_emphasis = phrase.ends_with("!")
	# Affect biases expansion, posture and tension. It never selects a pose.
	_mood_target = Vector3.ZERO
	match emotion:
		"happy": _mood_target = Vector3(0.85, -0.35, 0.1)
		"surprised": _mood_target = Vector3(1.0, -0.6, 0.6)
		"scared", "fear", "afraid": _mood_target = Vector3(-0.8, -0.55, 1.0)
		"sad": _mood_target = Vector3(-0.65, 1.0, -0.4)
		"angry": _mood_target = Vector3(0.3, 0.55, 0.85)
		"relaxed": _mood_target = Vector3(-0.2, 0.2, -0.65)
	_mood_target *= clampf(intensity, 0.0, 1.0)
	_cooldown = 0.0
	_quiet = 1.0

func _stress(strength: float) -> void:
	_cooldown = _rng.randf_range(0.31, 0.61)
	if _rng.randf() < 0.46:
		_lead = 1 - _lead
	var direction := 1.0 if _lead == 0 else -1.0
	_turn = direction * _rng.randf_range(0.35, 1.0)
	_tilt = _rng.randf_range(-1.0, 1.0)
	_effort = 0.0
	_accent = strength
	for i in 2:
		var hand: Hand = _hands[i]
		var reach := strength
		if i != _lead:
			if _rng.randf() > 0.22 + 0.45 * strength:
				continue
			reach *= _rng.randf_range(0.26, 0.78)
		var spread := _rng.randf_range(-0.07, 0.105) + _mood_target.x * 0.065
		var lift := _rng.randf_range(0.19, 0.34) + _mood_target.z * 0.055
		var depth := _rng.randf_range(0.12, 0.23) + _mood_target.x * 0.05
		hand.target = Hand.REST + Vector3(spread, lift, depth) * reach
		hand.hold = _rng.randf_range(0.26, 0.57)
		hand.palm_target = _rng.randf_range(0.15, 1.05) + (0.35 if _question else 0.0)

func sample(arms: ProceduralGesture, dt: float, speaking: bool, level: float) -> Dictionary:
	_energy = lerpf(_energy, level, 1.0 - exp(-dt * (32.0 if level > _energy else 9.0)))
	_baseline = lerpf(_baseline, _energy, 1.0 - exp(-dt * 3.6))
	_mood = _mood.lerp(_mood_target, 1.0 - exp(-dt * 6.0))
	_cooldown -= dt
	_accent *= exp(-dt * 4.8)
	if speaking and _energy > 0.085:
		# A sustained phrase can build emphasis even without sharp onsets.
		_effort += dt * _energy
		if _cooldown <= 0 and (_quiet > 0.14 or _energy - _baseline > 0.065 or _effort > 0.72):
			var emphasis := 0.12 if _emphasis else 0.0
			_stress(clampf(0.4 + sqrt(_energy) * 0.58 + emphasis, 0.0, 1.0))
		_quiet = 0.0
	else:
		_quiet += dt
	var engaged := speaking and _quiet < 0.4
	_weight = move_toward(_weight, 1.0 if engaged else 0.0, dt * (3.25 if engaged else 1.85))
	for hand in _hands:
		hand.advance(dt, engaged)
	if _weight <= 0.0:
		return {}

	var w := smoothstep(0.0, 1.0, _weight)
	_stance = lerpf(_stance, _turn, 1.0 - exp(-dt * 2.7))
	var shift := _stance * 0.048
	var yaw := _stance * 0.064
	var lean := _mood.y * 0.095 + _accent * 0.072
	var tilt := _tilt * (0.13 if _question else 0.065)
	var hips := Vector3(0, yaw, -shift * 0.5)
	var bones := {"Hips": hips}
	var detail := {
		"Spine": Vector3(lean * 0.45, -yaw * 0.8, shift * 0.7) * w,
		"Chest": Vector3(lean, -yaw - _turn * _accent * 0.075, tilt * 0.45) * w,
		"UpperChest": Vector3(_energy * 0.04, -yaw * 0.35, 0) * w,
		"Neck": Vector3(lean * 0.45, yaw * 0.4, tilt * 0.55) * w,
	}
	for i in 2:
		var hand: Hand = _hands[i]
		var side := 1 if i == 0 else -1
		var prefix := "Left" if i == 0 else "Right"
		var open := hand.openness
		var fingers := Vector3(-side * (0.1 + 0.27 * open), -0.75 + 1.15 * open + _accent * 0.23, 0.86)
		var palm := Vector3(-side, hand.roll, -0.16)
		arms.solve_arm(bones, side, hand.wrist, fingers, palm, 0.18 + 0.24 * open)
		var joint := prefix + "Hand"
		if bones.has(joint):
			var wrist := Quaternion.from_euler(bones[joint])
			var angle := Quaternion.IDENTITY.angle_to(wrist)
			if angle > deg_to_rad(48.0):
				bones[joint] = Quaternion.IDENTITY.slerp(wrist, deg_to_rad(48.0) / angle).get_euler()
		detail[prefix + "Shoulder"] = Vector3(0, -side * open * 0.08, side * (0.115 * open + 0.07 * _mood.z)) * w
		for j in HandPose.FINGERS.size():
			var curl := open * (0.14 + 0.033 * j) - _mood.z * 0.09
			for segment in HandPose.SEGMENTS:
				detail[prefix + HandPose.FINGERS[j] + segment] = Vector3(0, 0, side * curl * w)
		detail[prefix + "ThumbProximal"] = Vector3(0, side * open * w * 0.14, 0)
		# Bend the unloaded knee and compensate for pelvis rotation at the ankle.
		var knee := 0.095 + maxf(0, -side * _stance) * 0.15 + _accent * 0.045
		var thigh := Vector3(-0.51 * knee - side * yaw * 0.11, 0, -shift)
		bones[prefix + "UpperLeg"] = (Basis.from_euler(hips).inverse() * Basis.from_euler(thigh)).get_euler()
		bones[prefix + "LowerLeg"] = Vector3(knee, 0, 0)
		bones[prefix + "Foot"] = Vector3(-knee - thigh.x, 0, shift)
	var nod := 0.115 * _energy + 0.15 * _accent + 0.13 * _mood.y
	if _question:
		nod -= 0.065
	return {
		"weight": w, "overrides": bones, "additive": detail,
		"head_bias": Vector3(nod, yaw, tilt) * w,
		"plant_feet": true, "anchor_feet": true,
	}
