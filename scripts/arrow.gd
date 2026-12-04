class_name Arrow
extends Rewindable
## سهم من فخ: يطير أفقياً، يتجمّد بالإيقاف، ويرجع بموضعه وحالته مع الترجيع.

var velocity_x := -190.0
var active := false
var _kill_area: Area2D
var _sprite: Sprite2D

func _ready() -> void:
	super._ready()
	_sprite = get_node_or_null("Sprite2D")
	_kill_area = get_node_or_null("KillArea")
	_apply_active()

func fire(from_pos: Vector2, vx: float) -> void:
	global_position = from_pos
	velocity_x = vx
	active = true
	_apply_active()
	# Reset history so rewind stops at the spawn moment
	_positions.clear()
	_rotations.clear()
	_states.clear()
	_record()

func update_behavior(delta: float) -> void:
	if not active:
		return
	global_position.x += velocity_x * delta
	if global_position.x < -40.0 or global_position.x > 2600.0:
		active = false
		_apply_active()

func get_extra_state() -> Variant:
	return [active, velocity_x]

func apply_extra_state(s: Variant) -> void:
	if s is Array and s.size() == 2:
		active = bool(s[0])
		velocity_x = float(s[1])
		_apply_active()

func _apply_active() -> void:
	visible = active
	if _sprite:
		_sprite.flip_h = velocity_x < 0.0  # art points right; arrows fly left
	if _kill_area:
		_kill_area.monitoring = active

func reset_to_initial() -> void:
	active = false
	_apply_active()
	super.reset_to_initial()
