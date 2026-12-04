class_name Checkpoint
extends Area2D
## محطة شريط: نقطة حفظ. عند لمسها تصبح نقطة الإحياء.

signal activated(cp: Checkpoint)

var is_active := false
var _light: PointLight2D
var _sound: AudioStreamPlayer
var _pulse := 0.0
var _burst: CPUParticles2D

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body)
	_sound = AudioStreamPlayer.new()
	_sound.stream = load("res://assets/checkpoint.wav")
	add_child(_sound)
	_burst = CPUParticles2D.new()
	_burst.amount = 18
	_burst.lifetime = 0.6
	_burst.one_shot = true
	_burst.explosiveness = 0.9
	_burst.direction = Vector2(0, -1)
	_burst.spread = 160.0
	_burst.gravity = Vector2(0, -30)
	_burst.initial_velocity_min = 25.0
	_burst.initial_velocity_max = 70.0
	_burst.texture = load("res://assets/spark.png")
	_burst.color = Color(0.5, 0.95, 1.0, 1.0)
	_burst.position = Vector2(0, -16)
	_burst.emitting = false
	add_child(_burst)

func _process(delta: float) -> void:
	if not _light:
		return
	if is_active:
		_pulse = maxf(0.0, _pulse - delta * 2.0)
		_light.energy = 1.3 + _pulse * 1.4
	else:
		# Idle glow pulse: the tape station reads as interactable
		_pulse += delta
		_light.energy = 0.75 + sin(_pulse * 2.6) * 0.25

func _on_body(body: Node2D) -> void:
	if body is Player and not is_active:
		is_active = true
		_sound.play()
		_pulse = 1.0
		_burst.restart()
		if _light:
			_light.energy = 1.3
		activated.emit(self)

func set_light(l: PointLight2D) -> void:
	_light = l
