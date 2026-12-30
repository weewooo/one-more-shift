extends RefCounted
## A body that was just hit, living or dying: a ragdoll with muscles that want to stay upright. No reaction is prepared anywhere. A bullet is
## an impulse at its exact place and direction, everything else follows from the state he is in:
##  - the struck part is knocked away about its joint, what carries it follows weaker and later, the muscles there are numb for a while;
##  - his balance is balance_model.gd: weight, speed, feet, strength. It decides about steps and falls, here the body carries them out;
##  - trunk, hips and arms work against the tilt, legs carry only what they can reach, a wall in the way holds him.
## Pelvis and legs are held firmly where the balance has them, trunk, head and arms are soft and overdamped: they go with the blow and come
## home slowly, the later the weaker he is. The living get strength back and stand up. The dying lose it. A bullet never moves him.
## Luck is drawn once per body and from its seed. MOST at the same time, the oldest one gives up first.

const Hit := preload("res://game/enemies/hit_react.gd")
const Model := preload("res://game/enemies/balance_model.gd")
const MOST := 6
const ORDER := [["Hips", ""], ["Spine", "Hips"], ["Spine2", "Spine"], ["Neck", "Spine2"], ["Head", "Neck"],
	["LeftArm", "Spine2"], ["LeftForeArm", "LeftArm"], ["RightArm", "Spine2"], ["RightForeArm", "RightArm"],
	["LeftUpLeg", "Hips"], ["LeftLeg", "LeftUpLeg"], ["LeftFoot", "LeftLeg"], ["RightUpLeg", "Hips"], ["RightLeg", "RightUpLeg"], ["RightFoot", "RightLeg"]]
const PARENT := {"Spine": "Hips", "Spine2": "Spine", "Neck": "Spine2", "Head": "Neck", "LeftArm": "Spine2", "RightArm": "Spine2", "LeftForeArm": "LeftArm",
	"RightForeArm": "RightArm", "LeftUpLeg": "Hips", "RightUpLeg": "Hips", "LeftLeg": "LeftUpLeg", "RightLeg": "RightUpLeg", "LeftFoot": "LeftLeg", "RightFoot": "RightLeg"}
## rad/s one pistol round turns a struck part about its joint.
const TURNS := {"Hips": 3.0, "Spine": 7.0, "Spine2": 12.5, "Neck": 9.0, "Head": 10.0, "LeftArm": 17.0, "RightArm": 17.0, "LeftForeArm": 14.0, "RightForeArm": 14.0,
	"LeftUpLeg": 3.0, "RightUpLeg": 3.0, "LeftLeg": 5.0, "RightLeg": 5.0, "LeftFoot": 5.0, "RightFoot": 5.0}
const GRIP := 46.0              ## 1/s, how fast an arm at full strength gets moving. Little strength = gravity wins
const REFLEX := 0.10           ## s until the muscles answer a blow
const HEAVE := 0.30             ## m his weight shifts per rad of trunk against the hips
const LEAN := 0.66              ## rad
const LONGEST := 2.6            ## s of fighting for his balance
const FALL_TIME := 0.34         ## s from the lost step until nothing holds him any more

static var busy: Array = []
static var usec := 0            ## spent in tick(), for tests/qa_hits.gd --cost
static var ticks := 0

var done := false
var caught := false
var why := ""                   ## what ended it (QA)
var age := 0.0
var steps := 0
var wall := false
var weak := "Left"              ## leg that gives way first
var living := true
var pace := 1.0                 ## > 1: he needs longer than others
var m := Model.new()
var strength: float:
	get: return m.s
var speed: Vector3:              ## of his weight, m/s, flat
	get: return _v3(m.v)
var react: Hit
var fall := Vector3.ZERO        ## the way he goes down
var _body: EnemyPhysical
var _sk: Skeleton3D
var _base := []                 ## upright pose the muscles pull to: what the gait wrote last
var _home := Transform3D.IDENTITY
var _middle := Vector3.ZERO     ## where the pelvis was
var _at: Vector3:                ## his weight on the ground
	get: return _v3(m.c)
