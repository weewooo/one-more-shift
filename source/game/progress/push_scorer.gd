class_name PushScorer
extends RefCounted
## Pure Push math (headless-testable). Score = award points x multiplier. The multiplier is a short chain counter, not a
## permanent meter (R39): it rises per scored award and per new hall, holds for `hold_time` after the last action, then
## drains back to x1 over `drain_time` and the chain resets.

var t: PushTuning
var mult := 1.0
var max_mult := 1.0
var score := 0
var halls := 1          ## hall 1 = start
var chain := 0
var best_chain := 0
var idle := 0.0         ## seconds since the last action
var _drain_from := 1.0

func _init(tuning: PushTuning = null) -> void:
	t = tuning if tuning != null else PushTuning.new()

## Scores one award: returns the points actually added (after the multiplier that was active when it landed).
func add_points(points: int) -> int:
	# Remove binary drift from accumulated 0.1 steps before rounding half-points.
	var gained := roundi(snappedf(float(maxi(points, 0)) * mult, 0.000001))
	score += gained
	chain += 1
	best_chain = maxi(best_chain, chain)
	_bump(t.chain_step)
	return gained

## Any action that keeps the chain alive without points (a kill that gave no award).
func action() -> void:
	idle = 0.0

## New furthest hall `n`. Returns true when it was new (multiplier bonus per hall gained).
func reach_hall(n: int) -> bool:
	if n <= halls:
		return false
	_bump(t.hall_step * float(n - halls))
	halls = n
	return true

## Advances the hold/drain clock. Returns true when the multiplier value changed.
func tick(dt: float) -> bool:
	if mult <= 1.0:
		idle += dt
		return false
	var before := mult
	idle += dt
	if idle > t.hold_time:
		var k := clampf((idle - t.hold_time) / maxf(t.drain_time, 0.001), 0.0, 1.0)
		mult = lerpf(_drain_from, 1.0, k)
		if k >= 1.0:
			mult = 1.0
			chain = 0
	else:
		_drain_from = mult
	return not is_equal_approx(before, mult)

## 1 right after an action, 0 when the hold runs out (and while draining / at x1). Drives the meter ring.
func decay01() -> float:
	if mult <= 1.0 or idle >= t.hold_time:
		return 0.0
	return 1.0 - idle / maxf(t.hold_time, 0.001)

func _bump(step: float) -> void:
	mult = minf(mult + step, t.max_mult)
	_drain_from = mult
	max_mult = maxf(max_mult, mult)
	idle = 0.0

func stats() -> Dictionary:
	return {"score": score, "halls": halls, "max_mult": snappedf(max_mult, 0.01), "best_chain": best_chain}
