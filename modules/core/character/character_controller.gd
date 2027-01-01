extends Node3D
class_name CharacterController

const Config := preload("res://shared/config.gd")
const MODELS := Config.MODELS

@export_enum("pixiv", "faafaa", "shino") var active_model: String = Config.FALLBACK_MODEL
@export var relay_client_path: NodePath
@export var camera_path: NodePath
@export var model_path: NodePath = NodePath("Model")
@export var drag_smooth_speed: float = 16.0
@export var max_drag_distance: float = 2.5
@export var max_drag_speed: float = 3.5

@onready var _rig: VRMRig = $VRMRig
@onready var _router: CommandRouter = $CommandRouter
@onready var _expression_service: ExpressionService = $ExpressionService
@onready var _motion_service: MotionService = $MotionService
@onready var _look_at_service: LookAtService = $LookAtService
@onready var _speech_service: SpeechService = $SpeechService
@onready var _voice_input_service: VoiceInputService = get_node_or_null("VoiceInputService") as VoiceInputService
@onready var _idle_behavior: IdleBehavior = get_node_or_null("IdleBehavior") as IdleBehavior
@onready var _spring_bone_service: SpringBoneService = get_node_or_null("SpringBoneService") as SpringBoneService
@onready var _interaction_service: InteractionService = get_node_or_null("InteractionService") as InteractionService

var _camera: OrbitCamera
var _relay: RelayClient
var _current_model_key: String = ""
var _target_position: Vector3 = Vector3.ZERO

func _ready() -> void:
	_target_position = position
	_camera = get_node_or_null(camera_path) as OrbitCamera if not camera_path.is_empty() else null
	_relay = get_node_or_null(relay_client_path) as RelayClient if not relay_client_path.is_empty() else null
	if _camera != null:
		_camera.character_drag_requested.connect(_on_character_drag_requested)
		_camera.reset_requested.connect(reset_character_position)

	_speech_service.speech_started.connect(func(_text: String, _emotion: String) -> void:
		_motion_service.set_speaking(true)
	)
	_speech_service.speech_finished.connect(func() -> void:
		_motion_service.set_speaking(false)
	)
	_speech_service.phrase_started.connect(_motion_service.begin_phrase)
	_speech_service.speech_level_changed.connect(_motion_service.set_speech_level)
	if _relay != null:
		_relay.command_received.connect(_on_command_received)

	if not switch_model(Config.startup_model(active_model)):
		if active_model != Config.FALLBACK_MODEL and switch_model(Config.FALLBACK_MODEL):
			return
		var fallback := get_node_or_null(model_path) as Node3D
		if fallback != null:
			_bind_model(fallback)

func _process(delta: float) -> void:
	var dt := clampf(delta, 0.0, 1.0 / 30.0)
	var prev_pos := position
	var offset := _target_position - position
	if offset.length_squared() > 0.0000001:
		var alpha := 1.0 - exp(-dt * drag_smooth_speed)
		var step := offset * alpha
		var max_step := max_drag_speed * dt
		if max_step > 0.0 and step.length() > max_step:
			step = step.normalized() * max_step
		position += step
	if _motion_service != null:
		var world_vel := (position - prev_pos) / dt if dt > 0.0 else Vector3.ZERO
		var local_vel := global_transform.basis.inverse() * world_vel
		_motion_service.set_local_velocity(local_vel)
		if _spring_bone_service != null:
			_spring_bone_service.set_speech_state(_motion_service.is_speaking(), _motion_service.get_speech_level())
	if _spring_bone_service != null:
		_spring_bone_service.update_anchor(dt)

func reset_character_position() -> void:
	_target_position = Vector3.ZERO

func _on_character_drag_requested(world_delta: Vector3) -> void:
	var next_target := _target_position + world_delta
	var horiz := Vector2(next_target.x, next_target.z)
	if horiz.length() > max_drag_distance:
		horiz = horiz.normalized() * max_drag_distance
		next_target.x = horiz.x
		next_target.z = horiz.y
	_target_position = next_target

func switch_model(model_key: String) -> bool:
	var path: String = str(Config.models().get(model_key, ""))
	if path.is_empty():
		push_warning("utsei/body: unknown model key '%s'" % model_key)
		return false

	var existing := get_node_or_null(model_path) as Node3D
	if existing != null and existing.scene_file_path == path:
		_current_model_key = model_key
		_bind_model(existing)
		print("utsei/body: model=%s path=%s" % [model_key, path])
		return true

	if not ResourceLoader.exists(path):
		push_warning("utsei/body: model file not found: %s" % path)
		return false

	var packed := load(path) as PackedScene
	if packed == null:
		push_warning("utsei/body: failed to load model scene: %s" % path)
		return false

	var next_model := packed.instantiate() as Node3D
	if next_model == null:
		push_warning("utsei/body: model root is not Node3D: %s" % path)
		return false

	if existing != null:
		remove_child(existing)
		existing.queue_free()

	next_model.name = "Model"
	add_child(next_model)
	model_path = NodePath("Model")
	_current_model_key = model_key
	active_model = model_key
	_bind_model(next_model)
	print("utsei/body: model=%s path=%s" % [model_key, path])
	return true

func cycle_model() -> void:
	var keys := Config.models().keys()
	if keys.is_empty():
		return
	var start_idx := keys.find(_current_model_key)
	for offset in range(1, keys.size() + 1):
		var next_key: String = str(keys[(start_idx + offset) % keys.size()])
		if switch_model(next_key):
			return

func _bind_model(model: Node3D) -> void:
	_rig.setup(model)
	if _spring_bone_service != null:
		_spring_bone_service.setup(_rig, self)
	if _camera != null:
		_camera.fit_to_rig(_rig)
	_expression_service.setup(_rig)
	_motion_service.setup(_rig, _expression_service)
	_look_at_service.setup(_rig, _camera)
	if _idle_behavior != null:
		_idle_behavior.setup(_expression_service, _motion_service, _look_at_service)
	var active_relay: RelayClient = _relay if is_instance_valid(_relay) else null
	_router.setup(_expression_service, _motion_service, _look_at_service, _speech_service)
	_speech_service.setup(_expression_service, active_relay.get_tts_url() if active_relay != null else "")
	if _voice_input_service != null:
		_voice_input_service.setup(
			_speech_service,
			_idle_behavior,
			active_relay.get_stt_url() if active_relay != null else "",
			active_relay.get_chat_url() if active_relay != null else "",
			Config.voice_enabled(),
			Config.voice_vad_threshold(),
			Config.voice_silence_seconds()
		)
	if _interaction_service != null:
		_interaction_service.setup(
			_rig,
			_camera,
			_expression_service,
			_motion_service,
			_look_at_service,
			_speech_service,
			_idle_behavior,
			_spring_bone_service,
			active_relay,
			Config.interaction_language()
		)

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			switch_model("pixiv")
		KEY_2:
			switch_model("faafaa")
		KEY_3:
			switch_model("shino")
		KEY_M:
			cycle_model()
		KEY_V:
			if _voice_input_service != null:
				_voice_input_service.toggle_enabled()

func _on_command_received(event_type: String, payload: Dictionary) -> void:
	if _idle_behavior != null:
		_idle_behavior.notify_interaction()
	_router.dispatch(CommandEvent.from_raw(event_type, payload))
