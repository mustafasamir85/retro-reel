class_name Sticker
extends Area2D
## ملصق شخصية مخفي للتجميع (3 في الحلقة).

signal collected

var _taken := false
var _base_y := 0.0
var _t := 0.0
var _sound: AudioStreamPlayer
var _sprite: Sprite2D
var _sparkle: CPUParticles2D
var _burst: CPUParticles2D

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	_base_y = position.y
	body_entered.connect(_on_body)
	_sound = AudioStreamPlayer.new()
	_sound.stream = load("res://assets/sticker.wav")
	add_child(_sound)
	for c in get_children():
		if c is Sprite2D:
			_sprite = c
	# Ambient sparkle
	_sparkle = CPUParticles2D.new()
	_sparkle.amount = 7
	_sparkle.lifetime = 1.0
	_sparkle.direction = Vector2(0, -1)
	_sparkle.spread = 180.0
	_sparkle.gravity = Vector2(0, -12)
	_sparkle.initial_velocity_min = 4.0
	_sparkle.initial_velocity_max = 12.0
	_sparkle.scale_amount_min = 0.5
	_sparkle.scale_amount_max = 1.0
	_sparkle.texture = load("res://assets/spark.png")
	_sparkle.color = Color(1.0, 0.85, 0.4, 0.9)
	add_child(_sparkle)
	# Collect burst
	_burst = CPUParticles2D.new()
	_burst.amount = 16
	_burst.lifetime = 0.5
	_burst.one_shot = true
	_burst.explosiveness = 0.95
	_burst.direction = Vector2(0, -1)
	_burst.spread = 180.0
	_burst.gravity = Vector2(0, 60)
	_burst.initial_velocity_min = 30.0
	_burst.initial_velocity_max = 80.0
	_burst.texture = load("res://assets/spark.png")
	_burst.color = Color(1.0, 0.85, 0.4, 1.0)
	_burst.emitting = false
	add_child(_burst)

func _process(delta: float) -> void:
	_t += delta
	position.y = _base_y + sin(_t * 2.4) * 3.0
	if _sprite:
		_sprite.rotation = sin(_t * 1.8) * 0.12
		# Gentle shine pulse: collectible pops against the calmed background
		var s := 1.0 + sin(_t * 3.4) * 0.09
		_sprite.scale = Vector2(s, s)
	for c in get_children():
		if c is PointLight2D:
			c.energy = 0.8 + sin(_t * 3.4) * 0.3

func _on_body(body: Node2D) -> void:
	if body is Player and not _taken:
		_taken = true
		_sound.play()
		collected.emit()
		if _sprite:
			_sprite.hide()
		_sparkle.emitting = false
		_burst.restart()
		set_deferred("monitoring", false)
		await get_tree().create_timer(0.55).timeout
		hide()
