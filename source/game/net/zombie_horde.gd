extends Node3D
## Host movement and hit resolution. Guests reconstruct only the visible pose.
const CAP := 9
const Arsenal := preload("res://game/weapons/kiln_arsenal.gd")
static var balance := preload("res://game/data/kiln_tuning.gd").new()
const Wave := preload("res://game/modes/survival_wave.gd")
const Pickup := preload("res://game/modes/survival_perk.gd")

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
	var anim := EnemyAnim.new()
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
		var model := (load(config.model_path) as PackedScene).instantiate() as Node3D
		add_child(model)
		skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
		_mesh = model.find_child("Mercenary", true, false) as MeshInstance3D
		if _mesh == null:
			_mesh = model.find_children("*", "MeshInstance3D", true, false)[0]
		preload("res://game/enemies/infected_skin.gd").apply(self)
		var src := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var hips := NodePath(str(model.get_path_to(skeleton)) + ":" + EnemyRig.P + "Hips")
		var lib := EnemyAnim.library_for(config.model_path, src, hips)
		src.free()
		anim.build(model, skeleton, lib, 1.0)
		look.setup(skeleton, self)
		last = global_position
		previous = last
		Sfx.creature_warning(self, last + Vector3.UP, config.role, false)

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
			anim.play_hit(&"hit_front", 0.35)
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
		anim.play_death(EnemyAnim.death_clip(Vector3.BACK, false, 0.42))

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
		stride += travel.length()
		if stride > 1.45:
			stride = 0.0
			Sfx.play_at(self, last + Vector3.UP * 0.15, config.step_sound, &"enemy_step", 0.08, -7.0)
		anim.set_locomotion(global_basis.inverse() * travel / maxf(dt, 0.001), false, dt)
		anim.advance(dt)
		look.infected_reach(age, windup / config.melee_windup, config.gait_rate,
			1.0 if equipment_seed % 2 == 0 else -1.0, config.role, config.melee_cooldown - cooldown)

var game: Node
var units: Array[Husk] = []
var _windows: Array[Dictionary]
var _pending := Wave.quota(1, 1.0)
var _serial := 0
var _delay := 0.0
var _bay := -1
var _ammo: Pickup
var _dry_kills := 0
var _pickup_seq := 0
var _drop_type := 0
var _boost := 0
var boost_left := 0.0
var mods := RunModifiers.new()
var _rng := RandomNumberGenerator.new()

func boost_name() -> String:
	return str(UpgradePool.get_option(Wave.TEAM_BOOSTS[_boost - 1]).name) if _boost > 0 else ""

func _apply_boost(index: int, duration: float) -> void:
	boost_left = duration
	if _boost != index:
		_boost = index
		Wave.set_boost(mods, Wave.TEAM_BOOSTS[index - 1] if index > 0 else &"")

func setup(owner_game: Node, room: Node3D) -> void:
	game = owner_game
	_windows = room.survival_windows()
	for window in _windows:
		window.inside = room.to_global(window.inside)
		window.outside = room.to_global(window.outside)
	_rng.randomize()

func remaining() -> int:
	return _pending + units.size()

func _create(id: int, kind: int, at: Vector3, health: int, guest: bool) -> Husk:
	var unit := Husk.new()
	unit.equipment_seed = id
	unit.kind = kind
	unit.config = Wave.config(game.wave, kind == 2, kind == 1)
	unit.guest = guest
	unit.health = health if guest else roundi(unit.config.max_health)
	unit.position = at
	unit.destination = at
	add_child(unit)
	units.append(unit)
	return unit

func _spawn(dt: float) -> void:
	_delay -= dt
	if _delay > 0.0 or units.size() >= mini(CAP, Wave.limit(game.wave)) or _pending == 0:
		return
	if _bay < 0:
		for window in game.shop.shop.annex_windows():
			if game.shop.shop.annex_open(int(window.annex)) and not _windows.has(window):
				_windows.append(window)
		_bay = (_serial * (_windows.size() - 1) + game.wave) % _windows.size()
		for offset in _windows.size():
			var candidate: int = (_bay + offset) % _windows.size()
			var p: Vector3 = _windows[candidate].inside
			if p.distance_to(game.players[0].global_position) > 5 and p.distance_to(game.players[1].global_position) > 5:
				_bay = candidate
				break
		_delay = game.boards.delay_at(_windows[_bay].inside)
		if _delay > 0.0:
			return
	var kind := 0
	if Wave.elite_wave(game.wave) and _pending == 2:
		kind = 2
	elif Wave.runner(game.wave, Wave.quota(game.wave, 1.15) - _pending):
		kind = 1
	_serial = (_serial + 1) & 65535
	var end: Vector3 = _windows[_bay].inside + Vector3.UP * 0.04
	var start: Vector3 = _windows[_bay].outside
	var unit := _create(_serial, kind, start, 0, false)
	unit.threshold = start
	unit.landing = end
	unit.vault = unit.config.vault_time
	unit.rotation.y = atan2(start.x - end.x, start.z - end.z)
	_pending -= 1
	_bay = -1
	_delay = Wave.interval(game.wave)

