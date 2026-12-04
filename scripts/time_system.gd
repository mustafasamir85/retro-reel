extends Node
## TimeSys — قلب لعبة «حارس الشاشة القديمة»: الترجيع والإيقاف وبطارية الريموت.
## Rewindables record 4s of history; REWIND plays it backwards (player never recorded).
## PAUSE freezes time-affected objects only; battery drains while paused, recharges on ground.

signal pause_changed(on: bool)
signal battery_changed(value: float)
signal rewind_changed(active: bool)

const MAX_BATTERY := 1.0
const DRAIN_PER_SEC := 0.25    # ~4 seconds of pause at full battery
const RECHARGE_PER_SEC := 0.35

var time_paused: bool = false
var rewinding: bool = false
var battery: float = MAX_BATTERY
var glitch: float = 0.0        # 0..1, drives the CRT/VHS shader
var player: Node2D = null      # set by the player on ready
var player_on_floor: bool = false

var _pause_sound: AudioStreamPlayer
var _rewind_sound: AudioStreamPlayer

func _ready() -> void:
	process_priority = -100  # run before rewindables record/apply
	_pause_sound = AudioStreamPlayer.new()
	_pause_sound.stream = load("res://assets/pause.wav")
	add_child(_pause_sound)
	_rewind_sound = AudioStreamPlayer.new()
	_rewind_sound.stream = load("res://assets/rewind.wav")
	add_child(_rewind_sound)

func _physics_process(delta: float) -> void:
	# --- PAUSE toggle (E / touch pause button) ---
	if Input.is_action_just_pressed("time_pause"):
		set_pause(not time_paused)
	# --- REWIND held (Q / Shift / touch rewind button) ---
	var want_rewind := Input.is_action_pressed("rewind") and _any_history()
	if want_rewind != rewinding:
		rewinding = want_rewind
		rewind_changed.emit(rewinding)
		if rewinding:
			_rewind_sound.play()
	# --- Battery ---
	if time_paused:
		battery = maxf(0.0, battery - DRAIN_PER_SEC * delta)
		if battery <= 0.0:
			set_pause(false)
	elif player_on_floor:
		battery = minf(MAX_BATTERY, battery + RECHARGE_PER_SEC * delta)
	battery_changed.emit(battery)
	# --- Glitch amount for the CRT shader ---
	var target := 0.55 if rewinding else 0.0  # softened so the art stays readable; spikes still hit 1.0
	glitch = move_toward(glitch, target, delta * 6.0)

func set_pause(on: bool) -> void:
	if on and battery <= 0.02:
		return
	if on == time_paused:
		return
	time_paused = on
	pause_changed.emit(on)
	_pause_sound.play()

func _any_history() -> bool:
	for n in get_tree().get_nodes_in_group("rewindable"):
		if n.has_history():
			return true
	return false

func clear_buffers() -> void:
	for n in get_tree().get_nodes_in_group("rewindable"):
		n.reset_to_initial()

func spike_glitch() -> void:
	glitch = 1.0
