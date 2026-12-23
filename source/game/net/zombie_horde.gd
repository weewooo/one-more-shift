extends Node3D
## Host movement and hit resolution. Guests reconstruct only the visible pose.
const CAP := 36                  ## 24 in the late rounds, 4 for the second player, 6 crippled ones and some air
const Arsenal := preload("res://game/weapons/kiln_arsenal.gd")
const Shell := preload("res://game/combat/player_grenade.gd")
static var balance := preload("res://game/data/kiln_tuning.gd").new()
const Rules := preload("res://game/modes/survival_rules.gd")
const Match := preload("res://game/modes/survival_match.gd")
const DeathTable := preload("res://game/data/enemies/death_table.gd")

class Husk extends CharacterBody3D:
	var equipment_seed: int
	var kind: int
	var health: int
	var burn_owner := -1
	var burn_tier := 0
	var burn_at := 0
	var burn_left := 0
	var config: EnemyConfig
	var skeleton: Skeleton3D
	var _mesh: MeshInstance3D
	var anim: InfectedAnim
	var look := EnemyLook.new()
	var guest := false
	var destination: Vector3
	var facing := 0.0
	var waypoints := PackedVector3Array()
	var path_at := 0.0
	var target := -1
	var windup := 0.0
	var cooldown := 0.0
	var age := 0.0
	var stride := 0.0
	var last: Vector3
	var stuck := 0.0
	var previous: Vector3
	var vault := 0.0
	var threshold: Vector3
	var landing: Vector3
	var ring: MeshInstance3D
	var gate: Node3D
	var tear_left := 0.0
	var rise_left := 0.0
	var shove := Vector3.ZERO
	var shove_left := 0.0
	var trauma := EnemyTrauma.new()
	var blow := {}                 ## last shot in body axes, see struck()
	var pace_now := 0.0            ## m/s, for deaths at a run
	var model: Node3D

	func entering() -> bool:
		return vault > 0.0 or rise_left > 0.0

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 1 if not guest else 0
		floor_snap_length = 0.42
		floor_max_angle = deg_to_rad(48)
		if not guest:
			var shape := CollisionShape3D.new()
			var cap := CapsuleShape3D.new()
			cap.radius = 0.31
			cap.height = 1.77
			shape.shape = cap
			shape.position.y = 0.89
			add_child(shape)
		model = (load(config.model_path) as PackedScene).instantiate() as Node3D
		add_child(model)
		skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
		_mesh = model.find_child("Mercenary", true, false) as MeshInstance3D
		if _mesh == null:
			_mesh = model.find_children("*", "MeshInstance3D", true, false)[0]
		preload("res://game/enemies/infected_skin.gd").apply(self)
		var src := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		src.free()
		anim = InfectedAnim.new(equipment_seed, config.role)
		anim.build(model, skeleton, null, 1.0)
		model.scale = Vector3.ONE * anim.size
		look.setup(skeleton, self)
		trauma.attach(self)
		last = global_position
		previous = last
		Sfx.creature_warning(self, last + Vector3.UP, config.role, false)

	func lost_legs() -> int:
		return int(trauma.is_severed(&"leg_l")) + int(trauma.is_severed(&"leg_r"))

	## Same pace as in solo: limping, one leg gone, both gone.
	func pace() -> float:
		var lost := lost_legs()
		if lost > 0:
			return 0.5 if lost == 1 else 0.36
		return 1.0 if trauma.gait() == &"walk" else 0.72

	func telegraph(seconds: float) -> void:
		if seconds > 0.0 and windup <= 0.0:
			Sfx.creature_warning(self, global_position + Vector3.UP, config.role)
			if kind == 2 and ring == null:
				var hoop := TorusMesh.new()
				hoop.outer_radius = config.melee_range
				hoop.inner_radius = config.melee_range - 0.07
				var mat := StandardMaterial3D.new()
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mat.albedo_color = Color("ff7630")
				hoop.material = mat
				ring = MeshInstance3D.new()
				ring.mesh = hoop
				ring.position.y = 0.075
				add_child(ring)
		if ring != null:
			ring.visible = seconds > 0.0
		windup = seconds

	func impact(lethal: bool) -> void:
		if not lethal:
			if blow.is_empty():
				anim.play_hit(&"hit_front", 0.35)
			else:
				anim.play_hit(InfectedAnim.hit_name(blow.dir, blow.region, blow.force, blow.blast, pace_now), blow.flinch, blow.left)
		var cam := get_viewport().get_camera_3d()
		if cam == null or FxQuality.gore() < 0.01:
			return
		var point := global_position + Vector3.UP * 1.15
		if not cam.is_position_in_frustum(point):
			return
		var ray := PhysicsRayQueryParameters3D.create(cam.global_position, point, 1)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			preload("res://game/fx/gore_profile.gd").remote_hit(self, point, point.direction_to(cam.global_position), lethal, false, &"body", &"guard")

	func die() -> void:
		impact(true)
		telegraph(0.0)
		health = 0
		age = 0.0
		if blow.is_empty():      # a guest only sees the wounds
			var zone := trauma.worst()
			var region: StringName = {&"arm_l": &"l_arm", &"arm_r": &"r_arm", &"leg_l": &"legs", &"leg_r": &"legs"}.get(zone, zone)
			blow = {"dir": Vector3.BACK, "region": region, "force": 0.4, "blast": trauma.is_severed(&"arm_l") or trauma.is_severed(&"arm_r"),
					"left": zone in [&"arm_l", &"leg_l"], "worn": equipment_seed % 3 == 0}
		anim.play_death(InfectedAnim.death_name(blow.dir, blow.region, blow.force, blow.blast, pace_now, blow.worn), blow.left)

	## Host: remembers the shot that is about to land, for the reaction and for the death it may cause.
	func struck(weapon: WeaponDef, dir: Vector3, distance: float, head: bool) -> void:
		var region := &"head" if head else &"torso"
		var row := DeathTable.answer(DeathTable.class_of({"weapon": weapon}), region, distance)
		blow = {"dir": global_basis.inverse() * dir, "region": region, "force": clampf(row.push / 4.0 + 0.15, 0.0, 1.0),
				"blast": row.kind == &"shotgun" and row.reach > 0.5, "left": randf() < 0.5, "worn": row.kind == &"smg" or anim.hits_taken() >= 5, "flinch": row.flinch}

	func _process(dt: float) -> void:
		age += dt
		if health <= 0:
			if global_position.y > 0.045 and global_position.y < 1.3:
				global_position.y = move_toward(global_position.y, 0.04, dt * 3.8)
			anim.advance(dt)
			if age > 2.4:
				queue_free()
			return
		if guest:
			global_position = global_position.lerp(destination, 1.0 - exp(-22.0 * dt))
			rotation.y = lerp_angle(rotation.y, facing, 1.0 - exp(-18.0 * dt))
		var travel := global_position - last
		last = global_position
		travel.y = 0.0
		pace_now = lerpf(pace_now, travel.length() / maxf(dt, 0.001), 1.0 - exp(-8.0 * dt))
		stride += travel.length()
		if stride > 1.45:
			stride = 0.0
			Sfx.play_at(self, last + Vector3.UP * 0.15, config.step_sound, &"enemy_step", 0.08, -7.0)
		anim.tick_husk(self, travel, dt)

