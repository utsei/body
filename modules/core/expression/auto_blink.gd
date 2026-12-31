extends Node
class_name AutoBlink

enum Phase { WAIT, CLOSING, HOLD, OPENING }

var _config: ExpressionConfig
var _phase: Phase = Phase.WAIT
var _timer: float = 0.0
var _weight: float = 0.0
var _rng := RandomNumberGenerator.new()

func setup(config: ExpressionConfig) -> void:
	_config = config
	_rng.randomize()
	_phase = Phase.WAIT
	_weight = 0.0
	_schedule_next_blink()

func step(delta: float, suppressed: bool) -> float:
	if _config == null or not _config.auto_blink_enabled or suppressed:
		_phase = Phase.WAIT
		_weight = 0.0
		if _timer <= 0.0:
			_schedule_next_blink()
		return 0.0

	_timer += delta
	match _phase:
		Phase.WAIT:
			if _timer >= 0.0:
				_phase = Phase.CLOSING
				_timer = 0.0
		Phase.CLOSING:
			var dur := maxf(_config.blink_close_duration, 0.01)
			_weight = clampf(_timer / dur, 0.0, 1.0)
			if _timer >= dur:
				_phase = Phase.HOLD
				_timer = 0.0
		Phase.HOLD:
			_weight = 1.0
			if _timer >= maxf(_config.blink_hold_duration, 0.0):
				_phase = Phase.OPENING
				_timer = 0.0
		Phase.OPENING:
			var dur := maxf(_config.blink_open_duration, 0.01)
			_weight = 1.0 - clampf(_timer / dur, 0.0, 1.0)
			if _timer >= dur:
				_weight = 0.0
				_phase = Phase.WAIT
				_schedule_next_blink()
	return _weight

func _schedule_next_blink() -> void:
	var min_wait := _config.blink_interval_min if _config != null else 2.5
	var max_wait := _config.blink_interval_max if _config != null else 6.0
	_timer = -_rng.randf_range(min_wait, maxf(min_wait, max_wait))
