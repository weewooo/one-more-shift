class_name ReloadMoves
extends RefCounted
## What the gun, the magazine and both hands do during one reload: keys on the sound plan of the holder, which sets the timing.
## Lengths in metres and degrees in view space. The hands name grips of hand_grips.gd; a hand that holds a part follows it,
## so a magazine is never apart from the glove that carries it.

## Gun poses. "load" = held up while the magazine changes, "work" = while slide, bolt or handle is worked: [position, turn].
## "out" = the way the magazine leaves the well, "away" = where it goes below the picture.
const BOX := {
	&"pistol": {"load": [Vector3(-0.055, 0.080, 0.030), Vector3(17.0, 12.0, -30.0)], "work": [Vector3(-0.045, 0.062, 0.050), Vector3(6.0, 34.0, -16.0)],
		"out": Vector3(0.0, -0.098, 0.024), "away": [Vector3(-0.11, -0.27, 0.10), Vector3(20.0, 0.0, 35.0)], "work_grip": &"slide", "tempo": 0.24},
	&"midge": {"load": [Vector3(-0.055, 0.095, 0.030), Vector3(17.0, 12.0, -30.0)], "work": [Vector3(-0.045, 0.062, 0.050), Vector3(6.0, 14.0, -18.0)],
		"out": Vector3(0.0, -0.105, 0.036), "away": [Vector3(-0.11, -0.27, 0.10), Vector3(20.0, 0.0, 35.0)], "work_grip": &"slide", "tempo": 0.26},
	&"smg": {"load": [Vector3(-0.060, 0.055, 0.035), Vector3(14.0, 10.0, -26.0)], "work": [Vector3(-0.045, 0.030, 0.050), Vector3(5.0, 14.0, -16.0)],
		"out": Vector3(0.0, -0.175, 0.004), "away": [Vector3(-0.13, -0.33, 0.16), Vector3(26.0, 0.0, 34.0)], "work_grip": &"handle", "tempo": 0.32},
	&"tacker": {"load": [Vector3(-0.060, 0.060, 0.040), Vector3(16.0, 12.0, -32.0)], "work": [Vector3(-0.045, 0.040, 0.050), Vector3(5.0, 12.0, -14.0)],
		"out": Vector3(-0.012, -0.090, -0.010), "away": [Vector3(-0.13, -0.30, 0.16), Vector3(26.0, 10.0, 40.0)], "work_grip": &"handle", "tempo": 0.36},
	&"ar": {"load": [Vector3(-0.060, 0.055, 0.040), Vector3(14.0, 10.0, -26.0)], "work": [Vector3(-0.045, 0.040, 0.050), Vector3(5.0, 14.0, -16.0)],
		"out": Vector3(0.0, -0.150, 0.004), "away": [Vector3(-0.13, -0.33, 0.16), Vector3(26.0, 0.0, 34.0)], "work_grip": &"handle", "tempo": 0.36},
	&"carbine": {"load": [Vector3(-0.060, 0.060, 0.040), Vector3(15.0, 10.0, -28.0)], "work": [Vector3(-0.045, 0.040, 0.050), Vector3(5.0, 14.0, -16.0)],
		"out": Vector3(0.0, -0.070, 0.012), "away": [Vector3(-0.13, -0.33, 0.16), Vector3(34.0, 0.0, 34.0)], "work_grip": &"handle", "tempo": 0.33},
	&"dmr": {"load": [Vector3(-0.060, 0.050, 0.040), Vector3(12.0, 10.0, -28.0)], "work": [Vector3(-0.045, 0.040, 0.050), Vector3(4.0, 14.0, -18.0)],
		"out": Vector3(0.0, -0.085, 0.006), "away": [Vector3(-0.13, -0.34, 0.16), Vector3(30.0, 0.0, 34.0)], "work_grip": &"handle", "tempo": 0.38},
	&"kiln_arc": {"load": [Vector3(-0.060, 0.050, 0.040), Vector3(12.0, 10.0, -28.0)], "work": [Vector3(-0.045, 0.040, 0.050), Vector3(4.0, 14.0, -18.0)],
		"out": Vector3(0.0, -0.085, 0.006), "away": [Vector3(-0.13, -0.34, 0.16), Vector3(30.0, 0.0, 34.0)], "work_grip": &"handle", "tempo": 0.38},
	&"lmg": {"load": [Vector3(-0.055, 0.085, 0.030), Vector3(16.0, 12.0, -20.0)], "work": [Vector3(-0.045, 0.050, 0.050), Vector3(4.0, 14.0, -16.0)],
		"out": Vector3(0.0, -0.075, 0.0), "away": [Vector3(-0.17, -0.40, 0.18), Vector3(24.0, 0.0, 30.0)], "work_grip": &"handle", "tempo": 0.55},
}

