extends SceneTree

var failed := false

func _fail(msg: String) -> void:
	push_error("interaction test failed: " + msg)
	failed = true

func _make_click(pos: Vector2, pressed: bool, shift: bool = false) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = pos
	ev.shift_pressed = shift
	return ev

func _make_motion(pos: Vector2, rel: Vector2) -> InputEventMouseMotion:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.relative = rel
	return ev

func _step(service: InteractionService, motion: MotionService, steps: int, dt: float = 1.0 / 60.0) -> void:
	for _i in range(steps):
		service._process(dt)
		motion._process(dt)

func _init() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("RelayClient").queue_free()
	root.add_child(main)
	await process_frame

	var cc := main.get_node("CharacterController") as CharacterController
	var interaction := cc.get_node("InteractionService") as InteractionService
	var motion := cc.get_node("MotionService") as MotionService
	var rig := cc.get_node("VRMRig") as VRMRig
	var camera := main.get_node("Camera3D") as Camera3D

	# 1. Verify hit zones across every installed model.
	for model in CharacterController.MODELS:
		if not ResourceLoader.exists(CharacterController.MODELS[model]):
			continue
		if not cc.switch_model(model):
			_fail("could not switch to model " + model)
			continue
		await process_frame
		var zones := interaction.get_zones()
		for zone_name in ["head", "belly", "chest", "cheek", "hand", "shoulder"]:
			var world_center := zones.get_zone_world_center(zone_name)
			if world_center == Vector3.ZERO:
				_fail("%s missing zone center for %s" % [model, zone_name])
				continue
			var screen_pos := camera.unproject_position(world_center)
			var hit := interaction.hit_test_screen(screen_pos)
			if str(hit.get("zone", "")) != zone_name:
				_fail("%s expected hit '%s' at %s, got '%s'" % [model, zone_name, screen_pos, str(hit.get("zone", ""))])
		var miss := interaction.hit_test_screen(Vector2(4.0, 4.0))
		if not miss.is_empty():
			_fail("%s expected background miss at (4, 4), got %s" % [model, miss])
		print("zones verified for model=", model)

	# 2. Verify dialogue non-repetition (both en & id).
	for lang in ["en", "id"]:
		var dlg := InteractionDialogue.new(lang)
		var seen: Dictionary = {}
		var last_text := ""
		for i in range(6):
			var pick := dlg.pick("head:tap")
			var txt := str(pick.get("text", ""))
			if txt.is_empty():
				_fail("empty dialogue for lang=" + lang)
			if seen.has(txt):
				_fail("duplicate line within first 6 head:tap picks for lang=%s: %s" % [lang, txt])
			if txt == last_text:
				_fail("consecutive repeat for lang=" + lang)
			seen[txt] = true
			last_text = txt
		# Exhaust & reshuffle: verify no immediate consecutive repeat across deck boundary.
		for i in range(12):
			var pick := dlg.pick("belly:warn")
			var txt := str(pick.get("text", ""))
			if i > 0 and txt == last_text:
				_fail("consecutive belly:warn repeat across reshuffle for lang=" + lang)
			last_text = txt
	print("dialogue shuffle-bag verified for en & id")

	# 3. Record emitted interactions via signal (with a valid disconnected RelayClient).
	var offline_relay := RelayClient.new()
	if offline_relay.is_connected_to_relay():
		_fail("expected fresh RelayClient to report disconnected")
	interaction._relay = offline_relay

	var events: Array[Dictionary] = []
	interaction.interaction_triggered.connect(func(zone: String, gesture: String, text: String, emotion: String) -> void:
		events.append({"zone": zone, "gesture": gesture, "text": text, "emotion": emotion})
	)

	var head_screen := camera.unproject_position(interaction.get_zones().get_zone_world_center("head"))
	var belly_screen := camera.unproject_position(interaction.get_zones().get_zone_world_center("belly"))

	# Shift+Left click on character must pass through to OrbitCamera.
	if interaction.handle_input_event(_make_click(head_screen, true, true)):
		_fail("Shift+Left click should not be consumed by InteractionService")

	# 4. Single tap on head.
	if not interaction.handle_input_event(_make_click(head_screen, true)):
		_fail("head press was not handled")
	if not interaction.handle_input_event(_make_click(head_screen, false)):
		_fail("head release was not handled")
	_step(interaction, motion, 6)
	if rig.head_bias.length() < 0.01:
		_fail("head tap did not produce tactile head_bias")
	_step(interaction, motion, 30)
	if events.size() != 1 or events[0]["zone"] != "head" or events[0]["gesture"] != "tap":
		_fail("expected single head:tap event, got %s" % [events])

	# 5. Rapid pat-pat (3 quick clicks on head).
	_step(interaction, motion, 40)
	events.clear()
	for _p in range(3):
		interaction.handle_input_event(_make_click(head_screen, true))
		interaction.handle_input_event(_make_click(head_screen, false))
		_step(interaction, motion, 5)
	_step(interaction, motion, 30)
	if events.is_empty() or events[0]["zone"] != "head" or events[0]["gesture"] != "pat":
		_fail("expected head:pat event from rapid taps, got %s" % [events])

	# 6. Continuous head petting / stroking (elus).
	_step(interaction, motion, 40)
	events.clear()
	interaction.handle_input_event(_make_click(head_screen, true))
	var cursor := head_screen
	for i in range(18):
		var dx := 16.0 if (i % 4) < 2 else -16.0
		var next := cursor + Vector2(dx, 0.0)
		interaction.handle_input_event(_make_motion(next, next - cursor))
		cursor = next
		_step(interaction, motion, 2)
	interaction.handle_input_event(_make_click(cursor, false))
	_step(interaction, motion, 10)
	if events.is_empty() or events[0]["zone"] != "head" or events[0]["gesture"] != "pet":
		_fail("expected head:pet event from stroking, got %s" % [events])

	# 7. Belly pokes escalate to anger, and head petting calms anger with forgiveness.
	_step(interaction, motion, 40)
	events.clear()
	for idx in range(3):
		interaction.handle_input_event(_make_click(belly_screen, true))
		interaction.handle_input_event(_make_click(belly_screen, false))
		_step(interaction, motion, 35)
	if events.size() != 3:
		_fail("expected 3 belly anger events, got %d" % events.size())
	for ev in events:
		if ev["zone"] != "belly" or ev["emotion"] != "angry":
			_fail("expected angry belly reaction, got %s" % [ev])
	if interaction.get_belly_streak() != 3 or interaction.get_anger_level() < 2.0:
		_fail("expected escalated belly_streak=3 and anger>=2.0, got streak=%d anger=%.2f" % [interaction.get_belly_streak(), interaction.get_anger_level()])

	# Forgive via head petting!
	var anger_before := interaction.get_anger_level()
	events.clear()
	_step(interaction, motion, 230) # allow pet speech cooldown to expire
	interaction.handle_input_event(_make_click(head_screen, true))
	cursor = head_screen
	for i in range(16):
		var dx := 16.0 if (i % 4) < 2 else -16.0
		var next := cursor + Vector2(dx, 0.0)
		interaction.handle_input_event(_make_motion(next, next - cursor))
		cursor = next
		_step(interaction, motion, 2)
	interaction.handle_input_event(_make_click(cursor, false))
	if interaction.get_anger_level() >= anger_before:
		_fail("expected head petting to calm anger (before=%.2f after=%.2f)" % [anger_before, interaction.get_anger_level()])

	offline_relay.free()
	print("interaction tests complete, failed=", failed)
	quit(1 if failed else 0)
