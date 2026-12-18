extends "res://tests/sw_arsenal.gd"
## Real ray / cover collisions, deterministic simultaneous contacts, then a complete trigger pull.
const Salvo := preload("res://game/weapons/pellet_volley.gd")
const PUMP := preload("res://game/data/weapons/pump.tres")
var hits := {}
var kills := {}
var hit_data := {}

func _watch(target: Node3D, hp: float) -> Damageable:
	var d := Damageable.new()
	d.max_health = hp
	target.add_child(d)
	return d

func _shape(parent: Node3D, size: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(size, size, 0.1)
	var c := CollisionShape3D.new()
	c.shape = shape
	parent.add_child(c)

func _target() -> Node3D:
	var target := Node3D.new()
	add_child(target)
	return target

func _rays(holder: WeaponHolder) -> void:
	var a := _target()
	var b := _target()
	var first := _watch(a, 1.0)
	var second := _watch(b, 100.0)
	var labels := ["Head", "LeftForeArm", "RightArm", "LeftUpLeg", "RightLeg", "Hips", "Spine2",
			"Spine2", "RightLeg", "Head"]
	for i in labels.size():
		var skeleton := Skeleton3D.new()
		var bone := EnemyRig.P + str(labels[i])
		skeleton.add_bone(bone)
		var parent := a if i < 7 or i == 9 else b
		parent.add_child(skeleton)
		skeleton.global_position = Vector3(80+i, 4, -(30.05 if i == 7 else 5.05))
		var att := BoneAttachment3D.new()
		att.bone_name = bone
		skeleton.add_child(att)
		var area := Hitbox.new()
		area.zone = WeaponDef.Zone.HEAD if labels[i] == "Head" else WeaponDef.Zone.BODY
		area.damageable = first if parent == a else second
		_shape(area, 0.35)
		att.add_child(area)
	var wall := StaticBody3D.new()
	_shape(wall, 0.7)
	add_child(wall)
	wall.position = Vector3(89, 4, -2)
	await _wait(5)
	var batch := Salvo.new()
	var struck := {}
	for i in 10:
		var hit := holder._cast(Vector3(80+i, 4, 0), Vector3.FORWARD, PUMP, struck, batch)
		_check(not hit.is_empty(), "ray missed %d" % i)
		if i == 9:
			_check(hit.get("collider") == wall, "solid cover bypassed")
	_check(first.alive and second.alive, "damage before last ray")
	batch.resolve()
	batch.resolve()
	_check(int(struck.get(a, 0)) == 7 and int(struck.get(b, 0)) == 2, "wrong target counts")
	var info: Dictionary = hit_data.get(a, {})
	var zones: Dictionary = info.get("pellet_zones", {})
	for key in [&"head", &"belly", &"arm_l", &"arm_r", &"leg_l", &"leg_r", &"torso"]:
		_check(zones.get(key, 0) == 1 and info.get("pellet_points", {}).has(key), "missing zone " + String(key))
	_check(hits.get(a) == 1 and kills.get(a) == 1 and hits.get(b) == 1 and not kills.has(b), "duplicate hit or kill")
	_check(info.get("pellet_hits") == 7 and hit_data.get(b, {}).get("pellet_hits") == 2, "counts mixed")
	_check(not "headshot" in info.get("tags", []), "stray head pellet credited")
	_check(absf(second.health - (100.0 - 5.95 - 12.75)) < 0.01, "per-ray falloff or limb hit wrong")
	print("PELLETS split ", zones, " second remaining ", second.health, " blocked 1")

func _heavy(hp: float) -> void:
	var e := preload("res://game/enemies/rifleman.tscn").instantiate() as Rifleman
	e.variant = &"heavy"
	e.ai_enabled = false
	e.position = Vector3(-12, 0, 8)
	add_child(e)
	e.damageable.health = hp
	var batch := Salvo.new()
	for bone in ["Head", "Spine2"]:
		var box := e.skeleton.get_node("Hit" + bone + "/Hitbox") as Hitbox
		for i in 5:
			batch.add(e, box, box.zone, PUMP.damage_at(box.zone, 5), {"weapon": PUMP,
				"player_shot": true, "point": box.global_position, "distance": 5.0, "tags": [],
				"dir": Vector3.FORWARD, "normal": Vector3.BACK, "impulse": 0.0})
	batch.resolve()
	var final := maxf(hp - 97.75, 0.0)
	_check(is_equal_approx(e.damageable.health, final) and not e.helmet_on, "heavy head/body protection")
	_check(hits.get(e) == 1 and kills.get(e, 0) == int(final <= 0.0), "heavy kill accounting")
	print("PELLETS heavy ", hp, " -> ", e.damageable.health, " helmet ", e.helmet_on)

func _ready() -> void:
	Loadout.reset(false)
	Loadout.set_slots(&"pump", &"revolver")
	var pl := PLAYER.instantiate() as Player
	add_child(pl)
	var holder := pl.weapon_holder
	Events.hit.connect(func(t: Node, info: Dictionary) -> void:
		hits[t] = int(hits.get(t, 0)) + 1
		hit_data[t] = info)
	Events.killed.connect(func(t: Node, _info: Dictionary) -> void:
		kills[t] = int(kills.get(t, 0)) + 1)
	await _rays(holder)
	var close := _target()
	_watch(close, 1.0)
	var hb := Hitbox.new()
	hb.damageable = close.get_child(0) as Damageable
	_shape(hb, 1.6)
	close.add_child(hb)
	close.global_position = holder.rig.camera.to_global(Vector3.FORWARD * 3.0)
	await _wait(3)
	_fire(true)
	_fire(false)
	_check(hits.get(close) == 1 and kills.get(close) == 1 and hit_data.get(close, {}).get("pellet_hits") == 10,
			"first lethal pellet truncated the shot")
	print("PELLETS full hit ", hit_data.get(close, {}).get("pellet_hits"), " damage ", hit_data.get(close, {}).get("pellet_body_damage"))
	_heavy(185.0)
	_heavy(60.0)
	for id in Loadout.WEAPONS:
		var gun := Loadout.def_for(id)
		var near := gun.damage_at(WeaponDef.Zone.BODY, 5)
		var far := gun.damage_at(WeaponDef.Zone.BODY, 60) if gun.range_m >= 60 else 0.0
		print("BALANCE ", id, " body 5m=", near, " x", gun.pellets, " head 5m=", gun.damage_at(WeaponDef.Zone.HEAD, 5), " body 60m=", far)
	_check(Loadout.def_for(&"sniper").damage_at(WeaponDef.Zone.BODY, 60) >= 100, "long-range rifle")
	await _wait(4)
	for failure in failures:
		printerr("PELLETS FAIL ", failure)
	if failures.is_empty():
		print("SW PELLETS PASSED")
	AudioDirector.quit_game(int(not failures.is_empty()))
