class_name ArrowTrap
extends Rewindable
## فخ سهام: يطلق سهماً كل فترة. المؤقّت نفسه مسجَّل في الترجيع ويتجمّد بالإيقاف.

var interval := 1.7
var arrow_speed := -190.0
var _timer := 0.0
var _arrows: Array = []

func setup(p_interval: float, p_speed: float, arrows: Array) -> void:
	interval = p_interval
	arrow_speed = p_speed
	_arrows = arrows

func update_behavior(delta: float) -> void:
	_timer += delta
	if _timer >= interval:
		_timer = 0.0
		for a in _arrows:
			if not a.active:
				a.fire(global_position + Vector2(-10, 0), arrow_speed)
				break

func get_extra_state() -> Variant:
	return _timer

func apply_extra_state(s: Variant) -> void:
	_timer = float(s)

func reset_to_initial() -> void:
	_timer = 0.0
	super.reset_to_initial()
