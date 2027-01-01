extends RefCounted
## Camera-space sleeve endpoints keep elbows below the frame as the hands follow the weapon.
const Finishes = preload("res://game/weapons/weapon_finishes.gd")
const FABRIC := Color("404b46")
const LEATHER := Color("2d3139")
const RUBBER := Color("202630")
const GUARD := Color("29313c")
const THREAD := Color("616c68")
const Grips := preload("res://game/weapons/hand_grips.gd")
## Leather work gloves, the same pair on every gun: warm against the dark steel, the strap in the colour of the sleeve hem.
const GLOVE := Color("66624e")
const PALM := Color("4a483b")
const STRAP := Color("2d322f")

var right: HandRig
var left: HandRig
var emitter := Node3D.new()
var back := ViewMaterials.paint(surface_material(GLOVE, 0.88), ViewMaterials.GRIP_STROKES, 0.24, 0.5)
var palm := ViewMaterials.paint(surface_material(PALM, 0.9), ViewMaterials.GRIP_STROKES, 0.24, 0.4)
var strap := surface_material(STRAP, 0.9)
var shell := ViewMaterials.paint(surface_material(GUARD, 0.76), ViewMaterials.GRIP_STROKES, 0.3, 0.35)
var canvas := ViewMaterials.paint(surface_material(FABRIC, 0.94), ViewMaterials.CLOTH_STROKES, 0.45, 0.5)
var hem := ViewMaterials.paint(surface_material(FABRIC.darkened(0.22), 0.94), ViewMaterials.CLOTH_STROKES, 0.45, 0.4)
var rubber := ViewMaterials.solid(RUBBER, 0, 0.90)
var light := ViewMaterials.solid(Color("358190"), 0, 0.5, true)
var _mat_sink: Array[ShaderMaterial] = []

## The material stays quiet up close. The planes, seams and cuff carry the detail.
static func surface_material(tone: Color, roughness: float) -> ShaderMaterial:
	return ViewMaterials.solid(tone, 0, roughness)

static func _vertex(surface: SurfaceTool, v: Vector3, normal: Vector3) -> void:
	surface.set_normal(normal)
	surface.set_uv(Vector2(v.x * 0.83 + v.y * 0.56, v.z + v.y * 0.25) / 36.0)
	surface.add_vertex(v * 0.001)

## Chamfered cross sections in millimetres: [z, half width, half height, optional x, y].
## Corners retain the supplied bounds. Each side has a single normal across both triangles.
static func loft(parent: Node3D, mat: Material, rings: Array, power := 0.68, folds := false) -> MeshInstance3D:
	const N := 8
	var c := clampf(1.0 - 0.586 * power, 0.414, 0.82)
	var profile := PackedVector2Array([Vector2(1,c), Vector2(c,1), Vector2(-c,1), Vector2(-1,c),
			Vector2(-1,-c), Vector2(-c,-1), Vector2(c,-1), Vector2(1,-c)])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first := PackedVector3Array()
	var previous := PackedVector3Array()
	var base := 0
	for row in rings.size():
		var ring: Array = rings[row]
		var offset := Vector3(ring[3], ring[4], 0) if ring.size() > 3 else Vector3.ZERO
		var section := PackedVector3Array()
		for corner: Vector2 in profile:
			var v := offset + Vector3(corner.x * ring[1], corner.y * ring[2], ring[0])
			if folds:
				var a := corner.angle()
				var weight := smoothstep(170.0, 250.0, v.z)
				v.z += weight * (18.0 * sin(a + v.z * 0.014) + 8.0 * cos(2.0 * a - v.z * 0.009))
				var pinch := 1.0 + weight * 0.038 * sin(3.0 * a + v.z * 0.013)
				v.x *= pinch
				v.y *= pinch
			section.append(v)
		if row == 0:
			first = section
		else:
			for i in N:
				var j := (i + 1) % N
				var across := previous[j] - previous[i] + section[j] - section[i]
				var along := section[i] - previous[i] + section[j] - previous[j]
				var normal := across.cross(along).normalized()
				_vertex(surface, previous[i], normal)
				_vertex(surface, previous[j], normal)
				_vertex(surface, section[i], normal)
				_vertex(surface, section[j], normal)
				for index in [0, 2, 1, 1, 2, 3]:
					surface.add_index(base + index)
				base += 4
		previous = section
	for p in first:
		_vertex(surface, p, Vector3.FORWARD)
	for p in previous:
		_vertex(surface, p, Vector3.BACK)
	for i in range(1, N - 1):
		for index in [0, i, i + 1, N, N + i + 1, N + i]:
			surface.add_index(base + index)
	var piece := MeshInstance3D.new()
	piece.mesh = surface.commit()
	piece.material_override = mat
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.extra_cull_margin = 4.0
	piece.layers = ViewMaterials.LAYER
	parent.add_child(piece)
	return piece

