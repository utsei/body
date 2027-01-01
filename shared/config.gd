extends RefCounted

const MODELS: Dictionary = {
	"pixiv": "res://assets/models/pixiv_vrm1_sample/pixiv_vrm1_sample.vrm",
	"faafaa": "res://assets/models/faafaa-vrm_free/faa-free.vrm",
	"shino": "res://assets/models/Shino-vrm-v2.1/Shino-v2.1.vrm",
}
const FALLBACK_MODEL := "pixiv"

static func startup_model(preferred: String) -> String:
	var key := OS.get_environment("UTSEI_MODEL").strip_edges().to_lower()
	if key.is_empty():
		key = preferred
	if MODELS.has(key) and ResourceLoader.exists(MODELS[key]):
		return key
	return FALLBACK_MODEL
