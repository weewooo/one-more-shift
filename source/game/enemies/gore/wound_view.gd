class_name WoundView
extends Node
## Shows the wounds of one actor: holes in the skin, the inside behind them, stumps and loose limbs. Reads the model, never
## changes it. Below gore 0.75 nothing comes off and nothing opens to the bone, at 0 nothing shows at all.
## What a wound looks like depends on what made it (owner, 2026-12-23): bullets leave small dark holes with a larger one on the far
## side, a close shotgun and the sniper tear flesh, only machines and explosions show bone and open the body.

const Shapes := preload("res://game/enemies/gore/wound_shapes.gd")
const Chunks := preload("res://game/fx/gore/gore_chunks.gd")
const Bleed := preload("res://game/fx/gore/gore_bleed.gd")
const HOLES := 12
enum Look { TORN, BURNT, SHOCKED, SHOT }
const THICK: Array[float] = [0.0, 0.08, 0.11, 0.14, 0.18, 0.22, 0.27, 0.34]   ## same list as WOUND_THICK in wound.gdshaderinc
const WIDEST := 0.17
const TUNE: WoundTuning = preload("res://game/data/gore/wound_tuning.tres")
const FULL := 0.75
const WHOLE_LIMBS := Vector4(9, 9, -9, -9)
const WHOLE_HEAD := Vector4(0, 1, 0, 9)
## zone -> [upper bone, lower bone, end bone, extra length past the end, stump radius upper, lower, ankle]
const LIMBS := {
	&"arm_l": ["LeftArm", "LeftForeArm", "LeftHand", 0.17, 0.039, 0.034, 0.030],
	&"arm_r": ["RightArm", "RightForeArm", "RightHand", 0.17, 0.039, 0.034, 0.030],
	&"leg_l": ["LeftUpLeg", "LeftLeg", "LeftFoot", 0.10, 0.067, 0.047, 0.036],
	&"leg_r": ["RightUpLeg", "RightLeg", "RightFoot", 0.10, 0.067, 0.047, 0.036],
}
const PART_INDEX := {&"arm_l": 1, &"arm_r": 2, &"leg_l": 3, &"leg_r": 4, &"head": 5}

var host: Node3D
var sk: Skeleton3D
var body: MeshInstance3D
var frame := Transform3D.IDENTITY
var holes: Array[Dictionary] = []
var limbs := WHOLE_LIMBS
var head := WHOLE_HEAD
var interior: MeshInstance3D
const CUT_AT: Array[float] = [0.40, 0.20, 0.80]   ## WoundModel.Cut -> share of the bone that stays
var stumps := {}
var _cut := {}                ## zone -> WoundModel.Cut
var _open := false
var _limp := false
var _todo: Array[Mesh] = []
var _seed := 0.0
var _clock := 0.0             ## s of this view, the age of its marks
var _soak_until := 0.0        ## until then the marks on the cloth still grow
var _soak_next := 0.0
var _hands: Array[float] = [0.0, 0.0]   ## blood on the left and right hand, 0 to 1
var _touch := 0.0
var _warming := false

static func attach(actor: Node3D, rig: Skeleton3D, mesh: MeshInstance3D) -> WoundView:
	var view := actor.get_node_or_null("WoundView") as WoundView
	if view != null or rig == null or mesh == null:
		return view
	view = WoundView.new()
	view.name = "WoundView"
	view.host = actor
	view.sk = rig
	view.body = mesh
	view.frame = WoundSkin.rest_frame(actor, rig)
	view._seed = float(posmod(int(actor.get("equipment_seed")) if actor.get("equipment_seed") is int else hash(actor.position), 97)) * 0.37
	actor.add_child(view)
	return view

func _ready() -> void:
	set_physics_process(false)
	set_process(not _todo.is_empty())
	var settings := get_node_or_null("/root/GameSettings")
	if settings != null and settings.has_signal(&"changed"):
		settings.connect(&"changed", func(key: StringName, _v: Variant = null) -> void:
			if key == &"gore":
				_push())

