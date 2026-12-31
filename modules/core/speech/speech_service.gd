extends Node
class_name SpeechService

signal speech_started(text: String, emotion: String)
signal speech_finished()

var _expression_service: ExpressionService

func setup(expression_service: ExpressionService) -> void:
	_expression_service = expression_service

func speak(text: String, emotion: String = "") -> void:
	print("utsei/body: speak='%s' emotion=%s" % [text, emotion])
	speech_started.emit(text, emotion)
	if not emotion.is_empty() and _expression_service != null:
		_expression_service.set_expression(emotion, 1.0)
	# TTS playback and lip-sync viseme driver attach here when audio pipeline is added.
	speech_finished.emit()
