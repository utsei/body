extends Node3D
class_name CharacterController

@export var relay_client_path: NodePath
@export var animation_player_path: NodePath

var _animation_player: AnimationPlayer

func _ready() -> void:
	if not animation_player_path.is_empty():
		_animation_player = get_node_or_null(animation_player_path) as AnimationPlayer
	if _animation_player == null:
		_animation_player = find_child("AnimationPlayer", true, false) as AnimationPlayer

	if not relay_client_path.is_empty():
		var relay := get_node_or_null(relay_client_path) as RelayClient
		if relay != null:
			relay.command_received.connect(_on_command_received)

func _on_command_received(event_type: String, payload: Dictionary) -> void:
	match event_type:
		"expression":
			apply_expression(str(payload.get("name", "neutral")), float(payload.get("intensity", 1.0)))
		"motion":
			play_motion(str(payload.get("name", "idle")), float(payload.get("duration", 0.0)))
		"look_at":
			var target := Vector3(
				float(payload.get("x", 0.0)),
				float(payload.get("y", 1.4)),
				float(payload.get("z", 1.0))
			)
			look_at_target(target)
		"speak":
			handle_speak(str(payload.get("text", "")), str(payload.get("emotion", "")))
		_:
			print("utsei/body: unhandled event '%s' -> %s" % [event_type, payload])

func apply_expression(expression_name: String, intensity: float) -> void:
	print("utsei/body: expression=%s intensity=%.2f" % [expression_name, intensity])
	if _animation_player == null:
		return
	var target := expression_name if intensity > 0.0 else "neutral"
	if _animation_player.has_animation("RESET"):
		_animation_player.play("RESET")
		_animation_player.advance(0.0)
	if _animation_player.has_animation(target):
		_animation_player.play(target)

func play_motion(motion_name: String, duration: float) -> void:
	print("utsei/body: motion=%s duration=%.2f" % [motion_name, duration])
	if _animation_player != null and _animation_player.has_animation(motion_name):
		_animation_player.play(motion_name)

func look_at_target(target: Vector3) -> void:
	print("utsei/body: look_at=%s" % [target])
	# Hook head/eye IK bone target here.

func handle_speak(text: String, emotion: String) -> void:
	print("utsei/body: speak='%s' emotion=%s" % [text, emotion])
	# Hook TTS playback and lip-sync here.
