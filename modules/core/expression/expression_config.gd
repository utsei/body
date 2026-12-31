extends Resource
class_name ExpressionConfig

@export var blend_speed: float = 8.0
@export var default_expression: String = "neutral"
@export var auto_blink_enabled: bool = true
@export var blink_interval_min: float = 2.5
@export var blink_interval_max: float = 6.0
@export var blink_close_duration: float = 0.06
@export var blink_hold_duration: float = 0.04
@export var blink_open_duration: float = 0.1
@export var suppress_blink_expressions: PackedStringArray = PackedStringArray([
	"blink", "blinkLeft", "blinkRight", "relaxed", "happy"
])
