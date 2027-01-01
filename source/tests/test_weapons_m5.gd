extends RefCounted
## Headless logic for M5 weapons: defs, auto fire rate, mag reload ammo, recoil pattern, spread, falloff, loadout round trip.

const IDS: Array[StringName] = [&"revolver", &"smg", &"ar", &"pump", &"sniper"]

func run() -> Array:
	var f: Array = []
	for id in IDS:
		var d := load("res://game/data/weapons/%s.tres" % id) as WeaponDef
		if d == null:
			f.append("%s failed to load" % id)
			continue
		if d.id != id or d.fire_interval <= 0.0 or d.mag_size <= 0 or d.reserve_max < d.mag_size or d.damage <= 0.0:
			f.append("%s invalid basics" % id)
		if not Sfx.exists(StringName(String(d.sound) + "_shot")) or (d.sound != &"revolver" and not Sfx.exists(StringName(String(d.sound) + "_dry"))):
			f.append("%s shot/dry sound missing" % id)
		if d.damage_at(WeaponDef.Zone.HEAD, 0.0) < d.damage_at(WeaponDef.Zone.BODY, 0.0):
			f.append("%s head < body" % id)
		var prev := 99999.0
		for dist in [0.0, 5.0, 15.0, 30.0, 60.0, 120.0, 300.0]:
			var v := d.damage_at(WeaponDef.Zone.BODY, dist)
			if v > prev + 0.0001 or v <= 0.0:
				f.append("%s falloff not monotonic at %.0f" % [id, dist])
			prev = v
	var rev := load("res://game/data/weapons/revolver.tres") as WeaponDef
	var smg := load("res://game/data/weapons/smg.tres") as WeaponDef
	var ar := load("res://game/data/weapons/ar.tres") as WeaponDef
	var sn := load("res://game/data/weapons/sniper.tres") as WeaponDef
	if rev.auto or rev.base_spread(true) != 0.0 or rev.base_spread(false) != 0.0 or rev.spread_for(true, 8.0, 1.0) != 0.0 or rev.falloff_mult(500.0) != 1.0:
		f.append("revolver must stay spread-free/no falloff")
	if not smg.auto or not ar.auto or sn.auto:
		f.append("auto flags wrong")
	# auto fire rate: simulate 1 s of holding the trigger
	for d: WeaponDef in [smg, ar]:
		var s := WeaponState.new(d)
		var shots := 0
		var t := 0.0
		while t < 1.0:
			if s.try_fire():
				shots += 1
			s.tick(1.0 / 60.0)
			t += 1.0 / 60.0
		var rpm: float = 60.0 / d.fire_interval
		if absf(shots - rpm / 60.0) > 2.5:
			f.append("%s fired %d shots in 1 s (rpm %.0f)" % [d.id, shots, rpm])
	if 60.0 / smg.fire_interval < 800.0 or 60.0 / ar.fire_interval > 700.0:
		f.append("rpm out of design range")
	# mag reload with partial reserve and empty-extra
	var m := WeaponState.new(smg, 10)
	m.mag = 0
	m.start_reload()
	if absf(m.reload_total - (smg.reload_time + smg.reload_empty_extra)) > 0.001:
		f.append("empty reload should take the extra time")
	m.tick(10.0)
	if m.mag != 10 or m.reserve != 0:
		f.append("partial reserve reload wrong %d/%d" % [m.mag, m.reserve])
	var m2 := WeaponState.new(ar, 90)
	m2.mag = 12
	m2.start_reload()
	if absf(m2.reload_total - ar.reload_time) > 0.001:
		f.append("non-empty reload must not add extra")
	m2.tick(10.0)
	if m2.mag != 30 or m2.reserve != 72:
		f.append("mag reload wrong %d/%d" % [m2.mag, m2.reserve])
	# recoil pattern: deterministic, bounded, always upwards. Its shape is the rhythm of the gun and settles at the cap.
	for d: WeaponDef in [smg, ar]:
		var feel := d.feel
		var widest := absf(d.recoil_yaw_drift) * d.recoil_pattern_max_shots
		for q in feel.side_path:
			widest = maxf(widest, absf(d.recoil_yaw_drift) * d.recoil_pattern_max_shots + absf(q))
		for n in 40:
			var r := d.recoil_for(n, false)
			var want := d.recoil_pitch * feel.rhythm_at(n, false) + d.recoil_climb * mini(n, d.recoil_pattern_max_shots)
			if r.x <= 0.0 or r.x > 3.0 or absf(r.x - want) > 0.0001 or absf(r.y) > widest + 0.0001:
				f.append("%s recoil out of its pattern at %d: %s" % [d.id, n, r])
		if d.recoil_for(5, true).x >= d.recoil_for(5, false).x:
			f.append("%s ADS must reduce recoil" % d.id)
		if d.recoil_for(3, false) != d.recoil_for(3, false):
			f.append("recoil not deterministic")
		if feel.rhythm.size() > d.recoil_pattern_max_shots or not is_equal_approx(d.recoil_for(100, false).x, d.recoil_for(d.recoil_pattern_max_shots, false).x):
			f.append("%s pattern cap broken" % d.id)
	# spread: ADS tighter than hip, moving worse, bloom capped
	for weapon in [ar, smg, sn]:
		if weapon.spread_for(true, 12.0, 0.0) != 0.0:
			f.append("moving ADS first shot must follow the sight")
	if ar.spread_for(true, 8.0, 0.0, 1) <= 0.0 or smg.spread_for(true, 8.0, 0.0, 1) <= 0.0:
		f.append("automatic follow-up shots must retain spread even after bloom decays")
	if ar.spread_for(true, 0.0, 0.0) >= ar.spread_for(false, 0.0, 0.0):
		f.append("AR ADS should be tighter")
	if smg.spread_for(false, 8.0, 0.0) <= smg.spread_for(false, 0.0, 0.0):
		f.append("moving should add spread")
	if smg.spread_for(false, 0.0, 99.0) > smg.spread_hip + smg.spread_bloom_max + 0.0001:
		f.append("bloom must be capped")
	if sn.spread_for(true, 0.0, 0.0) != 0.0 or sn.spread_for(false, 0.0, 0.0) <= 0.5:
		f.append("sniper spread: ADS exact, hip loose")
	# fov / scope
	sn.optic = &"scope"
	if absf(sn.ads_fov() - sn.scope_fov_scale) > 0.0001 or not sn.is_scoped():
		f.append("scope fov")
	sn.optic = &"red_dot"
	if absf(sn.ads_fov() - sn.ads_fov_scale) > 0.0001:
		f.append("red dot fov")
	if sn.fire_interval < 1.1 or sn.mag_size != 5 or sn.reload_kind != &"rounds":
		f.append("sniper bolt data")
	if smg.reload_kind != &"mag" or ar.reload_kind != &"mag":
		f.append("mag reload kinds")
	# TTK sanity vs enemy hp
	for hp in [65.0, 80.0, 110.0, 185.0]:
		if ceil(hp / sn.damage_for_zone(WeaponDef.Zone.HEAD)) != 1.0:
			f.append("sniper headshot should one-shot hp %.0f" % hp)
	# loadout round trip -> Loadout.defs()
	Loadout.reset(false)
	if not Loadout.set_slots(&"smg", &"sniper") or not Loadout.set_optic(&"sniper", &"red_dot"):
		f.append("loadout set failed")
	var ds := Loadout.defs()
	if ds.size() != 2 or ds[0].id != &"smg" or ds[1].id != &"sniper" or ds[1].optic != &"red_dot":
		f.append("Loadout.defs wrong")
	Loadout.reset(false)
	var d0 := Loadout.defs()
	if d0[0].id != &"revolver" or d0[1].id != &"pump":
		f.append("Loadout reset should give revolver+pump")
	Loadout.reset()
	# reload sound mapping
	if WeaponState.reload_sound(&"revolver", &"insert") != &"revolver_reload_insert" or WeaponState.reload_sound(&"smg", &"mag_out") != &"smg_mag_out" \
			or WeaponState.reload_sound(&"sniper", &"bolt_open") != &"sniper_bolt_open" or WeaponState.reload_sound(&"sniper", &"insert_round") != &"sniper_round_insert":
		f.append("reload sound mapping")
	return f
