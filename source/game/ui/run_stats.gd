class_name RunStats
extends Node
## Run statistics for the pause menu and the death summary: time, distance, hall reached, score, best chain and combos.
## The data dictionary lives in a SceneTree meta so it survives the scene reload between halls; a new run (hall 1) resets it.
## The record/format helpers are static and pure (headless-testable).

const META := &"run_stats"
const COMBO_GAP := 4.0     ## seconds between awards that still count as one combo (matches the scorer chain window)
const MAX_COMBOS := 12

var data: Dictionary = new_data()
var alive := true
var _last_pos := Vector3.INF

static func new_data() -> Dictionary:
	return {"time": 0.0, "distance": 0.0, "room": 1, "score": 0, "kills": 0, "best_chain": 0, "combos": [], "awards_seen": {}}

## Adds one Events.skillshot payload. Awards closer than COMBO_GAP to the previous one extend the current combo.
static func record_award(d: Dictionary, award: Dictionary) -> void:
	var now := float(d["time"])
	var combos: Array = d["combos"]
	var entry := {"name": str(award.get("name", "")), "points": int(award.get("points", 0)), "ammo": int(award.get("ammo", 0)),
		"chain": int(award.get("chain", 1))}
	if combos.is_empty() or now - float(combos.back()["t"]) > COMBO_GAP:
		combos.append({"awards": [], "total": 0, "t": now, "chain": 1})
	var c: Dictionary = combos.back()
	if award.has("id"):
		var seen: Dictionary = d.get_or_add("awards_seen", {})
		seen[str(award["id"])] = int(seen.get(str(award["id"]), 0)) + 1
	c["awards"].append(entry)
	c["total"] = int(c["total"]) + entry["points"]
	c["t"] = now
	c["chain"] = maxi(int(c["chain"]), entry["chain"])
	d["best_chain"] = maxi(int(d["best_chain"]), entry["chain"])
	d["score"] = int(award.get("total", int(d["score"]) + entry["points"]))
	while combos.size() > MAX_COMBOS:
		combos.pop_front()

static func last_combo(d: Dictionary) -> Dictionary:
	var combos: Array = d["combos"]
	return combos.back() if not combos.is_empty() else {}

## Best combos by total points, highest first.
static func best_combos(d: Dictionary, count := 3) -> Array:
	var list: Array = (d["combos"] as Array).duplicate()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["total"]) > int(b["total"]))
	return list.slice(0, count)

static func format_time(seconds: float) -> String:
	var s := int(seconds)
	return "%d:%02d" % [s / 60, s % 60]

static func combo_text(c: Dictionary) -> String:
	if c.is_empty():
		return "No combo yet"
	var parts: PackedStringArray = []
	for a in c["awards"]:
		parts.append("%s +%d" % [a["name"], a["points"]])
	var s := "  /  ".join(parts)
	return "%s   =  %d%s" % [s, c["total"], ("   (chain x%d)" % c["chain"]) if int(c["chain"]) > 1 else ""]

## RunRecords keys of `rows`, same order (summary marks new personal bests per row).
const ROW_KEYS := ["time", "distance", "room", "score", "best_chain"]

## Label/value rows for the summary and pause screens.
static func rows(d: Dictionary) -> Array:
	return [["Time", format_time(float(d["time"]))], ["Distance", "%d m" % roundi(float(d["distance"]))],
		["Hall reached", "%02d" % int(d["room"])], ["Score", str(int(d["score"]))], ["Best chain", "x%d" % maxi(1, int(d["best_chain"]))]]

## Called when the scene starts. Hall 1 begins a fresh run; later halls continue the stored one.
func begin(room: int) -> void:
	alive = true
	_last_pos = Vector3.INF
	var tree := get_tree()
	var stored: Variant = tree.get_meta(META) if tree.has_meta(META) else null
	if room <= 1 or not stored is Dictionary:
		stored = new_data()
		tree.set_meta(META, stored)
	data = stored
	data["room"] = room

func reset_run() -> void:
	alive = true
	_last_pos = Vector3.INF
	if get_tree().has_meta(META):
		get_tree().remove_meta(META)
	data = new_data()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var ev := get_node("/root/Events")   # no autoload identifier: scripts stay loadable in `-s` test runs
	ev.skillshot.connect(func(award: Dictionary) -> void:
		if alive:
			record_award(data, award))
	ev.killed.connect(func(_t: Node, info: Dictionary) -> void:
		if alive and info.get("source") != "enemy" and _t is Node and NetShare.mine(info) and not _t.is_in_group(&"player"):
			data["kills"] = int(data["kills"]) + 1)
	ev.player_died.connect(func() -> void: alive = false)

func _process(dt: float) -> void:
	if not alive:
		return
	data["time"] = float(data["time"]) + dt
	var ps := get_tree().get_nodes_in_group(&"player")
	if ps.is_empty():
		return
	var p := (ps[0] as Node3D).global_position
	if _last_pos != Vector3.INF:
		var step := Vector2(p.x - _last_pos.x, p.z - _last_pos.z).length()
		if step < 6.0:   # ignore teleports / scene resets
			data["distance"] = float(data["distance"]) + step
	_last_pos = p
