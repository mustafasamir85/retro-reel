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

func _physics_process(delta: float) -> void:
	if TimeSys.rewinding:
		_rewind_step()
	elif TimeSys.time_paused:
		pass  # frozen: no update, no recording (buffer preserved)
	else:
		update_behavior(delta)
		_record()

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
