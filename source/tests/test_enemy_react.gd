extends RefCounted
## Headless unit tests: EnemyReact (poise stagger, leg knee, suppression, aim threat, wounded), marksman config, squad plan.

func run() -> Array:
	var f: Array = []
	var cfg := EnemyConfig.new()
	var r := EnemyReact.new(cfg)
	# poise: one light hit does not stagger, a beating does
	if r.on_hit(20.0, false, false) != EnemyReact.Stagger.NONE:
		f.append("20 dmg must not stagger")
	if r.on_hit(30.0, false, false) != EnemyReact.Stagger.STUMBLE or not r.staggered():
		f.append("50 dmg in the window must stumble")
	if r.on_hit(80.0, false, false) != EnemyReact.Stagger.NONE:
		f.append("stagger cooldown must block a second stagger")
	for i in 40:
		r.tick(0.1)
	if r.staggered() or r.stagger_kind != EnemyReact.Stagger.NONE:
		f.append("stagger must end")
	# poise drains over time
	var p := EnemyReact.new(cfg)
	p.on_hit(40.0, false, false)
	p.tick(2.0)
	if p.on_hit(10.0, false, false) != EnemyReact.Stagger.NONE:
		f.append("poise must recover between hits")
	# legs weigh more and drop to a knee
	var l := EnemyReact.new(cfg)
	if l.on_hit(30.0, true, false) != EnemyReact.Stagger.KNEE:
		f.append("30 dmg to the legs (x1.6) must buckle the knee")
	# lethal hits never stagger; threshold 0 never staggers
	var z := EnemyReact.new(cfg)
	if z.on_hit(200.0, false, true) != EnemyReact.Stagger.NONE:
		f.append("lethal hit must not stagger")
	var heavy := load("res://game/data/enemies/heavy.tres") as EnemyConfig
	var hr := EnemyReact.new(heavy)
	if hr.on_hit(60.0, false, false) != EnemyReact.Stagger.NONE:
		f.append("heavy must shrug off 60 dmg")
	# suppression: near misses rise it, it decays, resist dampens, spread widens
	var s := EnemyReact.new(cfg)
	s.on_near_miss(0.3)
	s.on_near_miss(0.3)
	if s.suppression < 0.5 or s.spread_mult() <= 1.5 or s.pause_mult() <= 1.2:
		f.append("two close misses must suppress (got %.2f)" % s.suppression)
	s.on_near_miss(5.0)
	if s.near_misses != 2:
		f.append("a far miss must not count")
	s.on_near_miss(0.1)
	if not s.wants_duck() or s.wants_duck():
		f.append("heavy suppression ducks once, then cools down")
	s.tick(10.0)
	if s.suppression > 0.0:
		f.append("suppression must decay")
	var hs := EnemyReact.new(heavy)
	hs.on_near_miss(0.1)
	hs.on_near_miss(0.1)
	hs.on_near_miss(0.1)
	if hs.suppression > 0.3 or hs.wants_duck():
		f.append("heavy resists suppression (got %.2f)" % hs.suppression)
	# geometry
	if not EnemyReact.aimed_at(Vector3.ZERO, Vector3.FORWARD, Vector3(0.3, 0, -20)):
		f.append("aim ray 0.3 m off the chest counts as aimed")
	if EnemyReact.aimed_at(Vector3.ZERO, Vector3.FORWARD, Vector3(2.0, 0, -20)):
		f.append("2 m off is not aimed")
	if EnemyReact.aimed_at(Vector3.ZERO, Vector3.FORWARD, Vector3(0, 0, 20)):
		f.append("behind the camera is not aimed")
	if absf(EnemyReact.miss_distance(Vector3.ZERO, Vector3.FORWARD, 50.0, Vector3(1, 0, -10)) - 1.0) > 0.001:
		f.append("miss distance 1 m")
	if EnemyReact.miss_distance(Vector3.ZERO, Vector3.FORWARD, 5.0, Vector3(1, 0, -10)) != INF:
		f.append("beyond the ray length: INF")
	# rusher evasion only when aimed and not point blank, with cooldown
	var rusher := load("res://game/data/enemies/rusher.tres") as EnemyConfig
	var rr := EnemyReact.new(rusher)
	if rr.want_evade(false, 10.0) or rr.want_evade(true, 2.0):
		f.append("no evade without aim or at point blank")
	if not rr.want_evade(true, 10.0) or rr.want_evade(true, 10.0):
		f.append("evade once when aimed, then cooldown")
	if EnemyReact.new(cfg).want_evade(true, 10.0):
		f.append("riflemen do not evade")
	# wounded
	if r.speed_mult(1.0) != 1.0 or r.speed_mult(0.2) >= 1.0:
		f.append("wounded below 30 % moves slower")
	# marksman: long range, telegraphed laser, never a one-shot (player 100 hp)
	var mk := load("res://game/data/enemies/marksman.tres") as EnemyConfig
	if mk == null or not mk.laser or mk.damage >= 50.0 or mk.preferred_min < 15.0 or mk.telegraph_time < 0.5:
		f.append("marksman config: laser, long range, long tell, no one-shot")
	# squad: a marksman is never sent to flank
	var plan := SquadBoard.plan([{"id": 1, "dist": 10.0, "aggression": 0.5, "role": &"rifleman", "hostile": true},
			{"id": 2, "dist": 30.0, "aggression": 0.9, "role": &"marksman", "hostile": true}], 1.0, 2)
	if plan[2] == SquadBoard.Order.FLANK:
		f.append("marksman must not flank")
	return f
