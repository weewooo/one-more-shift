extends RefCounted
## Balance of a body that was hit, seen from above (pure, no nodes): an inverted pendulum over two feet. `c` is where his weight is, `v` its
## speed, c + v / omega the place where a foot would have to stand to stop him. Inside his feet he holds it with his ankles, outside he has
## to step there, a little late and too short the weaker he is, so the next step follows at once. A step that misses by too much = he falls.
## Nothing is prepared: direction, number and length of the steps come from the hits, his own speed, his feet and what strength is left.
## World metres on the floor, x and z of a Vector3 as Vector2. Design and start values: docs/BODIES.md.

const TIPS := 0.33             ## m/s one pistol round tips him along its way
const LOSS := 0.38              ## strength it costs
const FLOOR_S := 0.25
const REST := 0.07              ## s on both feet between two steps while he goes on his way
const HEEL := 0.055             ## m from the ankle to the end of the sole
const TOE := 0.20
const HALF := 0.045
const NEAR := 0.03              ## m outside his feet that he still ignores
const LOST := 0.36             ## m outside the new sole: nobody catches that any more, ahead he can run after it
const BACK := 0.35              ## m, longest step from the standing foot
const SIDE := 0.62
const AHEAD := 0.55
const SWING := 0.25             ## s
const SURE := 0.40              ## share of the way to the right place a step reaches without any strength
const RUNS := 0.25              ## more of it for every m/s he is going ahead anyway
const LEAPS := 0.35             ## and m of longer stride

var c := Vector2.ZERO
var v := Vector2.ZERO
var feet: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]      ## ankles, left and right
var ahead := Vector2(0, -1)
var right := Vector2(1, 0)
var omega := 3.2
var s := 1.0                    ## strength
var back := 1.9                 ## s from nothing to full
var waits := 0.5                ## s before strength comes back
var one_back := 1.9             ## s, after one hit
var more_back := 0.4            ## s for every further hit
var most_back := 3.0
var will := Vector2.ZERO        ## m/s, where he wants to go. As soon as he has a little strength he stumbles on that way, in his own steps
var strides := 0                ## steps in a row on his own way
var ebb := 0.0                  ## 1/s, the dying lose theirs
var heavy := 1.0
var outside := 0.0              ## m the capture point is beside his feet
var over := Vector2.ZERO        ## the way he tips, that long
var swing := -1                 ## foot in the air
var from := Vector2.ZERO
var to := Vector2.ZERO
var t := 0.0
var time := SWING
var steps := 0
var landed := -1                ## foot that came down in this step(), else -1
var calm := 0.0                 ## s without any trouble
var fallen := false
var way := Vector2.ZERO         ## he goes down there
var chance: RandomNumberGenerator      ## null = always the same (tests)
var held := false               ## something solid holds him that way
var _since := 9.0
var _late := 0.0
var _last := -1
var _hits := 0
var _rest := 0.0

func hit(dir: Vector2, felt: float) -> void:
	v += dir * TIPS * felt / heavy * (0.9 if ebb <= 0.0 else 1.0)      # the living brace themselves
	s = maxf(FLOOR_S, s - LOSS * felt / heavy) if ebb <= 0.0 else maxf(0.0, s - LOSS * 0.5 * felt / heavy)
	_hits += 1
	back = minf(most_back, one_back + more_back * (_hits - 1))
	_since = 0.0
	calm = 0.0
	strides = 0

## What of his will the legs can carry out right now.
func wants() -> Vector2:
	return will * clampf((s - 0.12) / 0.4, 0.0, 1.0) if _since > 0.3 and ebb <= 0.0 and not held else Vector2.ZERO

func going() -> Vector2:
	return c + v / omega

func _luck(low: float, high: float) -> float:
	return chance.randf_range(low, high) if chance != null else (low + high) * 0.5

func _sole(i: int) -> PackedVector2Array:
	var a := feet[i] + ahead * TOE
	var b := feet[i] - ahead * HEEL
	return [a + right * HALF, a - right * HALF, b - right * HALF, b + right * HALF]

## What his feet cover, pulled together around its middle the weaker he is.
func area() -> PackedVector2Array:
	var hull := PackedVector2Array()
	for i in 2:
		if i != swing:
			hull.append_array(_sole(i))
	if swing < 0:
		hull = Geometry2D.convex_hull(hull)
		hull.remove_at(hull.size() - 1)
	var mid := Vector2.ZERO
	for p in hull:
		mid += p / hull.size()
	var firm := 0.4 + 0.6 * s
	for i in hull.size():
		hull[i] = mid + (hull[i] - mid) * firm
	return hull

static func clamp_into(area_: PackedVector2Array, p: Vector2) -> Vector2:
	if Geometry2D.is_point_in_polygon(p, area_):
		return p
	var best := area_[0]
	var least := INF
	for i in area_.size():
		var q := Geometry2D.get_closest_point_to_segment(p, area_[i], area_[(i + 1) % area_.size()])
		var d := q.distance_squared_to(p)
		if d < least:
			least = d
			best = q
	return best