var _lean := Vector3.ZERO       ## tilt of the trunk, rad, towards this side
var _pain := Vector3.ZERO       ## fold over a wound below the ribs, the same way
var _hunch := 0.0               ## rad he bends over in pain, whatever way he tips: nobody who is shot stays hanging backwards
var _hip := Vector3.ZERO        ## pelvis knocked out of the line, m
var _hip_v := Vector3.ZERO
var _feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      ## where they stand, ankles in the world
var _soles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]     ## the same with the heel off the floor
var _go: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]        ## m/s
var _heel: Array[float] = [0.0, 0.0]
var _swing: int:
	get: return m.swing
var _lift := 0.12
var _was := -1
var _ankle := 0.09
var _floor := 0.0
var _reach := 0.8
var _sag := 0.0                 ## m the pelvis comes down so that both legs reach their feet
var _dip := 0.0                 ## m the knees give under the load
var _dip_v := 0.0
var _yaw := 0.0
var _com := {}                  ## bone -> centre of mass in its own space
var _goals := {}                ## bone -> where it should be, in the skeleton
var _owed := 0.0
var _numb := {}                 ## bone -> 0..1
var _row := 0.0
var _ends := INF                ## s, the dying have only so long
var _giving := -1.0
var _tick := 0
var _since := 0.0
var _hand := Vector3.INF        ## place on a wall
var _luck := RandomNumberGenerator.new()
var _arms := 1.0

func begin(body: EnemyPhysical, reaction: Hit, base: Array, own: Vector3, alive: bool, chance: int) -> bool:
	_body = body
	_sk = body.skeleton
	react = reaction
	react.reset()
	_base = base
	living = alive
	_luck.seed = chance
	_arms = _luck.randf_range(0.7, 1.15)
	m.chance = _luck
	m.heavy = react.heavy * _luck.randf_range(0.85, 1.2) * (1.3 if react.infected else 1.0)      # the infected are stubborn
	# How long he needs is his own: strength comes back late and slowly, for the infected sooner.
	var slow := _luck.randf_range(0.85, 1.2)
	pace = slow
	m.waits = (0.14 if react.infected else 0.34) * slow
	m.one_back = (0.85 if react.infected else 1.5) * slow
	m.more_back = 0.18 if react.infected else 0.35
	m.most_back = (1.4 if react.infected else 2.6) * slow
	_row = _luck.randf() * TAU
	_home = _sk.global_transform
	var hips := body.by_name["Hips"] as PhysicalBone3D
	var ground := body._ray(hips.global_position, Vector3.DOWN, 1.4)
	if ground.is_empty() or body.gone.has("LeftLeg") or body.gone.has("RightLeg") or base.is_empty():
		done = true
		return false
	_floor = ground["position"].y
	if hips.global_position.y - _floor < 0.5:
		done = true
		return false
	_lay_base()
	_middle = _home * _sk.get_bone_global_pose(hips.get_bone_id()).origin
	for i in 2:
		_feet[i] = (body.by_name[["LeftFoot", "RightFoot"][i]] as PhysicalBone3D).global_position
		_soles[i] = _feet[i]
		m.feet[i] = _v2(_feet[i])
	m.omega = sqrt(9.81 / clampf(hips.global_position.y - _floor, 0.6, 1.2)) * _luck.randf_range(0.84, 0.97)
	_face_model()
	m.c = _v2(_middle)
	m.v = _v2(own).limit_length(3.2)
	_ankle = _sk.get_bone_global_rest(react._leg[0][2]).origin.y * _home.basis.get_scale().y
	_reach = (EnemyRig.length_of(_sk, "LeftUpLeg", "LeftLeg") + EnemyRig.length_of(_sk, "LeftLeg", "LeftFoot")) * _home.basis.get_scale().y * 0.985
	for i in 2:      # a foot in the air from his stride comes down first
		if _feet[i].y - _floor - _ankle > 0.05 and _feet[i].y >= _feet[1 - i].y and m.swing < 0:
			m.swing = i
			m.from = m.feet[i]
			m.time = 0.3
			m.t = 0.45
			m.to = m._target(i, m.clamp_into(m.area(), m.going()), 0.17)
			_lift = 0.0
			_was = i
	for pb in body.bones:
		var state := PhysicsServer3D.body_get_direct_state(pb.get_rid())
		_com[String(pb.bone_name).trim_prefix(EnemyRig.P)] = state.center_of_mass_local if state != null else Vector3.ZERO
	if not room():
		busy.pop_front().finish(false, "crowd")
	busy.append(self)
	return true