## Build shared meshes and shaders ahead of the first hit.
func warm() -> void:
	_todo.assign([body.mesh] + _parts())
	_warming = true
	set_process(true)
	WoundSkin.material_for(_active_material())
	WoundAnatomy.request(sk, frame, _fit())
	stump_mesh()
	Chunks.shape_mesh(Chunks.FLESH)
	var t := GenProf.t()
	Chunks.of(host)
	GenProf.mark("enemy.chunks", t)

## One mesh per frame, so neither a spawn nor the first hit carries the whole kit.
func _process(dt: float) -> void:
	_clock += dt
	if _clock < _soak_until:
		_grow()
	if not _warming:
		set_process(_clock < _soak_until)
		return
	if _todo.is_empty():
		if WoundAnatomy.ready_for(sk, _fit()):
			WoundAnatomy.for_rig(sk, frame, _fit())
			_warming = false
		return
	var mesh := _todo[0]
	WoundSkin.request(mesh, body.skin, sk, frame)
	if WoundSkin.finished(mesh):
		WoundSkin.mesh_for(mesh, body.skin, sk, frame)
		_todo.pop_front()

## The mark of a hit is there within a tenth of a second, creeps on for a second and has soaked as far as it goes after about seven.
static func soak_at(age: float) -> float:
	return 0.62 * smoothstep(-0.02, 0.09, age) + 0.18 * (1.0 - exp(-age * 2.2)) + 0.20 * smoothstep(0.6, TUNE.soak_seconds, age)

func _start_soaking() -> void:
	_soak_until = _clock + TUNE.soak_seconds
	_soak_next = 0.0
	set_process(true)

## Only one vector goes to the shader while the marks grow: often at first, then ten times a second.
func _grow() -> void:
	if _clock < _soak_next:
		return
	var age := TUNE.soak_seconds - (_soak_until - _clock)
	_soak_next = _clock + (0.03 if age < 0.6 else 0.1)
	if _open and is_instance_valid(body):
		body.set_instance_shader_parameter(&"wound_soak", _soaked())
		if _touch < _clock:
			_touch = _clock + 0.1
			_touch_wounds()

## Twelve shares of 8 bits, three in one number (wound_soaked in wound.gdshaderinc).
func _soaked() -> Vector4:
	var out := Vector4.ZERO
	var level := FxQuality.gore()
	if level <= 0.01:
		return out
	for i in mini(HOLES, holes.size()):
		var h := holes[i]
		var part := soak_at(_clock - float(h.get("born", -99.0))) * float(h.get("reach", 1.0)) * lerpf(0.5, 1.0, clampf(level, 0.0, 1.0))
		out[i / 3] += roundf(clampf(part, 0.0, 1.0) * 255.0) * [1.0, 256.0, 65536.0][i % 3]
	return out

## A hand that lies on a wound gets bloody, whoever moved it there: clutching, ragdoll or a pose.
func _touch_wounds() -> void:
	var changed := false
	for k in 2:
		if _hands[k] >= 1.0 or limbs[k] < 5.0:
			continue
		var bone := sk.find_bone(EnemyRig.P + ("LeftHand" if k == 0 else "RightHand"))
		var palm := sk.global_transform * sk.get_bone_global_pose(bone) * Vector3(0, 0.07, 0)
		for h in holes:
			if String(h.bone).begins_with("Left" if k == 0 else "Right") and String(h.bone).contains("Arm"):
				continue                # an arm does not hold itself
			if palm.distance_to(from_rest(h.at, h.bone)) < TUNE.hand_reach:
				_hands[k] = minf(1.0, _hands[k] + 0.34)
				changed = true
				break
	if changed:
		body.set_instance_shader_parameter(&"wound_mode", _mode())

func _mode(piece := 0.0) -> Vector4:
	var hand := 0.0
	if _hands[0] > 0.0 or _hands[1] > 0.0:
		hand = clampf(roundf(absf(joint("LeftHand").x) * 255.0), 1.0, 255.0) + 256.0 * roundf(_hands[0] * 15.0) + 4096.0 * roundf(_hands[1] * 15.0)
	return Vector4(piece, clampf(FxQuality.gore() * 1.4, 0.0, 1.0), hand, _seed)

func _parts() -> Array:
	var own: Array = body.get_meta(&"infected_parts", [])
	return own if not own.is_empty() else preload("res://game/fx/gore_parts.gd").human_parts(host)

func _fit() -> float:
	return float(body.get_meta(&"wound_fit", 1.0))

