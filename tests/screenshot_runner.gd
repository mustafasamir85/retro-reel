extends Node2D
## Captures gameplay screenshots (run under xvfb, not --headless).

var main: Node

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(20)
	await _shot("room1", Vector2(200, 320))
	await _shot("room2", Vector2(1000, 320))
	await _shot("boss", Vector2(2280, 320))
	print("SHOTS DONE")
	get_tree().quit(0)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _shot(name: String, pos: Vector2) -> void:
	main.player.respawn_at(pos)
	await _frames(40)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://tests/shot_%s.png" % name)
	print("saved ", name, " ", img.get_size())
