extends Node3D
class_name CharacterController

@export var relay_client_path: NodePath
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

	_expression_service.setup(_rig)
	_motion_service.setup(_rig, _expression_service)
	_look_at_service.setup(_rig)
	_speech_service.setup(_expression_service)
	if _idle_behavior != null:
		_idle_behavior.setup(_expression_service, _motion_service, _look_at_service)
	_router.setup(_expression_service, _motion_service, _look_at_service, _speech_service)

	if not relay_client_path.is_empty():
		var relay := get_node_or_null(relay_client_path) as RelayClient
		if relay != null:
			relay.command_received.connect(_on_command_received)

func _on_command_received(event_type: String, payload: Dictionary) -> void:
	if _idle_behavior != null:
		_idle_behavior.notify_interaction()
	_router.dispatch(CommandEvent.from_raw(event_type, payload))
