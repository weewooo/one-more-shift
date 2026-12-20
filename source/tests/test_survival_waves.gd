extends RefCounted
## Pure economy samples plus an optional real-scene run via await play(tree).
const Wave := preload("res://game/modes/survival_wave.gd")
const Rise := preload("res://game/modes/survival_rise.gd")

func run() -> Array:
	var failures := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var drops := 0
	for i in 10000:
		if rng.randf() < Wave.TUNE.perk_chance:
			drops += 1
	if drops < 350 or drops > 550:
		failures.append("ordinary perks should remain rare")
	print("SURVIVAL normal rolls=", drops, "/10000")
	failures.append_array(balance())
	return failures

# Standard density. Each trial starts with a full stock weapon and reserve.
# Estimate perfect close-range body hits only, no pickups, perks or shop travel.
# Empty reloads overlap the last trigger cooldown. The first shot is at t=0.
func _estimate(gun: WeaponDef, population: Array[int], hp: Array[float]) -> Dictionary:
	var shots := 0
	for i in population.size():
		shots += population[i] * ceili(hp[i] / (gun.damage * gun.pellets))
	var reloads := maxi(0, ceili(float(shots) / gun.mag_size) - 1)
	var missing := maxi(0, shots - gun.mag_size - gun.reserve_max)
	var refills := ceili(float(missing) / gun.mag_size)
	var seconds := (shots - 1) * gun.fire_interval + reloads * maxf(0.0, gun.reload_time + gun.reload_empty_extra - gun.fire_interval)
	return {"shots": shots, "reloads": reloads, "refills": refills, "seconds": seconds,
			"cost": refills * preload("res://game/world/survival_shop.gd").REFILL}

# The director reserves the first spawn for the elite, then uses encounter
# indices (including the elite) to determine which later spawns are runners.
func _population(wave: int) -> Array[int]:
	var quota := Wave.quota(wave, 1.0)
	var elite := int(Wave.elite_wave(wave))
	var runners := 0
	for i in range(elite, quota):
		runners += int(Wave.runner(wave, i))
	return [quota - elite - runners, runners, elite]

func _health(wave: int) -> Array[float]:
	return [Wave.config(wave, false).max_health, Wave.config(wave, false, true).max_health, Wave.config(wave, true).max_health]

func balance() -> Array:
	var failures := []
	for wave in [1, 5, 10, 30]:
		var population := _population(wave)
		var hp := _health(wave)
		var income := (population[0] + population[1]) * Wave.TUNE.normal_reward + population[2] * Wave.TUNE.elite_reward
		var cost := []
		for id in ["revolver", "pump", "dmr", "lmg"]:
			var gun := load("res://game/data/weapons/%s.tres" % id) as WeaponDef
			cost.append(_estimate(gun, population, hp).cost)
		print("ECONOMY wave=", wave, " revolver/pump/dmr/lmg cost=", cost)
		if cost.max() > income:
			failures.append("guaranteed kills cannot cover refills in wave %d" % wave)
		var low := _estimate(preload("res://game/data/weapons/pistol.tres"), population, hp)
		var high := _estimate(preload("res://game/data/weapons/lmg.tres"), population, hp)
		for level in ["low", "high"]:
			var equipment := low if level == "low" else high
			print("BALANCE wave=", wave, " loadout=", level, " gun=", "pistol" if level == "low" else "lmg",
					" shots=", equipment.shots, " reloads=", equipment.reloads, " refills=", equipment.refills,
					" cost=", equipment.cost, " income=", income, " seconds=", snappedf(equipment.seconds, 0.01))
		if high.seconds >= low.seconds or high.shots > low.shots or high.cost > low.cost:
			failures.append("LMG no longer improves the starter estimate in wave %d" % wave)
		if wave == 1 and (low.shots != 8 or low.reloads != 0 or low.cost != 0):
			failures.append("opening four walkers should take eight pistol body hits")
		if wave == 30 and (low.refills <= high.refills or high.refills <= 0):
			failures.append("late-round ammo pressure missing from the loadout comparison")
	return failures

