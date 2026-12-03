class_name Boss
extends Node2D
## حارس التمثال: يضرب بذراع حجرية. أوقف الذراع في منتصف الضربة، تسلّقها، واضرب النواة ×3.

signal defeated

enum Phase { RAISE, SLAM, REST, DEAD }

var hp := 3
var phase: int = Phase.RAISE
var phase_timer := 0.0
var core_invuln := 0.0
var slam_speed := 5.2  # rad/s, increases after each hit

var arm: Rewindable  # BossArm (AnimatableBody2D)
var _core_area: Area2D
var _core_sprite: Sprite2D
var _hit_sound: AudioStreamPlayer
var _flash := 0.0

const RAISED_ROT := -1.15   # arm up
const SLAMMED_ROT := 0.12   # arm down on the ground

func _ready() -> void:
	arm = get_node("Arm")
	_core_area = get_node("CoreArea")
	_core_sprite = get_node("CoreArea/CoreSprite")
	_hit_sound = AudioStreamPlayer.new()
	_hit_sound.stream = load("res://assets/hit.wav")
	add_child(_hit_sound)
	_core_area.body_entered.connect(_on_core_body)

func _physics_process(delta: float) -> void:
	if phase == Phase.DEAD:
		return
	core_invuln = maxf(0.0, core_invuln - delta)
	_flash = maxf(0.0, _flash - delta * 3.0)
	_core_sprite.modulate = Color(1, 1, 1).lerp(Color(2.2, 2.2, 2.2), _flash)
	if TimeSys.time_paused or TimeSys.rewinding:
		return  # frozen in time: the arm hangs mid-slam, climbable
	match phase:
		Phase.RAISE:
			arm.rotation = move_toward(arm.rotation, RAISED_ROT, delta * 1.6)
			if is_equal_approx(arm.rotation, RAISED_ROT):
				phase_timer += delta
				if phase_timer >= 0.55:
					phase = Phase.SLAM
					phase_timer = 0.0
		Phase.SLAM:
			arm.rotation = move_toward(arm.rotation, SLAMMED_ROT, delta * slam_speed)
			if is_equal_approx(arm.rotation, SLAMMED_ROT):
				phase = Phase.REST
				phase_timer = 0.0
				TimeSys.spike_glitch()
		Phase.REST:
			phase_timer += delta
			if phase_timer >= 2.6:
				phase = Phase.RAISE
				phase_timer = 0.0

func _on_core_body(body: Node2D) -> void:
	if body is Player:
		hit_core(body)

## Returns true if the hit registered. Core is hittable while the arm rests or time is paused.
func hit_core(player: Player = null) -> bool:
	if phase == Phase.DEAD or core_invuln > 0.0:
		return false
	var vulnerable := phase == Phase.REST or TimeSys.time_paused
	if not vulnerable:
		return false
	hp -= 1
	core_invuln = 1.6
	_flash = 1.0
	_hit_sound.play()
	slam_speed += 0.9
	if player:
		player.velocity = Vector2(-170.0, -260.0)  # knocked back off the statue
	if hp <= 0:
		phase = Phase.DEAD
		defeated.emit()
	else:
		phase = Phase.RAISE
		phase_timer = 0.0
	return true
