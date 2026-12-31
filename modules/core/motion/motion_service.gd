extends Node
class_name MotionService

@export var blend_speed: float = 9.0

var _rig: VRMRig
var _idle_breathing: IdleBreathing
var _gesture: ProceduralGesture
var _remaining_duration: float = 0.0
var _active_motion: String = "idle"
var _current_offsets: Dictionary = {} # bone_name -> Vector3 euler

const MANAGED_BONES := [
	"Spine", "Chest", "Neck",
	"LeftShoulder", "RightShoulder",
	"LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperArm", "RightLowerArm", "RightHand"
]

func setup(rig: VRMRig) -> void:
	_rig = rig
	_idle_breathing = get_node_or_null("IdleBreathing") as IdleBreathing
	_gesture = get_node_or_null("ProceduralGesture") as ProceduralGesture
	_remaining_duration = 0.0
	_active_motion = "idle"
	_current_offsets.clear()

func play_motion(motion_name: String, duration: float = 0.0) -> void:
	print("utsei/body: motion=%s duration=%.2f" % [motion_name, duration])
	_active_motion = motion_name
	_remaining_duration = maxf(duration, 0.0)
	if _rig != null and _rig.has_animation(motion_name):
		_rig.animation_player.play(motion_name)
		if _gesture != null:
			_gesture.stop()
		return
	if _gesture != null:
		_gesture.play(motion_name, duration)

func stop_motion() -> void:
	_active_motion = "idle"
	_remaining_duration = 0.0
	if _rig != null and _rig.has_animation("idle"):
		_rig.animation_player.play("idle")
	if _gesture != null:
		_gesture.stop()

func _process(delta: float) -> void:
	if _remaining_duration > 0.0:
		_remaining_duration -= delta
		if _remaining_duration <= 0.0:
			stop_motion()

	if _rig == null or _rig.skeleton == null:
		return

	var base_offsets := _idle_breathing.sample(delta) if _idle_breathing != null else {}
	var gesture_data := _gesture.sample(delta) if _gesture != null else {}
	var gesture_weight: float = float(gesture_data.get("weight", 1.0))
	var overrides: Dictionary = gesture_data.get("overrides", {})
	var additive: Dictionary = gesture_data.get("additive", {})
	var alpha := clampf(delta * blend_speed, 0.0, 1.0)

	for bone_name in MANAGED_BONES:
		var bone_idx := _rig.get_bone_idx(bone_name)
		if bone_idx < 0:
			continue
		var target_euler: Vector3 = base_offsets.get(bone_name, Vector3.ZERO)
		if overrides.has(bone_name):
			target_euler = target_euler.lerp(overrides[bone_name], gesture_weight)
		if additive.has(bone_name):
			target_euler += additive[bone_name]
		var prev_euler: Vector3 = _current_offsets.get(bone_name, target_euler)
		var next_euler := prev_euler.lerp(target_euler, alpha)
		_current_offsets[bone_name] = next_euler
		_rig.set_bone_skeleton_offset(bone_idx, next_euler)