func _active_material() -> Material:
	return body.material_override if body.material_override != null else body.get_active_material(0)

## Swap to the cuttable twin of the current mesh. False when this body cannot be cut.
func _cuttable() -> bool:
	if _open and WoundSkin._meshes.get(body.mesh) == body.mesh:
		return true
	var mesh := WoundSkin.mesh_for(body.mesh, body.skin, sk, frame)
	var material := WoundSkin.material_for(_active_material())
	if mesh == null or material == null:
		return false
	body.mesh = mesh
	body.material_override = material
	_open = true
	return true

## World position on a moving bone -> rest frame.
func to_rest(point: Vector3, bone: String) -> Vector3:
	var i := sk.find_bone(EnemyRig.P + bone)
	return frame * sk.get_bone_global_rest(i) * ((sk.global_transform * sk.get_bone_global_pose(i)).affine_inverse() * point)

func rest_dir(dir: Vector3, bone: String) -> Vector3:
	var i := sk.find_bone(EnemyRig.P + bone)
	var pose := (sk.global_basis * sk.get_bone_global_pose(i).basis).orthonormalized()
	return ((frame.basis * sk.get_bone_global_rest(i).basis).orthonormalized() * (pose.transposed() * dir)).normalized()

func from_rest(point: Vector3, bone: String) -> Vector3:
	var i := sk.find_bone(EnemyRig.P + bone)
	return sk.global_transform * sk.get_bone_global_pose(i) * (sk.get_bone_global_rest(i).affine_inverse() * (frame.affine_inverse() * point))

func joint(bone: String) -> Vector3:
	return frame * sk.get_bone_global_rest(sk.find_bone(EnemyRig.P + bone)).origin

## Position of the worst hole of a zone on the moving body, or INF.
func hole_point(zone: StringName) -> Vector3:
	var best := {}
	for h in holes:
		if h.zone == zone and (best.is_empty() or h.radius > best.radius):
			best = h
	return from_rest(best.at, best.bone) if not best.is_empty() else Vector3.INF

## event: zone, stage, kind, bone, point, dir and `share` (load over limit) from the model.
func wound(event: Dictionary) -> void:
	if not _cuttable():
		return
	var zone: StringName = event.zone
	var kind: StringName = event.kind
	var at := to_rest(event.point, event.bone)
	var dir := rest_dir(event.dir, event.bone)
	if kind not in [&"burn", &"shock", &"crush"] and _artery(event, at):
		_spurt_artery(event)
	var dying := _dying()
	if not dying and kind not in [&"burn", &"shock"]:
		Bleed.leak(host, self, zone)
	# A living head only gets holes and bleeds, whatever hit it. The skull opens in the moment of death.
	if shot(event) or (zone == &"head" and not dying and kind not in [&"burn", &"shock"]):
		_shoot(event, at, dir)
		_push()
		return
	if kind == &"puncture":
		# A heavy round: a hole where it enters, torn flesh where it leaves.
		_add_shot(zone, event.bone, at, dir, TUNE.flesh_entry, 0.0, event.stage)
		var gone := at + dir * maxf(0.10, _thickness(at, dir, zone, event.bone))
		_add_hole(zone, String(event.bone), gone, -dir, minf(TUNE.flesh_exit, TUNE.flesh_cap[zone]), 2, kind, TUNE.flesh_cap[zone])
		if zone == &"head":
			_open_skull(at, float(event.get("share", 1.0)))
		_push()
		return
	var flesh := not opens(event) and kind not in [&"burn", &"shock"]
	var cap: float = TUNE.flesh_cap[zone] if flesh else TUNE.radius_cap[zone]
	var stage := mini(2, event.stage) if flesh else int(event.stage)
	var radius: float = TUNE.zone_radius[zone] * float(TUNE.kind_radius.get(kind, 1.0)) \
			* (TUNE.radius_start + TUNE.radius_growth * minf(1.6, float(event.get("share", 0.5))))
	_add_hole(zone, String(event.bone), at, dir, minf(radius, cap), stage, kind, cap)
	if zone == &"head" and dying and kind not in [&"burn", &"shock"]:
		_open_skull(at, float(event.get("share", 1.0)))
	_push()

