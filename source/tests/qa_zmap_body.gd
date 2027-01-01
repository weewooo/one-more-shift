extends Node3D
## Looks for places that hold the player on Calder Freight: hundreds of bodies with his capsule and speeds press and jump into everything
## in eight directions, all zones or some. Doors stay shut. Two kinds of report: HANG = falls and does not move, TRAP = no direction leads out.
##   .\tools\gd.ps1 -TimeoutSec 280 res://tests/qa_zmap_body.tscn --fixed-fps 60 -- [--only=court,hall] [--step=1.1] [--corner] [--bare]
## --corner runs only the bare test: four plain wall corners, no map.
const Plan := preload("res://game/world/zmap/zmap_data.gd")
const TUNE := preload("res://game/data/movement_tuning.gd")
const PRESS := 110             ## ticks per direction
const DIRS := 8
var tune: MovementTuning = TUNE.new()
var bodies: Array[Dictionary] = []
var hangs := {}
var traps := {}
var high := {}
var starts := 0
var run := false
var loose := true              ## --bare leaves out Locomotion.unhang
var tick := 0

func _ready() -> void:
	var only := PackedStringArray()
	var step := 1.1
	var corner := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.get_slice("=", 1).split(",", false)
		elif a.begins_with("--step="):
			step = float(a.get_slice("=", 1))
		elif a == "--bare":
			loose = false
		elif a == "--corner":
			corner = true
	if corner:
		await _corner()
	else:
		var map := ZombieMap.create()
		add_child(map)
		map.build_dynamic()
		for z: StringName in Plan.ZONES:
			if only.is_empty() or String(z) in only:
				await _zone(z, step)
	for h: String in hangs:
		print("BODY HANG ", h, " | ", hangs[h])
	for h: String in traps:
		print("BODY TRAP ", h, " | ", traps[h])
	for h: String in high:
		print("BODY HIGH ", h, " | ", high[h])
	print("BODY starts=%d hangs=%d traps=%d high=%d" % [starts, hangs.size(), traps.size(), high.size()])
	AudioDirector.quit_game(0)

func _corner() -> void:
	var sb := StaticBody3D.new()
	add_child(sb)
	for b: Array in [[Vector3(0, -0.5, 0), Vector3(20, 1, 20)], [Vector3(0, 5, 31.0 - 0.25 - 31.0 - 4.0), Vector3(20, 10, 0.5)], [Vector3(-4.0, 5, 0), Vector3(0.5, 10, 20)], [Vector3(4.0, 5, 0), Vector3(0.5, 10, 20)], [Vector3(0, 5, 4.0), Vector3(20, 10, 0.5)]]:
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		cs.shape.size = b[1]
		cs.position = b[0]
		sb.add_child(cs)
	await get_tree().physics_frame
	var from: Array[Vector3] = []
	for k in 400:
		from.append(Vector3(randf_range(-3.0, 3.0), 0.05, randf_range(-3.0, 3.0)))
	await _bunch(from, "corner")

func _zone(z: StringName, step: float) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var r := Plan.rect(z)
	var space := get_world_3d().direct_space_state
	var near := PhysicsShapeQueryParameters3D.new()
	var ball := CylinderShape3D.new()
	ball.radius = step * 0.75 + 0.35
	ball.height = 1.2
	near.shape = ball
	near.collision_mask = 17
	var own := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.8
	own.shape = cap
	own.collision_mask = 17
	var from: Array[Vector3] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(z)
	var levels := [6.0] if z != &"hall" else [6.0, 3.4]
	var x := r.position.x + 0.36
	while x < r.end.x - 0.3:
		var q := r.position.y + 0.36
		while q < r.end.y - 0.3:
			for top: float in levels:
				var p := Vector3(clampf(x + rng.randf_range(-0.3, 0.3), r.position.x + 0.36, r.end.x - 0.36), top, clampf(q + rng.randf_range(-0.3, 0.3), r.position.y + 0.36, r.end.y - 0.36))
				var ray := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 9.0, 1)
				var hit := space.intersect_ray(ray)
				while not hit.is_empty() and hit.position.y > 1.6 and not (z == &"hall" and top > 5.0):       # a beam or a high load: look below it
					ray.from = hit.position + Vector3.DOWN * 0.4
					hit = space.intersect_ray(ray)
				if hit.is_empty():
					continue
				p.y = hit.position.y + 0.06
				own.transform = Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.92)
				if not space.intersect_shape(own, 1).is_empty():
					continue
				near.transform = Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.8)
				if not space.intersect_shape(near, 1).is_empty():
					from.append(p)
			q += step
		x += step
	print("BODY zone ", z, " ", from.size(), " starts")
	var k := 0
	while k < from.size():
		await _bunch(from.slice(k, k + 400), String(z))
		k += 400

