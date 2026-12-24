class_name MixedChain
extends RefCounted
## Kills of different kinds in quick succession: gun, kick, hook, blast, prop and every trap are one kind each (S8).
## A repeated kind neither counts nor breaks the chain, only time does. Pure logic: callers pass `now` in seconds.
## Points, names and texts are ordinary awards in default_skillshots.tres, so the codex lists them like all others.

const STEPS := {3: &"mixed_shift", 4: &"full_rotation", 5: &"whole_toolbox"}
const TRAP := "environment:"

var kinds := PackedStringArray()   ## kinds of the running chain, in order
var _deadline := 0.0
var _paid := {}                    ## award id -> times it was paid (SkillshotDef.decay_window)

## The one kind a kill belongs to. A trap beats what sent the victim there, a kick or hook beats the gun.
static func kind_of(info: Dictionary) -> String:
	var tags: Array = info.get("tags", [])
	for tag in tags:
		var name := str(tag)
		if name.begins_with(TRAP) and name not in ["environment:explosion", "environment:prop"]:
			return name.trim_prefix(TRAP).replace("_", " ").to_upper()
	if tags.has("environment:explosion") or info.get("source") == "explosion":
		return "BLAST"
	if tags.has("environment:prop") or info.get("source") == "prop":
		return "PROP"
	if info.get("source") in ["kick", "slide_kick", "impact"]:
		return "KICK"
	if tags.has("lash") or info.get("source") in ["lash", "sling", "rip"]:
		return "HOOK"
	return "GUN" if info.get("player_shot", false) else ""

## Counts one kill. Returns the award it completes, or {}.
func add(info: Dictionary, now: float, set: SkillshotSet) -> Dictionary:
	var kind := kind_of(info)
	if kind.is_empty():
		return {}
	if now > _deadline:
		kinds.clear()
	_deadline = now + set.mixed_window
	if kinds.has(kind):
		return {}
	kinds.append(kind)
	var id: StringName = STEPS.get(kinds.size(), &"")
	if id == &"":
		return {}
	var out := {}
	for d in set.defs:
		if d.id == id:
			var times: Array = _paid.get(id, []).filter(func(t: float) -> bool: return now - t <= d.decay_window)
			out = {"id": id, "name": d.display_name, "points": d.points_for(times.size()), "base": d.points,
				"repeats": times.size(), "kinds": kinds.duplicate()}
			times.append(now)
			_paid[id] = times
	if kinds.size() == STEPS.keys().max():
		kinds.clear()
	return out
