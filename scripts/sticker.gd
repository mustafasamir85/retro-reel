class_name Sticker
extends Area2D
## ملصق شخصية مخفي للتجميع (3 في الحلقة).

signal collected

var _taken := false
var _base_y := 0.0
var _t := 0.0
var _sound: AudioStreamPlayer

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	_base_y = position.y
	body_entered.connect(_on_body)
	_sound = AudioStreamPlayer.new()
	_sound.stream = load("res://assets/sticker.wav")
	add_child(_sound)

func _process(delta: float) -> void:
	_t += delta
	position.y = _base_y + sin(_t * 2.4) * 3.0

func _on_body(body: Node2D) -> void:
	if body is Player and not _taken:
		_taken = true
		_sound.play()
		collected.emit()
		hide()
		set_deferred("monitoring", false)