static func room() -> bool:
	busy = busy.filter(func(b: Variant) -> bool: return b != null and not b.done)
	return busy.size() < MOST

func finish(ok: bool, reason := "") -> void:
	done = true
	caught = ok
	why = reason
	busy.erase(self)
	react.let_go()

static func _v2(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)

static func _v3(p: Vector2) -> Vector3:
	return Vector3(p.x, 0.0, p.y)

func _face_model() -> void:
	var b := _ahead_basis()
	m.ahead = _v2(-b.z).normalized()
	m.right = _v2(b.x).normalized()

func hit(bone: String, point: Vector3, dir: Vector3, push: float) -> void:
	if not _body.by_name.has(bone) or dir.is_zero_approx():
		return
	var way := dir.normalized()
	var felt := Hit.felt(push) / 14.0 / react.heavy
	var s := _body.lt.scale
	# The blow turns the struck part about its joint, then, weaker, whatever carries it. Place and direction alone make it a twist, a tilt or
	# an arm that is flung back. Straight through the joint there is little to turn.
	var part := bone
	var at := point
	var share := 1.0
	while part != "":
		var pb := _body.by_name[part] as PhysicalBone3D
		var pivot := pb.global_position
		var arm := (at - pivot).cross(way)
		var turn := arm.normalized() * minf(1.0, arm.length() / 0.11) * minf(float(TURNS[part]) * felt, 18.0) * share
		pb.angular_velocity += turn * s
		pb.linear_velocity += turn.cross(pb.global_transform * (_com[part] as Vector3) - pivot) * s
		for other: String in PARENT:      # what hangs on it stays behind
			if PARENT[other] == part and other != bone and not other.ends_with("Leg"):
				(_body.by_name[other] as PhysicalBone3D).angular_velocity -= turn * (0.65 if other in ["Neck", "LeftArm", "RightArm"] else 0.3) * s
		_numb[part] = minf(float(_numb.get(part, 1.0)), 0.05 if part == bone else 0.45)
		if not part.begins_with("Spine"):
			at = pivot.lerp(at, 0.2)      # the joint pulls at the next part, a shoulder far beside the chest
		share *= 0.8 if part.ends_with("Arm") or part == "Head" else 0.55
		part = PARENT.get(part, "")
		if part == "Hips" and not bone in ["Hips", "Spine"]:
			break
	# How high it hits decides what goes first: low the pelvis goes from under him and he folds over it, high the trunk goes over.
	var hips := (_body.by_name["Hips"] as PhysicalBone3D).global_position
	var high := clampf((point.y - hips.y) / 0.42, -1.0, 1.2)
	var flat := way.slide(Vector3.UP)
	_hip_v += flat * 1.3 * felt * (1.0 - clampf(high, 0.0, 1.0))
	if high < 0.6 and not bone.contains("Leg") and not bone.ends_with("Arm"):
		_pain = (_pain - flat * 0.4 * felt * (1.0 - maxf(high, 0.0))).limit_length(0.6)
	m.hit(_v2(flat), felt * lerpf(0.55, 1.0, clampf(high, 0.0, 1.0)) * (0.5 if bone.ends_with("ForeArm") else 1.0))
	if bone.contains("Leg") or bone.contains("Foot"):
		weak = "Left" if bone.begins_with("Left") else "Right"
		_dip_v += 1.5 * felt
	react.mark(_sk, bone, point)
	_since = 0.0

