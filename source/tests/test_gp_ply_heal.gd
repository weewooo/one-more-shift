extends RefCounted
## Regression for the former heal slot, now a grenade. Regeneration remains passive.

const GrenadeAbilityScript := preload("res://game/player/grenade_ability.gd")

func run() -> Array:
	var f: Array = []
	var h: HealthTuning = load("res://game/player/default_health.tres")
	var a := GrenadeAbilityScript.new()
	var ticks: Array = []
	a.cooldown_tick.connect(func(r: float, total: float) -> void: ticks.append([r, total]))
	a.tick(0.01)
	a.tick(0.01)
	if ticks != [[0.0, 12.0]]:
		f.append("grenade must announce ready exactly once")
	if a.try_throw() or not a.is_ready():
		f.append("a detached grenade cannot use its charge")
	ticks.clear()
	a.cooldown_left = a.COOLDOWN
	for i in 50:
		a.tick(0.02)
	a.interrupt()
	if not is_equal_approx(a.cooldown_left, 11.0) or a.is_ready():
		f.append("interrupt must preserve grenade cooldown")
	var n := 0
	while a.cooldown_left > 0.0 and n < 700:
		a.tick(0.02)
		n += 1
	if absf(1.0 + n * 0.02 - 12.0) > 0.025 or not a.is_ready():
		f.append("grenade did not recharge after twelve seconds")
	if ticks.size() < 120 or ticks.size() > 121 or ticks[-1] != [0.0, 12.0]:
		f.append("grenade must publish ten ticks per second and finish at zero")
	var previous := 12.0
	for tick in ticks:
		if tick[0] >= previous or tick[0] < 0.0 or tick[1] != 12.0:
			f.append("invalid grenade cooldown tick %s" % [tick])
			break
		previous = tick[0]
	a.cooldown_left = 3.0
	a.reset()
	if not a.is_ready() or a.projectile != null:
		f.append("fresh run retained a grenade or cooldown")
	a.free()
	if h.regen_rate <= 0.0 or h.regen_rate >= 15.0 or h.regen_delay < 5.0:
		f.append("passive regeneration tuning out of range")
	if PlayerHealth.regen_step(20.0, h.max_health, h.regen_delay - 0.01, h, 1.0) != 20.0:
		f.append("regeneration started before the damage-free delay")
	var healed := PlayerHealth.regen_step(20.0, h.max_health, h.regen_delay, h, 1.0)
	if not is_equal_approx(healed, 20.0 + h.regen_rate):
		f.append("passive regeneration rate mismatch")
	if PlayerHealth.regen_step(0.0, h.max_health, h.regen_delay, h, 1.0) != 0.0:
		f.append("regeneration revived a dead player")
	if PlayerHealth.regen_step(h.max_health - 0.1, h.max_health, h.regen_delay, h, 1.0) != h.max_health:
		f.append("regeneration did not stop at max health")
	return f