static func strip(parent: Node3D, mat: Material, a: Vector3, b: Vector3, width: float, height: float) -> void:
	var length := a.distance_to(b)
	var piece := loft(parent, mat, [[0,width,height],[length,width,height]], 0.45)
	piece.position = a * 0.001
	piece.basis = Basis.looking_at(a - b, Vector3.BACK if absf(a.z - b.z) < length * 0.9 else Vector3.UP)

func _init(view: Node3D, mats: Array[ShaderMaterial]) -> void:
	mats.append_array([back, palm, strap, shell, canvas, hem, rubber, light])
	_mat_sink = mats
	var skin := {"back": back, "grip": palm, "trim": strap, "cloth": canvas, "hem": hem}
	right = HandRig.new(1, skin)
	left = HandRig.new(-1, skin)
	view.add_child(right)
	view.add_child(left)
	_bind(view)
	left.add_child(emitter)
	_launcher()
	view.add_child(ViewmodelLight.new())   ## viewmodel-only key / fill / rim + material ambient

## Compact hook launcher, held in the left fist while the hook / lash is in use. Origin = the point the rope leaves from
## (RopeVisual reads emitter + (0, 0.008, -0.05)); the grip hangs below, the glove closes round it.
func _launcher() -> void:
	var edge := Finishes.for_surface("Machined edges")
	var steel := ViewMaterials.solid(edge[0], edge[1], edge[2])
	var cable := ViewMaterials.solid(Color("c59338"), 0.0, 0.8)
	_mat_sink.append_array([steel, cable])
	emitter.position = Vector3(0.027, 0.047, LAUNCHER_Z)
	loft(emitter, shell, [[-30,12,14,0,3],[-24,16,18,0,3],[22,16,18,0,3],[52,13,15,0,1]], 0.45)             # receiver
	loft(emitter, rubber, [[-31,10,12,0,3],[-30,13,15,0,3],[-26,13,15,0,3]], 0.45)                         # front cap
	loft(emitter, steel, [[-54,8.5,8.5,0,8],[-50,9.5,9.5,0,8],[-40,8,8,0,8],[-24,8,8,0,8]], 1)             # barrel
	loft(emitter, steel, [[-52,11.5,11.5,0,8],[-46,11.5,11.5,0,8]], 1)                                      # muzzle ring
	loft(emitter, rubber, [[-55,6.8,6.8,0,8],[-53,6.8,6.8,0,8]], 1)                                         # bore
	strip(emitter, rubber, Vector3(0,21,-18), Vector3(0,21,44), 3, 1.5)                                     # top rail
	strip(emitter, steel, Vector3(0,23,-10), Vector3(0,23,-4), 1.2, 3)                                      # front sight
	var grip := Node3D.new()
	emitter.add_child(grip)
	grip.position = Vector3(0, -8, 40) * 0.001
	grip.rotation.x = PI * 0.5 + 0.2
	loft(grip, rubber, [[0,12.5,16],[22,12,17],[62,11.5,16],[86,12.5,17.5]], 0.5)
	loft(grip, shell, [[86,13,18],[90,13,18]], 0.5)
	for z in [20, 32, 44, 56]:
		strip(grip, shell, Vector3(-12.6, 0, z), Vector3(12.6, 0, z), 1.2, 17)
	strip(emitter, steel, Vector3(0,-11,8), Vector3(0,-27,8), 1.4, 1.4)                                      # trigger guard
	strip(emitter, steel, Vector3(0,-27,8), Vector3(0,-27,28), 1.4, 1.4)
	strip(emitter, steel, Vector3(0,-11,28), Vector3(0,-27,28), 1.4, 1.4)
	strip(emitter, rubber, Vector3(0,-8,16), Vector3(0,-19,14), 1.8, 1.6)                                    # trigger
	var spool := Node3D.new()
	emitter.add_child(spool)
	spool.position = Vector3(-17, 4, 14) * 0.001
	spool.rotation.y = PI * 0.5
	loft(spool, steel, [[-3,14,14],[3,14,14]], 1)
	loft(spool, cable, [[2.9,11.5,11.5],[3.5,11.5,11.5]], 1)
	loft(spool, rubber, [[3.4,4,4],[5,4,4]], 1)
	strip(emitter, light, Vector3(-5,22,36), Vector3(5,22,36), 1.4, 0.8)

