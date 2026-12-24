class_name DailyTasks
extends RefCounted
## Three small tasks per calendar day, the same for everybody on that date (S8). The first one works in every mode,
## co-op included. Pure helpers: UnlockAccount stores the counts and pays the reward, RunPayout reports the events.

const KEEP_DAYS := 8   ## remembered days, so a changed clock cannot pay the same day twice

static func for_day(key: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = DailySeed.seed_for("tasks-" + key)
	var common := []
	var skill := []
	for task: Dictionary in UnlockCatalog.data().tasks:
		(common if task.get("everywhere", false) else skill).append(task)
	var out := []
	for pool: Array in [common, skill, skill]:
		if not pool.is_empty():
			out.append(pool.pop_at(rng.randi() % pool.size()))
	return out

## Names of everything one kill counts as, for the daily tasks and for the challenges of locked guns.
static func kill_events(info: Dictionary) -> Array:
	var out := ["kill"]
	for tag in info.get("tags", []):
		out.append(str(tag))
	var kind := MixedChain.kind_of(info)
	if info.get("source") == "hazard" or kind not in ["", "GUN", "KICK", "HOOK", "BLAST", "PROP"]:
		out.append("trap")
	if kind == "BLAST":
		out.append("blast")
	if info.get("player_shot", false) and info.has("distance"):
		var metres := float(info.distance)
		if metres < 5.0:
			out.append("gun_near")
		if metres > 30.0:
			out.append("gun_long")
		if metres > 20.0 and out.has("headshot"):
			out.append("headshot_far")
	return out

## Adds `counts` {task id: amount} to the stored days and returns the tasks that were completed by it.
static func fold(days: Dictionary, key: String, counts: Dictionary) -> Array:
	var day: Dictionary = days.get_or_add(key, {"counts": {}, "paid": []})
	var done := []
	for task: Dictionary in for_day(key):
		var goal := int(task.goal)
		var n := mini(goal, int(day.counts.get(task.id, 0)) + maxi(0, int(counts.get(task.id, 0))))
		day.counts[task.id] = n
		if n >= goal and not day.paid.has(task.id):
			day.paid.append(task.id)
			done.append(task)
	var keys := days.keys()
	keys.sort()
	for old: String in keys:
		if days.size() > KEEP_DAYS and old != key:
			days.erase(old)
	return done
