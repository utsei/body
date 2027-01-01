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