func tick(dt: float) -> void:
	if boost_left > 0.0:
		var remaining_time := maxf(0.0, boost_left - dt)
		_apply_boost(_boost if remaining_time > 0.0 else 0, remaining_time)
	_collect(dt)
	if game.net.tick < game.ready_at:
		return
	if remaining() == 0:
		game.wave += 1
		game.ready_at = game.net.tick + roundi(Wire.TICK_RATE * Wave.TUNE.respite_seconds)
		for i in 2:
			game.points[i] += 100
		_pending = Wave.quota(game.wave, 1.15)
		_delay = 0.0
		return
	_burn()
	_spawn(dt)
	for unit in units:
		_hunt(unit, dt)
		if not _inside(unit.global_position):
			# Recover a missed floor before an invalid position can reject
			# the guest's entire snapshot or strand the next wave.
			unit.global_position = unit.landing
			unit.velocity = Vector3.ZERO
			unit.path_at = 0.0
			unit.vault = 0.0

func _hunt(unit: Husk, dt: float) -> void:
	var point := unit.global_position
	var cfg := unit.config
	if unit.vault > 0.0:
		unit.vault = maxf(0.0, unit.vault - dt)
		var t := 1.0 - unit.vault / cfg.vault_time
		unit.global_position = unit.threshold.lerp(unit.landing, t) + Vector3.UP * (1.15 * sin(PI * t))
		return
	unit.cooldown = maxf(0.0, unit.cooldown - dt)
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
					if game.hp[i] <= 0 or feet.distance_to(point) > cfg.melee_range or absf(feet.y - point.y) > Wave.TUNE.shock_height:
						continue
					var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP, feet + Vector3.UP, 1)
					if space.intersect_ray(ray).is_empty():
						game.damage(i, roundi(cfg.melee_damage))
			elif close and game.hp[unit.target] > 0:
				game.damage(unit.target, roundi(cfg.melee_damage))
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
	var move := dir * (0.0 if close else cfg.run_speed)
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
	var hit_power := weapon.damage * pellets * mods.damage_mult
	if head:
		hit_power *= weapon.head_multiplier * mods.headshot_mult
	var killed := _damage(victim, i, roundi(hit_power), head, tier)
	if secondary:
		if _damage(secondary, i, roundi(balance.arc_damage[tier]), false, tier):
			game.score[i] += 1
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
		if _damage(victim, i, roundi(balance.burn_damage[victim.burn_tier]), false, victim.burn_tier):
			game.score[i] += 1

func _damage(victim: Husk, i: int, amount: int, head: bool, tier := 0) -> bool:
	victim.health -= amount
	if victim.health > 0:
		victim.impact(false)
		game.points[i] += 10
		return false
	var payout := Wave.payout({"player_shot": true, "kiln_tier": tier, "tags": ["headshot"] if head else []}, victim.kind == 2, false)
	game.points[i] += payout.value
	_dry_kills += 1
	if not is_instance_valid(_ammo):
		var spot := victim.landing if victim.vault > 0.0 else victim.global_position
		if _dry_kills >= Wave.TUNE.max_ammo_mercy or _rng.randf() < Wave.TUNE.max_ammo_chance:
			_dry_kills = 0
			_drop(spot)
		elif _boost == 0 and (victim.kind == 2 or _rng.randf() < Wave.TUNE.perk_chance):
			_drop(spot, _rng.randi_range(1, Wave.TEAM_BOOSTS.size()))
	units.erase(victim)
	victim.die()
	return true

func _drop(at: Vector3, kind := 0) -> void:
	_drop_type = kind
	_ammo = Pickup.new()
	_ammo.option = UpgradePool.get_option(Wave.TEAM_BOOSTS[kind - 1]) if kind > 0 else {"id": &"max_ammo"}
	_ammo.position = at
	add_child(_ammo)
	Sfx.survival_cue(self, at, &"perk_drop")

func _remove_drop() -> void:
	if is_instance_valid(_ammo):
		_ammo.queue_free()
	_ammo = null
	_drop_type = 0

