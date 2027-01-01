extends Node
class_name InteractionService

signal interaction_triggered(zone: String, gesture: String, text: String, emotion: String)

@export var enabled: bool = true
@export var drag_threshold_px: float = 12.0
@export var pat_combo_window: float = 0.34
@export var pet_trigger_distance_px: float = 135.0
@export var pet_min_release_px: float = 55.0
@export var speech_cooldown_sec: float = 0.45
@export var pet_speech_cooldown_sec: float = 3.6
@export var anger_decay_delay_sec: float = 18.0

var _rig: VRMRig
var _camera: Camera3D
var _expression_service: ExpressionService
var _motion_service: MotionService
var _look_at_service: LookAtService
var _speech_service: SpeechService
var _idle_behavior: IdleBehavior
var _spring_bone_service: SpringBoneService
var _relay: RelayClient

var _zones := TouchZones.new()
var _dialogue := InteractionDialogue.new()
var _rng := RandomNumberGenerator.new()

# Active pointer gesture tracking
var _pointer_active: bool = false
var _active_zone: String = ""
var _active_side: String = "center"
var _press_pos: Vector2 = Vector2.ZERO
var _last_pos: Vector2 = Vector2.ZERO
var _drag_distance: float = 0.0
var _stroke_travel: float = 0.0
var _stroke_spoken_this_drag: bool = false
var _is_petting: bool = false
var _hover_zone: String = ""
var _cursor_shape: int = DisplayServer.CURSOR_ARROW

# Head pat-pat combo tracking
var _pat_count: int = 0
var _pat_commit_timer: float = -1.0
var _pat_already_spoke: bool = false

# Mood & escalation memory
var _anger_level: float = 0.0
var _anger_decay_delay: float = 0.0
var _belly_streak: int = 0
var _chest_streak: int = 0
var _pet_depth: int = 0
var _pet_depth_decay: float = 0.0
var _speech_cooldown: float = 0.0
var _pet_speech_cooldown: float = 0.0
var _sensitive_stroke_cooldown: float = 0.0

# Tactile physical spring state (head bob/lean + torso flinch)
var _head_pos: Vector3 = Vector3.ZERO
var _head_vel: Vector3 = Vector3.ZERO
var _head_target: Vector3 = Vector3.ZERO
var _torso_pos: Vector3 = Vector3.ZERO
var _torso_vel: Vector3 = Vector3.ZERO
var _torso_target: Vector3 = Vector3.ZERO

func _ready() -> void:
	_rng.randomize()

func setup(
	rig: VRMRig,
	camera: Camera3D,
	expression_service: ExpressionService,
	motion_service: MotionService,
	look_at_service: LookAtService,
	speech_service: SpeechService,
	idle_behavior: IdleBehavior,
	spring_bone_service: SpringBoneService,
	relay: RelayClient = null,
	language: String = "en"
) -> void:
	_rig = rig
	_camera = camera
	_expression_service = expression_service
	_motion_service = motion_service
	_look_at_service = look_at_service
	_speech_service = speech_service
	_idle_behavior = idle_behavior
	_spring_bone_service = spring_bone_service
	_relay = relay
	_zones.setup(rig)
	_dialogue.set_language(language)
	_reset_pointer_state()

func set_language(language: String) -> void:
	_dialogue.set_language(language)

func get_language() -> String:
	return _dialogue.get_language()

func get_zones() -> TouchZones:
	return _zones

func get_anger_level() -> float:
	return _anger_level

func get_belly_streak() -> int:
	return _belly_streak

func hit_test_screen(screen_pos: Vector2) -> Dictionary:
	return _zones.hit_test(_camera, screen_pos)

func _unhandled_input(event: InputEvent) -> void:
	if handle_input_event(event):
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()