func step(dt: float) -> void:
	landed = -1
	if fallen:
		v += way * 3.0 * dt
		c += v * dt
		return
	_since += dt
	if ebb > 0.0:
		s = maxf(0.0, s - ebb * dt)
	var on := wants()
	var goes := on.length() > 0.1
	if ebb <= 0.0 and _since > waits:
		s = minf(1.0, s + dt * 0.75 / back * (1.0 if goes or swing < 0 and outside < 0.001 else 0.4))      # hardly any while he fights for it
	var under := area()
	var xi := going()
	var cop := clamp_into(under, xi)
	if goes and swing >= 0:      # who walks lets himself fall ahead over the standing foot
		cop = cop.lerp(feet[1 - swing] + ahead * 0.05, 0.85)
	over = xi - cop
	outside = over.length()
	if swing < 0 and outside < 0.001 and not goes:      # nothing to catch: he brings his weight back over the middle
		var mid := (feet[0] + feet[1]) * 0.5 + ahead * 0.06
		cop = clamp_into(under, xi + (xi - mid) * 0.5)
	v += omega * omega * (c - cop) * dt
	c += v * dt
	calm = calm + dt if outside < 0.001 and swing < 0 else 0.0
	if swing >= 0:
		t += dt / time
		if t < 0.6:      # he corrects the step while the foot is in the air
			to = to.lerp(_target(swing, cop, (1.0 - t) * time), 1.0 - exp(-dt * 8.0))
		if t >= 1.0:
			feet[swing] = to
			landed = swing
			_last = swing
			swing = -1
			steps += 1
			strides = strides + 1 if goes else 0
			_late = 0.0
			_rest = 0.0
			xi = going()
			var miss := xi - clamp_into(area(), xi)
			if miss.length() > LOST * (1.0 + 0.8 * maxf(0.0, miss.normalized().dot(ahead))):
				fall(miss)
		return
	if held:
		return
	_rest += dt
	if goes and _rest > REST and (outside < 0.10 or over.normalized().dot(on.normalized()) > 0.6):
		over = on
		_step_out(cop, 1 - _last if _last >= 0 else -1)
	elif outside > NEAR:
		_late += dt
		if _late >= 0.08 + 0.10 * (1.0 - s):
			if s <= 0.02:
				fall(over)
				return
			_step_out(cop)
	else:
		_late = 0.0
		# Nobody stops or stays in a split: the foot behind comes after.
		var split := feet[0] - feet[1]
		if split.length() > 0.42 and (v.length() > 0.3 or calm > 0.15):
			over = v if v.length() > 0.3 else -ahead * signf(split.dot(ahead)) * 0.01
			_step_out(cop)

func fall(towards: Vector2) -> void:
	if not fallen:
		fallen = true
		way = towards.normalized() if towards.length() > 0.001 else (v.normalized() if v.length() > 0.05 else -ahead)

func _step_out(cop: Vector2, which := -1) -> void:
	var dir := over.normalized()
	var lead := (feet[0] - feet[1]).dot(dir)
	swing = 0 if lead < 0.0 else 1
	if absf(dir.dot(right)) > 0.7:      # sideways the foot on that side goes, as long as the legs are not in a split
		swing = 1 if dir.dot(right) > 0.0 else 0
		if absf((feet[0] - feet[1]).dot(right)) > 0.5:
			swing = 1 - swing
	elif absf(lead) < 0.08 and _last >= 0:
		swing = 1 - _last
	if which >= 0:
		swing = which
	from = feet[swing]
	t = 0.0
	time = SWING * _luck(0.8, 1.3)
	_noise = _luck(-0.10, 0.14)
	to = _target(swing, cop, time)

var _noise := 0.0

func _target(i: int, cop: Vector2, left: float) -> Vector2:
	var stance := feet[1 - i]
	var xi := cop + (going() - cop) * exp(omega * left)
	var short := minf(1.0, SURE + 0.6 * s)
	var fast := maxf(0.0, v.dot(ahead))
	var reach := (xi - stance) * minf(1.0 + 0.35 * minf(1.0, fast), short + RUNS * minf(1.5, fast))      # ahead is the way everybody can walk
	var go := wants()
	var goes := go.length() > 0.1
	if goes:      # the foot lands so far behind the place that would stop him that he keeps this speed
		var beat := SWING + REST
		reach = (xi - go * beat / (exp(omega * beat) - 1.0) - stance) * lerpf(0.85, 1.0, s)
	var on := clampf(reach.dot(ahead) - (0.05 if goes or reach.dot(ahead) > 0.0 else -HEEL * 0.5), -BACK, AHEAD + LEAPS * fast)
	var o := 1.0 if i == 1 else -1.0
	var out := (xi - stance).dot(right) * o
	var wild := clampf(maxf(clampf(out, 0.16, SIDE) * lerpf(0.85, 1.0, s) + 0.08, 0.27 if ebb <= 0.0 else 0.20) + _noise, 0.11, SIDE)      # never through the other leg
	# With his strength the steps get narrow and safe again, else he would waddle from one side to the other for ever.
	var sure := 1.0 if goes else clampf((s - 0.45) / 0.35, 0.0, 1.0)
	var beside := lerpf(wild, clampf(out + 0.06 + _noise * 0.25 * (1.3 - s), 0.13, SIDE), sure)
	return stance + ahead * on + right * o * beside

