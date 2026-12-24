extends RefCounted
## GP-WPN: reload cancel keeps what was loaded, crosshair ADS fade, SMG/pump feel tuning.

func _state(id: String, mag: int, reserve: int) -> WeaponState:
	var d := load("res://game/data/weapons/%s.tres" % id) as WeaponDef
	var s := WeaponState.new(d)
	s.mag = mag
	s.reserve = reserve
	return s

func run() -> Array:
	var f: Array = []
	# --- per-round (pump): three inserts happened, cancel keeps exactly three
	var p := _state("pump", 0, 20)
	p.start_reload()
	var plan := WeaponState.reload_plan(p.def.reload_time, 4)
	p.tick(plan[3] + 0.01)   # open + 3 inserts passed
	var moved := p.cancel_reload()
	if moved != 3 or p.mag != 3 or p.reserve != 17 or p.reloading:
		f.append("pump cancel after 3 inserts: moved=%d mag=%d reserve=%d" % [moved, p.mag, p.reserve])
	# before the first insert: nothing
	var p2 := _state("pump", 1, 20)
	p2.start_reload()
	p2.tick(0.2)
	if p2.cancel_gain() != 0 or p2.cancel_reload() != 0 or p2.mag != 1 or p2.reserve != 20:
		f.append("pump cancel before first insert must keep ammo")
	# cannot load more than the reserve holds
	var p3 := _state("pump", 0, 2)
	p3.start_reload()
	p3.tick(10.0 * 0.0 + p3.reload_total - 0.05)
	if p3.cancel_gain() > 2:
		f.append("cancel gain exceeds reserve")
	# --- revolver loads per round too
	var r := _state("revolver", 0, 36)
	r.start_reload()
	var rplan := WeaponState.reload_plan(r.def.reload_time, 6)
	r.tick(rplan[2] + 0.01)
	r.cancel_reload()
	if r.mag != 2 or r.reserve != 34:
		f.append("revolver cancel after 2 inserts: mag=%d reserve=%d" % [r.mag, r.reserve])
	# --- magazine weapon: before mag-in keeps old count, after counts as done
	var a := _state("smg", 10, 100)
	a.start_reload()
	a.tick(a.def.reload_time * 0.3)
	if a.cancel_gain() != 0:
		f.append("smg cancel before mag in must gain nothing")
	a.cancel_reload()
	if a.mag != 10 or a.reserve != 100:
		f.append("smg early cancel changed ammo")
	a.start_reload()
	a.tick(a.def.reload_time * 0.7)
	a.cancel_reload()
	if a.mag != a.def.mag_size or a.reserve != 100 - (a.def.mag_size - 10):
		f.append("smg late cancel must count as done: mag=%d reserve=%d" % [a.mag, a.reserve])
	# not reloading: no gain
	if _state("smg", 5, 50).cancel_gain() != 0:
		f.append("cancel_gain without a reload")
	# --- crosshair fades while ADS
	var cfg := {&"crosshair_style": 0, &"crosshair_opacity": 1.0}
	CrosshairPainter.ads_fade = 0.0
	var hip := CrosshairPainter.shapes(cfg, Vector2.ZERO)
	CrosshairPainter.ads_fade = 1.0
	var ads := CrosshairPainter.shapes(cfg, Vector2.ZERO)
	CrosshairPainter.ads_fade = 0.5
	var half := CrosshairPainter.shapes(cfg, Vector2.ZERO)
	CrosshairPainter.ads_fade = 0.0
	if hip.is_empty() or not ads.is_empty():
		f.append("crosshair must be hidden at full ADS fade and drawn in hipfire")
	if half.is_empty() or absf(float(half[half.size() - 1]["col"].a) - 0.5) > 0.01:
		f.append("crosshair half fade alpha wrong")
	# --- feel tuning
	var smg := load("res://game/data/weapons/smg.tres") as WeaponDef
	var side := smg.recoil_yaw   # random part plus the fixed path of the gun
	for q in smg.feel.side_path:
		side = maxf(side, smg.recoil_yaw + absf(q))
	if smg.recoil_pitch < 0.8 or side < 0.2 or smg.recoil_recovery <= 0.0:
		f.append("smg recoil not noticeable")
	var pump := load("res://game/data/weapons/pump.tres") as WeaponDef
	if pump.fov_punch <= 0.0 or pump.knock_speed <= 0.0 or pump.recoil_pitch < 5.0:
		f.append("pump feel (fov punch / knockback / kick) not set")
	if pump.pellets != 10 or pump.core_radius != 0.30 or pump.spread_hip != 2.2:
		f.append("pump pellet pattern must stay as tuned")
	return f