func play(tree: SceneTree, include_late := false, flow: InputSource = null) -> Array:
	var failures := []
	tree.set_meta(Wave.META, true)
	ArenaRun.begin(tree, 42)
	var scene := load("res://game/world/enemy_arena.tscn") as PackedScene
	var arena := scene.instantiate() as EnemyArena
	tree.root.add_child(arena)
	tree.current_scene = arena
	var run := arena.rogue
	run.set_physics_process(false)
	await tree.process_frame
	await tree.physics_frame
	var room := run._room_node
	if run._breach.windows.size() != 6:
		failures.append("expected six entry barricades")
	for opening in run._breach.windows:
		if opening.gate.boards != 3 or not opening.gate.find_children("*", "CollisionObject3D", true, false).is_empty():
			failures.append("missing boards or phantom window collision")
	var expected := Wave.TUNE.wallet
	var spent := 0
	var seen := {}
	var perks := 0
	var max_ammo := 0
	var choices := 0
	var runners := 0
	var rises := 0
	var holder: Node = run._player.weapon_holder
	if holder.states.size() != 1 or holder.states[0].def.id != &"pistol" or holder.states[0].mag != 12 or holder.states[0].reserve != 36 or run.score != 0:
		failures.append("starter inventory or score")
	if flow == null:
		holder.survival_buy(Loadout.def_for(&"smg"))
	for wave in range(1, 11):
		var peak := 0
		var elapsed := 0.0
		var bosses := 0
		var rest := run._break_left
		run._physics_process(rest)
		var quota := Wave.quota(wave, 1.0)
		if wave > 1 and rest < Wave.TUNE.respite_seconds:
			failures.append("short intermission")
		if run.wave != wave or run._quota != quota or run._room_node != room:
			failures.append("wave or room mismatch")
			break
		# Advance the wave director faster than real time. Allow actor setup, physics
		# and deletion each step. Kill through Damageable, never edit quota or score.
		for tick in 500:
			await tree.physics_frame
			var hatches := {}
			for entry: Dictionary in run._breach.pending:
				if entry.get("kind") == &"rise":
					hatches[entry.inside] = entry
			run._physics_process(0.25)
			elapsed += 0.25
			if run.state == ArenaRun.State.TRANSITION:
				break
			var living: Array = []
			for e in tree.get_nodes_in_group(&"enemy"):
				if e.is_queued_for_deletion() or e.is_dead():
					continue
				living.append(e)
				if not seen.has(e.get_instance_id()):
					seen[e.get_instance_id()] = true
					if e.config.weapon != &"claws" or e.config.fire_range > 0 or e.config.drop_weapon:
						failures.append("armed zombie")
					if e.is_rising():
						rises += 1
						var hatch: Dictionary = hatches.get(e.home, {})
						if hatch.is_empty() or hatch.due > run._breach.elapsed or not Rise.eligible(wave, hatch.encounter_index):
							failures.append("unannounced, early or ineligible hatch in wave %d" % wave)
						if e.variant != &"infected" or not Rise.safe_distance(run._player.global_position, e.home):
							failures.append("unsafe hatch or special infected in wave %d" % wave)
					elif not e.is_entering_window():
						failures.append("spawn without window or hatch entry")
					if e.variant == &"infected_elite":
						bosses += 1
					elif e.variant == &"infected_runner":
						runners += 1
					elif e.variant != &"infected":
						failures.append("non-infected spawn")
			peak = maxi(peak, living.size())
			if not living.is_empty() and (elapsed > 6.0 or living.size() == Wave.limit(wave)):
				var victim: Rifleman = living[0]
				victim.damageable.take_damage(9999, {"source": "kick"})
				victim.queue_free()
				if is_instance_valid(run._perk) and not run._perk.is_queued_for_deletion():
					perks += 1
					if is_instance_valid(run._perk.alternate):
						choices += 1
						if run._perk.option.id == run._perk.alternate.option.id:
							failures.append("duplicate options")
					run._perk.queue_free()
				if is_instance_valid(run._max_ammo) and not run._max_ammo.is_queued_for_deletion():
					max_ammo += 1
					for gun in holder.states:
						gun.mag = 0
						gun.reserve = 0
					var old: Vector3 = run._player.global_position
					run._player.global_position = run._max_ammo.global_position
					run._horde_tick(0.01)
					run._player.global_position = old
					for gun in holder.states:
						if gun.mag != 0 or gun.reserve != gun.def.reserve_max:
							failures.append("MAX AMMO incomplete")
		expected += quota * Wave.TUNE.normal_reward + bosses * (Wave.TUNE.elite_reward - Wave.TUNE.normal_reward)
		print("WAVE ", wave, " quota=", quota, " kills=", run.kills, " peak=", peak, " elapsed=", elapsed, " rest=", rest, " elite=", bosses, " points=", run.points, " tokens=", perks)
		if run.wave != wave + 1 or run.kills != quota or peak > Wave.limit(wave) or bosses != int(Wave.elite_wave(wave)) or run.points != expected - spent or run.score != expected - Wave.TUNE.wallet or tree.paused:
			failures.append("wave %d counters, elite, points or pause" % wave)
			break
		if flow != null and wave in [1, 2, 6, 7, 8, 10]:
			var remaining := run._break_left
			var issues: Array = await flow.call("visit", run, wave)
			failures.append_array(issues)
			spent += int({1: 300, 2: 400, 6: 1650, 7: 0, 8: 2500, 10: 5000}[wave])
			if run.wave != wave + 1 or run.state != ArenaRun.State.TRANSITION or run._break_left != remaining:
				failures.append("Shopping advanced the controlled intermission after wave %d" % wave)
			if run.points != expected - spent or run.score != expected - Wave.TUNE.wallet:
				failures.append("Shopping changed score or double-billed after wave %d" % wave)
			if not issues.is_empty():
				break
	var broken := 0
	for opening in run._breach.windows:
		if opening.gate.boards == 0:
			broken += 1
	if broken != 6:
		failures.append("not all occupied windows broke their boards")
	print("SURVIVAL perks=", perks, " choices=", choices, " max ammo=", max_ammo, " runners=", runners, " rises=", rises)
	if rises == 0:
		failures.append("no ground entry across ten waves")
	if choices == 0 or max_ammo == 0 or runners == 0:
		failures.append("missing special rewards or runners")
	if include_late and failures.is_empty():
		failures.append_array(await _late_round(tree, run))
	if tree.root.has_node("AudioDirector") and OS.get_environment("OMS_TEST_RECORDS") == "1":
		run._on_player_died()
		var best := ArenaRun.Records.read()
		if best.score < run.score or best.wave < 10:
			failures.append("survival record")
		if not tree.get_meta(Wave.META, false) or tree.get_meta(ArenaRun.META).wave != 1:
			failures.append("fresh survival restart")
	ArenaRun.end(tree)
	arena.queue_free()
	for i in 10:
		await tree.process_frame
	return failures