## True while the hit that is shown right now kills, and afterwards.
func _dying() -> bool:
	if host.has_method(&"is_dead") and host.is_dead():
		return true
	var d: Variant = host.get("damageable")
	return d is Damageable and d.health <= 0.0

## Bone and open body: machines and explosions only.
static func opens(event: Dictionary) -> bool:
	return event.kind in TUNE.open_kinds

## A bullet hole on whole skin. Not for a close shotgun or a heavy rifle, they tear flesh.
static func shot(event: Dictionary) -> bool:
	match event.kind:
		&"bullet":
			return true
		&"puncture":
			return not event.get("weapon", &"") in TUNE.flesh_guns
		&"tear":
			return event.get("weapon", &"") != &"" and float(event.get("force", 1.0)) < TUNE.flesh_force
	return false

## Loose bits that fit the wound: bone and organs only where the body is open, nothing from a bullet hole.
static func bits_for(event: Dictionary, bits: Array) -> Array:
	return bits if opens(event) else ([] if shot(event) else [Chunks.FLESH])

func _shoot(event: Dictionary, at: Vector3, dir: Vector3) -> void:
	# A shot into a stooping body runs almost along the resting one and would draw the hole out into a stripe.
	if WoundModel.is_limb(event.zone) and String(event.bone).contains("Arm"):
		dir.x *= 0.25
	elif event.zone != &"head":
		dir.y *= 0.25
	dir = dir.normalized() if dir.length_squared() > 0.01 else Vector3.BACK
	if event.kind != &"tear":
		var graze := bool(event.get("graze", false))
		_add_shot(event.zone, event.bone, at, dir, float(TUNE.shot_radius.get(event.get("weapon", &""), TUNE.shot_plain)),
				0.0 if graze else _thickness(at, dir, event.zone, event.bone), event.stage, TUNE.graze_soak if graze else 1.0)
		return
	# The pellets of a far shotgun: single small holes around the middle of the group. No exit.
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(dir)
	var turn := float(hash(Vector3i((at * 500.0).round())) % 628) * 0.01
	for i in clampi(roundi(float(event.force) * 10.0), 1, 4):
		var off := (side * cos(turn + i * 2.4) + up * sin(turn + i * 2.4)) * (0.0 if i == 0 else 0.022 + 0.014 * i)
		_add_shot(event.zone, event.bone, at + off, dir, TUNE.pellet_radius, 0.0, event.stage)

## Neck, upper arm, inner thigh and groin: some hits there open an artery. Never on a corpse.
func _artery(event: Dictionary, at: Vector3) -> bool:
	if host.has_method(&"is_dead") and host.is_dead():
		return false
	var bone := String(event.bone)
	var chance := 0.0
	# There is no hitbox for the neck: it is the top of the chest and the bottom of the head.
	if at.y > joint("Neck").y - 0.03 and at.y < joint("Head").y + 0.04 and absf(at.x) < 0.10:
		chance = TUNE.artery_neck_chance
	elif bone in ["LeftArm", "RightArm"] or (bone == "Hips" and at.y < joint("Hips").y + 0.02) or (bone.contains("UpLeg") and absf(at.x) < absf(joint(bone).x) + 0.015):
		chance = TUNE.artery_chance
	return chance > 0.0 and randf() < chance

func _spurt_artery(event: Dictionary) -> void:
	var socket := sk.get_node_or_null("Hit" + String(event.bone)) as Node3D
	if socket == null:
		return
	var mark := Node3D.new()
	mark.name = "Artery"
	socket.add_child(mark)
	# Out of the hole it entered, so it runs down in front of the body.
	var out: Vector3 = -(event.dir as Vector3).normalized()
	var side := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
	mark.global_transform = Transform3D(Basis(side, out, side.cross(out)), event.point)
	if not Bleed.artery(host, mark, randi_range(3, 5), 0.8 + 0.4 * float(event.get("force", 0.5))):
		mark.queue_free()

