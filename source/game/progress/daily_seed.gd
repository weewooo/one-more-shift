class_name DailySeed
extends RefCounted
## Daily run: one Endless seed per calendar day (local date), the same for every restart that day, so runs compare.
## Active while the SceneTree carries META; the title's normal Play / going back to the title clears it.

const META := &"daily_seed"

static func date_key(d: Dictionary) -> String:
	return "%04d-%02d-%02d" % [int(d.get("year", 0)), int(d.get("month", 0)), int(d.get("day", 0))]

## Pure: stable positive seed for a date key.
static func seed_for(key: String) -> int:
	return int(("endless-daily-" + key).hash()) & 0x7fffffff

static func today_key() -> String:
	return date_key(Time.get_date_dict_from_system())

static func begin(tree: SceneTree) -> int:
	var key := today_key()
	tree.set_meta(META, {"key": key, "seed": seed_for(key)})
	return seed_for(key)

static func clear(tree: SceneTree) -> void:
	if tree.has_meta(META):
		tree.remove_meta(META)

## {key, seed} of the active daily run, or {}.
static func active(tree: SceneTree) -> Dictionary:
	return tree.get_meta(META) if tree.has_meta(META) else {}