var game: Node
var units: Array[Husk] = []
var _serial := 0
var _shooter := -1              ## seat whose shot is being resolved, for the points of a lost limb
var last_claw := 30
var wounds := WoundSync.new()

func setup(owner_game: Node, _room: Node3D) -> void:
	game = owner_game

func nearest_to(at: Vector3) -> Vector3:
	var best := at + Vector3.FORWARD
	var d := INF
	for unit in units:
		if unit.global_position.distance_squared_to(at) < d:
			d = unit.global_position.distance_squared_to(at)
			best = unit.global_position + Vector3.UP
	return best

func _create(id: int, kind: int, pace: int, at: Vector3, health: int, guest: bool) -> Husk:
	var unit := Husk.new()
	unit.equipment_seed = id
	unit.kind = kind
	unit.config = Rules.config(game.wave, kind, pace, Rules.own_tempo(id))
	unit.set_meta(Match.PACE, pace)
	unit.guest = guest
	unit.health = health if guest else roundi(unit.config.max_health)
	unit.position = at
	unit.destination = at
	add_child(unit)
	if not guest:
		unit.trauma.severed.connect(func(zone: StringName, _event: Dictionary) -> void:
			if zone != &"head" and _shooter >= 0:
				game.game.limb_off(_shooter))
	units.append(unit)
	return unit