## Every bullet keeps its own hole. When all places are taken the oldest bullet hole makes room.
func _add_shot(zone: StringName, bone: String, at: Vector3, dir: Vector3, radius: float, through: float, stage: int, reach := 1.0) -> void:
	_start_soaking()
	var fresh := {"zone": zone, "bone": bone, "at": at, "dir": dir, "radius": radius, "stage": stage, "look": Look.SHOT, "through": through, "born": _clock, "reach": reach}
	if holes.size() >= HOLES:
		# The nearest one, its mark lies below the new one. The oldest would take a visible red patch off the body.
		var old := -1
		var gap := INF
		for i in holes.size():
			var h := holes[i]
			var d := (h.at as Vector3).distance_to(at) + (0.0 if h.zone == zone else 5.0)
			if h.look == Look.SHOT and d < gap:
				gap = d
				old = i
		if old < 0:
			return
		fresh.born = minf(_clock, float(holes[old].get("born", _clock)))
		holes.remove_at(old)
	holes.append(fresh)

## Way from the entry to the far side of the resting body. The trunk is an oval, limbs and head are round.
func _thickness(at: Vector3, dir: Vector3, zone: StringName, bone: String) -> float:
	if zone == &"head":
		return 0.18
	if zone != &"torso":
		return 0.09 if zone in [&"arm_l", &"arm_r"] else 0.15 if bone.contains("UpLeg") else 0.11
	var middle := joint("Spine2")
	var oval := Vector2(0.17, 0.12) * _fit()
	var p := Vector2(at.x - middle.x, at.z - middle.z) / oval
	var d := Vector2(dir.x, dir.z) / oval
	var a := d.length_squared()
	if a < 1.0:
		return 0.0                 # almost along the spine: it stays inside
	var b := p.dot(d)
	var det := b * b - a * (p.length_squared() - 1.0)
	return clampf((sqrt(det) - b) / a, 0.14, 0.34) if det > 0.0 else 0.0

## One wound as a vector for the shader: place, and in w a whole number below 2^24 that a float holds exactly.
static func pack_hole(h: Dictionary, stage: int, radius: float) -> Vector4:
	var d: Vector3 = (h.dir as Vector3).normalized() if not (h.dir as Vector3).is_zero_approx() else Vector3.BACK
	var o := Vector2(d.x, d.y) / (absf(d.x) + absf(d.y) + absf(d.z))
	if d.z < 0.0:
		o = Vector2((1.0 - absf(o.y)) * (1.0 if d.x >= 0.0 else -1.0), (1.0 - absf(o.x)) * (1.0 if d.y >= 0.0 else -1.0))
	var thick := 0
	for i in THICK.size():
		if absf(THICK[i] - float(h.get("through", 0.0))) < absf(THICK[thick] - float(h.get("through", 0.0))):
			thick = i
	var w := clampi(roundi(sqrt(radius / WIDEST) * 31.0), 1, 31) + 32 * (clampi(stage, 0, 3) + 4 * int(h.look))
	w += 512 * roundi((o.x * 0.5 + 0.5) * 63.0) + 32768 * roundi((o.y * 0.5 + 0.5) * 63.0) + 2097152 * thick
	return Vector4(h.at.x, h.at.y, h.at.z, w)

func _add_hole(zone: StringName, bone: String, at: Vector3, dir: Vector3, radius: float, stage: int, kind: StringName, cap: float) -> void:
	_start_soaking()
	var look := Look.BURNT if kind == &"burn" else (Look.SHOCKED if kind == &"shock" else Look.TORN)
	var slot := -1
	var nearest := INF
	for i in holes.size():
		var h := holes[i]
		var gap: float = (h.at as Vector3).distance_to(at)
		if h.zone == zone and h.look == look and gap < nearest and (gap < h.radius * TUNE.merge_reach or holes.size() >= HOLES):
			nearest = gap
			slot = i
	if slot >= 0:
		var h := holes[slot]
		h.at = (h.at as Vector3).lerp(at, 0.3)
		h.radius = maxf(h.radius, minf(cap, maxf(h.radius, radius) + radius * 0.16))
		h.stage = maxi(h.stage, stage)
		return
	var fresh := {"zone": zone, "bone": bone, "at": at, "dir": dir, "radius": radius, "stage": stage, "look": look, "born": _clock}
	if holes.size() < HOLES:
		holes.append(fresh)
		return
	var smallest := 0
	for i in holes.size():
		if holes[i].radius < holes[smallest].radius:
			smallest = i
	holes[smallest] = fresh

