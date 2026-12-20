class_name SkillshotDef
extends Resource
## One named award. A kill earns it when its tag set contains all of `tags_all`, at least one of `tags_any` (if any are
## listed) and none of `tags_none`. Tags are the hit-info tags (lash, kick, headshot, environment:spikes, wallrun, ...) plus
## the derived ones SkillshotScorer adds (kill, shot, direct, double_kill, triple_kill, point_blank, last_bullet, long_range,
## multi_blast) and SkillshotEvaluator adds (low_health, bounty).
## Anti-farm: the same award again within `decay_window` s pays points * decay_factor^repeats, never below min_fraction.

@export var id: StringName = &""
@export var display_name := ""
@export var how_to := ""
enum Feedback { STANDARD, HIGHLIGHT }
@export var feedback := Feedback.STANDARD
@export var points := 50
@export var launch_points := 0   ## Optional payout for a single pull or kick into this hazard.
@export var tags_all: Array[String] = []
@export var tags_any: Array[String] = []
@export var tags_ordered: Array[String] = []   ## Causal subsequence, ignoring unrelated context tags.
@export var tags_none: Array[String] = []
@export var decay_window := 20.0
@export var decay_factor := 0.6
@export var min_fraction := 0.25

func matches(tags: Array) -> bool:
	var start := 0
	for step in tags_ordered:
		var at := tags.find(step, start)
		if at < 0:
			return false
		start = at + 1
	for t in tags_all:
		if not tags.has(t):
			return false
	for t in tags_none:
		if tags.has(t):
			return false
	if tags_any.is_empty():
		return true
	for t in tags_any:
		if tags.has(t):
			return true
	return false

func repeat_factor(repeats: int) -> float:
	return maxf(min_fraction, pow(decay_factor, float(repeats)))

## Points for an award that was already given `repeats` times inside the window (never 0).
func points_for(repeats: int) -> int:
	return maxi(1, roundi(points * repeat_factor(repeats)))
