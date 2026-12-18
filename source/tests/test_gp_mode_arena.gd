extends RefCounted
## Arena roguelike: pool/roll determinism, modifiers, quota, room picking, unlock (pure, headless).

func run() -> Array:
	var f: Array = []
	# modifiers neutral vs arena defaults
	var n := RunModifiers.new_neutral()
	if not n.regen_enabled or n.ammo_drop_mult != 1.0:
		f.append("neutral modifiers must be neutral")
	var m := RunModifiers.new()
	if m.regen_enabled or m.ammo_drop_mult >= 1.0 or m.health_drop_mult >= 1.0:
		f.append("arena defaults must be scarce / no regen")
	# every pool entry applies and stacks until max
	for o in UpgradePool.POOL:
		var mm := RunModifiers.new()
		var fx := UpgradePool.apply(o["id"], mm)
		if fx.has("unknown"):
			f.append("pool id not handled: %s" % o["id"])
		if mm.count(o["id"]) != 1:
			f.append("taken not recorded: %s" % o["id"])
	if not UpgradePool.apply(&"nope", m).has("unknown"):
		f.append("unknown id must report unknown")
	# roll: 3 distinct, deterministic, respects max stacks
	var r1 := RandomNumberGenerator.new()
	r1.seed = 42
	var r2 := RandomNumberGenerator.new()
	r2.seed = 42
	var a := UpgradePool.roll(r1, RunModifiers.new(), 3)
	var b := UpgradePool.roll(r2, RunModifiers.new(), 3)
	if a.size() != 3 or str(a) != str(b):
		f.append("roll must give 3 deterministic options")
	var ids := {}
	for o in a:
		ids[o["id"]] = true
	if ids.size() != 3:
		f.append("roll options must be distinct")
	var kinds := {}
	for o in a:
		kinds[o["kind"]] = true
	if kinds.size() != 3:
		f.append("roll should vary kinds")
	var capped := RunModifiers.new()
	for i in 99:
		capped.taken.append(&"super_kick")
	for i in 20:
		var rr := RandomNumberGenerator.new()
		rr.seed = i
		for o in UpgradePool.roll(rr, capped, 3):
			if o["id"] == &"super_kick":
				f.append("maxed upgrade must leave the pool")
				break
	# effects
	var e := RunModifiers.new()
	UpgradePool.apply(&"dmg", e)
	UpgradePool.apply(&"super_kick", e)
	UpgradePool.apply(&"regen_on", e)
	if not is_equal_approx(e.damage_mult, 1.15) or e.super_kick_charges != 2 or not e.regen_enabled or e.damage_taken_mult <= 1.0:
		f.append("apply effects wrong")
	if not UpgradePool.apply(&"heal_now", e).has("heal"):
		f.append("heal_now must return heal effect")
	# waves
	if ArenaRun.quota(1) != 5 or ArenaRun.quota(2) <= ArenaRun.quota(1) or ArenaRun.quota(99) != 30:
		f.append("quota curve")
	# room picking: deterministic, avoids recent, eligible only
	var defs := ChunkLibrary.all()
	var elig := ArenaRun.eligible(defs)
	if elig.size() < 3:
		f.append("need >= 3 eligible arena rooms, got %d" % elig.size())
	else:
		var p1 := ArenaRun.pick_room(defs, 1234, 3)
		var p2 := ArenaRun.pick_room(defs, 1234, 3)
		if p1 == null or p1 != p2:
			f.append("pick_room not deterministic")
		var seen := {}
		for w in range(1, 25):
			seen[ArenaRun.pick_room(defs, 99, w).id] = true
		if seen.size() < 3:
			f.append("rooms should vary across waves, got %d kinds" % seen.size())
		var last := ArenaRun.pick_room(defs, 5, 1)
		for w in range(2, 12):
			var nx := ArenaRun.pick_room(defs, 5, w, [last.id])
			if elig.size() > 1 and nx.id == last.id:
				f.append("recent room repeated")
			last = nx
	# unlock
	var rec := RunRecords.new_records()
	if ArenaUnlock.is_unlocked_in(rec):
		f.append("fresh profile must be locked")
	rec["best"]["room"] = ArenaUnlock.ROOMS_NEEDED
	if not ArenaUnlock.is_unlocked_in(rec):
		f.append("unlock at ROOMS_NEEDED")
	if ArenaUnlock.is_arena_unlocked("user://__no_such_records.cfg"):
		f.append("missing file must be locked")
	return f