const LAUNCHER_Z := -0.058
const RECOIL_RISE := 0.018   ## s from the shot to full kick
const RECOIL_DECAY := 11.0   ## 1/s settle after the kick

## Launcher kick 0..1 at `t` s after the hook input: 0 until the shot (LashMotion.WIND_UP), a sharp rise, then an
## exponential settle with a small undershoot so the fist visibly recovers. Pure (tested).
static func launcher_recoil(t: float) -> float:
	var s := t - LashMotion.WIND_UP
	if s <= 0.0:
		return 0.0
	if s < RECOIL_RISE:
		return s / RECOIL_RISE
	var u := s - RECOIL_RISE
	return exp(-u * RECOIL_DECAY) * cos(u * 9.0)

static func view_scale(view: Node3D) -> float:
	var mdl := view.get_node_or_null("Model") as Node3D
	return mdl.scale.x if mdl != null else 1.0

## A raised bolt handle stands beside the scope: the hand closes and keeps to the right of it and below, or its fingers lie over the scope.
const BOLT_UP := deg_to_rad(60.0)
const BOLT_ASIDE := Vector3(0.026, -0.004, 0.024)      ## m, right, up, back, seen from the eye
const BOLT_FIST := 0.5
const FEED_LEVEL := 0.35       ## share of the roll of the gun the feeding hand turns back, more would push its folded fingers through the stock
const FEED_ASIDE := Vector3(0.004, 0.0, 0.016)      ## m, it holds the round at its back end, so the fingers stay out of the receiver
const PALM_HEIGHT := 0.03          ## middle of the palm above the ledge it lies on
## One body for all guns, seen from the eye (m), the same rule as blender/oms_hands/arms.py: real arm lengths, elbows hanging down. The
## body leans with the gun, so an arm always keeps the same bend (REACH = shoulder to wrist). HandRig keeps the wrists straight.
const UPPER := 0.30
const FORE := 0.27
const SHORT: Array[StringName] = [&"pistol", &"midge", &"revolver", &"splitter"]   ## held like a pistol, arms further out in front
const ONE_HAND: Array[StringName] = [&"pistol", &"revolver"]   ## the free hand waits below the picture
const SHOULDER_L := Vector2(-0.12, -0.22)
const SHOULDER_R := Vector2(0.14, -0.20)
const REACH_SHORT := [0.50, 0.48]  ## right, left
const REACH := 0.44
const RETURN := 0.16          ## s from an interrupted reload back to the hold
## Trigger finger: how far its joints close for a shot (rad) and how the pull lets go again. The trigger has no clock of its own,
## it is moved by the finger tip.
const PULL := [0.0, 0.025, 0.22, 0.26]
const STAY := 0.08            ## s the finger stays at the back after a shot, shorter it goes unseen in the kick
const LET_GO := 0.08          ## s from there to the open finger, shorter on fast guns so that every shot has its own pull
const HELD := 0.82            ## pull that stays while an automatic gun is held down, every shot jerks it back to 1
const TENSION := 0.035        ## rad the other fingers close with it
const TRIGGER_TRAVEL := 0.009 ## m (view size) a trigger moves at most

