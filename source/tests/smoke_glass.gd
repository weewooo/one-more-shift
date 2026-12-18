extends Node3D
## BreakableGlass: bullets, launched bodies (tag environment:glass), explosions; pooled shard budget; environment reactions.
## godot --headless --path . res://tests/smoke_glass.tscn
const U := preload("res://tests/combat_util.gd")
var fails: Array = []

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)

func _pane(pos: Vector3) -> BreakableGlass:
	var g := BreakableGlass.new()
	g.size = Vector3(4.0, 3.0, 0.12)   # normal = z
	g.position = pos
	add_child(g)
	return g

func _ready() -> void:
	get_tree().create_timer(60).timeout.connect(func() -> void: get_node("/root/AudioDirector").quit_game(1))
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	cs.shape = box
	floor_body.add_child(cs)
	floor_body.position.y = -0.5
	add_child(floor_body)
	# 1. a bullet hit shatters, removes collision, spawns shards
	var a := _pane(Vector3(0, 1.5, 0))
	_check(a.collision_layer == 1 and not a.broken, "pane starts solid")
	a.apply_hit(10.0, {"player_shot": true, "dir": Vector3(0, 0, -1)})
	_check(a.broken and a.collision_layer == 0, "bullet must break the pane and drop collision")
	_check(GlassShards.active_count(get_tree()) > 10, "shards spawned")
	# 2. a launched prop flying through breaks it and carries environment:glass
	var b := _pane(Vector3(10, 1.5, 0))
	var prop := LashableProp.new()
	prop.position = Vector3(10, 1.5, 6)
	add_child(prop)
	await U.wait(self, 3)
	prop.launch(Vector3(0, 0, -14), {"tags": ["kick"], "source": "kick"})
	for i in 90:
		await get_tree().physics_frame
		if b.broken:
			break
	_check(b.broken, "launched prop must break the pane")
	_check(prop.tags.has("environment:glass"), "launched body must be tagged environment:glass (%s)" % [prop.tags])
	# 3. explosion shatters nearby glass and shards stay bounded
	var panes: Array[BreakableGlass] = []
	for i in 5:
		panes.append(_pane(Vector3(-20 + i * 0.5, 1.5, 12)))
	get_tree().call_group(&"hanging_fixtures", &"blast", Vector3(-19, 1, 10))
	_check(panes.all(func(p: BreakableGlass) -> bool: return p.broken), "explosion must break glass in range")
	_check(GlassShards.active_count(get_tree()) <= GlassShards.MAX_SHARDS, "shard budget")
	# 4. shards expire
	await U.seconds(self, GlassShards.LIFETIME + 0.5)
	_check(GlassShards.active_count(get_tree()) == 0, "shards expire after their lifetime")
	# 5. environment reactions move on a blast and settle (physics process off at rest)
	var fx := SwingingFixture.new()
	fx.position = Vector3(0, 8, 0)
	add_child(fx)
	var panel := LoosePanel.new()
	panel.position = Vector3(5, 6, 0)
	add_child(panel)
	get_tree().call_group(&"hanging_fixtures", &"blast", Vector3(2, 0, 2))
	await U.wait(self, 10)
	_check(not fx.rotation.is_zero_approx() and absf(panel.rotation.x) > 0.0, "fixtures must react to a blast")
	await U.seconds(self, 25.0)
	_check(not fx.is_physics_processing() and not panel.is_physics_processing(), "fixtures must settle and sleep")
	# 6. roller door opens by explosion
	var door := RollerDoor.new()
	door.position = Vector3(0, 2, -30)
	add_child(door)
	door.blast(Vector3(0, 1, -25))
	await U.seconds(self, 1.0)
	_check(door.is_open and door.collision_layer == 0, "explosion must open the roller door")
	if fails.is_empty():
		print("SMOKE GLASS PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("SMOKE GLASS FAIL " + m)
		get_node("/root/AudioDirector").quit_game(1)