## Guns that take their rounds one by one. "hand" feeds, the other one keeps hold. "seat" = where a round ends up (gun space, view size),
## "port" = where it waits before the push, seen from the seat, "away" = below the picture (view axes), "tilt" = turn of the part that is loaded.
const ROUNDS := {
	&"pump": {"left": true, "load": [Vector3(-0.020, 0.030, -0.020), Vector3(10.0, 9.0, -26.0)], "seat": Vector3(0.0, 0.034, -0.105),
		"port": [Vector3(0.0, -0.030, 0.045), Vector3(22.0, 0.0, 0.0)], "away": Vector3(-0.10, -0.24, 0.10), "tilt": 0.0, "shell": 0.0100, "size": 0.062},
	&"revolver": {"left": true, "load": [Vector3(-0.050, 0.070, 0.030), Vector3(8.0, 14.0, -28.0)], "seat": Vector3(0.0, 0.081, -0.0486),
		"port": [Vector3(-0.010, -0.004, 0.050), Vector3.ZERO], "away": Vector3(-0.09, -0.25, 0.08), "tilt": 0.0, "shell": 0.0, "size": 0.0},
	&"sniper": {"left": false, "load": [Vector3(-0.050, 0.040, 0.030), Vector3(4.0, 10.0, 24.0)], "seat": Vector3(0.0, 0.105, -0.024),
		"port": [Vector3(0.036, 0.012, 0.012), Vector3(0.0, 18.0, 0.0)], "away": Vector3(0.20, -0.22, 0.12), "tilt": 0.0, "shell": 0.0052, "size": 0.066},
	&"lever": {"left": false, "load": [Vector3(-0.060, 0.050, 0.030), Vector3(6.0, 12.0, 30.0)], "seat": Vector3(0.006, 0.036, -0.075),
		"port": [Vector3(0.024, -0.004, 0.040), Vector3(0.0, 26.0, 0.0)], "away": Vector3(0.18, -0.20, 0.12), "tilt": 0.0, "shell": 0.0058, "size": 0.052},
	&"break": {"left": true, "load": [Vector3(-0.050, 0.070, 0.040), Vector3(14.0, 10.0, -12.0)], "seat": Vector3(0.0, 0.053, -0.060),
		"port": [Vector3(0.0, 0.010, 0.070), Vector3.ZERO], "away": Vector3(-0.10, -0.26, 0.06), "tilt": -38.0, "shell": 0.0, "size": 0.0},
}
const ACTION := {&"kiln_scatter": &"pump", &"ridgeback": &"lever", &"splitter": &"break"}

const BACK := 0.40         ## s from the loading pose back to the shoulder

var gun: Array = []        ## [s, position, turn, stop]
var mag: Array = []
var left: Array = []       ## [s, grip, bow of the way there, how far the fingers open on it]
var right: Array = []
var gone: Array = []       ## spans in which nothing is carried: the old magazine is away, the round is in the gun
var pull := Vector2(-1.0, -1.0)   ## slide, bolt or charging handle: starts to move, is let go
var total := 1.0