var grips := {}               ## grip name -> [part that carries the hand, Transform3D in view space, finger angles]
var moves: ReloadMoves        ## of the running reload
var cores: Array[Node3D] = [] ## fill of a ribbed grip, hidden together with the gun
var _parts := {}              ## part name -> [node, its transform in the view at rest]
var _view: Node3D
var _short := false
var _knob := Vector3.ZERO     ## of a bolt, between the fingers of the hand that works it (space of the hand)
var _pull_time := 99.0        ## s since the last shot
var _squeeze := 0.0
var _fresh := false           ## shot since the last picture: the full pull is seen for one frame
var _trigger: Node3D          ## moved by the finger tip
var _trigger_rest := Transform3D.IDENTITY
var _trigger_turns := false   ## hangs on a pin (turns) instead of sliding
var _index_clear := 0.0
var _last := {}               ## hand -> state of the last frame, for the way back from a cancelled reload
var _from := {}
var _return_time := 0.0
var _was_loading := false
var _throw_t := 99.0
var _was_casting := false
var _lash_cast := false
var _lash := 0.0
var _pull := 0.0
var _mantle := 0.0

func _bind(view: Node3D) -> void:
	_view = view
	var id: StringName = view.get(&"model_id")
	if not Grips.GRIPS.has(id):
		id = view.get(&"style")
	var at := (view.get(&"model") as Node3D).position
	for set_: Dictionary in [Grips.GRIPS[&"common"], Grips.GRIPS.get(id, {})]:
		for key: StringName in set_:
			var g: Array = set_[key]
			grips[key] = [g[0], Transform3D(Basis(g[2] as Quaternion), at + g[1]), PackedFloat32Array(g[3])]
			if not _parts.has(g[0]):
				var node := view.get(&"_inst") as Node3D
				if g[0] != &"":
					node = node.find_child(g[0], true, false) as Node3D
				_parts[g[0]] = [node, _within(node)] if node != null else _parts[&""]
	_short = id in SHORT
	right.straight = id in ONE_HAND
	if view.get(&"style") in [&"sniper", &"lever"]:
		_find_pinch(view.get(&"style"))
	_fill_ribs(id, at)
	_trigger = (view.get(&"_inst") as Node3D).find_child("Trigger", true, false) as Node3D
	if _trigger != null:
		_trigger_rest = _trigger.transform
		_trigger_turns = view.get(&"style") in [&"revolver", &"pump", &"sniper"]

## What the firing hand works with is round: the knob of the bolt, a cartridge. So it turns about it and the arm stays low, whatever the rifle
## and the bolt do. Glued to the bolt it took the lift of the handle and the roll of the gun along and came in from above, over the scope.
func _find_pinch(style: StringName) -> void:
	for key: StringName in [&"bolt", &"feed"]:
		if not grips.has(key):
			continue
		var pose: PackedFloat32Array = grips[key][2]
		right.fingers(pose)
		var tips := Vector3.ZERO
		var count := 0
		for digit in 4:
			if pose[digit * 4 + 1] < 1.5:      # the others are folded away
				tips += right.pad(digit)
				count += 1
		var held := (tips / maxi(count, 1) + right.pad(4)) * 0.5
		if key == &"bolt":
			_knob = held
		else:      # one angle for the whole reload: the round must not turn in the fingers
			grips[key][1] = Transform3D(Basis.IDENTITY, FEED_ASIDE) * _roll(grips[key][1], held, -FEED_LEVEL * deg_to_rad((ReloadMoves.ROUNDS[style].load[1] as Vector3).z))

## The hand turned about the bore, around the point `held` between its fingers.
static func _roll(hand: Transform3D, held: Vector3, angle: float) -> Transform3D:
	var turned := Basis(Vector3.BACK, angle) * hand.basis
	return Transform3D(turned, hand * held - turned * held)

## Grips of open ribs would show the palm behind them.
func _fill_ribs(id: StringName, at: Vector3) -> void:
	if not Grips.CORES.has(id):
		return
	var c: Array = Grips.CORES[id]
	var corners := PackedVector3Array()
	for k in [0, 3]:
		for x: float in [-c[6], c[6]]:
			for z: float in [c[k + 1], c[k + 2]]:
				corners.append(Vector3(x, c[k], z))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var middle := Vector3.ZERO
	for v in corners:
		middle += v / 8.0
	for face: Array in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		var normal := (corners[face[1]] - corners[face[0]]).cross(corners[face[2]] - corners[face[0]]).normalized()
		var out := normal.dot(corners[face[0]] - middle) > 0.0
		surface.set_normal(normal if out else -normal)
		for i: int in ([0, 2, 1, 0, 3, 2] if out else [0, 1, 2, 0, 2, 3]):   # clockwise = front
			surface.add_vertex(corners[face[i]])
	var core := MeshInstance3D.new()
	core.name = "GripCore"
	core.mesh = surface.commit()
	core.material_override = rubber
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.extra_cull_margin = 4.0
	core.layers = ViewMaterials.LAYER
	core.position = at
	_view.add_child(core)
	cores.append(core)

