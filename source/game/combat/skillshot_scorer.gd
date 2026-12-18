class_name SkillshotScorer
extends RefCounted
## Pure kill -> awards logic (no nodes, no clock: callers pass `now` in seconds). Several awards can stack on one kill; the
## same award repeated inside its window pays less (SkillshotDef.points_for). Fully headless-testable.

const DOUBLE_KILL_WINDOW := 1.5
const TRIPLE_KILL_WINDOW := 2.5   ## three kills inside this many seconds = triple_kill
const POINT_BLANK_M := 2.5
const LOW_HEALTH := 0.3   ## kills below this player health fraction earn the low_health tag (Second Wind)
const BLAST_WINDOW := 0.6
const LONG_RANGE_M := 35.0
const CHAIN_WINDOW := 4.0
const TRAP_WINDOW := 8.0
const TRAP_TAGS := ["environment:spikes", "environment:press", "environment:electric", "environment:live_wire",
	"environment:fan", "environment:void", "environment:hook"]
const MAX_CHAIN := 5            ## chain multiplier = 1 + CHAIN_STEP * (chain - 1): x2.0 at the cap
const CHAIN_STEP := 0.25
const META_AWARDS: Array[StringName] = [&"two_fer", &"chain_reaction", &"hat_trick", &"bounty_hunter"]   ## never count as the kill's style
const SET_PATH := "res://game/data/skillshots/default_skillshots.tres"

var set: SkillshotSet
var _kills: Array[float] = []
var _blasts: Array[float] = []
var _given := {}   ## Award ID or physical trap instance ID -> recent award times for this player.
var _last_style: StringName
var _chain := 0
var _deadline := 0.0

func _init(s: SkillshotSet = null) -> void:
	set = s if s != null else load(SET_PATH) as SkillshotSet

## Tags of a kill: the hit info tags plus everything derivable (see SkillshotDef). Does not change the history.
func kill_tags(info: Dictionary, now: float) -> Array:
	var tags: Array = []
	for t in info.get("tags", []):
		tags.append(str(t))
	tags.append("kill")
	var shot := bool(info.get("player_shot", false))
	if shot:
		tags.append("shot")
	var src := str(info.get("source", ""))
	# Launch tags retain their original order. A later pull alone cannot turn an earlier kick into a finisher.
	if src == "hazard" and tags.has("kick") and tags.find("kick") < tags.find("lash") and not tags.has("pull_kick"):
		tags.erase("kick")
	if shot or src == "kick" or src == "slide_kick":
		tags.append("direct")
	if shot and bool(info.get("last_bullet", false)):
		tags.append("last_bullet")
	var wpn: Variant = info.get("weapon")
	var wid := ""
	if wpn is Resource and wpn.get("id") != null:
		wid = str(wpn.get("id"))
	if shot and wid == "revolver" and float(info.get("distance", 0.0)) > LONG_RANGE_M:
		tags.append("long_range")
	if shot and float(info.get("distance", 99.0)) < POINT_BLANK_M:
		tags.append("point_blank")
	if _recent(_kills, now, DOUBLE_KILL_WINDOW) > 0:
		tags.append("double_kill")
	if _recent(_kills, now, TRIPLE_KILL_WINDOW) > 1:
		tags.append("triple_kill")
	if tags.has("environment:explosion") and _recent(_blasts, now, BLAST_WINDOW) > 0:
		tags.append("multi_blast")
	return tags

## Adds the world-context tags (player low_health, target bounty) to a copy of the kill info.
static func with_context(info: Dictionary, target: Node, hp_frac: float) -> Dictionary:
	var out := info.duplicate()
	var tags: Array = (info.get("tags", []) as Array).duplicate()
	if hp_frac > 0.0 and hp_frac < LOW_HEALTH:
		tags.append("low_health")
	if is_instance_valid(target) and target.has_meta(&"bounty"):
		tags.append("bounty")
	out["tags"] = tags
	return out

## A trap contact resolves to its strongest matching finish. Independent bounty rewards still pay.
## Generic tag-only awards without a contact or player impulse retain ordinary style stacking.
func _trap_finish(tags: Array, info: Dictionary) -> SkillshotDef:
	if not (info.has("hazard_id") or info.get("source") == "hazard" or info.has("environment")
			or tags.has("lash") or tags.has("kick") or tags.has("roller") or tags.has("prop_impact")):
		return null
	for tag in TRAP_TAGS:
		if not tags.has(tag):
			continue
		var best: SkillshotDef
		for d in set.defs:
			if not (d.tags_all.has(tag) or d.tags_any.has(tag)) or not d.matches(tags):
				continue
			if best == null or d.points > best.points:
				best = d
		return best
	return null