func arrive(kind: int, entry: Dictionary, share: float, pace: int) -> Husk:
	_serial = (_serial + 1) & 65535
	var unit := _create(_serial, kind, pace, entry.outside, 0, false)
	unit.health = maxi(1, roundi(unit.config.max_health * share))
	enter(unit, entry)
	return unit

func enter(unit: Husk, entry: Dictionary) -> void:
	unit.threshold = entry.outside
	unit.landing = entry.inside + Vector3.UP * 0.04
	unit.velocity = Vector3.ZERO
	unit.waypoints.clear()
	unit.path_at = 0.0
	if entry.rise:
		unit.rise_left = Rules.TUNE.riser_seconds
		unit.global_position = unit.landing + Vector3.DOWN * 1.7
	else:
		unit.gate = entry.gate
		unit.tear_left = Rules.TUNE.tear_seconds
		unit.vault = unit.config.vault_time
		unit.global_position = unit.threshold
		unit.rotation.y = atan2(unit.threshold.x - unit.landing.x, unit.threshold.z - unit.landing.z)

func tick(dt: float) -> void:
	_burn()
	for unit: Husk in units.duplicate():
		_hunt(unit, dt)

func _hunt(unit: Husk, dt: float) -> void:
	var point := unit.global_position
	var cfg := unit.config
	if unit.rise_left > 0.0:
		unit.rise_left = maxf(0.0, unit.rise_left - dt)
		unit.global_position = unit.landing + Vector3.DOWN * 1.7 * unit.rise_left / Rules.TUNE.riser_seconds
		return
	if unit.vault > 0.0 and is_instance_valid(unit.gate) and unit.gate.boards > 0:
		unit.tear_left -= dt
		if unit.tear_left <= 0.0:
			unit.tear_left = Rules.TUNE.tear_seconds
			unit.gate.tear()
		return
	if unit.vault > 0.0:
		unit.vault = maxf(0.0, unit.vault - dt)
		var t := 1.0 - unit.vault / cfg.vault_time
		unit.global_position = unit.threshold.lerp(unit.landing, t) + Vector3.UP * (1.15 * sin(PI * t))
		return
	unit.gate = null
	unit.cooldown = maxf(0.0, unit.cooldown - dt)
	if unit.shove_left > 0.0:
		unit.shove_left -= dt
		unit.telegraph(0.0)
		unit.velocity = unit.shove * maxf(0.0, unit.shove_left / 0.45) + Vector3.DOWN * 9.0
		unit.move_and_slide()
		return
	if unit.windup <= 0.0:
		var best := INF
		unit.target = -1
		for i in 2:
			var distance := point.distance_squared_to(game.players[i].global_position)
			if game.hp[i] > 0 and distance < best:
				best = distance
				unit.target = i
	if unit.target < 0:
		return
	var dest: Vector3 = game.players[unit.target].global_position
	var space := unit.get_world_3d().direct_space_state
	var close := point.distance_to(dest) <= cfg.melee_range
	if close:
		close = space.intersect_ray(PhysicsRayQueryParameters3D.create(point + Vector3.UP, dest + Vector3.UP, 1)).is_empty()
	var dir := dest - point
	if unit.windup > 0.0:
		unit.telegraph(maxf(0.0, unit.windup - dt))
		if unit.windup == 0.0:
			unit.cooldown = cfg.melee_cooldown
			if unit.kind == 2:
				for i in 2:
					var feet: Vector3 = game.players[i].global_position
					if game.hp[i] <= 0 or feet.distance_to(point) > cfg.melee_range or absf(feet.y - point.y) > Rules.TUNE.shock_height:
						continue
					var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP, feet + Vector3.UP, 1)
					if space.intersect_ray(ray).is_empty():
						game.damage(i, roundi(cfg.melee_damage))
			elif close and game.hp[unit.target] > 0:
				last_claw = roundi(cfg.melee_damage)
				game.damage(unit.target, last_claw)
		return
	if close and unit.cooldown <= 0.0:
		unit.telegraph(cfg.melee_windup)
		return
	unit.path_at -= dt
	if unit.path_at <= 0.0:
		unit.path_at = 0.34 + 0.025 * (unit.equipment_seed % 6)
		var nav := unit.get_world_3d().navigation_map
		if NavigationServer3D.map_get_iteration_id(nav) > 0:
			unit.waypoints = NavigationServer3D.map_get_path(nav, point, dest, true)
		if point.distance_squared_to(unit.previous) < 0.04 and not close:
			unit.stuck += unit.path_at
		else:
			unit.stuck = 0.0
		unit.previous = point
	while not unit.waypoints.is_empty() and point.distance_squared_to(unit.waypoints[0]) < 0.25:
		unit.waypoints.remove_at(0)
	if not unit.waypoints.is_empty() and not close:
		dir = unit.waypoints[0] - point
	dir.y = 0.0
	dir = dir.normalized()
	if unit.stuck > 1.0:
		dir = dir.rotated(Vector3.UP, 1.25 if unit.equipment_seed % 2 else -1.25)
	if dir.length_squared() > 0.01:
		unit.rotation.y = lerp_angle(unit.rotation.y, atan2(-dir.x, -dir.z), minf(1, dt * cfg.turn_speed))
	var pace: float = cfg.run_speed
	if game.wave > 1 and game.game.remaining() <= Rules.TUNE.straggler_count:
		pace = maxf(pace * Rules.TUNE.straggler_pace, Rules.TUNE.straggler_least)
	var move := dir * (0.0 if close else pace * unit.pace())
	for other in units:
		if unit == other:
			continue
		var gap := point - other.global_position
		if gap.length_squared() < 0.76:
			move += gap.normalized() * (0.88 - gap.length()) * 4.5
	move.y = minf(0.0, unit.velocity.y) - 22.0 * dt
	unit.velocity = move
	unit.move_and_slide()

