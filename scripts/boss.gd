class_name Boss
extends Node2D
## حارس التمثال: يضرب بذراع حجرية. أوقف الذراع في منتصف الضربة، تسلّقها، واضرب النواة ×3.

signal defeated
signal slam_landed
signal core_hit

enum Phase { RAISE, SLAM, REST, DEAD }

var hp := 3
var phase: int = Phase.RAISE
var phase_timer := 0.0
var core_invuln := 0.0
var slam_speed := 5.2  # rad/s, increases after each hit

var arm: Rewindable  # BossArm (AnimatableBody2D)
var _core_area: Area2D
var _core_sprite: Sprite2D
var _core_light: PointLight2D
var _body_sprite: Sprite2D
var _hit_sound: AudioStreamPlayer
var _flash := 0.0
var _core_burst: CPUParticles2D
var _slam_dust: CPUParticles2D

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
	_core_light = get_node_or_null("CoreArea/PointLight2D")
	_body_sprite = get_node_or_null("StaticBody2D/Sprite2D")
	# Core-hit spark burst
	_core_burst = CPUParticles2D.new()
	_core_burst.amount = 26
	_core_burst.lifetime = 0.55
	_core_burst.one_shot = true
	_core_burst.explosiveness = 0.95
	_core_burst.direction = Vector2(0, -1)
	_core_burst.spread = 180.0
	_core_burst.gravity = Vector2(0, 220)
	_core_burst.initial_velocity_min = 60.0
	_core_burst.initial_velocity_max = 150.0
	_core_burst.scale_amount_min = 0.7
	_core_burst.scale_amount_max = 1.4
	_core_burst.texture = load("res://assets/spark.png")
	_core_burst.color = Color(1.0, 0.75, 0.3, 1.0)
	_core_burst.emitting = false
	_core_area.add_child(_core_burst)
	# Slam dust burst (repositioned to the fist on impact)
	_slam_dust = CPUParticles2D.new()
	_slam_dust.amount = 22
	_slam_dust.lifetime = 0.6
	_slam_dust.one_shot = true
	_slam_dust.explosiveness = 0.9
	_slam_dust.direction = Vector2(0, -1)
	_slam_dust.spread = 70.0
	_slam_dust.gravity = Vector2(0, 200)
	_slam_dust.initial_velocity_min = 40.0
	_slam_dust.initial_velocity_max = 110.0
	_slam_dust.scale_amount_min = 1.2
	_slam_dust.scale_amount_max = 2.6
	_slam_dust.texture = load("res://assets/dust.png")
	_slam_dust.color = Color(0.8, 0.85, 0.8, 0.8)
	_slam_dust.emitting = false
	add_child(_slam_dust)

func _physics_process(delta: float) -> void:
	if phase == Phase.DEAD:
		# Death: arm crashes down, statue goes dark and still
		arm.rotation = move_toward(arm.rotation, SLAMMED_ROT, delta * 2.0)
		if _body_sprite:
			_body_sprite.modulate = _body_sprite.modulate.lerp(Color(0.45, 0.48, 0.52), delta * 2.0)
		if _core_light:
			_core_light.energy = maxf(0.0, _core_light.energy - delta * 2.0)
		return
	core_invuln = maxf(0.0, core_invuln - delta)
	_flash = maxf(0.0, _flash - delta * 3.0)
	_core_sprite.modulate = Color(1, 1, 1).lerp(Color(2.2, 2.2, 2.2), _flash)
	if _core_light:
		_core_light.energy = lerpf(_core_light.energy, 1.4 + _flash * 2.2, delta * 12.0)
	if _body_sprite:
		var target := Color(0.72, 0.88, 1.12) if TimeSys.time_paused else Color.WHITE
		_body_sprite.modulate = _body_sprite.modulate.lerp(target, delta * 10.0)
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
				_slam_dust.global_position = arm.global_position + Vector2(-88, 30).rotated(arm.rotation)
				_slam_dust.restart()
				slam_landed.emit()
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
	_core_burst.restart()
	core_hit.emit()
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
