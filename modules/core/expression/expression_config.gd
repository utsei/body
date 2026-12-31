extends Resource
class_name ExpressionConfig

@export var blend_speed: float = 8.0
@export var default_expression: String = "neutral"
@export var auto_reset_expression: bool = true
@export var expression_hold_duration: float = 3.0
@export var post_speech_expression_hold: float = 1.0
@export var auto_blink_enabled: bool = true
@export var blink_interval_min: float = 2.5
@export var blink_interval_max: float = 6.0
@export var blink_close_duration: float = 0.06
@export var blink_hold_duration: float = 0.04
@export var blink_open_duration: float = 0.1
@export var suppress_blink_expressions: PackedStringArray = PackedStringArray([
	"blink", "blinkLeft", "blinkRight", "relaxed", "happy"
])
# Calibrated caps for VRoid Fcl_ALL_* presets so expressions stay natural and never distort the mouth.
@export var expression_intensity_caps: Dictionary = {
	"happy": 0.65,
	"surprised": 0.60,
	"angry": 0.72,
	"sad": 0.78,
	"relaxed": 0.75,
}
# All-in-one expressions that also deform the mouth and must yield slightly during lip-sync.
@export var mouth_affecting_expressions: PackedStringArray = PackedStringArray([
	"happy", "surprised", "angry", "sad", "relaxed"
])
# Fallback caps while speaking for models without separate Fcl_BRW_*/Fcl_MTH_* shapes so eyes stay open.
@export var speaking_intensity_caps: Dictionary = {
	"happy": 0.20,
	"relaxed": 0.25,
	"angry": 0.35,
	"sad": 0.35,
}
