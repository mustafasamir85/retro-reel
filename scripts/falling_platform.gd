class_name FallingPlatform
extends Rewindable
## منصة حجرية تسقط عند الوقوف عليها؛ الترجيع يعيدها للأعلى وهي صلبة فيركبها البطل.

enum State { IDLE, SHAKING, FALLING, DOWN }

var state: int = State.IDLE
var fall_speed := 0.0
var shake_timer := 0.0
var bottom_y := 0.0  # set by level builder (global y where it stops)
var _player_on_top := false
var _sprite: Sprite2D
var _swirl: CPUParticles2D
var _sprite_base_x := 0.0

func setup(p_bottom_y: float) -> void:
	bottom_y = p_bottom_y

func _ready() -> void:
	super._ready()
	var detector := Area2D.new()
	detector.collision_layer = 0
	detector.collision_mask = 2  # player layer
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(60, 8)
	cs.shape = r
	cs.position = Vector2(0, -10)
	detector.add_child(cs)
	add_child(detector)
	detector.body_entered.connect(func(b): if b is Player: _player_on_top = true)
	detector.body_exited.connect(func(b): if b is Player: _player_on_top = false)
	# Rewind swirl particles + sprite handle for shake jitter
	for c in get_children():
		if c is Sprite2D:
			_sprite = c
			_sprite_base_x = c.position.x
	_swirl = CPUParticles2D.new()
	_swirl.amount = 20
	_swirl.lifetime = 0.7
	_swirl.direction = Vector2(0, -1)
	_swirl.spread = 180.0
	_swirl.gravity = Vector2(0, -50)
	_swirl.initial_velocity_min = 14.0
	_swirl.initial_velocity_max = 34.0
	_swirl.tangential_accel_min = 90.0
	_swirl.tangential_accel_max = 160.0
	_swirl.scale_amount_min = 1.0
	_swirl.scale_amount_max = 2.0
	_swirl.texture = load("res://assets/dust.png")
	_swirl.color = Color(0.5, 0.9, 1.0, 0.85)
	_swirl.position = Vector2(0, 4)
	_swirl.emitting = false
	add_child(_swirl)

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_swirl.emitting = TimeSys.rewinding
	if _sprite != null:
		if state == State.SHAKING and not TimeSys.time_paused and not TimeSys.rewinding:
			_sprite.position.x = _sprite_base_x + randf_range(-1.3, 1.3)
		else:
			_sprite.position.x = _sprite_base_x

func update_behavior(delta: float) -> void:
	match state:
		State.IDLE:
			if _player_on_top:
				state = State.SHAKING
				shake_timer = 0.35
		State.SHAKING:
			shake_timer -= delta
			if shake_timer <= 0.0:
				state = State.FALLING
				fall_speed = 40.0
		State.FALLING:
			fall_speed += 520.0 * delta
			global_position.y += fall_speed * delta
			if global_position.y >= bottom_y:
				global_position.y = bottom_y
				state = State.DOWN
		State.DOWN:
			pass

func get_extra_state() -> Variant:
	return [state, fall_speed, shake_timer]

func apply_extra_state(s: Variant) -> void:
	if s is Array and s.size() == 3:
		state = int(s[0])
		fall_speed = float(s[1])
		shake_timer = float(s[2])

func reset_to_initial() -> void:
	state = State.IDLE
	fall_speed = 0.0
	shake_timer = 0.0
	super.reset_to_initial()
