extends RefCounted
## A pickup or award during a reload cannot retroactively add insert events.

func run() -> Array:
	var f: Array = []
	for id in Loadout.WEAPONS:
		var d := Loadout.def_for(id)
		if id in [&"revolver", &"pump"]:
			# Measure the first actionable physics tick, not only the target duration.
			for missing in [1, 2, d.mag_size]:
				var clock := WeaponState.new(d)
				clock.mag -= missing
				var reserve := clock.reserve
				var target := 1.1 + float(missing) * (1.1 / 6.0 if id == &"revolver" else 1.3 / 4.0)
				var frames := 0
				clock.start_reload()
				while clock.reloading and frames < 480:
					clock.tick(1.0 / 120.0)
					frames += 1
				var actual := frames / 120.0
				print("RELOAD CLOCK %s rounds=%d target=%.4f actual=%.4f ticks=%d" % [id, missing, target, actual, frames])
				if actual < target - 0.00001 or actual > target + 1.0 / 120.0 + 0.00001:
					f.append("%s timed reload drift at %d rounds" % [id, missing])
				if not clock.can_fire() or clock.mag != d.mag_size or clock.reserve != reserve - missing:
					f.append("%s timed reload lost ammunition or did not unlock fire" % id)
			var pair := WeaponState.new(d)
			pair.mag -= 2
			pair.start_reload()
			var expected := 1.46666667 if id == &"revolver" else 1.75
			if pair.reload_rounds != 2 or not is_equal_approx(pair.reload_total, expected):
				f.append("%s two-round duration %s" % [id, pair.reload_total])
			pair.tick(expected - 0.05)
			if pair.cancel_reload() != 2:
				f.append("%s two inserts were not retained" % id)
			pair.mag = 0
			pair.start_reload()
			if not is_equal_approx(pair.reload_total, d.reload_time):
				f.append("%s full reload duration changed" % id)
		for cancel in [true, false]:
			var s := WeaponState.new(d, 1)
			s.mag = 0
			s.start_reload()
			s.tick(s.reload_total - 0.05)
			s.add_reserve(d.mag_size)
			if cancel:
				s.cancel_reload()
			else:
				s.tick(0.1)
			if s.mag != 1 or s.reserve != d.mag_size:
				f.append("%s changed the original one-round plan on %s" % [id, "cancel" if cancel else "finish"])
			s.start_reload()
			s.tick(s.reload_total + 0.1)
			if s.mag != d.mag_size or s.reserve != 1:
				f.append("%s lost picked-up rounds on the next reload" % id)
	return f