func fire(i: int, cmd: InputCmd, weapon: WeaponDef) -> int:
	var player: Node3D = game.players[i]
	var origin: Vector3 = player.global_position + Vector3.UP * player.locomotion.eye_height
	var dir := -Basis.from_euler(Vector3(cmd.pitch, cmd.yaw, 0.0)).z
	var distance := weapon.range_m
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + dir * distance, 1)
	ray.hit_from_inside = true
	var wall := player.get_world_3d().direct_space_state.intersect_ray(ray)
	if not wall.is_empty():
		distance = origin.distance_to(wall.position)
	var victim: Husk
	for unit in units:
		var box := AABB(unit.global_position - Vector3(0.36, 0, 0.36), Vector3(0.72, 1.88, 0.72))
		var hit: Variant = box.intersects_segment(origin, origin + dir * distance)
		if hit != null and origin.distance_to(hit) < distance:
			distance = origin.distance_to(hit)
			victim = unit
	if victim == null:
		return 0
	var head := (origin + dir * distance).y > victim.global_position.y + 1.47
	var pellets := maxi(1, roundi(weapon.pellets * clampf(8.0 / maxf(1, distance), 0.1, 1.0)))
	var tier := Arsenal.tier(weapon)
	var start := origin + dir * distance
	var secondary: Husk
	if weapon.id == &"kiln_arc":
		secondary = _neighbor(victim, start, balance.arc_range[tier])
	var hit_power: float = weapon.damage * pellets * game.mods[i].damage_mult
	if head:
		hit_power *= weapon.head_multiplier * game.mods[i].headshot_mult
	# Wounds as in solo: a burst head, too many lost limbs or a destroyed torso kill, whatever health is left.
	_shooter = i
	if victim.trauma.strike(victim, start, weapon.damage * pellets, WoundModel.kind_of({"weapon": weapon})):
		hit_power = maxf(hit_power, victim.health)
	_shooter = -1
	victim.struck(weapon, dir, origin.distance_to(start), head)
	var killed := _damage(victim, i, roundi(hit_power), &"head" if head else &"body")
	if secondary:
		_damage(secondary, i, roundi(balance.arc_damage[tier]), &"body")
	elif weapon.id == &"kiln_scatter" and not killed and victim.burn_left == 0:
		victim.burn_owner = i
		victim.burn_tier = tier
		victim.burn_left = mini(3, balance.burn_ticks)
		victim.burn_at = game.net.tick + roundi(balance.burn_interval * Wire.TICK_RATE)
	return 2 if killed else 1

