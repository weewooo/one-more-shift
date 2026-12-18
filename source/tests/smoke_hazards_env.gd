extends Node
## ENV-H1 smoke: real physics, real TargetDummy ragdolls launched (kick / lash tags) into every new environment hazard.
## Each must die with environment:<type>, keep its launch tags, and earn the hazard's skillshot. Also: a lashed prop is
## batted back by the fan, the closed cabinet arms when its door is yanked.
## godot --headless --path . res://tests/smoke_hazards_env.tscn

const U := preload("res://tests/combat_util.gd")
var fails: Array = []
var rec: U.Rec
var scorer := SkillshotScorer.new()

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)

func _floor(center: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	b.add_child(cs)
	b.position = center - Vector3(0, size.y * 0.5, 0)
	add_child(b)

func _hazard(path: String, pos: Vector3, yaw := 0.0, props := {}) -> EnvHazard:
	var h := (load(path) as PackedScene).instantiate() as EnvHazard
	for k in props:
		h.set(k, props[k])
	h.position = pos
	h.rotation.y = yaw
	add_child(h)
	return h

func _dummy(pos: Vector3) -> TargetDummy:
	var d := (load("res://game/world/dummy.tscn") as PackedScene).instantiate() as TargetDummy
	d.position = pos
	add_child(d)
	return d

func _ready() -> void:
	rec = U.Rec.new()
	_floor(Vector3(20, 0, 0), Vector3(60, 1, 24))
	_floor(Vector3(60, 0, 6), Vector3(14, 1, 20))    # drop test: floor ends at z = -4
	await U.wait(self, 10)
	await _case("spikes", "res://game/world/hazards/spike_wall.tscn", Vector3(0, 0.6, -6), Vector3(0, 4, -14), ["kick"], "spike_dinner")
	await _case("electric", "res://game/world/hazards/fuse_cabinet.tscn", Vector3(10, 0, -6), Vector3(0, 4, -12), ["lash", "kick"], "ground_fault")
	await _case("live_wire", "res://game/world/hazards/hv_fence.tscn", Vector3(20, 0, -6), Vector3(0, 4, -12), ["kick"], "line_check")
	await _case("fan", "res://game/world/hazards/wall_fan.tscn", Vector3(30, 1.4, -6), Vector3(0, 4.5, -11), ["lash", "kick"], "air_mail")
	await _case("press", "res://game/world/hazards/hydraulic_press.tscn", Vector3(40, 0, -6), Vector3(0, 5.5, -5.5), ["lash"], "flat_pack", {"auto_sense": true})
	await _drop()
	await _fan_prop()
	await _cabinet_door()
	await _structure()
	if fails.is_empty():
		print("SMOKE HAZARDS ENV PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("SMOKE HAZARDS ENV FAIL " + m)
		get_node("/root/AudioDirector").quit_game(1)

func _kill_info(d: Node) -> Dictionary:
	for e in rec.kills:
		if e[0] == d:
			return e[1]
	return {}

func _case(type: String, path: String, pos: Vector3, vel: Vector3, tags: Array, award: String, props := {}) -> void:
	var h := _hazard(path, pos, 0.0, props)
	var d := _dummy(Vector3(pos.x, 0, -2.0))
	await U.wait(self, 30)
	d.launch(vel, {"tags": tags})
	for i in 40:
		await U.wait(self, 12)
		if not d.damageable.alive:
			break
	var info := _kill_info(d)
	_check(not d.damageable.alive, "%s: launched dummy must die (health %.0f, at %s)" % [type, d.damageable.health, d.aim_point()])
	var ktags: Array = info.get("tags", [])
	_check(ktags.has("environment:" + type), "%s: kill must carry environment:%s (got %s)" % [type, type, ktags])
	for t in tags:
		_check(ktags.has(t), "%s: kill must keep launch tag %s (got %s)" % [type, t, ktags])
	_check(h.kills >= 1, "%s: hazard feedback did not run" % type)
	if not info.is_empty():
		var ids: Array = scorer.score(info, float(Time.get_ticks_msec()) * 0.001 + 100.0 * type.length()).map(func(a: Dictionary) -> String: return str(a["id"]))
		_check(ids.has(award), "%s: expected skillshot %s, got %s" % [type, award, ids])
	print("hazard %s: alive=%s tags=%s" % [type, d.damageable.alive, ktags])
	await U.wait(self, 60)

func _drop() -> void:
	var h := _hazard("res://game/world/hazards/drop_edge.tscn", Vector3(60, 0, -4), PI)
	var d := _dummy(Vector3(60, 0, -1.0))
	await U.wait(self, 30)
	d.launch(Vector3(0, 4, -8), {"tags": ["kick"]})
	for i in 40:
		await U.wait(self, 12)
		if not d.damageable.alive:
			break
	var info := _kill_info(d)
	var ktags: Array = info.get("tags", [])
	_check(not d.damageable.alive and ktags.has("environment:void"), "void: dummy kicked over the edge must die with environment:void (%s)" % [ktags])
	_check(h.kills >= 1, "void: feedback did not run")
	if not info.is_empty():
		var ids: Array = scorer.score(info, 900.0).map(func(a: Dictionary) -> String: return str(a["id"]))
		_check(ids.has("shove_off"), "void: expected shove_off, got %s" % [ids])
	print("hazard void: alive=%s tags=%s" % [d.damageable.alive, ktags])

func _fan_prop() -> void:
	var h := _hazard("res://game/world/hazards/wall_fan.tscn", Vector3(0, 1.4, 6), PI)
	var p := LashableProp.new()
	p.position = Vector3(0, 1.4, 2.5)
	add_child(p)
	await U.wait(self, 20)
	p.launch(Vector3(0, 1.0, 12), {"tags": ["lash"]})
	var max_back := 0.0
	for i in 120:
		await U.wait(self, 1)
		max_back = maxf(max_back, -p.linear_velocity.z / maxf(p.local_time.scale, 0.05))
	_check(max_back > 4.0, "fan must bat a lashed prop back out (max back speed %.1f)" % max_back)
	h.queue_free()
	p.queue_free()

func _cabinet_door() -> void:
	var cab := _hazard("res://game/world/hazards/fuse_cabinet_closed.tscn", Vector3(10, 0, 6), PI) as FuseCabinet
	await U.wait(self, 10)
	_check(not cab.active, "closed cabinet must be dead")
	Launch.launch(cab.door, Vector3(0, 2, 8), {"tags": ["lash"]})
	await U.wait(self, 60)
	_check(cab.active and cab.is_in_group(&"hazard"), "yanked door must arm the cabinet")
	_check(cab.door.global_position.distance_to(cab.global_position) > 0.8, "torn door must fly off (%.2f m)" % cab.door.global_position.distance_to(cab.global_position))

## Every hazard scene shows only modelled meshes (no BoxMesh / CylinderMesh / PrimitiveMesh), each surface with a hazard
## material; idle press frame and ram are harmless; standing targets are never killed by kill zones; spike API intact.
func _structure() -> void:
	var scenes := ["spike_wall", "fuse_cabinet", "fuse_cabinet_closed", "hv_fence", "wall_fan", "hydraulic_press", "drop_edge"]
	var x := -20.0
	for nm in scenes:
		var h := _hazard("res://game/world/hazards/%s.tscn" % nm, Vector3(x, 0, 14))
		x -= 6.0
		var meshes := 0
		for n in h.find_children("*", "GeometryInstance3D", true, false):
			var m: Mesh = null
			if n is MeshInstance3D:
				m = (n as MeshInstance3D).mesh
			elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
				m = (n as MultiMeshInstance3D).multimesh.mesh
			if m == null:
				continue
			meshes += 1
			_check(not (m is PrimitiveMesh), "%s: visible primitive mesh %s on %s" % [nm, m.get_class(), n.name])
			for i in m.get_surface_count():
				var mat: Material = (n as MeshInstance3D).get_surface_override_material(i) if n is MeshInstance3D else m.surface_get_material(i)
				_check(mat != null and HazardMats.keys().has(StringName(mat.resource_name)), "%s: %s surface %d without hazard material" % [nm, n.name, i])
		_check(meshes > 0, "%s: no model mesh" % nm)
	await U.wait(self, 5)
	var press := _hazard("res://game/world/hazards/hydraulic_press.tscn", Vector3(-70, 0, 14), 0.0, {"interval": 100.0}) as HydraulicPress
	await U.wait(self, 5)
	_check(not press.is_in_group(&"hazard") and not press.ram.is_in_group(&"hazard"), "idle press must not be lethal")
	press._enter(HydraulicPress.Phase.STAMP)
	_check(press.ram.is_in_group(&"hazard") and str(press.ram.get("hazard_type")) == "press", "stamping ram must be a press hazard body")
	# a standing (not launched) dummy inside a kill zone survives
	var fan := _hazard("res://game/world/hazards/wall_fan.tscn", Vector3(-80, 1.4, 14))
	var d := _dummy(Vector3(-80, 0, 14.55))
	await U.wait(self, 30)
	_check(d.damageable.alive, "standing dummy in the fan zone must survive")
	var sp := Hazard.new()
	sp.size = Vector3(4, 2, 0.6)
	sp.position = Vector3(-90, 1, 14)
	add_child(sp)
	var mm := sp.get_node_or_null(^"Spikes") as MultiMeshInstance3D
	_check(sp.hazard_type == "spikes" and sp.is_in_group(&"hazard") and mm != null and mm.multimesh.instance_count == 8, "Hazard.new() spike wall API broken")