static func smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / maxf(b - a, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func make(id: StringName, style: StringName, plan: Array[float], seconds: float, rounds: int, before: int) -> ReloadMoves:
	if style in [&"pistol", &"smg", &"ar"]:
		return box(id if BOX.has(id) else (style if BOX.has(style) else &"pistol"), plan, seconds)
	return rounds(style if ROUNDS.has(style) else &"revolver", plan, seconds, before)

## Guns fed round by round, plan = [open, one insert per round .., close]. `before` = rounds still in the gun.
static func rounds(style: StringName, plan: Array[float], seconds: float, before: int) -> ReloadMoves:
	var m := ReloadMoves.new()
	var d: Dictionary = ROUNDS[style]
	var n := plan.size() - 2
	var first := plan[1]
	var last := plan[n]
	var close := plan[n + 1]
	m.total = seconds
	var p: Vector3 = d.load[0]
	var r: Vector3 = d.load[1]
	var port: Array = d.port
	var turn := Basis.from_euler((r + Vector3(d.tilt, 0.0, 0.0)) * (PI / 180.0))
	var away: Vector3 = turn.inverse() * d.away
	var lean := (port[1] as Vector3) * 1.6
	# --- the round: up from the pouch, waits at the port, goes home; the hand is on it all the time
	var fetch := maxf(first - 0.24, 0.02)
	m.mag = [[fetch, away, lean, true]]
	m.gone = [Vector2(-1.0, fetch)]
	for i in range(1, n + 1):
		var t := plan[i]
		m.mag.append_array([[t - 0.085, port[0], port[1], false], [t, Vector3.ZERO, Vector3.ZERO, true], [t + 0.03, Vector3.ZERO, Vector3.ZERO, true]])
		if i < n:
			var step := plan[i + 1] - t
			# Quick loading keeps the next rounds in the palm, slow loading goes back to the pouch.
			var reach := clampf((step - 0.16) / 0.17, 0.0, 1.0)
			if style == &"pump":      # every shell comes from below the picture, one beat each, else it would appear in the open hand
				reach = clampf((step - 0.12) / 0.08, 0.0, 1.0)
			var middle := t + step * 0.46
			m.mag.append([middle, port[0] * (1.0 - reach) + away * reach, port[1] * (1.0 - reach) + lean * reach, true])
			m.gone.append(Vector2(t + 0.02, middle))
	m.gone.append(Vector2(last + 0.02, seconds + 1.0))
	# --- the gun: up, a nudge with every round, back
	m.gun = [[0.0, Vector3.ZERO, Vector3.ZERO, true]]
	var hold := &"hold_l" if d.left else &"hold_r"
	var feeding := [[0.0, hold, Vector3.ZERO, 0.0]]
	var resting := [[0.0, &"hold_r" if d.left else &"hold_l", Vector3.ZERO, 0.0]]
	var home := close
	if style == &"revolver":
		# push the cylinder out, muzzle up and the cases drop, muzzle down for the new rounds, push it shut
		m.gun.append_array([[0.10, p, Vector3(14.0, 8.0, -26.0), false], [0.25, p + Vector3(0.0, 0.020, 0.020), Vector3(44.0, 6.0, -30.0), false]])
		feeding.append_array([[0.17, &"cylinder", Vector3(-0.05, -0.02, 0.0), 0.4], [0.20, &"cylinder", Vector3.ZERO, 0.0]])   # up from below the picture
		home = seconds
	elif style == &"break":
		m.gun.append_array([[0.09, p + Vector3(0.0, 0.012, 0.0), r + Vector3(12.0, 0.0, 0.0), false], [0.20, p + Vector3(0.0, -0.016, 0.0), r + Vector3(-6.0, 0.0, 0.0), false]])
		feeding.append([0.18, hold, Vector3.ZERO, 0.0])
		home = seconds
	elif style == &"sniper":
		feeding.append_array([[0.07, &"bolt", Vector3(0.012, 0.0, 0.0), 0.7], [0.21, &"bolt", Vector3.ZERO, 0.0]])
	m.gun.append([maxf(first - 0.11, m.gun[-1][0] + 0.08), p, r, false])
	for i in range(1, n + 1):
		m.gun.append([plan[i] + 0.015, p + Vector3(0.0, 0.006, -0.006), r + Vector3(2.5, 0.0, 2.5), false])
		m.gun.append([plan[i] + 0.095, p, r, false])
	# The revolver needs the hand on the cylinder first, it takes the round later: otherwise it would have to jump there.
	var ready := maxf(first - (0.09 if style == &"revolver" else 0.17), feeding[-1][0] + 0.05)
	m.gone[0] = Vector2(-1.0, ready)   # nothing shows before the hand has it
	feeding.append_array([[ready, &"feed", Vector3(0.0, -0.07, 0.03), 0.5], [last + 0.04, &"feed", Vector3.ZERO, 0.0]])
	match style:
		&"revolver":
			m.gun.append_array([[close - 0.10, p, Vector3(12.0, 14.0, -34.0), false], [close + 0.03, p + Vector3(0.004, 0.0, 0.0), Vector3(8.0, 4.0, 8.0), false]])
			feeding.append_array([[maxf(close - 0.13, last + 0.12), &"cylinder", Vector3(-0.02, 0.0, 0.0), 0.5], [close + 0.09, &"cylinder", Vector3.ZERO, 0.0]])
		&"break":
			m.gun.append_array([[close - 0.12, p, r + Vector3(-6.0, 0.0, 0.0), false], [close, p + Vector3(0.0, 0.014, -0.006), r + Vector3(9.0, 0.0, 4.0), false]])
			feeding.append([maxf(close - 0.16, last + 0.16), hold, Vector3(-0.02, -0.02, 0.0), 0.7])
		&"sniper":
			feeding.append_array([[maxf(close - 0.34, last + 0.14), &"bolt", Vector3(0.02, 0.0, 0.0), 0.7], [close + 0.02, &"bolt", Vector3.ZERO, 0.0],
				[minf(close + 0.24, seconds - 0.02), hold, Vector3.ZERO, 0.6]])
			home = close + 0.20
		_:
			feeding.append([minf(close, last + 0.34), hold, Vector3(0.0, -0.02, 0.0), 0.7])
			home = maxf(minf(close + 0.02, last + 0.40), seconds - 0.04) if before > 0 else close + 0.02
			if style == &"pump" and before > 0:      # sinks as soon as the last shell is in: held up there the left arm lies across the picture
				m.gun.append([last + 0.30, p * 0.4, r * 0.4, false])
			elif style == &"pump":                   # still tilted while the forend is worked, down when it may fire
				m.gun.append([close, p * 0.8, r * 0.6, false])
				home = seconds
			elif before > 0 and home - BACK > last + 0.16:      # up there until it may fire again
				m.gun.append([home - BACK, p + Vector3(0.0, -0.004, 0.004), r + Vector3(-3.0, 0.0, 4.0), false])
	m.gun.append([home, Vector3.ZERO, Vector3.ZERO, true])
	if home == seconds:
		feeding.append([seconds, hold, Vector3(-0.01, -0.01, 0.0), 0.6])
	m.left = feeding if d.left else resting
	m.right = resting if d.left else feeding
	return m

## Magazine guns, plan = [mag out, mag in, (charge)].
static func box(id: StringName, plan: Array[float], seconds: float) -> ReloadMoves:
	var m := ReloadMoves.new()
	var d: Dictionary = BOX[id]
	var a := plan[0]
	var b := plan[1]
	var c := plan[2] if plan.size() > 2 else -1.0
	var tempo: float = d.tempo
	m.total = seconds
	var drop := a + minf(tempo, (b - a) * 0.42)
	var rise := maxf(drop + 0.05, b - tempo * 1.35)
	var out: Vector3 = d.out
	var away: Array = d.away
	m.gone = [Vector2(drop, rise)]
	m.mag = [[a, Vector3.ZERO, Vector3.ZERO, true], [a + tempo * 0.28, out * 0.55, Vector3.ZERO, false],
		[a + tempo * 0.52, out * 1.25, (away[1] as Vector3) * 0.15, false], [drop, away[0], away[1], true],
		[rise, away[0], away[1], true], [b - tempo * 0.62, out * 1.45, (away[1] as Vector3) * 0.12, false],
		[b - tempo * 0.24, out * 0.62, Vector3.ZERO, false], [b, Vector3.ZERO, Vector3.ZERO, true]]
	var p: Vector3 = d.load[0]
	var r: Vector3 = d.load[1]
	m.gun = [[0.0, Vector3.ZERO, Vector3.ZERO, true], [a - 0.02, p, r, false],
		[a + tempo * 0.35, p + Vector3(0.003, -0.012, 0.004), r + Vector3(6.0, -2.0, -5.0), false],
		[drop + 0.04, p + Vector3(0.0, 0.004, 0.0), r + Vector3(-2.0, 2.0, 3.0), false],
		[b - tempo * 0.45, p + Vector3(-0.004, -0.006, 0.0), r + Vector3(-3.0, 0.0, -4.0), false],
		[b + 0.025, p + Vector3(0.0, 0.016, -0.004), r + Vector3(6.0, 0.0, 3.0), false],
		[b + 0.14, p, r, false]]
	m.right = [[0.0, &"hold_r", Vector3.ZERO, 0.0]]
	m.left = [[0.0, &"hold_l", Vector3.ZERO, 0.0], [a - 0.015, &"mag", Vector3(-0.02, -0.02, 0.0), 0.7], [b + 0.05, &"mag", Vector3.ZERO, 0.0]]
	if c > 0.0:
		var q: Vector3 = d.work[0]
		var s: Vector3 = d.work[1]
		m.pull = Vector2(c - 0.13, c)
		m.gun.append_array([[c - 0.15, q, s, false], [c - 0.02, q + Vector3(0.0, -0.003, 0.014), s + Vector3(-4.0, 3.0, 0.0), false],
			[c + 0.05, q + Vector3(0.0, 0.004, -0.012), s + Vector3(3.0, 0.0, 2.0), false], [seconds + 0.02, Vector3.ZERO, Vector3.ZERO, true]])
		m.left.append([maxf(b + 0.05, c - 0.15 - tempo * 1.5), &"mag", Vector3.ZERO, 0.0])
		m.left.append_array([[c - 0.15, d.work_grip, Vector3(-0.09 if id == &"lmg" else -0.05, 0.02, 0.0), 0.8], [c, d.work_grip, Vector3.ZERO, 0.0],
			[seconds + 0.01, &"hold_l", Vector3(-0.045, 0.0, 0.05), 0.8]])
	else:
		# The gun comes back when it may fire, not before: a gun at rest that does not shoot looks broken.
		var home := maxf(minf(seconds, b + 0.46), seconds - 0.04)
		if home - BACK > b + 0.20:
			m.gun.append([home - BACK, p + Vector3(0.0, -0.005, 0.004), r + Vector3(-3.0, 2.0, 4.0), false])
			m.left.append([home - BACK, &"mag", Vector3.ZERO, 0.0])
		m.gun.append([home, Vector3.ZERO, Vector3.ZERO, true])
		m.left.append([home, &"hold_l", Vector3(-0.02, -0.01, 0.0), 0.7])
	return m

## Position and turn (degrees) of a track at `t`. Runs through the keys, comes to rest only where a key says so.
static func at(track: Array, t: float) -> Array:
	if track.is_empty() or t <= track[0][0]:
		return [track[0][1], track[0][2]] if not track.is_empty() else [Vector3.ZERO, Vector3.ZERO]
	for i in range(1, track.size()):
		if t >= track[i][0]:
			continue
		var a: Array = track[i - 1]
		var b: Array = track[i]
		var span: float = maxf(b[0] - a[0], 0.0001)
		var w: float = (t - a[0]) / span
		var out := []
		for k in [1, 2]:
			var enter := Vector3.ZERO if a[3] else _speed(track, i - 1, k) * span
			var leave := Vector3.ZERO if b[3] else _speed(track, i, k) * span
			var w2 := w * w
			var w3 := w2 * w
			out.append((a[k] as Vector3) * (2.0 * w3 - 3.0 * w2 + 1.0) + enter * (w3 - 2.0 * w2 + w) + (b[k] as Vector3) * (3.0 * w2 - 2.0 * w3) + leave * (w3 - w2))
		return out
	return [track[-1][1], track[-1][2]]

static func _speed(track: Array, i: int, k: int) -> Vector3:
	if i <= 0 or i >= track.size() - 1:
		return Vector3.ZERO
	return ((track[i + 1][k] as Vector3) - (track[i - 1][k] as Vector3)) / maxf(track[i + 1][0] - track[i - 1][0], 0.0001) * 0.9

## [grip before, grip after, weight, bow, how far the fingers open] of a hand.
func hand(is_left: bool, t: float) -> Array:
	var track := left if is_left else right
	for i in range(1, track.size()):
		if t < track[i][0]:
			return [track[i - 1][1], track[i][1], smooth(track[i - 1][0], track[i][0], t), track[i][2], track[i][3]]
	return [track[-1][1], track[-1][1], 1.0, Vector3.ZERO, 0.0]

func gun_at(t: float) -> Array:
	return at(gun, t)

## Magazine off its seat, in view-sized metres.
func mag_at(t: float) -> Transform3D:
	var k := at(mag, t)
	return Transform3D(Basis.from_euler((k[1] as Vector3) * (PI / 180.0)), k[0])

## Moves a carried part, turned about its own middle. `seat` = its rest transform in its parent, `unit` = size of the model in the view.
func carry(node: Node3D, seat: Transform3D, middle: Vector3, unit: float, t: float) -> void:
	var step := mag_at(t)
	var pivot := seat * middle
	node.transform = Transform3D(step.basis, pivot + step.origin / unit - step.basis * pivot) * seat

func mag_shown(t: float) -> bool:
	for span: Vector2 in gone:
		if t >= span.x and t <= span.y:
			return false
	return true

## 0..1 slide, bolt or charging handle held back.
func pull_at(t: float) -> float:
	return smooth(pull.x, pull.y - 0.03, t) * (1.0 - smooth(pull.y, pull.y + 0.05, t)) if pull.x >= 0.0 else 0.0

func trigger_ready(t: float) -> bool:
	return t > total - 0.12