## Scores one kill. Returns [{id, name, points, base, repeats}] and records the kill / awards.
func score(info: Dictionary, now: float) -> Array[Dictionary]:
	var tags := kill_tags(info, now)
	var out: Array[Dictionary] = []
	var finish := _trap_finish(tags, info)
	for d in set.defs:
		if finish != null and d != finish and d.id != &"bounty_hunter":
			continue
		if not d.matches(tags):
			continue
		var key: Variant = d.id
		var window := TRAP_WINDOW if d == finish else d.decay_window
		if d == finish and int(info.get("hazard_id", 0)) != 0:
			key = int(info["hazard_id"])
		var times: Array = _given.get(key, [])
		times = times.filter(func(t: float) -> bool: return now - t <= window)
		var repeats := times.size()
		var award := {"id": d.id, "name": d.display_name, "points": d.points_for(repeats), "base": d.points, "repeats": repeats}
		if d == finish:
			_finish_points(award, d, tags, repeats)
		out.append(award)
		times.append(now)
		_given[key] = times
	# Count one style per kill. Repeated styles and plain kills break the chain.
	var style: StringName = &""
	var best := 0
	for a in out:
		if a.id not in META_AWARDS and a.base > best:
			style = StringName("trap:" + str(a.environment)) if a.has("environment") else a.id
			best = a.base
	if style == &"":
		_chain = 0
	else:
		_chain = mini(MAX_CHAIN, _chain + 1) if now <= _deadline and style != _last_style else 1
		_deadline = now + CHAIN_WINDOW
	_last_style = style
	if _chain > 1:
		for a in out:
			a.points = roundi(a.points * multiplier(_chain))
			if a.has("environment"):
				a.variety = true
		out.back()["chain"] = _chain
	if _chain > 0 and not out.is_empty():
		out.back()["combo"] = _chain          # combo window HUD: level + seconds left to extend it
		out.back()["window"] = CHAIN_WINDOW
	_kills.append(now)
	if tags.has("environment:explosion"):
		_blasts.append(now)
	_prune(now)
	return out

## The HUD receives the actual factors. One award feeds ammo and Push, even during a multi-kill.
static func _finish_points(award: Dictionary, d: SkillshotDef, tags: Array, repeats: int) -> void:
	var pair := d.tags_all.has("lash") and d.tags_all.has("kick")
	var stage := 3 if pair else (2 if tags.has("lash") or tags.has("kick") else 1)
	var base := d.launch_points if stage == 2 and d.launch_points > 0 else d.points
	var multi := 3 if tags.has("triple_kill") else (2 if tags.has("double_kill") else 1)
	var factor := d.repeat_factor(repeats)
	for tag in TRAP_TAGS:
		if tags.has(tag):
			award.environment = "roller" if tag == "environment:press" and tags.has("roller") else tag.trim_prefix("environment:")
			break
	award.stage = stage
	award.base = base
	award.trap_repeats = repeats
	award.trap_factor = factor
	award.variety = false
	award.multi = multi
	award.points = maxi(1, roundi(base * factor * (1.0 + 0.25 * (multi - 1))))

## A style chain at the cap charges the adrenaline kick (Kick.overdrive).
static func charges_overdrive(award: Dictionary) -> bool:
	return int(award.get("combo", 0)) >= MAX_CHAIN

static func multiplier(chain: int) -> float:
	return 1.0 + CHAIN_STEP * float(clampi(chain, 1, MAX_CHAIN) - 1)

## Current chain level (0 = none) and seconds left to extend it.
func chain_state(now: float) -> Vector2:
	return Vector2(_chain, maxf(0.0, _deadline - now)) if now <= _deadline else Vector2.ZERO

func reset() -> void:
	_chain = 0
	_last_style = &""
	_deadline = 0.0
	_kills.clear()
	_blasts.clear()
	_given.clear()

static func _recent(times: Array, now: float, window: float) -> int:
	var n := 0
	for t in times:
		if now - float(t) <= window:
			n += 1
	return n

func _prune(now: float) -> void:
	for key in _given.keys():
		if key is int and now - float(_given[key].back()) > TRAP_WINDOW:
			_given.erase(key)
	_kills = _kills.filter(func(t: float) -> bool: return now - t <= 30.0)
	_blasts = _blasts.filter(func(t: float) -> bool: return now - t <= 30.0)
