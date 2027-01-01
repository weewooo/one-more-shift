extends "res://tests/qa_solid.gd"
## A shot that visibly passes a prop passes it in the game: no shape in a room of Arena, Push, Zombie or duel may stop a bullet more
## than TOL beside what is drawn. The same survey as qa_solid.gd with a wider grid, so a new prop or room is checked without a new line here.
## A shape without anything drawn on or near it is named too: give its body the meta BulletRay.LOOKS or draw it.
##   .\tools\gd.ps1 res://tests/smoke_solid.tscn

const SHARE := 0.002                   ## of all stops: thin edges between two rays of this grid

func _ready() -> void:
	grid = 3
	var fails := await _bullets()
	ChunkMats.warm()
	ChunkBase.tracing = true
	for id: String in Array(ChunkLibrary.IDS).map(func(r: StringName) -> String: return String(r)) + ["zombie_match"] + DUEL.keys():
		await _survey(id)
	var stops := 0
	for k: String in _rows:
		var e: Dictionary = _rows[k]
		stops += e.stops
		if e.air > maxf(1.0, e.stops * SHARE):
			fails.append("%s: %d of %d bullets stop in the air, up to %.0f cm beside it, %s" % [k, e.air, e.stops, e.far * 100.0, e.at])
	if stops < 50000:
		fails.append("only %d stops, the survey did not see the rooms" % stops)
	for f: String in fails:
		printerr("FAIL " + f)
	print("SOLID %d stops at %d kinds of things. %s" % [stops, _rows.size(), "PASSED" if fails.is_empty() else "FAILED"])
	get_node("/root/AudioDirector").quit_game(int(not fails.is_empty()))

## A round tank with the box of 0.4.3 around it, a man behind its corner, and the man in front of it.
func _bullets() -> Array:
	var fails: Array = []
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2, 2, 2)
	cs.shape = box
	body.add_child(cs)
	var tank := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = 1.0
	tube.bottom_radius = 1.0
	tube.height = 2.0
	tank.mesh = tube
	body.add_child(tank)
	add_child(body)
	var man := Hitbox.new()
	var ms := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.1
	ms.shape = ball
	man.add_child(ms)
	add_child(man)
	var cases := [
		["past the corner of the box", Vector3(2.349, 0, -0.651), Vector3(-1.151, 0, 2.849), true],
		["man inside the corner of the box", Vector3(0.9, 0, 0.9), Vector3(-1.151, 0, 2.849), true],
		["man behind the tank", Vector3(0.3, 0, -3), Vector3(0.3, 0, 5), false],
		["man in front of the tank", Vector3(0.3, 0, 2), Vector3(0.3, 0, 5), true],
		["close to the tank, over its edge", Vector3(0, 1.12, -4), Vector3(0, 1.02, 1.3), true],
		["close to the tank, below its edge", Vector3(0, 0.9, -4), Vector3(0, 0.95, 1.3), false],
	]
	for c: Array in cases:
		man.position = c[1]
		await get_tree().physics_frame
		await get_tree().physics_frame
		var q := PhysicsRayQueryParameters3D.create(c[2], c[2] + (c[1] - c[2]).normalized() * 50.0, 0b11)
		q.collide_with_areas = true
		var hit := BulletRay.cast(get_world_3d().direct_space_state, q)
		if (not hit.is_empty() and hit.collider == man) != c[3]:
			fails.append("%s: hit %s" % [c[0], hit])
		if q.from != c[2]:
			fails.append("the query comes back changed")
	body.queue_free()
	man.queue_free()
	await get_tree().physics_frame
	return fails
