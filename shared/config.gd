extends RefCounted

const MODELS: Dictionary = {
	"pixiv": "res://assets/models/pixiv_vrm1_sample/pixiv_vrm1_sample.vrm",
	"faafaa": "res://assets/models/faafaa-vrm_free/faa-free.vrm",
	"shino": "res://assets/models/Shino-vrm-v2.1/Shino-v2.1.vrm",
}
const FALLBACK_MODEL := "pixiv"

const LOCAL_CONFIG := "res://config.cfg"

static func models() -> Dictionary:
	var available := MODELS.duplicate()
	var settings := ConfigFile.new()
	if settings.load(LOCAL_CONFIG) == OK:
		for key in settings.get_section_keys("models"):
			var path = settings.get_value("models", key)
			if path is String and not path.is_empty():
				available[key.to_lower()] = path
	return available

static func startup_model(preferred: String) -> String:
	var key := OS.get_environment("UTSEI_MODEL").strip_edges().to_lower()
	if key.is_empty():
		var settings := ConfigFile.new()
		if settings.load(LOCAL_CONFIG) == OK:
			key = str(settings.get_value("character", "model", "")).strip_edges().to_lower()
	if key.is_empty():
		key = preferred
	var available := models()
	if available.has(key) and ResourceLoader.exists(available[key]):
		return key
	return FALLBACK_MODEL

static func interaction_language(fallback: String = "en") -> String:
	var lang := OS.get_environment("UTSEI_INTERACTION_LANG").strip_edges().to_lower()
	if lang.is_empty():
		var settings := ConfigFile.new()
		if settings.load(LOCAL_CONFIG) == OK:
			lang = str(settings.get_value("interaction", "language", "")).strip_edges().to_lower()
	if lang in ["en", "id"]:
		return lang
	return fallback

static func voice_enabled(fallback: bool = true) -> bool:
	var raw := OS.get_environment("UTSEI_MIC_ENABLED").strip_edges().to_lower()
	if not raw.is_empty():
		return raw in ["1", "true", "yes", "on"]
	var settings := ConfigFile.new()
	if settings.load(LOCAL_CONFIG) == OK:
		return bool(settings.get_value("voice", "enabled", fallback))
	return fallback

static func voice_vad_threshold(fallback: float = 0.018) -> float:
	var raw := OS.get_environment("UTSEI_MIC_THRESHOLD").strip_edges()
	if raw.is_valid_float():
		return clampf(raw.to_float(), 0.003, 0.25)
	var settings := ConfigFile.new()
	if settings.load(LOCAL_CONFIG) == OK:
		var val = settings.get_value("voice", "vad_threshold", fallback)
		if val is float or val is int:
			return clampf(float(val), 0.003, 0.25)
	return fallback

static func voice_silence_seconds(fallback: float = 1.50) -> float:
	var raw := OS.get_environment("UTSEI_MIC_SILENCE_SECONDS").strip_edges()
	if raw.is_valid_float():
		return clampf(raw.to_float(), 0.4, 5.0)
	var settings := ConfigFile.new()
	if settings.load(LOCAL_CONFIG) == OK:
		var val = settings.get_value("voice", "silence_seconds", fallback)
		if val is float or val is int:
			return clampf(float(val), 0.4, 5.0)
	return fallback

