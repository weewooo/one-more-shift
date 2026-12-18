extends RefCounted
## Headless logic: ammo accounting, reload edge cases, head/body damage.

func _def() -> WeaponDef:
	return load("res://game/data/weapons/revolver.tres")

func run() -> Array:
	var f: Array = []
	var d := _def()
	if d == null:
		return ["revolver.tres failed to load"]
	# fire/ammo accounting
	var s := WeaponState.new(d)
	if s.mag != 6 or s.reserve != 36:
		f.append("initial ammo wrong %d/%d" % [s.mag, s.reserve])
	if not s.try_fire() or s.mag != 5:
		f.append("first shot should consume 1")
	if s.try_fire():
		f.append("cooldown must block immediate second shot")
	s.tick(d.fire_interval + 0.01)
	if not s.try_fire() or s.mag != 4:
		f.append("shot after cooldown failed")
	# empty mag
	for i in 10:
		s.tick(1.0)
		s.try_fire()
	if s.mag != 0:
		f.append("mag should be empty, is %d" % s.mag)
	s.tick(1.0)
	if s.try_fire():
		f.append("empty mag fired")
	# reload moves exactly missing rounds
	if not s.start_reload():
		f.append("reload should start")
	if s.try_fire():
		f.append("firing during reload")
	if s.tick(d.reload_time * 0.5) or s.mag != 0:
		f.append("reload must not finish early / mag unchanged mid-reload")
	if not s.tick(d.reload_time) or s.mag != 6 or s.reserve != 30:
		f.append("reload result wrong %d/%d" % [s.mag, s.reserve])
	# partial reload: 4 in mag, reserve 36 -> only 2 moved
	var p := WeaponState.new(d)
	p.mag = 4
	p.start_reload()
	p.tick(10.0)
	if p.mag != 6 or p.reserve != 34:
		f.append("partial reload wrong %d/%d" % [p.mag, p.reserve])
	# full mag: no reload
	if WeaponState.new(d).start_reload():
		f.append("full mag must not reload")
	# reserve smaller than need
	var r := WeaponState.new(d, 2)
	r.mag = 0
	r.start_reload()
	r.tick(10.0)
	if r.mag != 2 or r.reserve != 0:
		f.append("short reserve reload wrong %d/%d" % [r.mag, r.reserve])
	# no reserve: cannot reload
	if r.start_reload():
		f.append("reload with empty reserve")
	# cancel reload (weapon swap): nothing moves
	var c := WeaponState.new(d)
	c.mag = 1
	c.start_reload()
	c.tick(0.3)   # before the first round goes in (inserts later keep their rounds, see test_gp_wpn_reload)
	c.cancel_reload()
	c.tick(10.0)
	if c.mag != 1 or c.reserve != 36 or c.reloading:
		f.append("cancelled reload changed ammo")
	# reserve cap
	c.add_reserve(999)
	if c.reserve != d.reserve_max:
		f.append("reserve not capped")
	# damage zones
	var head := d.damage_for_zone(WeaponDef.Zone.HEAD)
	var body := d.damage_for_zone(WeaponDef.Zone.BODY)
	if d.spread_hip != 0.0 or d.pellets != 1:
		f.append("revolver must have no spread, 1 pellet")
	var dmg := Damageable.new()
	dmg.max_health = 100.0
	dmg.health = 100.0
	if dmg.take_damage(body) or not dmg.alive:
		f.append("one body shot must not kill 100 hp")
	dmg.reset()
	if not dmg.take_damage(head) or dmg.alive:
		f.append("one head shot must kill 100 hp")
	if head <= body:
		f.append("head must exceed body")
	# hitbox routes damage with zone info
	var tgt := Damageable.new()
	tgt.health = 100.0
	var hb := Hitbox.new()
	hb.zone = WeaponDef.Zone.HEAD
	hb.damageable = tgt
	if not hb.apply_hit(head) or tgt.alive:
		f.append("hitbox apply_hit head failed")
	for n in [dmg, tgt, hb]:
		n.free()
	return f