## Deadly hit: he fights on, but the strength runs out within about `seconds`.
func dying(seconds: float) -> void:
	living = false
	_ends = age + seconds
	m.ebb = 0.5 / maxf(seconds, 0.2)

func give_way() -> void:
	m.s = minf(m.s, 0.05)
	m.ebb = 0.01

func tick(delta: float) -> void:
	var from := Time.get_ticks_usec()
	_tick_on(delta)
	usec += Time.get_ticks_usec() - from
	ticks += 1

func _tick_on(delta: float) -> void:
	if done:
		return
	var s := _body.lt.scale
	var dt := delta * s
	if dt <= 0.0:
		return
	age += dt
	_since += dt
	_tick += 1
	for nm: String in _numb:
		_numb[nm] = minf(1.0, _numb[nm] + dt * (1.0 if living else 0.4) if _since > 0.15 else _numb[nm])
	var hips := _body.by_name["Hips"] as PhysicalBone3D
	if _tick % 2 == 0:
		var ground := _body._ray(hips.global_position, Vector3.DOWN, 1.5)
		if ground.is_empty():
			m.fall(m.v)
			fall = _v3(m.way)
			finish(false, "edge")
			return
		_floor = lerpf(_floor, ground["position"].y, 0.25)
	_walk(dt)
	if done:
		return
	var hold := 1.0
	if m.fallen and _giving < 0.0:
		_giving = 0.0
		fall = _v3(m.way)
		weak = "Left" if (m.feet[0] - m.feet[1]).dot(m.way) > 0.0 else "Right"
		why = "tipped"
		if fall.dot(_ahead_basis().z) > 0.4:      # backwards everybody pulls his belly in and sits down
			_pain = -fall * 0.12
			_lean = fall * 0.75
	elif _body.gone.has("LeftLeg") or _body.gone.has("RightLeg"):      # shot off while he staggers
		m.fall((m.feet[0] - m.feet[1]) * (1.0 if _body.gone.has("LeftLeg") else -1.0))
	elif not living and age >= _ends:
		m.fall(m.v if m.v.length() > 0.15 else (_v2(_pain) if _pain.length() > 0.1 else m.ahead))
	if _giving >= 0.0:
		_giving += dt
		hold = 1.0 - smoothstep(0.0, FALL_TIME, _giving)
		if _giving >= FALL_TIME:
			finish(false, why)
			return
	# The goals change slowly enough for every second tick, the muscles pull in every one.
	_owed += dt
	if _tick % 2 == 0 or _goals.is_empty():
		_goal(_owed)
		_owed = 0.0
	_pull(delta, s, hold)
	if (hips.global_position - _here() * (_goals["Hips"] as Transform3D).origin).length() > 0.45 and age > 0.2 and _giving < 0.0:
		m.fall(m.v)
		fall = _v3(m.way)
		finish(false, "torn")          # something holds him: the rest is weight
		return
	# He has it again: he stands with his weight over both feet, or he puts his foot down for the second time on his own way. What is still
	# missing (straight back, gun up) comes in hit_after.gd and hit_react.gd, without physics.
	if living and not m.fallen and strength > (0.6 if react.infected else 0.75):
		if m.calm > (0.18 if react.infected else 0.35) and m.v.length() < 0.2 or m.strides >= 2 and m.landed >= 0 and m.v.length() < m.will.length() + 0.8:
			finish(true, "caught")
	# Nobody fights for his balance for ever: after a while he either has it or he goes down.
	if living and not done and not m.fallen and age > LONGEST and _since > 0.6:
		if strength > 0.45 and (m.landed >= 0 or m.calm > 0.1) and m.v.length() < 1.6:
			finish(true, "caught")
		elif age > LONGEST + 1.0:
			m.fall(m.v if m.v.length() > 0.1 else m.ahead)