## Transform of a part of the gun in the space of the view.
func _within(node: Node3D) -> Transform3D:
	var t := node.transform
	var up := node.get_parent() as Node3D
	while up != null and up != _view:
		t = up.transform * t
		up = up.get_parent() as Node3D
	return t

## How far a part has moved from its rest pose, in view space. The hand that holds it moves along.
func shift(part: StringName) -> Transform3D:
	var row: Array = _parts.get(part, _parts[&""])
	return (_within(row[0]) * (row[1] as Transform3D).affine_inverse()).orthonormalized()

## Hand in a grip right now: [Transform3D in view space, finger angles].
func grip(key: StringName) -> Array:
	var g: Array = grips.get(key, grips[&"hold_r"])
	var at := shift(g[0]) * (g[1] as Transform3D)
	if key != &"bolt":
		return [at, g[2]]
	var up := _view.rotation.z + shift(g[0]).basis.get_euler().z
	var high := smoothstep(0.0, BOLT_UP, up)
	at = _roll(at, _knob, -up)
	at.origin += Basis(Vector3.BACK, -_view.rotation.z) * BOLT_ASIDE * high
	return [at, _mix(g[2], grips[&"fist"][2], BOLT_FIST * high)]

## Blend of two hands. `lift` bows the way in between, the fingers open while the hand travels.
func _between(a: Array, b: Array, w: float, lift := Vector3.ZERO, loose := 0.0) -> Array:
	if w <= 0.0:
		return a
	if w >= 1.0:
		return b
	var t := (a[0] as Transform3D).interpolate_with(b[0], w)
	var bow := sin(PI * w)
	t.origin += lift * bow
	return [t, _mix(_mix(a[1], b[1], w), grips[&"open"][2], minf(1.0, bow * 1.3) * loose)]

static func _mix(a: PackedFloat32Array, b: PackedFloat32Array, w: float) -> PackedFloat32Array:
	if w <= 0.0:
		return a
	var out := a.duplicate()
	for i in out.size():
		out[i] = lerpf(a[i], b[i], w)
	return out

func begin_reload(plan: ReloadMoves) -> void:
	moves = plan

## A shot or a dry click: the finger is at the back in the same frame, also when it lay along the frame before.
func squeeze() -> void:
	_squeeze = 1.0
	_pull_time = 0.0
	_fresh = true
	_index_clear = 0.0

## 0..1 how far the trigger is pulled (tests).
func pulled() -> float:
	return _squeeze

func _pull_step(view: Node3D, dt: float, player: Player) -> void:
	if _fresh:
		_fresh = false
		return
	_pull_time += dt
	var gun := view.get(&"weapon") as WeaponDef
	var gap := gun.fire_interval if gun != null else STAY + LET_GO
	if gun != null and gun.auto and player != null and _squeeze > 0.0:
		var c := InputSource.cmd_of(player)
		if c.live and c.held(InputCmd.B.FIRE):   # held down: one long pull, every shot jerks it back to 1
			_squeeze = move_toward(_squeeze, minf(HELD, _squeeze), dt * (1.0 - HELD) / maxf(gap * 0.7, 0.02))
			return
	if _pull_time >= STAY - 0.001:
		_squeeze = move_toward(_squeeze, 0.0, dt / clampf(gap * 0.95 - STAY, 0.03, LET_GO))

## The trigger goes where the finger tip goes. `from` and `to` = pad at rest and now, in the space of the view.
func _move_trigger(from: Vector3, to: Vector3) -> void:
	if _trigger == null:
		return
	var frame := _within(_trigger.get_parent() as Node3D)
	var size := frame.basis.get_scale().x
	var back := clampf(((to - from) * frame.basis.orthonormalized()).z, 0.0, TRIGGER_TRAVEL)
	_trigger.transform = _trigger_rest
	if _trigger_turns:
		var arm := maxf(absf((frame.affine_inverse() * from).y - _trigger_rest.origin.y), 0.012 / size)
		_trigger.basis = Basis(Vector3.RIGHT, -atan(back / size / arm)) * _trigger_rest.basis
	else:
		_trigger.position.z += back / size

