extends Node
class_name RelayClient

signal command_received(event_type: String, payload: Dictionary)
signal connection_changed(connected: bool)

@export var relay_ws_url: String = "ws://localhost:8080/ws"
@export var reconnect_interval: float = 3.0

var _socket: WebSocketPeer = WebSocketPeer.new()
var _is_connected: bool = false
var _reconnect_timer: float = 0.0

func _ready() -> void:
	_connect_to_relay()

func _connect_to_relay() -> void:
	var err := _socket.connect_to_url(relay_ws_url)
	if err != OK:
		push_warning("utsei/body: failed to start WebSocket connection (%s)" % err)
		_reconnect_timer = reconnect_interval

func _process(delta: float) -> void:
	_socket.poll()
	var state := _socket.get_ready_state()

	if state == WebSocketPeer.STATE_OPEN:
		if not _is_connected:
			_is_connected = true
			connection_changed.emit(true)
			print("utsei/body: connected to %s" % relay_ws_url)
		while _socket.get_available_packet_count() > 0:
			var raw := _socket.get_packet().get_string_from_utf8()
			_handle_message(raw)
	elif state == WebSocketPeer.STATE_CLOSED:
		if _is_connected:
			_is_connected = false
			connection_changed.emit(false)
			print("utsei/body: disconnected from core")
		_reconnect_timer -= delta
		if _reconnect_timer <= 0.0:
			_reconnect_timer = reconnect_interval
			_socket = WebSocketPeer.new()
			_connect_to_relay()

func get_api_base_url() -> String:
	var base := relay_ws_url.trim_suffix("/").trim_suffix("/ws")
	if base.begins_with("wss://"):
		return "https://" + base.trim_prefix("wss://")
	if base.begins_with("ws://"):
		return "http://" + base.trim_prefix("ws://")
	return ""

func get_tts_url() -> String:
	var base := get_api_base_url()
	return base + "/api/v1/tts" if not base.is_empty() else ""

func get_stt_url() -> String:
	var base := get_api_base_url()
	return base + "/api/v1/stt" if not base.is_empty() else ""

func get_chat_url() -> String:
	var base := get_api_base_url()
	return base + "/api/v1/chat" if not base.is_empty() else ""

func is_connected_to_relay() -> bool:
	return _is_connected and _socket.get_ready_state() == WebSocketPeer.STATE_OPEN

func send_state(payload: Dictionary) -> void:
	if _socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var message := {
		"type": "state",
		"payload": payload
	}
	_socket.send_text(JSON.stringify(message))

func _handle_message(raw: String) -> void:
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var event_type: String = str(parsed.get("type", ""))
	var payload: Dictionary = parsed.get("payload", {})
	if event_type != "":
		command_received.emit(event_type, payload)