func _bunch(from: Array[Vector3], label: String) -> void:
	starts += from.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = from.size()
	for p in from:
		var b := CharacterBody3D.new()
		b.collision_layer = 0
		b.collision_mask = 17
		b.floor_snap_length = 0.35
		b.floor_max_angle = 0.8
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.35
		cap.height = 1.8
		cs.shape = cap
		cs.position.y = 0.9
		b.add_child(cs)
		b.position = p
		add_child(b)
		bodies.append({"b": b, "from": p, "out": 0.0, "hang": 0, "turn": rng.randf_range(-0.35, 0.35), "beat": rng.randi_range(20, 60), "rest": 0, "label": label})
	tick = 0
	run = true
	while run:
		await get_tree().physics_frame
	for e in bodies:
		if e.out < 1.0:
			traps["%s %s" % [label, _at(e.from)]] = "gets %.2f m away, ends at %s" % [e.out, _r(e.b.global_position)]
		e.b.queue_free()
	bodies.clear()

func _physics_process(dt: float) -> void:
	if not run:
		return
	var turn := tick / PRESS
	if turn >= DIRS + 2:
		run = false
		return
	for e in bodies:
		var b: CharacterBody3D = e.b
		var angle: float = (turn * 3 % DIRS) * TAU / DIRS + e.turn * (1 if turn < DIRS else 0)
		var wish := Vector3(sin(angle), 0, cos(angle))
		var floor_ := b.is_on_floor()
		var v := b.velocity
		v = _velocity(v, floor_, wish, floor_ and tick % int(e.beat) < 3, dt)
		b.velocity = v
		var before := b.global_position
		b.move_and_slide()
		if loose:
			Locomotion.unhang(b, v, before, dt)
		var p := b.global_position
		e.out = maxf(e.out, Vector2(p.x - e.from.x, p.z - e.from.z).length())
		if not b.is_on_floor() and v.y < -1.0 and before.distance_to(p) < 0.0005:
			e.hang += 1
			if e.hang == 12:
				var on := []
				for i in b.get_slide_collision_count():
					var c := b.get_slide_collision(i)
					on.append("%s n%s" % [_what(c), c.get_normal().snapped(Vector3.ONE * 0.001)])
				hangs["%s %s" % [e.label, _at(p)]] = "%s dir %d v %s on %s" % [p.snapped(Vector3.ONE * 0.001), int(rad_to_deg(angle)), v.snapped(Vector3.ONE * 0.1), ", ".join(on.slice(0, 3))]
		else:
			e.hang = 0
		e.rest = e.rest + 1 if b.is_on_floor() and p.y > 1.45 and p.y < 40.0 and absf(p.y - 4.0) > 0.1 else 0
		if e.rest == 40:
			high["%s %s" % [e.label, _at(p)]] = "stands at %s" % _r(p)
	tick += 1

func _velocity(v: Vector3, floor_: bool, wish: Vector3, jump: bool, dt: float) -> Vector3:
	return Locomotion.step_velocity(v, floor_, wish, 7.0, jump, tune, dt)

func _what(c: KinematicCollision3D) -> String:
	var s := c.get_collider_shape() as CollisionShape3D
	if s == null:
		return "?"
	return "%s %s%s" % [s.shape.get_class().trim_suffix("Shape3D"), _r(s.global_position), " " + str((s.shape as BoxShape3D).size.snapped(Vector3.ONE * 0.01)) if s.shape is BoxShape3D else ""]

func _at(p: Vector3) -> String:
	return "(%.0f %.0f %.0f)" % [p.x, p.y, p.z]

func _r(p: Vector3) -> String:
	return "(%.2f %.2f %.2f)" % [p.x, p.y, p.z]