func _neighbor(primary: Husk, start: Vector3, radius: float) -> Husk:
	var closest: Husk
	var best := radius * radius
	var space := primary.get_world_3d().direct_space_state
	for other in units:
		if other == primary or other.health <= 0:
			continue
		var point := other.global_position + Vector3.UP * 1.1
		var distance := start.distance_squared_to(point)
		if distance > best:
			continue
		var query := PhysicsRayQueryParameters3D.create(start, point, 1)
		query.hit_from_inside = true
		if space.intersect_ray(query).is_empty():
			closest = other
			best = distance
	return closest

func _burn() -> void:
	for victim: Husk in units.duplicate():
		if victim.burn_left <= 0 or game.net.tick < victim.burn_at:
			continue
		victim.burn_left -= 1
		victim.burn_at = game.net.tick + roundi(balance.burn_interval * Wire.TICK_RATE)
		var i := victim.burn_owner
		_damage(victim, i, roundi(balance.burn_damage[victim.burn_tier]), &"body")

func _damage(victim: Husk, i: int, amount: int, how: StringName) -> bool:
	if victim.health <= 0:
		return false
	if game.game.one_hit_left > 0.0 and victim.kind != Rules.Kind.TYRANT:
		amount = maxi(amount, victim.health)
	victim.health -= amount
	if victim.health > 0:
		victim.impact(false)
		game.game.hit(i, victim)
		return false
	_finish(victim, i, how)
	return true

func _finish(victim: Husk, i: int, how: StringName) -> void:
	units.erase(victim)
	if i >= 0 and how != &"trap":
		game.score[i] += 1
	wounds.bury(victim.equipment_seed, victim.trauma, game.net.tick)
	game.game.killed(i, victim, how, victim.landing if victim.entering() else victim.global_position)
	victim.die()

func slay(victim: Node3D, i: int, how: StringName) -> void:
	if victim.health <= 0:
		return
	if how == &"trap" and victim.kind == Rules.Kind.TYRANT:
		victim.health -= roundi(victim.config.max_health * Rules.TUNE.tyrant_share * 0.5)
		if victim.health > 0:
			victim.impact(false)
			return
	_finish(victim, i, how)

## Both peers fly the shell for the eye. Only the host's blast counts.
func throw(i: int, at: Vector3, speed: Vector3) -> void:
	var shell := Shell.new()
	Rules.arm_grenade(shell)
	shell.on_blast = _blast.bind(i) if game.mine == 0 else func(_at: Vector3) -> void: pass
	add_child(shell)
	shell.add_collision_exception_with(game.players[i])
	shell.fly(at, speed)

func _blast(at: Vector3, i: int) -> void:
	var space := get_world_3d().direct_space_state
	for unit: Husk in units.duplicate():
		var body := unit.global_position + Vector3.UP
		var distance := body.distance_to(at)
		var amount := Rules.grenade_damage(distance)
		if amount <= 0.0 or not space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.1, body, 1)).is_empty():
			continue
		if _damage(unit, i, roundi(amount), &"grenade") or unit.kind == Rules.Kind.TYRANT:
			continue
		if distance <= Rules.TUNE.grenade_legs:
			_shooter = i
			Rules.take_leg(unit, at)
			_shooter = -1
		if not unit.entering():
			unit.shove = ((body - at) * Vector3(1, 0, 1)).normalized() * Rules.TUNE.grenade_push
			unit.shove_left = 0.45
	for j in 2:
		var away: float = game.players[j].global_position.distance_to(at) / Rules.TUNE.grenade_radius
		if away < 1.0:
			game.damage(j, roundi(Rules.TUNE.grenade_self * (1.0 - away)))