func _collect(dt: float) -> void:
	if not is_instance_valid(_ammo):
		return
	_ammo.age += dt
	if _ammo.age >= Wave.TUNE.perk_seconds:
		_remove_drop()
		return
	_ammo._present()
	for i in 2:
		if game.hp[i] > 0 and _ammo.collect(game.players[i], 0.0):
			var kind := _drop_type
			Sfx.survival_cue(self, _ammo.global_position, &"perk" if kind else &"max_ammo")
			_remove_drop()
			if kind > 0:
				_apply_boost(kind, Wave.TUNE.boost_seconds)
			else:
				_pickup_seq = (_pickup_seq + 1) & 255
				game.max_ammo()
			return

## 12 + 9 * 13 = 129 bytes maximum. Validate the complete list before
## mutating any live model, so a truncated packet cannot despawn the horde.
func write(w: Wire.Writer) -> void:
	w.u8(_pending).u8(units.size())
	for unit in units:
		var p := unit.global_position
		w.u16(unit.equipment_seed).u8(unit.kind).u16(unit.health)
		w.i16(roundi(p.x * 100)).i16(roundi(p.y * 100)).i16(roundi(p.z * 100))
		w.u8(roundi(unit.rotation.y * 256 / TAU)).u8(ceili(unit.windup * 100))
	var item := _ammo.global_position if is_instance_valid(_ammo) else Vector3.ZERO
	w.u8(_pickup_seq).u8(1 + floori(_ammo.age * 8) if is_instance_valid(_ammo) else 0)
	w.i16(roundi(item.x * 100)).i16(roundi(item.y * 100)).i16(roundi(item.z * 100))
	w.u8((_boost << 4) | _drop_type).u8(ceili(boost_left * 8.0))

func read(r: Wire.Reader) -> bool:
	var pending := r.u8()
	var count := r.u8()
	var incoming := {}
	if r.bad or pending + count > Wave.TUNE.quota_limit or count > CAP or r.left() != count * 13 + 10:
		r.bad = true
		return false
	for j in count:
		var id := r.u16()
		var kind := r.u8()
		var health := r.u16()
		var p := Vector3(r.i16(), r.i16(), r.i16()) * 0.01
		var yaw := r.u8() * TAU / 256
		var attack := r.u8() * 0.01
		if incoming.has(id) or kind > 2 or health < 1 or health > Wave.TUNE.boss_max_health or attack > 1.0 or not _inside(p):
			r.bad = true
			return false
		incoming[id] = [kind, health, p, yaw, attack]
	var seq := r.u8()
	var age := r.u8()
	var item := Vector3(r.i16(), r.i16(), r.i16()) * 0.01
	var codes := r.u8()
	var duration := r.u8() / 8.0
	var boost := codes >> 4
	var drop := codes & 15
	if r.bad or age > 240 or not _inside(item) or (age == 0 and (item != Vector3.ZERO or drop != 0)):
		r.bad = true
		return false
	if boost > Wave.TEAM_BOOSTS.size() or drop > Wave.TEAM_BOOSTS.size() or duration > Wave.TUNE.boost_seconds or (boost == 0) != (duration == 0.0):
		r.bad = true
		return false
	if boost != 0 and boost != _boost:
		Sfx.survival_cue(self, item if age > 0 else game.players[game.mine].global_position, &"perk")
	_apply_boost(boost, duration)
	if _pickup_seq != seq:
		_pickup_seq = seq
		Sfx.survival_cue(self, _ammo.global_position if is_instance_valid(_ammo) else game.players[game.mine].global_position, &"max_ammo")
	if age == 0:
		_remove_drop()
	else:
		if _drop_type != drop:
			_remove_drop()
		if not is_instance_valid(_ammo):
			_drop(item, drop)
		_ammo.global_position = item
		_ammo.age = float(age - 1) / 8.0
		_ammo._present()
	_pending = pending
	var known := {}
	for unit in units.duplicate():
		if not incoming.has(unit.equipment_seed) or incoming[unit.equipment_seed][0] != unit.kind:
			units.erase(unit)
			unit.die()
		else:
			known[unit.equipment_seed] = unit
	for id in incoming:
		var data: Array = incoming[id]
		var unit: Husk = known.get(id)
		if unit == null:
			unit = _create(id, data[0], data[2], data[1], true)
			unit.rotation.y = data[3]
		if unit.health > data[1]:
			unit.impact(false)
		unit.health = data[1]
		unit.destination = data[2]
		unit.facing = data[3]
		unit.telegraph(data[4])
	return true

static func _inside(p: Vector3) -> bool:
	return absf(p.x) <= 38 and p.y >= -2 and p.y <= 12 and p.z >= -40 and p.z <= 80
