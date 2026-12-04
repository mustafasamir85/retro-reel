class_name Rewindable
extends Node2D
## Base class for every time-affected object. Records position/rotation/extra state
## every physics frame into a 4-second ring buffer (240 frames @60fps).
## During REWIND it plays the buffer backwards. Platforms are AnimatableBody2D with
## sync_to_physics=false (code-driven transforms), so they stay solid while rewinding
## and the player can ride them upward. (sync_to_physics=true fought the rewind sets.)

const MAX_FRAMES := 240

var _positions: Array[Vector2] = []
var _rotations: Array[float] = []
var _states: Array = []
var _initial_position: Vector2
var _initial_rotation: float = 0.0

func _ready() -> void:
	add_to_group("rewindable")
	_initial_position = global_position
	_initial_rotation = rotation
	_record()

const FROST_TINT := Color(0.72, 0.88, 1.12, 1.0)
const REWIND_TINT := Color(0.85, 1.05, 1.15, 1.0)

var _ghost_timer := 0.0

func _physics_process(delta: float) -> void:
	if TimeSys.rewinding:
		_rewind_step()
	elif TimeSys.time_paused:
		pass  # frozen: no update, no recording (buffer preserved)
	else:
		update_behavior(delta)
		_record()
	# Visual state: frost tint while frozen, cyan tint + ghost trail while rewinding
	var target := Color.WHITE
	if TimeSys.time_paused:
		target = FROST_TINT
	elif TimeSys.rewinding:
		target = REWIND_TINT
	modulate = modulate.lerp(target, delta * 10.0)
	if TimeSys.rewinding:
		_ghost_timer -= delta
		if _ghost_timer <= 0.0:
			_ghost_timer = 0.07
			_spawn_ghost()

func _spawn_ghost() -> void:
	var src := _first_sprite(self)
	if src == null or src.texture == null or get_parent() == null:
		return
	var ghost := Sprite2D.new()
	ghost.texture = src.texture
	ghost.flip_h = src.flip_h
	ghost.flip_v = src.flip_v
	ghost.region_enabled = src.region_enabled
	ghost.region_rect = src.region_rect
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.modulate = Color(0.45, 0.9, 1.0, 0.4)
	ghost.z_index = -1
	get_parent().add_child(ghost)
	ghost.global_transform = src.global_transform
	var tw := ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.35)
	tw.tween_callback(ghost.queue_free)

func _first_sprite(n: Node) -> Sprite2D:
	for c in n.get_children():
		if c is Sprite2D:
			return c
		var deep := _first_sprite(c)
		if deep != null:
			return deep
	return null

## Override: normal per-frame behavior (movement, timers...).
func update_behavior(_delta: float) -> void:
	pass

## Override: return extra state to record (ints/floats/arrays).
func get_extra_state() -> Variant:
	return null

## Override: restore extra state during rewind.
func apply_extra_state(_state: Variant) -> void:
	pass

func has_history() -> bool:
	return _positions.size() > 1

func _record() -> void:
	_positions.append(global_position)
	_rotations.append(rotation)
	_states.append(get_extra_state())
	if _positions.size() > MAX_FRAMES:
		_positions.pop_front()
		_rotations.pop_front()
		_states.pop_front()

func _rewind_step() -> void:
	if _positions.size() <= 1:
		return
	_positions.pop_back()
	_rotations.pop_back()
	_states.pop_back()
	global_position = _positions[_positions.size() - 1]
	rotation = _rotations[_rotations.size() - 1]
	apply_extra_state(_states[_states.size() - 1])

func reset_to_initial() -> void:
	global_position = _initial_position
	rotation = _initial_rotation
	_positions.clear()
	_rotations.clear()
	_states.clear()
	_record()
