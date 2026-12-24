class_name SkillshotEvaluator
extends Node
## Listens to Events.killed (created by the Player), scores each enemy kill with SkillshotScorer, converts the points into
## ammo for the player's weapons (AmmoReward) and announces every award on Events.skillshot for the HUD feed.
## Props (barrels, crates) and the player itself never score.

var scorer: SkillshotScorer
var mixed := MixedChain.new()
var holder: WeaponHolder
var total := 0           ## all points this session (pause menu only)
var awards := 0
var _clock := 0.0
var _hp_frac := 1.0

func chain_state() -> Vector2:
	return scorer.chain_state(_clock)

func _physics_process(dt: float) -> void:
	_clock += dt

func _ready() -> void:
	scorer = SkillshotScorer.new()
	Events.killed.connect(_on_killed)
	Events.health_changed.connect(func(c: float, m: float) -> void: _hp_frac = c / maxf(m, 1.0))

static func scores(target: Node) -> bool:
	return is_instance_valid(target) and not target.has_meta(&"no_points") and (target is TargetDummy or target.is_in_group(&"enemy"))

func _on_killed(target: Node, info: Dictionary) -> void:
	if not scores(target) or info.get("source") == "enemy":
		return
	if info.has("attacker") and holder != null and info["attacker"] != holder.player:
		return   # multiplayer: only the shooter scores (offline kills carry no attacker)
	handle_kill(SkillshotScorer.with_context(info, target, _hp_frac), _clock, target)

## Scores a kill and pays out. Returns the award dictionaries (id, name, points, ammo).
func handle_kill(info: Dictionary, now: float, target: Node = null) -> Array[Dictionary]:
	var res := scorer.score(info, now)
	var milestone := mixed.add(info, now, scorer.set)
	if not milestone.is_empty():
		res.append(milestone)
	for a in res:
		var ammo := holder.reward_points(float(a["points"])) if holder != null else 0
		a["ammo"] = ammo
		total += int(a["points"])
		awards += 1
		a["total"] = total
		if target != null:
			a.victim_id = target.get_instance_id()
			if info.has("hazard_id"):
				a.hazard_id = info.hazard_id
		if target != null and a.get("feedback") == SkillshotDef.Feedback.HIGHLIGHT:
			var local := target.get("local_time") as LocalTime
			var incoming := local.target_scale() if local != null else 1.0
			if scorer.highlight(local, a, now):
				# A kick can still own a slower clock at contact. Make the finish
				# perceptible without extending its window or overriding the kick.
				if incoming < 1.0:
					local.push(&"skillshot_finish", minf(scorer.set.local_scale, incoming * Launch.response.moving_focus_ratio), scorer.set.duration)
				a.sound = scorer.set.sound
				a.highlight = true
		Events.skillshot.emit(a)
	return res