# Reuse the room after the ten consecutive rounds, skipping only rounds 11–29.
# Keep the original transition timer, actual breach scheduler and kill accounting.
func _late_round(tree: SceneTree, run: ArenaRun) -> Array:
	var failures := []
	if run.wave != 11 or run.state != ArenaRun.State.TRANSITION:
		return ["Round 30 fixture requires a clean transition from round 10"]
	run.wave = 30
	var rest := run._break_left
	if not is_equal_approx(rest, Wave.TUNE.respite_seconds) or rest < 0.25:
		return ["Missing late-round intermission"]
	run._physics_process(rest - 0.25)
	if run.state != ArenaRun.State.TRANSITION:
		return ["Late round started before the end of the break"]
	var wallet := run.points
	var score := run.score
	run._physics_process(0.25)
	var quota := Wave.quota(30, 1.0)
	var limit := Wave.limit(30)
	if run.state != ArenaRun.State.FIGHT or run._quota != quota or run.kills != 0:
		return ["Round 30 did not start with the expected quota"]
	var population: Array[int] = [0, 0, 0]
	var hp: Array[float] = [0.0, 0.0, 0.0]
	var expected_hp := _health(30)
	var roles := [&"infected", &"infected_runner", &"infected_elite"]
	var seen := {}
	var peak := 0
	var elapsed := 0.0
	for tick in 500:
		await tree.physics_frame
		run._physics_process(0.25)
		elapsed += 0.25
		if run.state != ArenaRun.State.FIGHT:
			break
		var living: Array[Rifleman] = []
		for enemy in tree.get_nodes_in_group(&"enemy"):
			if not enemy is Rifleman or enemy.is_queued_for_deletion() or enemy.is_dead():
				continue
			living.append(enemy)
			var key := enemy.get_instance_id()
			if seen.has(key):
				continue
			seen[key] = true
			var index := roles.find(enemy.variant)
			if index < 0:
				failures.append("Unexpected actor in round 30")
				continue
			population[index] += 1
			var damageable: Damageable = enemy.damageable
			hp[index] = damageable.max_health
			if damageable.health != expected_hp[index] or damageable.max_health != expected_hp[index]:
				failures.append("Round 30 spawn health mismatch for %s" % enemy.variant)
		peak = maxi(peak, living.size())
		# Fill to capacity, then allow one replacement at a time. Drain the last pack.
		if not living.is_empty() and (living.size() >= limit or run.kills + living.size() >= quota):
			var victim := living[0]
			victim.damageable.take_damage(9999, {"source": "kick"})
			victim.queue_free()
	print("WAVE 30 quota=", run._quota, " kills=", run.kills, " peak=", peak, " elapsed=", elapsed,
			" rest=", rest, " elite=", population[2], " points=", run.points)
	print("POPULATION wave=30 normal=", population[0], " runner=", population[1], " elite=", population[2],
			" hp=", hp[0], "/", hp[1], "/", hp[2])
	if population != _population(30) or hp != expected_hp or seen.size() != quota or peak != limit:
		failures.append("Round 30 population, spawn health or active cap mismatch")
	var payout := (quota - 1) * Wave.TUNE.normal_reward + Wave.TUNE.elite_reward
	if run.state != ArenaRun.State.TRANSITION or run.wave != 31 or run.kills != quota or tree.paused or run._break_left != rest:
		failures.append("Round 30 did not clear to a full intermission")
	if run.points - wallet != payout or run.score - score != payout:
		failures.append("Round 30 reward mismatch")
	return failures

