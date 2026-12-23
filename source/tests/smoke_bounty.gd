extends Node
## Bounty + records smoke (headless): Endless with enemies, mark one enemy as bounty, kill it as the player, expect the
## Bounty Hunter award, the glow removed, a combo window payload, adrenaline kick charge, finish_run writing records.
## godot --headless --path . res://tests/smoke_bounty.tscn

var fails: Array = []
var awards: Array = []

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	var world := (load("res://game/world/gen/endless_rooms.tscn") as PackedScene).instantiate() as Node3D
	world.seed_override = 4242
	world.enemies = true
	add_child(world)
	get_node("/root/Events").skillshot.connect(func(a: Dictionary) -> void: awards.append(a))
	var ui := world.get_node("UI") as UiRoot
	_check(ui.bounty != null and ui.combo != null, "UiRoot must own BountyDirector and ComboWindow")
	_check(ui.best_watch != null and ui.best_watch.stats == ui.stats, "BestWatch must read the run stats")
	var enemy: Node3D = null
	for i in 600:
		await _frames(1)
		for e in get_tree().get_nodes_in_group(&"enemy"):
			if e.has_method("is_dead") and not e.is_dead():
				enemy = e
				break
		if enemy != null:
			break
	_check(enemy != null, "no enemy spawned in 10 s")
	if enemy != null:
		ui.bounty.mark(enemy)
		_check(enemy.has_meta(&"bounty"), "marked enemy needs the bounty meta")
		await _frames(2)
		var dmg: Node = enemy.get("damageable")
		dmg.take_damage(99999.0, {"source": "weapon", "player_shot": true, "tags": ["headshot"], "distance": 20.0,
			"dir": Vector3.FORWARD, "point": enemy.global_position + Vector3(0, 1.6, 0), "impulse": 0.0})
		await _frames(4)
		var ids := awards.map(func(a: Dictionary) -> String: return str(a.get("id", "")))
		_check(ids.has("bounty_hunter"), "bounty kill must pay bounty_hunter, got %s" % [ids])
		_check(ui.bounty.target == null and ui.bounty.collected == 1, "bounty must resolve after the kill")
		_check(not is_instance_valid(enemy) or not enemy.has_meta(&"bounty"), "bounty meta must be cleared")
		_check(awards.any(func(a: Dictionary) -> bool: return a.has("combo")), "style award must carry the combo payload")
	var player := world.get("player") as Player
	get_node("/root/Events").skillshot.emit({"id": &"skeet", "name": "Skeet", "points": 1, "combo": SkillshotScorer.MAX_CHAIN, "window": 4.0})
	await _frames(1)
	_check(player.kick.overdrive > 0.0, "a maxed chain must charge the adrenaline kick")
	await _frames(2)
	ui.open_pause()
	ui._open_skills()
	await _frames(2)
	_check(ui.skill_list.visible and not ui.pause_panel.visible, "Skillshots page must replace the pause panel")
	# ART-05: awards are cards in one GridContainer per category under _rows (headings between them)
	var cards := 0
	for c in ui.skill_list._rows.get_children():
		if c is GridContainer:
			cards += c.get_child_count()
	_check(cards > 20 and cards == ui.skill_list._list.size(), "skillshot list must show every award (%d cards, %d awards)" % [cards, ui.skill_list._list.size()])
	ui._show_pause()
	_check(not ui.skill_list.visible and ui.pause_panel.visible, "Back returns to pause")
	ui.resume()
	var path := RunRecords.PATH
	var before := int(RunRecords.load_records()["runs"])
	ui.finish_run()
	ui.finish_run()   # idempotent
	var rec := RunRecords.load_records()
	_check(int(rec["runs"]) == before + 1, "finish_run must count exactly one run (%d -> %d)" % [before, int(rec["runs"])])
	_check(rec["codex"].has("bounty_hunter") or enemy == null, "codex must contain the earned award")
	_check(path != "", "records path")
	if fails.is_empty():
		print("SMOKE BOUNTY PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("SMOKE BOUNTY FAIL " + m)
		get_node("/root/AudioDirector").quit_game(1)