func _ahead_basis() -> Basis:
	return Basis(Vector3.UP, _yaw) * react._body.global_basis.orthonormalized() if react._body != null else Basis.IDENTITY

## The balance goes on by one step, the feet follow it.
func _walk(dt: float) -> void:
	if _tick % 8 == 0 and m.will != Vector2.ZERO and _body._ray(_at + Vector3.UP * (_floor + 0.5 - _at.y) + _v3(m.will.normalized()) * 0.75, Vector3.DOWN, 1.1).is_empty():
		m.will = Vector2.ZERO      # an edge: nobody stumbles on over it of his own will
	m.step(dt)
	if not m.held:
		_block()
	var middle := (m.feet[0] + m.feet[1]) * 0.5 if m.swing < 0 else m.feet[1 - m.swing]
	_hip_v += (-_hip * 130.0 - _hip_v * 19.0) * dt
	_hip += _hip_v * dt
	_dip_v += (-45.0 * _dip - 13.4 * _dip_v) * dt
	_dip += _dip_v * dt
	_pain = _pain.move_toward(Vector3.ZERO, dt * (0.4 if living else 0.12))
	if living:
		var bend := (0.16 + 0.5 * (1.0 - strength)) * (0.55 if react.infected else 1.0) if _since > 0.12 and _giving < 0.0 else 0.0
		_hunch = lerpf(_hunch, bend, 1.0 - exp(-dt * (5.0 if bend > _hunch else 2.5)))
	# He tips with the trunk first and pushes the hips the other way.
	var tilt := _v3(m.going() - middle - m.ahead * 0.05) * 1.85
	if living and _since > 0.3:      # nobody who is that weak holds still: he rolls slowly over his feet
		tilt += Vector3(sin(_row * 0.29), 0.0, cos(_row * 0.23 + 1.0)) * 0.16 * (1.0 - strength)
	_lean = _lean.lerp(tilt.limit_length(LEAN), 1.0 - exp(-dt * 6.0))
	_row += dt * (7.0 + 3.0 * _arms)
	_go = [Vector3.ZERO, Vector3.ZERO]
	if m.landed >= 0:
		var i := m.landed
		var real := (_body.by_name[["LeftFoot", "RightFoot"][i]] as PhysicalBone3D).global_position
		m.feet[i] = m.feet[i].lerp(_v2(real), 0.8)      # it stands where it really is
		_feet[i] = Vector3(m.feet[i].x, _ground_at(m.feet[i]), m.feet[i].y)
		steps += 1
		_dip_v += 0.35 + minf(1.1, m.v.length()) * lerpf(1.7, 1.0, strength)
		if not living:      # the dying waver on their own
			m.v += Vector2(_luck.randf_range(-1, 1), _luck.randf_range(-1, 1)) * 0.15
	if m.swing >= 0 and not m.fallen:
		if m.swing != _was:
			_lift = _luck.randf_range(0.07, 0.17)
		var u := clampf(m.t, 0.0, 1.0)
		var was := _feet[m.swing]
		var flat := m.from.lerp(m.to, smoothstep(0.0, 1.0, u))
		var start := was.y if _lift <= 0.0 else _floor + _ankle
		_feet[m.swing] = Vector3(flat.x, lerpf(start, _floor + _ankle, u) + _lift * sin(PI * pow(u, 0.85)), flat.y)
		_go[m.swing] = ((_feet[m.swing] - was) / dt).limit_length(6.0)
	_was = m.swing

func _ground_at(p: Vector2) -> float:
	var ground := _body._ray(Vector3(p.x, _floor + 0.6, p.y), Vector3.DOWN, 1.3)
	return (ground["position"].y if not ground.is_empty() else _floor) + _ankle

