class_name PatrolStatue
extends Rewindable
## تمثال حارس يتحرك ذهاباً وإياباً؛ لمسه قاتل. الإيقاف يجمّده والترجيع يعيد موضعه.

var min_x := 0.0
var max_x := 0.0
var speed := 55.0
var dir := 1.0

func setup(p_min_x: float, p_max_x: float, p_speed: float = 55.0) -> void:
	min_x = p_min_x
	max_x = p_max_x
	speed = p_speed

func update_behavior(delta: float) -> void:
	global_position.x += dir * speed * delta
	if global_position.x >= max_x:
		global_position.x = max_x
		dir = -1.0
	elif global_position.x <= min_x:
		global_position.x = min_x
		dir = 1.0

func get_extra_state() -> Variant:
	return dir

func apply_extra_state(s: Variant) -> void:
	dir = float(s)

func reset_to_initial() -> void:
	dir = 1.0
	super.reset_to_initial()
