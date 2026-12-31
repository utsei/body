extends Node
class_name SpeechService

signal speech_started(text: String, emotion: String)
signal speech_finished()

var _expression_service: ExpressionService
var _lip_sync: LipSync

func setup(expression_service: ExpressionService) -> void:
	_expression_service = expression_service
	_lip_sync = get_node_or_null("LipSync") as LipSync
	if _lip_sync != null:
		_lip_sync.setup(_expression_service)
		if not _lip_sync.finished.is_connected(_on_lip_sync_finished):
			_lip_sync.finished.connect(_on_lip_sync_finished)

func speak(text: String, emotion: String = "", intensity: float = 1.0) -> void:
	print("utsei/body: speak='%s' emotion=%s intensity=%.2f" % [text, emotion, intensity])
	speech_started.emit(text, emotion)
	if _expression_service != null:
		if not emotion.is_empty():
			_expression_service.set_expression(emotion, intensity)
		_expression_service.set_hold_locked(_lip_sync != null)
	if _lip_sync != null:
		_lip_sync.speak(text)
	else:
		if _expression_service != null:
			_expression_service.schedule_reset()
		speech_finished.emit()

func stop() -> void:
	if _lip_sync != null:
		_lip_sync.stop()
	if _expression_service != null:
		_expression_service.set_hold_locked(false)
		_expression_service.schedule_reset()

func _on_lip_sync_finished() -> void:
	if _expression_service != null:
		_expression_service.set_hold_locked(false)
		_expression_service.schedule_reset()
	speech_finished.emit()
