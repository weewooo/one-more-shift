class_name ArenaUnlock
extends RefCounted
## Reaching hall ROOMS_NEEDED in Endless unlocks Arena even on an unranked run.
## Title screen: `ArenaUnlock.is_arena_unlocked()` enables the button; `ArenaUnlock.hint()` is the tooltip/lock text.

const ROOMS_NEEDED := 5

static func _furthest_room(rec: Dictionary) -> int:
	# Preserve unlocks from profiles created before unranked progress was tracked separately.
	return maxi(int(rec.get("arena_room", 0)), int((rec.get("best", {}) as Dictionary).get("room", 0)))

static func is_unlocked_in(rec: Dictionary) -> bool:
	return _furthest_room(rec) >= ROOMS_NEEDED

static func is_arena_unlocked(path := RunRecords.PATH) -> bool:
	return is_unlocked_in(RunRecords.load_records(path))

static func hint(path := RunRecords.PATH) -> String:
	var best := _furthest_room(RunRecords.load_records(path))
	return "Reach room %d in Endless to unlock (best: %d)" % [ROOMS_NEEDED, best]

## Locked arena button: disabled, readable label, unlock hint as tooltip.
static func apply_lock(b: Button, unlocked: bool, hint_text: String) -> void:
	b.disabled = not unlocked
	b.text = "ARENA" if unlocked else "ARENA  (LOCKED)"
	b.tooltip_text = "" if unlocked else hint_text