func verify_boss(tree: SceneTree) -> Array:
	var failures := []
	tree.set_meta(Wave.META, true)
	ArenaRun.begin(tree, 42)
	var scene := load("res://game/world/enemy_arena.tscn") as PackedScene
	var arena := scene.instantiate() as EnemyArena
	tree.root.add_child(arena)
	tree.current_scene = arena
	var run := arena.rogue
	run.set_physics_process(false)
	await tree.process_frame
	await tree.physics_frame
	var fresh: WeaponHolder = run._player.weapon_holder
	if fresh.states.size() != 1 or fresh.current_def().id != &"pistol" or fresh.survival_tier() != 0:
		failures.append("Fresh arena inherited forged equipment")
	run.wave = 5
	run._begin_horde()
	run._spawn_infected(run._breach.windows[0])
	var shock := run._shock
	shock.set_physics_process(false)
	var boss := run._boss
	boss.ai_enabled = false
	for i in 360:
		await tree.physics_frame
		if not boss.is_entering_window():
			break
	boss.global_position = Vector3(0, 0.1, -6)
	for i in 36:
		await tree.physics_frame
	boss.ai_enabled = true
	var player := run._player
	var hp: Damageable = player.health.damageable
	for mode in ["jump", "cover", "hit"]:
		shock._cooldown = 0.0
		var initial := hp.health
		shock._physics_process(0.01)
		if not shock.warning or not shock.visible or boss.ai_enabled:
			failures.append("no windup " + mode)
		shock._physics_process(Wave.TUNE.shock_windup * 0.7)
		if hp.health != initial:
			failures.append("damage before impact")
		var barrier := StaticBody3D.new()
		if mode == "jump":
			player.global_position.y += 1.0
		if mode == "cover":
			var col := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(2, 2, 0.3)
			col.shape = shape
			barrier.add_child(col)
			barrier.position = Vector3(0, 1, -4)
			arena.add_child(barrier)
			await tree.physics_frame
			await tree.physics_frame
		for i in 120:
			shock._physics_process(0.015)
			if not shock._casting:
				break
		print("BOSS ", mode, " damage=", initial - hp.health, " restored=", boss.ai_enabled)
		if not boss.ai_enabled or shock.visible or (hp.health < initial) != (mode == "hit"):
			failures.append("shockwave " + mode)
		if mode == "jump":
			player.global_position.y -= 1.0
		barrier.free()
		await tree.physics_frame
		await tree.physics_frame
	boss.damageable.take_damage(9999, {"source": "kick"})
	if run.points != Wave.TUNE.wallet + Wave.TUNE.elite_reward or not is_instance_valid(run._perk):
		failures.append("boss payout")
	if is_instance_valid(run._perk):
		var token := run._perk
		var placement := token.global_position
		var wall := StaticBody3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(2, 2, 0.1)
		var col := CollisionShape3D.new()
		col.shape = shape
		wall.add_child(col)
		arena.add_child(wall)
		wall.global_position = placement + Vector3(0, 0.8, 0.5)
		player.global_position = placement + Vector3.BACK
		await tree.physics_frame
		await tree.physics_frame
		if token.collect(player, 0.01):
			failures.append("perk through wall")
		wall.free()
		player.global_position = placement + Vector3.BACK * (Wave.TUNE.perk_radius + 0.05)
		if token.collect(player, 0.01):
			failures.append("perk beyond radius")
		player.global_position = placement
		if not token.collect(player, 0.01) or token.collect(player, Wave.TUNE.perk_seconds):
			failures.append("perk pickup or expiry")
		await tree.physics_frame
	var holder: Node = player.weapon_holder
	for state in holder.states:
		state.mag = 0
		state.reserve = 0
	run._horde_tick(Wave.TUNE.dry_seconds - 0.1)
	if holder.total_ammo() != 0:
		failures.append("early rescue")
	run._horde_tick(0.11)
	print("DRY rescue=", holder.total_ammo(), " cooldown=", run._rescue_left)
	if holder.total_ammo() < 2:
		failures.append("empty loadout had no safety net")
	holder.states[holder.current].reserve = 0
	run._horde_tick(Wave.TUNE.dry_seconds)
	if holder.total_ammo() != 0:
		failures.append("reserve cooldown bypass")
	ArenaRun.end(tree)
	arena.queue_free()
	for i in 10:
		await tree.process_frame
	return failures
