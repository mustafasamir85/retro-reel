extends Node2D
## Headless automated tests for Retro Reel mechanics. Run:
##   godot --headless --path . res://tests/test_runner.tscn
## Prints PASS/FAIL per test and exits 0 (all pass) or 1.

var main: Node
var failures := 0

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _frames(10)
	await _test_rewind_solid_platform()
	await _test_pause_freezes_hazard()
	await _test_battery()
	await _test_boss_win()
	await _test_checkpoint_respawn()
	print("=== %s ===" % ("ALL TESTS PASSED" if failures == 0 else "%d TEST(S) FAILED" % failures))
	get_tree().quit(0 if failures == 0 else 1)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("PASS: ", name, (" — " + detail) if detail else "")
	else:
		failures += 1
		print("FAIL: ", name, (" — " + detail) if detail else "")

func _platform() -> FallingPlatform:
	for n in get_tree().get_nodes_in_group("rewindable"):
		if n is FallingPlatform:
			return n
	return null

func _test_rewind_solid_platform() -> void:
	var plat := _platform()
	var start_y := plat.global_position.y
	# Put the player on the platform and let it fall
	main.player.respawn_at(Vector2(plat.global_position.x, plat.global_position.y - 20))
	await _frames(90)  # shake + fall
	var fallen_y := plat.global_position.y
	_check("platform falls when stood on", fallen_y > start_y + 20.0,
		"start=%.0f fallen=%.0f" % [start_y, fallen_y])
	# Hold rewind: platform must rise back while solid (player rides it)
	Input.action_press("rewind")
	await _frames(80)  # enough to undo shake+fall, not so long the platform re-falls
	Input.action_release("rewind")
	var back_y := plat.global_position.y
	_check("rewind restores platform position", absf(back_y - start_y) < 6.0,
		"start=%.0f back=%.0f" % [start_y, back_y])
	await _frames(5)
	_check("platform solid during/after rewind (player standing)", main.player.is_on_floor(),
		"player_y=%.0f plat_top=%.0f" % [main.player.global_position.y, back_y - 6.0])

func _test_pause_freezes_hazard() -> void:
	var patrol: Node2D = null
	for n in get_tree().get_nodes_in_group("rewindable"):
		if n is PatrolStatue:
			patrol = n
			break
	main.player.respawn_at(Vector2(46 * 16, 320))
	await _frames(10)
	TimeSys.battery = 1.0
	TimeSys.set_pause(true)
	await _frames(3)
	var frozen_pos: Vector2 = patrol.global_position
	await _frames(40)
	_check("pause freezes hazard", patrol.global_position == frozen_pos,
		"pos=%s" % str(patrol.global_position))
	var px: float = main.player.global_position.x
	Input.action_press("move_right")
	await _frames(25)
	Input.action_release("move_right")
	_check("player still moves during pause", main.player.global_position.x > px + 20.0,
		"moved=%.0fpx" % (main.player.global_position.x - px))
	TimeSys.set_pause(false)

func _test_battery() -> void:
	main.player.respawn_at(Vector2(46 * 16, 320))
	await _frames(10)
	TimeSys.battery = 0.8
	TimeSys.set_pause(true)
	await _frames(60)
	var drained := TimeSys.battery
	_check("battery drains during pause", drained < 0.6, "battery=%.2f" % drained)
	TimeSys.set_pause(false)
	await _frames(60)
	_check("battery recharges on ground", TimeSys.battery > drained + 0.15,
		"battery=%.2f" % TimeSys.battery)

func _test_boss_win() -> void:
	var boss: Boss = main.boss
	boss.phase = Boss.Phase.REST
	for i in 3:
		boss.core_invuln = 0.0
		boss.phase = Boss.Phase.REST
		boss.hit_core(null)
		await _frames(3)
	_check("3 core hits trigger win", main.won and boss.hp == 0,
		"hp=%d won=%s" % [boss.hp, str(main.won)])

func _test_checkpoint_respawn() -> void:
	main.won = false
	main.player.invulnerable = false
	var cp_pos := Vector2(86 * 16, 256)
	main.current_respawn = cp_pos
	main.player.respawn_at(Vector2(200, 320))
	await _frames(5)
	main.player.die()
	await _frames(5)
	_check("checkpoint respawn works",
		main.player.global_position.distance_to(cp_pos) < 4.0,
		"pos=%s" % str(main.player.global_position))
