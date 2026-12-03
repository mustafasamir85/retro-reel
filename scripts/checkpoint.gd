class_name Checkpoint
extends Area2D
## محطة شريط: نقطة حفظ. عند لمسها تصبح نقطة الإحياء.

signal activated(cp: Checkpoint)

var is_active := false
var _light: PointLight2D
var _sound: AudioStreamPlayer

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body)
	_sound = AudioStreamPlayer.new()
	_sound.stream = load("res://assets/checkpoint.wav")
	add_child(_sound)

func _on_body(body: Node2D) -> void:
	if body is Player and not is_active:
		is_active = true
		_sound.play()
		if _light:
			_light.energy = 1.3
		activated.emit(self)

func set_light(l: PointLight2D) -> void:
	_light = l
