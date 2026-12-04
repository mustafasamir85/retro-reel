class_name Player
extends CharacterBody2D
## البطل: جري وقفز (coyote + jump buffer)، لا يُسجَّل أبداً في ذاكرة الترجيع.
## HD art: hero_hd.png — 12 frames of 64x60 (idle, run x6, jump, fall, land, rewind, pause).

signal died

const SPEED := 150.0
const JUMP_VELOCITY := -335.0
const GRAVITY := 900.0
const COYOTE_TIME := 0.10
const BUFFER_TIME := 0.12
const FRAME_W := 64
const FRAME_H := 60
const SPRITE_SCALE := 1.333  # hero visual ~64px tall (was ~48)
const SPRITE_Y := -40.0      # feet (frame bottom y=60) anchored at origin
# Camera rooms: [limit_left, limit_right, zoom] — closer view, per-room framing
const ROOMS := [
	[0, 720, 1.45],
	[720, 1360, 1.45],
	[1360, 2000, 1.45],
	[2000, 2560, 1.18],  # boss arena: wider, keeps statue + hero in view
]

var cam: Camera2D
var invulnerable := false

var _coyote := 0.0
var _buffer := 0.0
var _sprite: AnimatedSprite2D
var _jump_sound: AudioStreamPlayer
var _remote_light: PointLight2D
var _shadow: Sprite2D
var _dust: CPUParticles2D
var _was_on_floor := false
var _fall_speed := 0.0
var _land_timer := 0.0
var _shake := 0.0
var _t := 0.0
var _facing := 1.0
var _room := -1
var _look_offset := Vector2.ZERO
var _zoom_target := 1.45

func _ready() -> void:
	TimeSys.player = self
	# Blob shadow (follows the floor via raycast, drawn under the sprite)
	_shadow = Sprite2D.new()
	_shadow.texture = load("res://assets/shadow.png")
	_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shadow.top_level = true
	_shadow.z_index = 0
	add_child(_shadow)
	# Collision: 18x56 box, feet at origin bottom (hero visual ~64px tall)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(18, 56)
	shape.shape = rect
	shape.position = Vector2(0, -28)
	add_child(shape)
	# Animated sprite from hero_hd.png (12 frames of 64x60, feet anchored at y=58)
	_sprite = AnimatedSprite2D.new()
	var tex: Texture2D = load("res://assets/hero_hd.png")
	var frames := SpriteFrames.new()
	frames.add_animation("idle")
	frames.add_animation("run")
	frames.add_animation("jump")
	frames.add_animation("fall")
	frames.add_animation("land")
	frames.add_animation("rewind")
	frames.add_animation("pause")
	frames.set_animation_speed("run", 12.0)
	frames.set_animation_loop("land", false)
	frames.add_frame("idle", _frame(tex, 0))
	for i in [1, 2, 3, 4, 5, 6]:
		frames.add_frame("run", _frame(tex, i))
	frames.add_frame("jump", _frame(tex, 7))
	frames.add_frame("fall", _frame(tex, 8))
	frames.add_frame("land", _frame(tex, 9))
	frames.add_frame("rewind", _frame(tex, 10))
	frames.add_frame("pause", _frame(tex, 11))
	_sprite.sprite_frames = frames
	_sprite.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
	_sprite.position = Vector2(0, SPRITE_Y)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Rim outline + saturation lift: hero pops against the temple background
	var rim := ShaderMaterial.new()
	rim.shader = load("res://shaders/hero_rim.gdshader")
	_sprite.material = rim
	add_child(_sprite)
	# Camera: smooth follow, look-ahead, per-room limits/zoom (see _update_camera)
	cam = Camera2D.new()
	cam.position = Vector2(0, -26)
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 7.0
	cam.limit_top = -40
	cam.limit_bottom = 368
	cam.zoom = Vector2(_zoom_target, _zoom_target)
	add_child(cam)
	cam.make_current()
	_update_camera(0.0, true)
	# Remote glow: warm key light on the hero, cyan rewind, blue pause
	_remote_light = PointLight2D.new()
	_remote_light.texture = load("res://assets/light.png")
	_remote_light.color = Color(1.0, 0.85, 0.6)
	_remote_light.energy = 0.95
	_remote_light.texture_scale = 1.05
	_remote_light.position = Vector2(16, -46)
	add_child(_remote_light)
	# Landing / jump dust
	_dust = CPUParticles2D.new()
	_dust.amount = 12
	_dust.lifetime = 0.45
	_dust.one_shot = true
	_dust.explosiveness = 0.9
	_dust.direction = Vector2(0, -1)
	_dust.spread = 55.0
	_dust.gravity = Vector2(0, 160)
	_dust.initial_velocity_min = 18.0
	_dust.initial_velocity_max = 42.0
	_dust.scale_amount_min = 0.8
	_dust.scale_amount_max = 1.6
	_dust.texture = load("res://assets/dust.png")
	_dust.color = Color(0.85, 0.9, 0.85, 0.7)
	_dust.position = Vector2(0, -2)
	_dust.emitting = false
	add_child(_dust)
	_jump_sound = AudioStreamPlayer.new()
	_jump_sound.stream = load("res://assets/jump.wav")
	add_child(_jump_sound)
	_sprite.play("idle")