## The boot throws everything in front of it back. Host-side twin of the solo kick.
func kick(i: int, eye: Vector3, aim: Vector3, with: RunModifiers) -> int:
	var struck := 0
	for unit: Husk in units.duplicate():
		if unit.entering():
			continue
		var to := unit.global_position + Vector3.UP * 1.1 - eye
		var flat := (to * Vector3(1, 0, 1)).normalized()
		if to.length() > 2.9 * with.kick_distance_mult or (aim * Vector3(1, 0, 1)).normalized().dot(flat) < 0.55:
			continue
		struck += 1
		if not _damage(unit, i, roundi(Rules.TUNE.kick_damage * with.kick_force_mult), &"melee") and unit.kind != Rules.Kind.TYRANT:
			unit.shove = flat * 11.0 * with.kick_force_mult
			unit.shove_left = 0.45
	return struck

## 1 + 17 bytes per zombie with its wounds, then up to 49 bytes for bodies that just died. Validate the
## complete list before mutating any live model, so a truncated packet cannot despawn the horde.
func write(w: Wire.Writer) -> void:
	var count := mini(units.size(), CAP)
	w.u8(count)
	for j in count:
		var unit := units[j]
		var p := unit.global_position
		w.u16(unit.equipment_seed).u8(unit.kind | int(unit.get_meta(Match.PACE, 0)) << 4).u16(unit.health)
		w.i16(roundi(p.x * 100)).i16(roundi(p.y * 100)).i16(roundi(p.z * 100))
		w.u8(roundi(unit.rotation.y * 256 / TAU)).u8(ceili(unit.windup * 100))
	wounds.write(w, units.slice(0, count), game.net.tick)

func read(r: Wire.Reader) -> bool:
	var count := r.u8()
	var incoming := {}
	if r.bad or count > CAP or r.left() < count * 17 + 1:
		r.bad = true
		return false
	for j in count:
		var id := r.u16()
		var type := r.u8()
		var kind := type & 15
		var health := r.u16()
		var p := Vector3(r.i16(), r.i16(), r.i16()) * 0.01
		var yaw := r.u8() * TAU / 256
		var attack := r.u8() * 0.01
		if incoming.has(id) or kind >= Rules.Kind.size() or type >> 4 >= Rules.Pace.size() or health < 1 or attack > 1.0 or not game.room.bounds.grow(8.0).has_point(game.room.to_local(p)):
			r.bad = true
			return false
		incoming[id] = [kind, health, p, yaw, attack, type >> 4]
	var hurt := WoundSync.read(r, count)
	if r.bad or r.left() != 0:
		r.bad = true
		return false
	var slot := 0
	for id in incoming:   # same order as written
		incoming[id].append(hurt.alive[slot])
		slot += 1
	var known := {}
	for unit: Husk in units.duplicate():
		if not incoming.has(unit.equipment_seed) or incoming[unit.equipment_seed][0] != unit.kind:
			units.erase(unit)
			if hurt.dead.has(unit.equipment_seed):
				unit.trauma.apply_code(unit, hurt.dead[unit.equipment_seed])
			unit.die()
		else:
			known[unit.equipment_seed] = unit
	for id in incoming:
		var data: Array = incoming[id]
		var unit: Husk = known.get(id)
		if unit == null:
			unit = _create(id, data[0], data[5], data[2], data[1], true)
			unit.rotation.y = data[3]
		if unit.health > data[1]:
			unit.impact(false)
		unit.health = data[1]
		unit.destination = data[2]
		unit.facing = data[3]
		unit.telegraph(data[4])
		unit.trauma.apply_code(unit, data[6])
	return true