func handle_input_event(event: InputEvent) -> bool:
	if not enabled or _rig == null or _camera == null:
		return false

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return false
		if mb.pressed:
			# Keep Shift/Ctrl/Alt + Left-Drag reserved for camera pan/orbit/drag.
			if mb.shift_pressed or mb.ctrl_pressed or mb.alt_pressed:
				return false
			var hit := _zones.hit_test(_camera, mb.position)
			if hit.is_empty():
				return false
			_pointer_active = true
			_active_zone = str(hit["zone"])
			_active_side = str(hit.get("side", "center"))
			_press_pos = mb.position
			_last_pos = mb.position
			_drag_distance = 0.0
			_stroke_travel = 0.0
			_stroke_spoken_this_drag = false
			_is_petting = false
			_set_cursor(DisplayServer.CURSOR_POINTING_HAND)
			return true
		elif _pointer_active:
			var zone := _active_zone
			var side := _active_side
			var was_petting := _is_petting
			var drag_dist := _drag_distance
			var stroke_travel := _stroke_travel
			var spoke_during_drag := _stroke_spoken_this_drag
			_reset_pointer_state()
			_update_hover_cursor(mb.position)

			if not was_petting and drag_dist < drag_threshold_px:
				_handle_tap(zone, side)
			elif was_petting and not spoke_during_drag and stroke_travel >= pet_min_release_px:
				_trigger_pet_reaction(zone)
			return true

	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _pointer_active:
			var delta_px := mm.position - _last_pos
			_last_pos = mm.position
			var step := delta_px.length()
			_drag_distance += step

			if _drag_distance >= drag_threshold_px:
				if not _is_petting:
					_is_petting = true
					_set_cursor(DisplayServer.CURSOR_DRAG)
				# Refresh zone if the user glides smoothly between head and cheek.
				var live_hit := _zones.hit_test(_camera, mm.position)
				if not live_hit.is_empty():
					var live_zone := str(live_hit["zone"])
					if live_zone == "head" or live_zone == "cheek" or live_zone == _active_zone:
						_active_zone = live_zone
						_active_side = str(live_hit.get("side", "center"))
				_handle_stroke(_active_zone, delta_px, step)
			return true
		else:
			_update_hover_cursor(mm.position)

	return false

func _process(delta: float) -> void:
	var dt := clampf(delta, 0.0, 0.05)
	if dt <= 0.0:
		return

	if _speech_cooldown > 0.0:
		_speech_cooldown = maxf(0.0, _speech_cooldown - dt)
	if _pet_speech_cooldown > 0.0:
		_pet_speech_cooldown = maxf(0.0, _pet_speech_cooldown - dt)
	if _sensitive_stroke_cooldown > 0.0:
		_sensitive_stroke_cooldown = maxf(0.0, _sensitive_stroke_cooldown - dt)

	# Commit pending head tap vs pat-pat combo once the rapid-tap window finishes.
	if _pat_commit_timer > 0.0:
		_pat_commit_timer -= dt
		if _pat_commit_timer <= 0.0:
			_pat_commit_timer = -1.0
			var count := _pat_count
			var already_spoke := _pat_already_spoke
			_pat_count = 0
			_pat_already_spoke = false
			if not already_spoke and count > 0:
				if count >= 2:
					_trigger_head_pat_reaction()
				else:
					_trigger_head_tap_reaction()

	# Mood decay over calm time.
	if _anger_decay_delay > 0.0:
		_anger_decay_delay = maxf(0.0, _anger_decay_delay - dt)
	elif _anger_level > 0.0:
		_anger_level = maxf(0.0, _anger_level - dt * 0.08)
		if _anger_level <= 0.15:
			_belly_streak = 0
			_chest_streak = 0

	if _pet_depth_decay > 0.0:
		_pet_depth_decay = maxf(0.0, _pet_depth_decay - dt)
	elif _pet_depth > 0 and not _is_petting:
		_pet_depth = 0

	# Ease petting targets back toward zero when not actively stroking.
	if not _is_petting:
		var relax_alpha := 1.0 - exp(-dt * 8.0)
		_head_target = _head_target.lerp(Vector3.ZERO, relax_alpha)
		_torso_target = _torso_target.lerp(Vector3.ZERO, relax_alpha)

	# Step tactile springs (critically-ish damped for lively physical bounce without jitter).
	var head_acc := (_head_target - _head_pos) * 85.0 - _head_vel * 14.5
	_head_vel += head_acc * dt
	_head_pos += _head_vel * dt
	_head_pos = Vector3(
		clampf(_head_pos.x, -0.32, 0.36),
		clampf(_head_pos.y, -0.28, 0.28),
		clampf(_head_pos.z, -0.28, 0.28)
	)

	var torso_acc := (_torso_target - _torso_pos) * 70.0 - _torso_vel * 13.5
	_torso_vel += torso_acc * dt
	_torso_pos += _torso_vel * dt
	_torso_pos = Vector3(
		clampf(_torso_pos.x, -0.24, 0.22),
		clampf(_torso_pos.y, -0.22, 0.22),
		clampf(_torso_pos.z, -0.18, 0.18)
	)

	if _motion_service != null:
		var active_head := _head_pos.length_squared() > 0.000004
		var active_torso := _torso_pos.length_squared() > 0.000004
		if active_head or active_torso:
			var bones := {}
			if active_head:
				bones["Neck"] = Vector3(_head_pos.x * 0.35, _head_pos.y * 0.25, _head_pos.z * 0.40)
			if active_torso:
				bones["Spine"] = Vector3(_torso_pos.x * 0.55, _torso_pos.y * 0.45, _torso_pos.z * 0.50)
				bones["Chest"] = Vector3(_torso_pos.x * 0.65, _torso_pos.y * 0.55, _torso_pos.z * 0.55)
			_motion_service.set_interaction_offsets(bones, _head_pos)
		else:
			_motion_service.clear_interaction_offsets()

