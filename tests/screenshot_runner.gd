extends Node2D
## Captures staged gameplay screenshots (run under xvfb, not --headless):
## room1 = hero riding the rewinding platform (swirl + ghosts),
## room2 = pause moment (frost-tinted patrol, hero pause pose),
## boss  = frozen mid-slam arm with the hero standing on it.

var main: Node

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(20)
	main.player.invulnerable = true  # staging only: arrows/patrol must not kill the pose
	await _shot_room1()
	await _shot_room2()
	await _shot_boss()
	await _shot_wide()
	print("SHOTS DONE")
	get_tree().quit(0)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _save(name: String) -> void:
	print("staging ", name, " player=", main.player.global_position, " respawn=", main.current_respawn)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("res://tests/shot_%s.png" % name)
	print("saved ", name, " ", img.get_size())

func _platform() -> FallingPlatform:
	for n in get_tree().get_nodes_in_group("rewindable"):
		if n is FallingPlatform:
			return n
	return null

func _shot_room1() -> void:
	var plat := _platform()
	main.player.respawn_at(Vector2(plat.global_position.x, plat.global_position.y - 20))
	await _frames(70)  # shake + fall partway
	Input.action_press("rewind")
	await _frames(34)  # mid-rise: swirl + ghost trail visible, hero higher in frame
	await _save("room1")
	Input.action_release("rewind")
	await _frames(10)

func _shot_room2() -> void:
	main.player.respawn_at(Vector2(960, 320))
	await _frames(10)
	for n in get_tree().get_nodes_in_group("rewindable"):
		if n is PatrolStatue:
			n.global_position.x = 1010.0  # stage the frozen patrol beside the hero
	await _frames(20)
	TimeSys.set_pause(true)
	await _frames(12)  # frost tint settles, hero shows pause pose
	await _save("room2")
	TimeSys.set_pause(false)
	await _frames(5)

func _shot_wide() -> void:
	# Full-screen expand proof: 21:9 window, no bars, layout anchored
	DisplayServer.window_set_size(Vector2i(1680, 720))
	await _frames(20)
	await _shot_room1_stage()
	await _save("wide")
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await _frames(10)

func _shot_room1_stage() -> void:
	var plat := _platform()
	main.player.respawn_at(Vector2(plat.global_position.x, plat.global_position.y - 20))
	await _frames(70)
	Input.action_press("rewind")
	await _frames(34)
	Input.action_release("rewind")

func _shot_boss() -> void:
	# Freeze the arm mid-slam and stand the hero on it
	main.boss.arm.rotation = -0.55
	main.boss.phase = Boss.Phase.SLAM
	TimeSys.set_pause(true)
	var arm_pos: Vector2 = main.boss.arm.global_position
	var stand := arm_pos + Vector2(-55, -16).rotated(-0.55)
	main.player.respawn_at(stand)
	await _frames(14)
	await _save("boss")
	TimeSys.set_pause(false)