## Hides / shows the gloves and sleeves (scope overlay covers the screen).
func set_shown(on: bool) -> void:
	right.visible = on
	left.visible = on
	for core in cores:
		core.visible = on

## 0..1 how far the left hand is committed to the hook / lash (the view adds a small body pose for it).
func cast_amount() -> float:
	return _lash

func visible_hand(hand: HandRig) -> bool:
	return hand.visible and (hand == right or busy() < 0.05)

## 0..1 the free hand is somewhere else (rope, launcher, ledge): nothing may hang in it.
func busy() -> float:
	return maxf(_lash, _mantle)

func pose(view: Node3D, anim: ViewAnim, dt: float, reload_t: float, player: Player) -> void:
	var loading := reload_t >= 0.0 and moves != null
	var hands := {right: grip(&"hold_r"), left: grip(&"hold_l")}
	var on_grip := 1.0
	var works := loading
	var inv := view.transform.affine_inverse()
	if loading:
		for hand: HandRig in hands:
			var step := moves.hand(hand == left, reload_t)
			hands[hand] = _travel(hand, view, inv, grip(step[0]), grip(step[1]), step[2], step[3], step[4])
			if hand == right:
				on_grip = (1.0 - step[2] if step[0] == &"hold_r" else 0.0) + (step[2] if step[1] == &"hold_r" else 0.0)
	else:
		var sn := anim as SniperAnim
		if sn != null and grips.has(&"bolt"):
			hands[right] = _travel(right, view, inv, hands[right], grip(&"bolt"), sn.hand_amount(), Vector3(0.012, 0.0, 0.0), 0.7)
			works = sn.hand_amount() > 0.0
	# The weapon state can cancel on any insert frame. Recover from the actual pose of both hands.
	if not loading and _was_loading:
		_return_time = RETURN
		_from = _last.duplicate()
	_was_loading = loading
	if _return_time > 0.0 and not loading:
		_return_time = maxf(0.0, _return_time - dt)
		for hand: HandRig in hands:
			hands[hand] = _between(hands[hand], _from[hand], smoothstep(0.0, RETURN, _return_time))
	_last = hands.duplicate()
	# trigger finger: on the trigger, along the frame while loading, running, kicking and throwing, pulls with the shot
	_pull_step(view, dt, player)
	var away := loading and not moves.trigger_ready(reload_t)
	if view is RevolverView and _squeeze <= 0.0:
		away = away or view.sprint_pose() > 0.45 or view.get(&"_throwing") or view._kick_since(player) < 0.45
	_index_clear = move_toward(_index_clear, 1.0 if away else 0.0, dt * 11.0)
	var open: PackedFloat32Array = (hands[right][1] as PackedFloat32Array).duplicate()
	var off: PackedFloat32Array = grips.get(&"clear", grips[&"point"])[2]
	for i in 4:
		open[i] = lerpf(open[i], off[i], smoothstep(0.0, 1.0, _index_clear) * on_grip)
	var fr := open.duplicate()
	for i in 16:
		fr[i] += _squeeze * on_grip * (PULL[i] if i < 4 else (TENSION if i % 4 > 1 else 0.0))
	hands[right] = [hands[right][0], fr]
	right.transform = hands[right][0]
	if _squeeze > 0.0:
		right.fingers(open)
		var rest_pad := right.transform * right.pad(0)
		right.fingers(fr)
		_move_trigger(rest_pad, right.transform * right.pad(0))
	elif _trigger != null and _trigger.transform != _trigger_rest:
		_trigger.transform = _trigger_rest
	hands[left] = _free_hand(view, hands[left], dt, player)
	var down := inv.basis.orthonormalized() * Vector3.DOWN
	for i in 2:
		var hand: HandRig = right if i == 0 else left
		hand.transform = hands[hand][0]
		hand.fingers(hands[hand][1])
		var wrist := view.transform * (hand.transform * hand._rest[HandRig.FOREARM].origin)
		# the higher the hand works, the steeper the arm: otherwise its sleeve would end in the picture
		hand.forearm(inv * elbow(wrist, i == 1, _short), down, 0.3 + 3.0 * maxf(0.0, wrist.y + 0.1) if works else 0.0)