func _handle_tap(zone: String, side: String) -> void:
	_notify_idle()
	match zone:
		"head":
			_apply_head_pat_impulse()
			_pat_count += 1
			_pat_commit_timer = pat_combo_window
			if _pat_count >= 3 and not _pat_already_spoke:
				_pat_already_spoke = true
				_trigger_head_pat_reaction()
		"belly":
			_apply_flinch_impulse(side, 1.0)
			_trigger_belly_reaction("tap")
		"chest":
			_apply_flinch_impulse(side, 1.1)
			_trigger_chest_reaction("tap")
		"cheek":
			_apply_cheek_impulse(side)
			_perform_bucket("cheek", "tap", "cheek:tap")
		"hand":
			_apply_gentle_impulse(side)
			_perform_bucket("hand", "tap", "hand:tap")
		"shoulder":
			_apply_gentle_impulse(side)
			_perform_bucket("shoulder", "tap", "shoulder:tap")
		_:
			_apply_head_pat_impulse()
			_trigger_head_tap_reaction()

func _handle_stroke(zone: String, delta_px: Vector2, step: float) -> void:
	_notify_idle()
	if zone == "belly":
		_apply_flinch_impulse("center", 1.15)
		if _sensitive_stroke_cooldown <= 0.0:
			_sensitive_stroke_cooldown = 1.6
			_stroke_spoken_this_drag = true
			_trigger_belly_reaction("pet")
		return
	if zone == "chest":
		_apply_flinch_impulse("center", 1.2)
		if _sensitive_stroke_cooldown <= 0.0:
			_sensitive_stroke_cooldown = 1.6
			_stroke_spoken_this_drag = true
			_trigger_chest_reaction("pet")
		return

	# Gentle stroking on head, cheek, or hand.
	_stroke_travel += step
	var norm_x := clampf(delta_px.x / 22.0, -1.0, 1.0)
	var norm_y := clampf(delta_px.y / 22.0, -1.0, 1.0)

	if zone == "head":
		# Lean head gently down/into the petting hand and roll smoothly with horizontal rubs.
		_head_target = Vector3(
			clampf(0.11 + norm_y * 0.06, 0.04, 0.22),
			clampf(_head_target.y * 0.85 - norm_x * 0.08, -0.14, 0.14),
			clampf(_head_target.z * 0.82 + norm_x * 0.14, -0.18, 0.18)
		)
		_torso_target = Vector3(0.03, 0.0, _head_target.z * 0.35)
		_push_spring_impulse(Vector3(norm_x * 0.18, -0.10, 0.04))
		if _expression_service != null and not _is_speaking():
			if _anger_level >= 1.2:
				_expression_service.set_expression("relaxed", 0.55)
			else:
				_expression_service.set_expression("relaxed" if _pet_depth >= 1 else "happy", 0.72)
	elif zone == "cheek":
		var side_sign := 1.0 if _active_side == "left" else -1.0
		_head_target = Vector3(0.04, side_sign * 0.12, side_sign * 0.14 + norm_x * 0.06)
		_push_spring_impulse(Vector3(norm_x * 0.14, -0.04, 0.04))
		if _expression_service != null and not _is_speaking():
			_expression_service.set_expression("relaxed", 0.70)
	elif zone == "hand":
		_head_target = Vector3(0.03, 0.0, 0.06)
		_push_spring_impulse(Vector3(norm_x * 0.08, 0.0, 0.03))

	var trigger_dist := pet_trigger_distance_px if zone != "hand" else 110.0
	if _stroke_travel >= trigger_dist and _pet_speech_cooldown <= 0.0:
		_stroke_travel = 0.0
		_stroke_spoken_this_drag = true
		_trigger_pet_reaction(zone)