## The side of the skull that was hit is gone, the brain stays. A hit below the eyes tears the jaw open instead.
func _open_skull(at: Vector3, share: float) -> void:
	var base := joint("Head")
	var centre := base + Vector3(0, (joint("HeadTop_End").y - base.y) * 0.62, -0.01)
	var out := at - centre
	if out.y < -0.085 or head != WHOLE_HEAD:
		return
	var n := (out.normalized() * 0.72 + Vector3.UP * 0.62).normalized()
	head = Vector4(n.x, n.y, n.z, n.dot(centre) + lerpf(0.050, 0.014, clampf(share - 0.8, 0.0, 1.0)))

func cut_height(zone: StringName, cut: int) -> float:
	var l: Array = LIMBS[zone]
	var k := mini(cut, 1)
	return joint(l[k]).distance_to(joint(l[k + 1])) * CUT_AT[cut]

## Take a limb or the head off. Returns the loose piece, or null when it burst or the budget is full.
func sever(zone: StringName, cut: int, dir: Vector3, force: float, kind: StringName, keep_piece := true) -> RigidBody3D:
	if FxQuality.gore() < FULL or not _cuttable():
		return null
	if zone == &"head" and kind in TUNE.gun_kinds:
		_shot_head(dir, kind)
		return null
	var piece: RigidBody3D = null
	_cut[zone] = cut
	_retire(zone)
	set_physics_process(true)
	if zone == &"head":
		var y := joint("Head").y + 0.012
		var burst := kind not in [&"slice", &"blast"]
		if keep_piece and not burst:
			head = WHOLE_HEAD
			piece = _loose(zone, "Head", 0.0, 0.24, Vector4(0, 1, 0, y), WHOLE_LIMBS, dir, force)
		var at := sk.to_global(sk.get_bone_global_pose(sk.find_bone(EnemyRig.P + "Head")).origin) + Vector3.UP * 0.09
		head = Vector4(0, 1, 0, y)
		_stump(zone, "Head", 0.012, 0.047, kind)
		if keep_piece and burst:
			Chunks.burst_head(host, at, dir, force)
		elif keep_piece:
			Chunks.scatter(host, at, dir, force, [Chunks.FLESH, Chunks.FLESH, Chunks.SHARD])
	else:
		var l: Array = LIMBS[zone]
		var bone: String = l[mini(cut, 1)]
		var length := cut_height(zone, cut)
		var rest_cut := joint(bone).lerp(joint(l[mini(cut, 1) + 1]), CUT_AT[cut])
		var next := limbs
		match zone:
			&"arm_l": next.x = absf(rest_cut.x)
			&"arm_r": next.y = absf(rest_cut.x)
			&"leg_l": next.z = rest_cut.y
			&"leg_r": next.w = rest_cut.y
		if keep_piece:
			var span := joint(bone).distance_to(joint(l[1])) + joint(l[1]).distance_to(joint(l[2])) + float(l[3])
			piece = _loose(zone, bone, length, span, WHOLE_HEAD, next, dir, force, float(l[4 + cut]))
		limbs = next
		var stump := _stump(zone, bone, length, float(l[4 + cut]), kind)
		if keep_piece:
			Chunks.scatter(host, stump.global_position, dir, force, [Chunks.FLESH, Chunks.FLESH, Chunks.SHARD])
	_push()
	return piece

## The rules call this head lost, the picture keeps it: only machines and explosions tear a head off (owner, 2026-12-23).
func _shot_head(dir: Vector3, kind: StringName) -> void:
	var way := rest_dir(dir, "Head")
	var middle := joint("Head") + Vector3.UP * 0.10
	var cap: float = TUNE.flesh_cap[&"head"]
	_add_hole(&"head", "Head", middle - way * 0.10, way, cap * 0.6, 2, kind, cap)
	_add_hole(&"head", "Head", middle + way * 0.10, -way, cap, 2, kind, cap)
	if kind != &"bullet":
		_open_skull(middle + way * 0.10, 0.8)
	Chunks.scatter(host, from_rest(middle + way * 0.10, "Head"), dir, 0.6, [Chunks.FLESH] if kind == &"bullet" else [Chunks.FLESH, Chunks.SHARD])
	_push()