## A wall, a railing, a car: what is in the way holds him.
func _block() -> void:
	if _tick % 4 != 0 or speed.length() < 0.15:
		return
	var chest := (_body.by_name["Spine2"] as PhysicalBone3D).global_position
	var hit_ := _body._ray(chest, speed.normalized(), 0.45)
	if hit_.is_empty() or absf((hit_["normal"] as Vector3).y) > 0.6:
		return
	wall = true
	m.held = true
	_hand = hit_["position"]
	m.v = _v2(speed.slide(hit_["normal"]) * 0.4)

## Where the skeleton stands now: his weight less what the trunk hangs over, turned about his own pelvis.
func _here() -> Transform3D:
	var pelvis := _at - (_lean + _pain * 0.6 - _ahead_basis().z * _hunch * 0.6) * HEAVE + _hip
	return Transform3D(Basis(Vector3.UP, _yaw), Vector3(pelvis.x, _middle.y, pelvis.z)) * Transform3D(Basis.IDENTITY, -_middle) * _home

func _lay_base() -> void:
	for b in _base.size():
		_sk.set_bone_pose_position(b, _base[b][0])
		_sk.set_bone_pose_rotation(b, _base[b][1])

## Writes the goal pose into the skeleton. What is drawn is the physical body, nobody sees this one.
func _goal(dt: float) -> void:
	_lay_base()
	var pose := react.pose
	var turn := _ahead_basis().inverse()
	var tilt := turn * (Vector3.UP.cross(_lean))
	var fold := turn * (Vector3.UP.cross(_pain - _ahead_basis().z * _hunch))
	pose[Hit.HIPS] = tilt * 0.28 + fold * 0.5
	pose[Hit.SPINE] = tilt * 0.4 + fold * 0.3
	pose[Hit.CHEST] = tilt * 0.38 + fold * 0.25
	# Ahead and to the side the eyes stay level as long as they can. Backwards he arches: hips ahead, chin up.
	var arch := clampf(_lean.dot(_ahead_basis().z) * 2.5, 0.0, 1.0) * (1.0 - clampf(_hunch * 1.6, 0.0, 0.7))
	pose[Hit.CHEST] += tilt * 0.3 * arch
	pose[Hit.HIPS] -= tilt * 0.25 * arch
	pose[Hit.NECK] = tilt * lerpf(-0.25, 0.25, arch) + fold * 0.1
	pose[Hit.HEAD] = tilt * lerpf(-0.3, 0.2, arch)
	var tired := 1.0 - strength
	pose[Hit.PELVIS] = Vector3(0, -(0.05 + 0.07 * tired + _pain.length() * 0.12), 0)
	pose[Hit.KNEES] = Vector3(0.2, 0.2, 0) * (0.5 + tired)
	# The arms row against the tilt: up and out on the far side of it, each in its own time.
	var gone := clampf(_lean.length() * 2.6 + m.outside * 1.5, 0.0, 1.0)
	var against := -(turn * _lean).normalized() if _lean.length() > 0.03 else Vector3.ZERO
	for i in 2:
		var o := 1.0 if i == 1 else -1.0
		var phase := _row if i == 0 else _row * 0.83 + 2.6      # each in its own time
		var hand := Vector3(o * 0.72, -0.28 + 0.42 * gone * _arms, -0.12) + against * 0.42 * gone + Vector3(o * 0.16 * cos(phase), 0.42 * sin(phase), 0.38 * cos(phase)) * gone
		if i == 1 and react.armed:      # this one carries the gun: it hangs low in front of him and hardly swings
			hand = hand.lerp(Vector3(0.3, -0.85, -0.35), 0.7)
		var on := smoothstep(0.12, 0.6, gone)
		var wound := 0.0
		if not react.infected and react.wound >= 0 and i == react.hand_for() and _since > 0.35:
			wound = 0.75 * (1.0 - smoothstep(0.3, 0.75, gone)) * (1.0 - smoothstep(0.75, 0.95, strength) if living else 1.0)
		if _hand.is_finite() and (i == 1) == ((turn * (_hand - _at)).x > 0.0):
			hand = (turn * (_hand - (_body.by_name[["LeftArm", "RightArm"][i]] as PhysicalBone3D).global_position)) / 0.55
			on = 1.0
			wound = 0.0
		pose[Hit.L_HAND + i * 2] = hand
		pose[Hit.L_ARM + i * 2] = Vector3(on, wound * (1.0 - on), 0)
	var here := _here()
	var back := here.affine_inverse()
	var frame := react._frame(_sk)
	var face := -_ahead_basis().z
	var right := (here.basis.orthonormalized().inverse() * _ahead_basis().x).normalized()
	var size := _home.basis.get_scale().y
	var feet := []
	var deep := 0.0
	for i in 2:
		var over := (here.origin * 0.0 + _at - _feet[i]).dot(face)      # how far he has gone on over this foot
		var up := clampf((atan2(over, 0.6) - 0.28) * 1.3, 0.0, 1.0) if over > 0.0 else clampf((atan2(over, 0.6) + 0.35) * 0.8, -0.35, 0.0)
		if _swing == i:
			up = 0.45 * sin(PI * minf(m.t * 1.1, 1.0)) * (1.0 if _go[i].dot(face) > 0.0 else 0.7)
		_heel[i] = lerpf(_heel[i], up, 1.0 - exp(-dt * 20.0))
		var rise := maxf(_heel[i], 0.0)
		_soles[i] = _feet[i] + (Vector3.UP * sin(rise) + face * (1.0 - cos(rise))) * 0.13
		var foot := _sk.get_bone_global_rest(react._leg[i][2])
		foot.basis = Basis(right, -_heel[i]) * foot.basis.orthonormalized()
		foot.origin = back * _soles[i]
		feet.append(foot)
		if _swing != i:      # the pelvis never stands higher than the leg can reach: a wide stance is a low one
			var hip := here * (_sk.get_bone_global_pose(react._leg[i][0]).origin + frame * pose[Hit.PELVIS])
			var away := (_soles[i] - hip).slide(Vector3.UP).length()
			deep = maxf(deep, hip.y - _soles[i].y - sqrt(maxf(0.04, _reach * _reach - away * away)))
	# The knees go first when he falls, else he would tip over like a mast.
	var sinks := smoothstep(0.0, FALL_TIME, _giving) * 0.38 if _giving > 0.0 else 0.0
	_sag = lerpf(_sag, clampf(maxf(deep, _dip) + sinks, 0.0, 0.5), 1.0 - exp(-dt * 18.0))
	var hips := react._bone[Hit.HIPS]
	var p := _sk.get_bone_parent(hips)
	var shift := frame * Vector3(0, -_sag / size, 0)
	_sk.set_bone_pose_position(hips, _sk.get_bone_pose_position(hips) + (shift if p < 0 else _sk.get_bone_global_pose(p).basis.inverse() * shift))
	react.driven = true
	react.apply(_sk, feet)
	react.apply_head(_sk)
	react.apply_arms(_sk)
	for link: Array in ORDER:
		_goals[link[0]] = _sk.get_bone_global_pose((_body.by_name[link[0]] as PhysicalBone3D).get_bone_id())