func _trigger_head_tap_reaction() -> void:
	if _anger_level >= 1.3:
		_calm_anger(0.75)
		_perform_bucket("head", "tap", "head:forgive")
		return
	_perform_bucket("head", "tap", "head:tap")

func _trigger_head_pat_reaction() -> void:
	if _anger_level >= 1.1:
		_calm_anger(1.4)
		_perform_bucket("head", "pat", "head:forgive")
		return
	_pet_depth_decay = 16.0
	_perform_bucket("head", "pat", "head:pat")

func _trigger_pet_reaction(zone: String) -> void:
	_pet_speech_cooldown = pet_speech_cooldown_sec
	if zone == "head":
		if _anger_level >= 1.0:
			_calm_anger(1.8)
			_perform_bucket("head", "pet", "head:forgive")
			return
		var bucket := "head:pet_deep" if _pet_depth >= 1 else "head:pet_start"
		_pet_depth += 1
		_pet_depth_decay = 20.0
		_perform_bucket("head", "pet", bucket)
	elif zone == "cheek":
		_calm_anger(0.8)
		_perform_bucket("cheek", "pet", "cheek:pet")
	elif zone == "hand":
		_calm_anger(0.6)
		_perform_bucket("hand", "pet", "hand:pet")
	else:
		_perform_bucket("shoulder", "tap", "shoulder:tap")

func _trigger_belly_reaction(gesture: String) -> void:
	_belly_streak += 1
	_anger_level = minf(_anger_level + 1.15, 3.5)
	_anger_decay_delay = anger_decay_delay_sec
	_pet_depth = 0
	var bucket := "belly:warn"
	if _belly_streak == 2:
		bucket = "belly:angry"
	elif _belly_streak >= 3:
		bucket = "belly:furious"
	_perform_bucket("belly", gesture, bucket, true)

func _trigger_chest_reaction(gesture: String) -> void:
	_chest_streak += 1
	_anger_level = minf(_anger_level + 1.25, 3.5)
	_anger_decay_delay = anger_decay_delay_sec
	_pet_depth = 0
	var bucket := "chest:warn" if _chest_streak <= 1 else "chest:angry"
	_perform_bucket("chest", gesture, bucket, true)

func _calm_anger(amount: float) -> void:
	_anger_level = maxf(0.0, _anger_level - amount)
	if _anger_level <= 0.4:
		_belly_streak = 0
		_chest_streak = 0