## Hitboxes and ragdoll bones of a missing limb must neither stop bullets nor prop up the body.
func _retire(zone: StringName) -> void:
	if _cut.get(zone, 0) == WoundModel.Cut.FOOT:
		var foot := sk.get_node_or_null("Hit" + String(LIMBS[zone][1]) + "/Hitbox/Foot") as CollisionShape3D
		if foot != null:
			foot.set_deferred(&"disabled", true)
	for bone in gone_bones(zone, int(_cut.get(zone, 0))):
		var box := sk.get_node_or_null("Hit" + bone + "/Hitbox") as Area3D
		if box != null:
			box.set_deferred(&"collision_layer", 0)
			box.remove_from_group(&"aim_target")
		var pb := _ragdoll_bone(bone)
		if pb != null:
			pb.set_deferred(&"collision_layer", 0)
			pb.set_deferred(&"collision_mask", 0)

static func gone_bones(zone: StringName, cut := 0) -> Array[String]:
	var out: Array[String] = []
	if zone == &"head":
		out.append("Head")
	else:
		out.assign((LIMBS[zone] as Array).slice(2 if cut == WoundModel.Cut.FOOT else 1, 3))
	return out

func _ragdoll_bone(bone: String) -> PhysicalBone3D:
	var physical := host.get("physical") as EnemyPhysical
	return physical.by_name.get(bone) as PhysicalBone3D if physical != null else null

## Every start of a full or partial simulation switches the limb collisions back on.
func _physics_process(_dt: float) -> void:
	var physical := host.get("physical") as EnemyPhysical
	var now := physical != null and physical.simulating
	if now and not _limp:
		retire_all()
	_limp = now

func retire_all() -> void:
	for zone: StringName in stumps:
		_retire(zone)

static var _stump_mesh: ArrayMesh

static func stump_mesh() -> ArrayMesh:
	if _stump_mesh != null:
		return _stump_mesh
	# Unit radius, +Y out of the body: ragged muscle crown, hanging shreds and a splintered bone.
	var s := Shapes.new()
	s.begin()
	s.smooth(true)
	s.blob(Vector3(0, -0.10, 0), Vector3(1.0, 0.42, 1.0), 9, 18, func(d: Vector3) -> Vector2:
		var a := atan2(d.x, d.z)
		return Vector2(1.0 + 0.10 * sin(a * 5.0 + 0.7) * sin(a * 3.0) + 0.13 * maxf(0.0, d.y) * sin(a * 7.0), lerpf(0.75, 1.0, maxf(0.0, d.y))))
	for i in 5:
		var a := TAU * i / 5.0 + 0.3 * sin(i * 4.1)
		var root := Vector3(sin(a), 0.02, cos(a)) * 0.84
		var hang := 0.30 + 0.42 * absf(sin(i * 2.3))
		s.tissue = Shapes.Tissue.MUSCLE if i % 3 else Shapes.Tissue.FAT
		s.tube([root - Vector3(0, 0.25, 0), root + Vector3(0, hang * 0.5, 0), root * 1.07 + Vector3(0, hang, 0)],
				[Vector2(0.30, 0.16), Vector2(0.21, 0.09), Vector2(0.03, 0.02)], 5)
	s.tissue = Shapes.Tissue.BONE
	s.smooth(false)
	var rows := []
	for k in 4:
		var row := []
		for i in 7:
			var a := TAU * i / 7.0
			var y: float = [-0.2, 0.30, 0.46 + 0.14 * sin(i * 2.6 + 0.4), 0.26][k]
			var r: float = [0.28, 0.25, 0.25, 0.11][k]
			row.append([Vector3(sin(a) * r + 0.06, y, cos(a) * r), 1.0 if k < 3 else 0.35, 0.0])
		rows.append(row)
	s.grid(rows)
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/fx/gore/chunk.gdshader")
	_stump_mesh = s.finish(m)
	return _stump_mesh

func _stump(zone: StringName, bone: String, along: float, radius: float, _kind: StringName) -> Node3D:
	if stumps.has(zone):
		stumps[zone].queue_free()
	var socket := BoneAttachment3D.new()
	socket.name = "Stump_" + zone
	socket.bone_name = EnemyRig.P + bone
	sk.add_child(socket)
	var cap := MeshInstance3D.new()
	cap.mesh = stump_mesh()
	cap.position = Vector3(0, along, 0)
	cap.scale = Vector3.ONE * radius * _fit()
	socket.add_child(cap)
	_track(cap)
	stumps[zone] = socket
	socket.force_update_transform()
	Bleed.spurt(host, cap)
	return cap

