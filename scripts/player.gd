class_name Player
extends CharacterBody2D
## البطل: جري وقفز (coyote + jump buffer)، لا يُسجَّل أبداً في ذاكرة الترجيع.

signal died

const SPEED := 150.0
const JUMP_VELOCITY := -335.0
const GRAVITY := 900.0
const COYOTE_TIME := 0.10
const BUFFER_TIME := 0.12

var _coyote := 0.0
var _buffer := 0.0
var _sprite: AnimatedSprite2D
var _jump_sound: AudioStreamPlayer
var invulnerable := false

func _ready() -> void:
	TimeSys.player = self
	# Collision: 12x30 box, feet at origin bottom
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(12, 30)
	shape.shape = rect
	shape.position = Vector2(0, -15)
	add_child(shape)
	# Animated sprite from hero.png (8 frames of 32x40)
	_sprite = AnimatedSprite2D.new()
	var tex: Texture2D = load("res://assets/hero.png")
	var frames := SpriteFrames.new()
	frames.add_animation("idle")
	frames.add_animation("run")
	frames.add_animation("jump")
	frames.add_animation("fall")
	frames.set_animation_speed("idle", 3.0)
	frames.set_animation_speed("run", 10.0)
	for i in 2:
		frames.add_frame("idle", _frame(tex, i))
	for i in [2, 3, 4, 5]:
		frames.add_frame("run", _frame(tex, i))
	frames.add_frame("jump", _frame(tex, 6))
	frames.add_frame("fall", _frame(tex, 7))
	_sprite.sprite_frames = frames
	_sprite.position = Vector2(0, -20)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)
	# Camera
	var cam := Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 8.0
	cam.limit_left = 0
	cam.limit_right = 2560
	cam.limit_top = -40
	cam.limit_bottom = 368
	add_child(cam)
	cam.make_current()
	# Small warm light so the hero stays readable in the dark temple
	var light := PointLight2D.new()
	light.texture = load("res://assets/light.png")
	light.color = Color(1.0, 0.85, 0.6)
	light.energy = 0.55
	light.texture_scale = 1.6
	light.position = Vector2(0, -18)
	add_child(light)
	_jump_sound = AudioStreamPlayer.new()
	_jump_sound.stream = load("res://assets/jump.wav")
	add_child(_jump_sound)
	_sprite.play("idle")

func _frame(tex: Texture2D, i: int) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(i * 32, 0, 32, 40)
	return at

func _physics_process(delta: float) -> void:
	# Gravity
	if not is_on_floor():
		velocity.y += GRAVITY * delta
		_coyote -= delta
	else:
		_coyote = COYOTE_TIME
	# Jump buffer
	if Input.is_action_just_pressed("jump"):
		_buffer = BUFFER_TIME
	else:
		_buffer -= delta
	if _buffer > 0.0 and _coyote > 0.0:
		velocity.y = JUMP_VELOCITY
		_buffer = 0.0
		_coyote = 0.0
		_jump_sound.play()
	# Variable jump height
	if Input.is_action_just_released("jump") and velocity.y < -120.0:
		velocity.y = -120.0
	# Horizontal
	var dir := Input.get_axis("move_left", "move_right")
	if dir != 0.0:
		velocity.x = dir * SPEED
		_sprite.flip_h = dir < 0.0
	else:
		velocity.x = move_toward(velocity.x, 0.0, SPEED * 8.0 * delta)
	move_and_slide()
	TimeSys.player_on_floor = is_on_floor()
	# Animation
	if not is_on_floor():
		_sprite.play("jump" if velocity.y < 0.0 else "fall")
	elif dir != 0.0:
		_sprite.play("run")
	else:
		_sprite.play("idle")

func die() -> void:
	if invulnerable:
		return
	died.emit()

func respawn_at(pos: Vector2) -> void:
	global_position = pos
	velocity = Vector2.ZERO
