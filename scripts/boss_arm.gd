class_name BossArm
extends Rewindable
## ذراع التمثال: جسم صلب قابل للترجيع؛ تسجّل دورانها وحالة الزعيم معاً.

var boss: Boss

func _ready() -> void:
	boss = get_parent() as Boss
	super._ready()

func get_extra_state() -> Variant:
	if boss:
		return [boss.phase, boss.phase_timer]
	return null

func apply_extra_state(s: Variant) -> void:
	if boss and s is Array and s.size() == 2:
		boss.phase = int(s[0])
		boss.phase_timer = float(s[1])

func reset_to_initial() -> void:
	if boss:
		boss.phase = Boss.Phase.RAISE
		boss.phase_timer = 0.0
	super.reset_to_initial()