func _track(node: MeshInstance3D) -> void:
	node.add_to_group(&"gore_wounds")
	var gear: Variant = host.get("_gear_meshes")
	if gear is Array:
		# Fades out with the corpse.
		gear.append(node)

func _loose(zone: StringName, bone: String, from: float, to: float, head_cut: Vector4, limb_cut: Vector4, dir: Vector3, force: float, cap_radius := 0.045) -> RigidBody3D:
	var parts := _parts()
	if parts.size() != 6 or not Chunks.room_for_piece(host):
		return null
	var mesh := WoundSkin.mesh_for(parts[PART_INDEX[zone]], body.skin, sk, frame)
	if mesh == null:
		return null
	var i := sk.find_bone(EnemyRig.P + bone)
	var rest := sk.get_bone_global_rest(i)
	var centre := Vector3(0, (from + to) * 0.5, 0)
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = body.material_override
	piece.transform = Transform3D(Basis.IDENTITY, -centre) * rest.affine_inverse()
	_uniforms(piece, limb_cut, head_cut, float(1 + WoundModel.ZONES.find(zone)))
	var radius := 0.10 if zone == &"head" else (0.05 if zone in [&"arm_l", &"arm_r"] else 0.075)
	var cap := MeshInstance3D.new()
	cap.mesh = stump_mesh()
	cap.scale = Vector3.ONE * cap_radius * (1.0 if zone == &"head" else 0.92)
	cap.basis = Basis(Vector3.RIGHT, PI).scaled(cap.scale)
	cap.position = Vector3(0, from, 0) - centre
	var pose := sk.global_transform * sk.get_bone_global_pose(i)
	var pb := _ragdoll_bone(bone)
	# A limb that leaves a moving ragdoll keeps its own momentum.
	var carried := pb.linear_velocity if pb != null and (host.physical as EnemyPhysical).simulating else Vector3.ZERO
	return Chunks.add_piece(host, piece, cap, pose * Transform3D(Basis.IDENTITY, centre), radius, to - from, dir, force, carried)

func _uniforms(node: GeometryInstance3D, limb_cut: Vector4, head_cut: Vector4, piece := 0.0) -> void:
	var level := FxQuality.gore()
	for i in HOLES:
		var a := Vector4.ZERO
		if i < holes.size() and level > 0.01:
			var h := holes[i]
			var stage := int(h.stage) if level >= FULL else mini(2, h.stage)
			a = pack_hole(h, stage, h.radius * lerpf(0.6, 1.0, clampf(level, 0.0, 1.0)))
		node.set_instance_shader_parameter(("wound_a%d" if i < 6 else "wound_b%d") % (i % 6), a)
	node.set_instance_shader_parameter(&"wound_limbs", limb_cut)
	node.set_instance_shader_parameter(&"wound_head", head_cut)
	node.set_instance_shader_parameter(&"wound_soak", _soaked())
	node.set_instance_shader_parameter(&"wound_mode", _mode(piece))

func _push() -> void:
	if not _open or not is_instance_valid(body):
		return
	var full := FxQuality.gore() >= FULL
	var l := limbs if full else WHOLE_LIMBS
	var h := head if full else WHOLE_HEAD
	_uniforms(body, l, h)
	var deep := l != WHOLE_LIMBS or h != WHOLE_HEAD
	for hole in holes:
		deep = deep or (hole.stage >= 2 and hole.look == Look.TORN)
	if deep and interior == null:
		var kit := WoundAnatomy.for_rig(sk, frame, _fit())
		interior = MeshInstance3D.new()
		interior.name = "Inside"
		interior.mesh = kit.mesh
		interior.skin = kit.skin
		interior.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sk.add_child(interior)
		interior.skeleton = NodePath("..")
		_track(interior)
	if interior != null:
		interior.visible = deep and FxQuality.gore() > 0.01
		_uniforms(interior, l, h)
	for zone: StringName in stumps:
		stumps[zone].visible = full
