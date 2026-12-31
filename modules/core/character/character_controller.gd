extends Node3D
class_name CharacterController

const MODELS: Dictionary = {
	"pixiv": "res://assets/models/pixiv_vrm1_sample/pixiv_vrm1_sample.vrm",
	"faafaa": "res://assets/models/faafaa-vrm_free/faa-free.vrm",
	"shino": "res://assets/models/Shino-vrm-v2.1/Shino-v2.1.vrm",
}
const DEFAULT_MODEL := "faafaa"
const FALLBACK_MODEL := "pixiv"

@export_enum("pixiv", "faafaa", "shino") var active_model: String = DEFAULT_MODEL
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

var _camera: OrbitCamera
var _relay: RelayClient
var _current_model_key: String = ""

func _ready() -> void:
	_camera = get_node_or_null(camera_path) as OrbitCamera if not camera_path.is_empty() else null
	_relay = get_node_or_null(relay_client_path) as RelayClient if not relay_client_path.is_empty() else null

	_speech_service.speech_started.connect(func(_text: String, _emotion: String) -> void:
		_motion_service.set_speaking(true)
	)
	_speech_service.speech_finished.connect(func() -> void:
		_motion_service.set_speaking(false)
	)
	_speech_service.speech_level_changed.connect(_motion_service.set_speech_level)
	if _relay != null:
		_relay.command_received.connect(_on_command_received)

	if not switch_model(active_model):
		if active_model != FALLBACK_MODEL and switch_model(FALLBACK_MODEL):
			return
		var fallback := get_node_or_null(model_path) as Node3D
		if fallback != null:
			_bind_model(fallback)

func switch_model(model_key: String) -> bool:
	var path: String = str(MODELS.get(model_key, ""))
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
	var keys := MODELS.keys()
	if keys.is_empty():
		return
	var start_idx := keys.find(_current_model_key)
	for offset in range(1, keys.size() + 1):
		var next_key: String = str(keys[(start_idx + offset) % keys.size()])
		if switch_model(next_key):
			return

func _bind_model(model: Node3D) -> void:
	_rig.setup(model)
	if _camera != null:
		_camera.fit_to_rig(_rig)
	_expression_service.setup(_rig)
	_motion_service.setup(_rig, _expression_service)
	_look_at_service.setup(_rig)
	if _idle_behavior != null:
		_idle_behavior.setup(_expression_service, _motion_service, _look_at_service)
	_router.setup(_expression_service, _motion_service, _look_at_service, _speech_service)
	_speech_service.setup(_expression_service, _relay.get_tts_url() if _relay != null else "")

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

func _on_command_received(event_type: String, payload: Dictionary) -> void:
	if _idle_behavior != null:
		_idle_behavior.notify_interaction()
	_router.dispatch(CommandEvent.from_raw(event_type, payload))