func _pull(delta: float, s: float, hold: float) -> void:
	var on := _here()
	_body.joints.hold(5.0 * s * s, 6.0 * s * s, 6.0 * s * s, 1.0 * s * s)
	var weight := Launch.gravity() * _body.cfg.ragdoll_gravity * s * s * delta
	for link: Array in ORDER:
		var nm: String = link[0]
		if _body.gone.has(nm):
			continue
		var pb := _body.by_name[nm] as PhysicalBone3D
		var goal := on * (_goals[nm] as Transform3D)
		var leg := nm.ends_with("Leg") or nm.ends_with("Foot")
		var arm := nm.ends_with("Arm")
		var trunk := nm == "Hips" or nm.begins_with("Spine")
		var head := nm in ["Neck", "Head"]
		var numb := float(_numb.get(nm, 1.0))
		var k := hold
		var rate := 18.0
		var most := 16.0
		if arm:
			k = lerpf(0.3, 0.75, strength) * numb * maxf(hold, 0.3)
			rate = 11.0
			most = 10.0
		elif not leg:
			k = lerpf(0.2, 0.6, strength) * numb * maxf(hold, 0.2)
			rate = 10.0
			most = 9.0
		var a := 1.0 - exp(-delta * s * GRIP * k)
		var turn := Quaternion(goal.basis.orthonormalized() * pb.global_basis.orthonormalized().inverse())
		if turn.w < 0.0:
			turn = -turn
		var gap := turn.get_angle()
		var want := turn.get_axis() * minf(gap * rate, most) * s if gap > 0.002 else Vector3.ZERO
		var spin := pb.angular_velocity.lerp(want, a)
		if (trunk or head) and gap > 0.0 and (nm != "Hips" or hold < 0.6):
			# Stiffness and damping apart: he goes with the blow, then comes home slowly and never past it.
			var stiff := (70.0 + 190.0 * strength * strength) * maxf(numb, 0.4) * maxf(hold, 0.1)
			if gap > 0.7:
				stiff += (gap - 0.7) * 300.0
			var drag := maxf(12.0, 2.4 * sqrt(stiff))
			if _since < REFLEX:      # nobody tenses up before he has felt it
				stiff *= 0.1
				drag = 2.5
			var base := (_body.by_name[link[1]] as PhysicalBone3D).angular_velocity if link[1] != "" else Vector3.ZERO
			spin = pb.angular_velocity + (turn.get_axis() * gap * stiff * s * s - (pb.angular_velocity - base) * drag * s) * delta
		var com := pb.global_transform * (_com[nm] as Vector3)
		var go := pb.linear_velocity
		if trunk or leg:
			go.y += weight * hold * 0.85      # carried by the legs
		if link[1] == "":
			spin = pb.angular_velocity.lerp(want, 1.0 - exp(-delta * s * 200.0 * hold)) if _since > REFLEX else spin
			var to := ((goal * (_com[nm] as Vector3) - com) * 20.0).limit_length(4.0) + speed
			go = go.lerp(to * s, 1.0 - exp(-delta * s * 70.0 * hold))
		elif leg:
			# Legs are the firm part: the whole chain from the hip to the standing foot goes where the pose has it.
			var i := 0 if nm.begins_with("Left") else 1
			var sole := nm.ends_with("Foot")
			var gone := (_soles[i] - pb.global_position) if sole else (goal * (_com[nm] as Vector3) - com)
			var own := _go[i] if sole else speed.lerp(_go[i], 0.35 if nm.ends_with("UpLeg") else 0.7)
			go = go.lerp(((gone * 26.0).limit_length(6.0) + own) * s, 1.0 - exp(-delta * s * 110.0 * hold))
			spin = pb.angular_velocity.lerp(want, 1.0 - exp(-delta * s * 80.0 * hold))
		else:
			# About its own joint: what hangs on a moving part moves along with it.
			var up := _body.by_name[link[1]] as PhysicalBone3D
			var pivot := pb.global_position
			var carried := up.linear_velocity + up.angular_velocity.cross(pivot - up.global_transform * (_com[link[1]] as Vector3))
			# The trunk and the head ride on him: his own steps must not whip them round. Arms trail.
			go = go.lerp(carried + spin.cross(com - pivot), maxf(a, (0.95 if trunk else 0.85 if head else 0.3) * hold))
		pb.angular_velocity = spin
		pb.linear_velocity = go