func _frame(tex: Texture2D, i: int) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(i * FRAME_W, 0, FRAME_W, FRAME_H)
	return at

func add_shake(amount: float) -> void:
	_shake = maxf(_shake, amount)

func _physics_process(delta: float) -> void:
	_t += delta
	_fall_speed = velocity.y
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
		_dust.amount_ratio = 0.5
		_dust.restart()
	# Variable jump height
	if Input.is_action_just_released("jump") and velocity.y < -120.0:
		velocity.y = -120.0
	# Horizontal
	var dir := Input.get_axis("move_left", "move_right")
	if dir != 0.0:
		velocity.x = dir * SPEED
		_sprite.flip_h = dir < 0.0
		_facing = signf(dir)
	else:
		velocity.x = move_toward(velocity.x, 0.0, SPEED * 8.0 * delta)
	move_and_slide()
	TimeSys.player_on_floor = is_on_floor()
	# Landing juice
	if is_on_floor() and not _was_on_floor and _fall_speed > 170.0:
		_land_timer = 0.14
		_dust.amount_ratio = 1.0
		_dust.restart()
	_was_on_floor = is_on_floor()
	_land_timer = maxf(0.0, _land_timer - delta)
	# Animation
	if TimeSys.rewinding:
		_sprite.play("rewind")
	elif not is_on_floor():
		_sprite.play("jump" if velocity.y < 0.0 else "fall")
	elif _land_timer > 0.0:
		_sprite.play("land")
	elif dir != 0.0:
		_sprite.play("run")
	elif TimeSys.time_paused:
		_sprite.play("pause")
	else:
		_sprite.play("idle")
	# Idle bob + remote light state
	_sprite.position.y = SPRITE_Y + (sin(_t * 3.2) * 0.9 if _sprite.animation == "idle" else 0.0)
	_remote_light.position.x = -16.0 if _sprite.flip_h else 16.0
	if TimeSys.rewinding:
		_remote_light.color = Color(0.45, 0.9, 1.0)
		_remote_light.energy = 1.55
	elif TimeSys.time_paused:
		_remote_light.color = Color(0.55, 0.75, 1.0)
		_remote_light.energy = 1.3
	else:
		_remote_light.color = Color(1.0, 0.85, 0.6)
		_remote_light.energy = 0.95 + sin(_t * 5.0) * 0.06
	_update_shadow()
	_update_camera(delta)

## Zoom for a room: base framing, raised on wide screens so the visible
## width (viewport / zoom) never exceeds the room width.
func _room_zoom(room: int) -> float:
	var room_w := float(ROOMS[room][1]) - float(ROOMS[room][0])
	var view_w := get_viewport_rect().size.x
	return maxf(float(ROOMS[room][2]), view_w / room_w)

## Room framing + look-ahead follow. Shake rides on top of the look offset.
func _update_camera(delta: float, snap := false) -> void:
	var x := global_position.x
	var room := 0
	for i in ROOMS.size():
		if x >= float(ROOMS[i][0]):
			room = i
	if room != _room or snap:
		_room = room
		cam.limit_left = int(ROOMS[room][0])
		cam.limit_right = int(ROOMS[room][1])
		if snap:
			_zoom_target = _room_zoom(room)
			cam.zoom = Vector2(_zoom_target, _zoom_target)
	# Full-screen expand: on wider-than-16:9 screens zoom in just enough
	# that the view never spills past the room's art edges.
	_zoom_target = _room_zoom(_room)
	# Look-ahead: toward facing + a little velocity lead; peek down on fast falls
	var look := Vector2(
		clampf(_facing * 40.0 + velocity.x * 0.05, -56.0, 56.0),
		-8.0 + clampf(velocity.y * 0.02, -6.0, 20.0))
	if snap:
		_look_offset = look
	else:
		_look_offset = _look_offset.lerp(look, clampf(delta * 3.5, 0.0, 1.0))
		var z := lerpf(cam.zoom.x, _zoom_target, clampf(delta * 2.2, 0.0, 1.0))
		cam.zoom = Vector2(z, z)
	var shake_off := Vector2.ZERO
	if _shake > 0.0:
		shake_off = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake * 4.0
		_shake = maxf(0.0, _shake - delta * 3.2)
	cam.offset = _look_offset + shake_off

func _update_shadow() -> void:
	var space := get_world_2d().direct_space_state
	var from := global_position + Vector2(0, -4)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0, 150), 1)
	var hit := space.intersect_ray(query)
	if hit:
		var dist: float = hit.position.y - global_position.y
		_shadow.visible = true
		_shadow.global_position = Vector2(global_position.x, hit.position.y - 2.0)
		var k := clampf(1.0 - dist / 150.0, 0.25, 1.0)
		_shadow.scale = Vector2(k, k) * 1.3
		_shadow.modulate = Color(1, 1, 1, 0.55 * k)
	else:
		_shadow.visible = false

func die() -> void:
	if invulnerable:
		return
	died.emit()

func respawn_at(pos: Vector2) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	_update_camera(0.0, true)
	cam.reset_smoothing()
