extends RefCounted
## Headless logic for T1.9: jump buffer/coyote/height, air control, ammo flow + refill, health regen, sfx files.

const DT := 1.0 / 120.0

func _tuning() -> MovementTuning:
	return load("res://game/data/default_movement.tres")

func _loco() -> Locomotion:
	var l := Locomotion.new()
	l.tuning = _tuning()
	return l

func run() -> Array:
	var f: Array = []
	var t := _tuning()
	# --- jump height: 1.2 m boxes easy, 1.8 m not reachable with a single jump
	var apex := t.jump_velocity * t.jump_velocity / (2.0 * t.gravity)
	if apex < 1.45 or apex > 1.75:
		f.append("single-jump apex %.2f m should be 1.45..1.75" % apex)
	var v := Vector3.ZERO
	var y := 0.0
	var peak := 0.0
	v = Locomotion.step_velocity(v, true, Vector3.ZERO, 0.0, true, t, DT)
	for i in 240:
		y += v.y * DT
		peak = maxf(peak, y)
		v = Locomotion.step_velocity(v, false, Vector3.ZERO, 0.0, false, t, DT)
	if peak < 1.45 or peak > 1.75:
		f.append("simulated jump peak %.2f" % peak)
	# --- coyote time + buffer (pure timers on Locomotion)
	var l := _loco()
	for i in 10:
		l.update_jump_timers(true, false, false, true, DT)
	if not l.update_jump_timers(false, true, false, true, DT):
		f.append("coyote: jump right after leaving the floor must work")
	l.free()
	l = _loco()
	l.update_jump_timers(true, false, false, true, DT)
	var late := false
	for i in int((t.coyote_time + 0.05) / DT):
		late = l.update_jump_timers(false, false, false, true, DT)
	if l.update_jump_timers(false, true, false, true, DT) or late:
		f.append("coyote: jump after coyote_time must NOT work")
	l.free()
	l = _loco()
	l.update_jump_timers(true, false, false, true, DT)
	var doubled := l.update_jump_timers(true, true, false, true, DT)
	if not doubled or l.update_jump_timers(false, true, false, true, DT):
		f.append("no mid-air second jump (needs fresh coyote)")
	# buffer: press 0.08 s before landing -> jumps on landing; 0.3 s before -> does not
	l.free()
	l = _loco()
	l.update_jump_timers(false, true, false, true, DT)
	var fired := false
	for i in int(0.08 / DT):
		fired = l.update_jump_timers(false, false, false, true, DT) or fired
	if fired or not l.update_jump_timers(true, false, false, true, DT):
		f.append("buffer: press shortly before landing must jump on landing")
	l.free()
	l = _loco()
	l.update_jump_timers(false, true, false, true, DT)
	for i in int(0.3 / DT):
		l.update_jump_timers(false, false, false, true, DT)
	if l.update_jump_timers(true, false, false, true, DT):
		f.append("buffer: stale press must not jump")
	# crouch blocks jump, held bhop works only on floor
	l.free()
	l = _loco()
	if l.update_jump_timers(true, true, true, false, DT):
		f.append("jump while blocked (crouch) must not fire")
	l.free()
	l = _loco()
	if not l.update_jump_timers(true, false, true, true, DT):
		f.append("auto-bhop: held jump on floor should jump")
	l.free()
	# --- air control: strong direction change, no runaway
	var ws := t.sprint_speed
	var a := Vector3(0, 3.0, -ws)
	var right := Vector3.RIGHT
	for i in int(0.4 / DT):
		a = Locomotion.step_velocity(a, false, right, ws, false, t, DT)
	var ang := rad_to_deg(Vector3(a.x, 0, a.z).angle_to(Vector3(0, 0, -1)))
	if ang < 45.0:
		f.append("air direction change too weak: %.0f deg in 0.4 s" % ang)
	for i in 1200:
		var wish := Vector3(1, 0, -1).normalized() if (i / 60) % 2 == 0 else Vector3(-1, 0, -1).normalized()
		a = Locomotion.step_velocity(a, false, wish, ws, false, t, DT)
		a.y = 3.0
	if Vector3(a.x, 0, a.z).length() > t.air_speed_limit + 0.01:
		f.append("air strafing runaway: %.2f m/s" % Vector3(a.x, 0, a.z).length())
	var mom := Vector3(0, 0, -6.0)
	var m2 := Locomotion.step_velocity(mom, false, Vector3.ZERO, 0.0, false, t, DT)
	if absf(m2.z + 6.0) > 0.001:
		f.append("no input in air must keep momentum")
	# --- ammo: whole mag + reserve, refill, sane
	var d: WeaponDef = load("res://game/data/weapons/revolver.tres")
	var s := WeaponState.new(d)
	var shots := 0
	for i in 200:
		if s.mag == 0:
			s.start_reload()
			s.tick(10.0)
		s.tick(1.0)
		if s.try_fire():
			shots += 1
	if shots != d.mag_size + d.reserve_max:
		f.append("expected %d shots from a full start, got %d" % [d.mag_size + d.reserve_max, shots])
	var states: Array[WeaponState] = [s]
	s.tick(1.0)
	if s.try_fire() or s.start_reload():
		f.append("out of ammo must not fire/reload")
	if not AmmoDrop.give(states, 1.0) or s.reserve != d.mag_size:
		f.append("drop gave wrong reserve %d" % s.reserve)
	s.start_reload()
	s.tick(10.0)
	s.tick(1.0)
	if not s.try_fire():
		f.append("cannot shoot after an ammo drop")
	s.reserve = d.reserve_max
	if AmmoDrop.give(states, 1.0):
		f.append("drop on full reserve must report no change")
	# --- health
	var h: HealthTuning = load("res://game/player/default_health.tres")
	if PlayerHealth.regen_step(50.0, 100.0, h.regen_delay - 0.1, h, 1.0) != 50.0:
		f.append("regen before delay")
	var hp := 50.0
	for i in 120:
		hp = PlayerHealth.regen_step(hp, 100.0, h.regen_delay + 1.0, h, DT)
	if absf(hp - (50.0 + h.regen_rate)) > 0.05:
		f.append("regen rate off: %.2f" % hp)
	if PlayerHealth.regen_step(0.0, 100.0, 99.0, h, 1.0) != 0.0 or PlayerHealth.regen_step(99.9, 100.0, 99.0, h, 5.0) != 100.0:
		f.append("regen must not revive and must cap")
	var dm := Damageable.new()
	dm.health = 100.0
	var info := {}
	dm.take_damage(25.0, info)
	if info.get("lethal", true) or dm.health != 75.0:
		f.append("25 dmg should not be lethal / health 75")
	var info2 := {}
	dm.take_damage(500.0, info2)
	if not info2.get("lethal", false) or dm.alive:
		f.append("lethal flag / death")
	dm.free()
	# --- audio files exist for every name
	for base in Sfx.BASE_DB:
		var n := Sfx.variant_count(base)      # of the file really played, a sound may borrow another one
		for i in maxi(n, 1):
			if not ResourceLoader.exists(Sfx.stream_path(base, i + 1)):
				f.append("missing sfx file %s" % Sfx.stream_path(base, i + 1))
	var last := 0
	for i in 40:
		var idx := Sfx.pick_index(&"footstep_concrete", randi())
		if idx == last:
			f.append("footstep variation repeated")
			break
		last = idx
	return f
