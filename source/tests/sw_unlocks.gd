extends SceneTree
## Only run under a separate, empty sw_unlocks_* APPDATA folder.
const Progress := preload("res://game/progress/attachment_progress.gd")
const Catalog := preload("res://game/weapons/attachment_catalog.gd")
var errors: Array[String] = []
var bus: Node
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors.append(label)

func _kill(info: Dictionary, duplicate := false, enemy := true) -> void:
	var actor := Node.new()
	root.add_child(actor)
	if enemy:
		actor.add_to_group(&"enemy")
	bus.killed.emit(actor, info)
	if duplicate:
		bus.killed.emit(actor, info)
	actor.free()

func _run() -> void:
	var appdata := OS.get_environment("APPDATA")
	if not appdata.get_file().begins_with("sw_unlocks_") or FileAccess.file_exists(Progress.PATH) \
			or FileAccess.file_exists(RunRecords.PATH) or FileAccess.file_exists(PushBoard.PATH):
		printerr("SW_UNLOCKS requires empty temporary APPDATA sw_unlocks_*")
		root.get_node("AudioDirector").quit_game(2)
		return
	bus = root.get_node("Events")
	var shot := {"player_shot": true, "tags": ["headshot"], "distance": 7.0}
	var records := RunRecords.new_records()
	records["total_kills"] = 123
	_check(RunRecords.save_records(records) == OK, "legacy profile")
	_kill(shot)
	_check(not Progress.unlocked(&"brake"), "training/menu credited")
	_check(not Progress.equip(&"smg", ["brake"]), "locked attachment accepted")
	var owner_node := Node.new()
	root.add_child(owner_node)
	var run := PushRun.new()
	owner_node.add_child(run)
	_kill(shot, false, false)
	_kill({"source": "enemy", "player_shot": true})
	paused = true
	_kill(shot)
	paused = false
	_check(not FileAccess.file_exists(Progress.PATH), "non-enemy, friendly fire or pause credited")
	_kill(shot, true)
	_check(Progress.unlocked(&"brake") and Progress.status(&"brace").current == 1, "first kill")
	_check(Progress.status(&"rail").current == 1 and Progress.status(&"quickgrip").current == 1, "duplicate")
	_check(Progress.equip(&"revolver", ["brake"]), "equip early unlock")
	bus.player_died.emit()
	_kill(shot)
	_check(Progress.status(&"rail").current == 1, "post-death credit")
	owner_node.free()
	var second := Progress.new()
	root.add_child(second)
	second.start(bus)
	second.start(bus)
	_kill(shot)
	_check(Progress.status(&"quickgrip").current == 1, "restart carried kill clock")
	second._physics_process(5.1)
	_kill(shot)
	_check(Progress.status(&"quickgrip").current == 1, "outside pair window")
	for i in 3:
		_kill({"player_shot": true, "distance": 15.0})
	_kill({"source": "kick", "tags": ["kick"]})
	_kill({"source": "hazard", "tags": ["lash", "kick", "pull_kick", "environment:spikes"]}, true)
	second.free()
	for id in Catalog.IDS:
		var state := Progress.status(id)
		_check(state.unlocked and state.current == state.goal and not state.task.is_empty(), "goal " + id)
	for weapon in Loadout.WEAPONS:
		_check(Progress.equip(weapon, ["rail", "brake"]), "valid pair " + String(weapon))
	_check(Progress.equip(&"pump", ["brace", "wrap"]), "separate pump")
	_check(not Progress.equip(&"pump", ["brake", "extension"]), "same slot")
	_check(not Progress.equip(&"pump", ["brake", "brace", "wrap"]), "third attachment")
	_check(not Progress.equip(&"pump", ["missing"]) and not Progress.equip(&"missing", []), "unknown IDs")
	_check(Progress.equipped(&"pump") == ["brace", "wrap"] and Progress.equipped(&"ar") == ["rail", "brake"], "persistence")
	_check(Progress.equip(&"pump", []) and Progress.equipped(&"pump").is_empty(), "clear")
	_check(RunRecords.load_records().total_kills == 123, "overwrote legacy records")
	var cfg := ConfigFile.new()
	cfg.set_value("counts", "brake", "1")
	cfg.set_value("counts", "extension", 999)
	cfg.set_value("counts", "rail", -1)
	cfg.set_value("equipped", "ar", ["brake", "extension", null, 2, "rail"])
	_check(cfg.save(Progress.PATH) == OK and Progress.equipped(&"ar").is_empty(), "corrupt profile bleed")
	cfg.set_value("counts", "brake", 1)
	cfg.save(Progress.PATH)
	_check(Progress.equipped(&"ar") == ["brake"], "legacy unlocked only")
	cfg.set_value("meta", "version", 99)
	cfg.save(Progress.PATH)
	_check(not Progress.unlocked(&"brake") and not Progress.equip(&"ar", []), "overwrote future profile")
	for label in errors:
		printerr("SW_UNLOCKS FAIL ", label)
	print("SW_UNLOCKS ", "PASS" if errors.is_empty() and checks >= 28 else "FAIL", " checks=", checks, " errors=", errors.size())
	root.get_node("AudioDirector").quit_game(0 if errors.is_empty() and checks >= 28 else 1)