## A hand on its way from one grip to the next. Half way it holds nothing and turns with its arm: the straight way between two grips
## can lead through poses no wrist reaches.
func _travel(hand: HandRig, view: Node3D, inv: Transform3D, a: Array, b: Array, w: float, lift: Vector3, loose: float) -> Array:
	var state := _between(a, b, w, lift, loose)
	if w <= 0.0 or w >= 1.0:
		return state
	var t: Transform3D = state[0]
	var from := (a[0] as Transform3D).basis.get_rotation_quaternion()
	var to := (b[0] as Transform3D).basis.get_rotation_quaternion()
	var half := Transform3D(Basis(from.slerp(to, 0.5)), t.origin)
	var wrist: Vector3 = hand._rest[HandRig.FOREARM].origin
	var arm := (half.affine_inverse() * (inv * elbow(view.transform * (half * wrist), hand == left, _short)) - wrist).normalized()
	var over := Vector3.BACK.angle_to(arm) - HandRig.WRIST
	var axis := Vector3.BACK.cross(arm)
	if over > 0.0 and axis.length_squared() > 1e-8:
		var mid := (half.basis * Basis(axis.normalized(), over)).get_rotation_quaternion()
		state[0] = Transform3D(Basis(from.slerp(mid, w * 2.0) if w < 0.5 else mid.slerp(to, w * 2.0 - 1.0)), t.origin)
	return state

## Elbow of the arm that ends in this wrist, seen from the eye. Pure (tested).
static func elbow(wrist: Vector3, is_left: bool, short: bool) -> Vector3:
	var at := SHOULDER_L if is_left else (SHOULDER_R if short else Vector2(0.15 + 0.7 * wrist.x, SHOULDER_R.y))   # beside a stock the arm needs room
	var reach: float = REACH_SHORT[int(is_left)] if short else REACH
	var side := Vector2(wrist.x, wrist.y).distance_squared_to(at)
	var shoulder := Vector3(at.x, at.y, wrist.z + sqrt(maxf(reach * reach - side, 0.03)))
	return TwoBoneIK.elbow(shoulder, wrist, UPPER, FORE, shoulder + 3.0 * Vector3(0.10 if is_left else (0.0 if short else clampf(2.6 * wrist.x, 0.0, 0.45)), -1.0, 0.0))

