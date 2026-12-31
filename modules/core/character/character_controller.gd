extends Node3D
class_name CharacterController

@export var relay_client_path: NodePath
@export var camera_path: NodePath
@export var model_path: NodePath = NodePath("Model")

@onready var _rig: VRMRig = $VRMRig
@onready var _router: CommandRouter = $CommandRouter
@onready var _expression_service: ExpressionService = $ExpressionService
@onready var _motion_service: MotionService = $MotionService
@onready var _look_at_service: LookAtService = $LookAtService
@onready var _speech_service: SpeechService = $SpeechService
@onready var _idle_behavior: IdleBehavior = get_node_or_null("IdleBehavior") as IdleBehavior

func _ready() -> void:
	var model := get_node_or_null(model_path) as Node3D
	_rig.setup(model)

	var camera := get_node_or_null(camera_path) as OrbitCamera if not camera_path.is_empty() else null
	if camera != null:
		camera.fit_to_rig(_rig)

	_expression_service.setup(_rig)
	_motion_service.setup(_rig, _expression_service)
	_look_at_service.setup(_rig)
	if _idle_behavior != null:
		_idle_behavior.setup(_expression_service, _motion_service, _look_at_service)
	_router.setup(_expression_service, _motion_service, _look_at_service, _speech_service)

	var relay := get_node_or_null(relay_client_path) as RelayClient if not relay_client_path.is_empty() else null
	_speech_service.setup(_expression_service, relay.get_tts_url() if relay != null else "")
	_speech_service.speech_started.connect(func(_text: String, _emotion: String) -> void:
		_motion_service.set_speaking(true)
	)
	_speech_service.speech_finished.connect(func() -> void:
		_motion_service.set_speaking(false)
	)
	_speech_service.speech_level_changed.connect(_motion_service.set_speech_level)
	if relay != null:
		relay.command_received.connect(_on_command_received)

func _on_command_received(event_type: String, payload: Dictionary) -> void:
	if _idle_behavior != null:
		_idle_behavior.notify_interaction()
	_router.dispatch(CommandEvent.from_raw(event_type, payload))