func _perform_bucket(zone: String, gesture: String, bucket: String, force_interrupt: bool = false) -> void:
	if not force_interrupt and _speech_cooldown > 0.0:
		return
	_speech_cooldown = speech_cooldown_sec

	var entry := _dialogue.pick(bucket)
	var text := str(entry.get("text", ""))
	var emotion := str(entry.get("emotion", "happy"))
	var intensity := float(entry.get("intensity", 0.85))
	var motion_name := str(entry.get("motion", ""))
	var duration := float(entry.get("duration", 0.0))

	if _expression_service != null:
		_expression_service.set_expression(emotion, intensity)

	var actions: Dictionary = {}
	if not motion_name.is_empty():
		actions["motion"] = motion_name
		if duration > 0.0:
			actions["duration"] = duration

	if _speech_service != null and not text.is_empty():
		_speech_service.speak(text, emotion, intensity, actions)
	elif _motion_service != null and not motion_name.is_empty():
		_motion_service.play_motion(motion_name, duration)

	if is_instance_valid(_relay) and _relay.is_connected_to_relay():
		_relay.send_state({
			"interaction": {
				"zone": zone,
				"gesture": gesture,
				"bucket": bucket,
				"emotion": emotion,
				"anger": snappedf(_anger_level, 0.01),
			}
		})

	interaction_triggered.emit(zone, gesture, text, emotion)
	print("utsei/body: interaction zone=%s gesture=%s bucket=%s emotion=%s" % [zone, gesture, bucket, emotion])

func _apply_head_pat_impulse() -> void:
	# Quick cute downward head dip + soft roll rebound + hair/ear bounce.
	var roll_kick := _rng.randf_range(-0.9, 0.9)
	_head_vel += Vector3(2.3, _rng.randf_range(-0.4, 0.4), roll_kick)
	_torso_vel += Vector3(0.45, 0.0, roll_kick * 0.25)
	_push_spring_impulse(Vector3(roll_kick * 0.22, -0.45, 0.14))
	if _expression_service != null and not _is_speaking():
		_expression_service.set_expression("happy", 0.72)

func _apply_flinch_impulse(side: String, strength: float) -> void:
	var twist := 0.0
	if side == "left":
		twist = -1.2
	elif side == "right":
		twist = 1.2
	else:
		twist = _rng.randf_range(-0.9, 0.9)
	_torso_vel += Vector3(-2.1 * strength, twist * strength, _rng.randf_range(-0.6, 0.6))
	_head_vel += Vector3(-1.3 * strength, -twist * 0.5, _rng.randf_range(-0.7, 0.7))
	_push_spring_impulse(Vector3(twist * 0.28, 0.35 * strength, -0.42 * strength))

func _apply_cheek_impulse(side: String) -> void:
	var sign_dir := -1.0 if side == "left" else 1.0
	_head_vel += Vector3(0.4, sign_dir * 1.6, sign_dir * 1.3)
	_push_spring_impulse(Vector3(sign_dir * 0.25, -0.1, 0.12))

func _apply_gentle_impulse(side: String) -> void:
	var sign_dir := 1.0 if side == "left" else -1.0
	_head_vel += Vector3(0.35, sign_dir * 0.9, sign_dir * 0.6)
	_push_spring_impulse(Vector3(sign_dir * 0.16, -0.08, 0.08))

func _push_spring_impulse(force: Vector3) -> void:
	if _spring_bone_service != null:
		_spring_bone_service.add_impulse(force)

func _notify_idle() -> void:
	if _idle_behavior != null:
		_idle_behavior.notify_interaction()

func _is_speaking() -> bool:
	return _speech_service != null and _speech_service.is_speaking()

func _reset_pointer_state() -> void:
	_pointer_active = false
	_active_zone = ""
	_active_side = "center"
	_drag_distance = 0.0
	_stroke_travel = 0.0
	_stroke_spoken_this_drag = false
	_is_petting = false

func _update_hover_cursor(screen_pos: Vector2) -> void:
	var hit := _zones.hit_test(_camera, screen_pos)
	_hover_zone = str(hit.get("zone", ""))
	if _hover_zone.is_empty():
		_set_cursor(DisplayServer.CURSOR_ARROW)
	else:
		_set_cursor(DisplayServer.CURSOR_POINTING_HAND)

func _set_cursor(shape: int) -> void:
	if shape == _cursor_shape:
		return
	_cursor_shape = shape
	if DisplayServer.get_name() != "headless":
		DisplayServer.cursor_set_shape(shape)