## Hook, lash, ledge and grenade take the left hand away from the gun.
func _free_hand(view: Node3D, state: Array, dt: float, player: Player) -> Array:
	var inv := view.transform.affine_inverse()
	var casting := false
	var attached := false
	var taut := false
	if player != null and player.lash != null:
		casting = player.lash.get_child_count() > 0 or player.grapple.phase != Grapple.Phase.IDLE
		attached = player.grapple.phase == Grapple.Phase.ATTACHED
		taut = attached and player.grapple.taut
		_mantle = move_toward(_mantle, 1.0 if player.locomotion.state == Locomotion.State.MANTLE else 0.0, dt * 9.0)
	if casting and not _was_casting:
		_throw_t = 0.0
		_lash_cast = player.lash.get_child_count() > 0   # lash = launcher shot; the grapple keeps its throw pose
	_was_casting = casting
	_throw_t += dt
	_lash = move_toward(_lash, 1.0 if casting else 0.0, dt * (14.0 if casting else 5.0))
	# wrist launcher only shows while the hook / lash is in use; otherwise the left glove stays clean
	var gadget := ViewChoreo.smooth(0.0, 0.35, _lash)
	emitter.visible = gadget > 0.01
	emitter.scale = Vector3.ONE * maxf(gadget, 0.01)
	_pull = move_toward(_pull, 1.0 if attached else 0.0, dt * 6.0)
	# hook / lash: the fist snaps the launcher up onto the aim line, fires (sharp kick back + muzzle climb), settles,
	# then holds and hauls on the rope. Shot moment = LashMotion.WIND_UP, the same instant the hook leaves the muzzle.
	var recoil := 0.0
	if _lash > 0.0:
		var cast_cam := Vector3(-0.173, -0.115, -0.555)
		if _lash_cast:
			recoil = launcher_recoil(_throw_t)
			var aim := ViewChoreo.smooth(0.0, LashMotion.WIND_UP, _throw_t)
			cast_cam += Vector3(0.025, 0.02, -0.02) * aim + Vector3(0.0, 0.03, 0.085) * recoil
		else:
			# grapple: wind back then throw past full reach
			var wind := ViewChoreo.smooth(0.0, 0.05, _throw_t) * (1.0 - ViewChoreo.smooth(0.05, 0.12, _throw_t))
			var thrust := sin(PI * clampf((_throw_t - 0.05) / 0.16, 0.0, 1.0)) * 0.6
			cast_cam += Vector3(0.05, 0.03, 0.22) * wind + Vector3(-0.02, 0.02, -0.09) * thrust
		var tremble := Vector3(sin(_throw_t * 61.0), cos(_throw_t * 53.0), 0.0) * 0.0025 if taut else Vector3.ZERO
		cast_cam = cast_cam.lerp(Vector3(-0.15, -0.16, -0.4), _pull * 0.7) + tremble
		var turn := Basis.from_euler(Vector3(0.1 + 0.3 * _pull + 0.55 * recoil, -0.34, -0.55))
		var haul := player.lash.haul if player != null and player.lash != null else Vector3.ZERO       # somebody hangs on the rope and pulls
		if haul != Vector3.ZERO:
			cast_cam += haul * Vector3(0.045, 0.035, 0.03)
			turn = Basis.from_euler(Vector3(haul.y * 0.14, -haul.x * 0.16, -haul.x * 0.10)) * turn
		state = _between(state, [Transform3D(turn, inv * cast_cam), grips[&"fist"][2]], _lash)
	emitter.position.z = LAUNCHER_Z + 0.012 * recoil   # the receiver slides back in the fist on the shot
	# mantle: the free hand lies flat on the edge itself, palm down, and stays there while the body rises over it
	var climb := _mantle * (1.0 - _lash)
	if climb > 0.0:
		var eye := (view.get_parent() as Node3D).global_transform.orthonormalized()
		var ahead := Basis(Vector3.UP, eye.basis.get_euler().y)
		var edge := clampf(player.locomotion._mantle_end.y + PALM_HEIGHT - eye.origin.y, -0.2, -0.04)   # lower it would leave the picture
		var there := Transform3D(ahead * Basis.from_euler(Vector3(0.12, -0.2, -PI * 0.5)), eye.origin + ahead * Vector3(-0.16, edge, -0.5))
		state = _between(state, [inv * (eye.affine_inverse() * there), grips[&"flat"][2]], climb)
	var phase := player.grenade.throw_phase if player != null and player.grenade != null else -1.0
	var throwing := smoothstep(0.0, 0.20, phase) * (1.0 - smoothstep(0.61, 1.0, phase))
	if throwing > 0.0:
		# Wind back, then cross the projectile sweep endpoint while the wrist is still moving.
		var windup := smoothstep(0.0, 0.20, phase)
		var sweep := smoothstep(0.20, 0.58, phase) / smoothstep(0.20, 0.58, player.grenade.RELEASE)
		var drawn := Vector3(-0.20, -0.21, -0.40).lerp(Vector3(-0.27, -0.08, -0.25), windup)
		var arc := drawn.lerp(Vector3(-0.15, -0.14, -0.58), sweep)
		arc.y += 0.042 * sin(PI * sweep)
		var follow := smoothstep(player.grenade.RELEASE, 0.72, phase)
		arc += Vector3(0.02, -0.035, 0.0) * follow
		var aim := Basis.from_euler(Vector3(0.38 * windup - sweep * 0.50, -0.40, -0.57 + sweep * 0.35 + follow * 0.20))
		var hold := _mix(grips[&"ball"][2], grips[&"open"][2], smoothstep(0.39, 0.55, phase))
		var there := Transform3D(inv.basis.orthonormalized() * aim, inv * (arc - aim * Vector3(0.035, 0.023, -0.030)))
		state = _between(state, [there, hold], throwing)
	return state
