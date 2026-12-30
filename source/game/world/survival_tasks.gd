extends Node3D
## What the round tasks look like: job board, job marks, screams and bursts. Draws state only. Rules: survival_match.gd,
## survival_jobs.gd, looks of the special zombies: survival_special.gd. The map brings finished models as Marker3D nodes under "Stations" (zmap_stations.gd); without them the
## places of layout() still work.
const Jobs := preload("res://game/modes/survival_jobs.gd")
const Rules := preload("res://game/modes/survival_rules.gd")
const ZoneEvents := preload("res://game/modes/survival_events.gd")
const Special := preload("res://game/modes/survival_special.gd")
const Chunks := preload("res://game/fx/gore/gore_chunks.gd")

var _match: Node
var _site: Node3D
var _breakers: Array[Dictionary] = []  ## {lever, lamp, shine, lit}
var _was_power: Variant = null         ## null until the first look at the match
var _power_zone := &""                 ## stays without lamps until the main switch is thrown
var _waking: Array = []                ## [time left, zone]: the lamps come back one zone after the other
var _board: Label3D
var _shown := ""
var _marks: Array[Node3D] = []         ## rings on the floor
var _tickets: Array[MeshInstance3D] = []   ## yellow tickets over whatever the job wants
var _age := 0.0
var _gas: MultiMeshInstance3D
var _gas_zone := &""
var _gas_seat: Array[Vector4] = []     ## place and size of every cloud
var _gas_edge: Node3D                  ## vapour and a pale line in every passage of the zone
var _gas_full := 0.0
var _gas_vapour: StandardMaterial3D    ## of the curtains in the passages
var _gas_tongues: StandardMaterial3D   ## of the flames in the passages, clear until the gas is lit
var _gas_fire := 0.0                   ## s the lit gas still burns
var _gas_glow: OmniLight3D
var _dark := &""
var _strips: Node3D                    ## reflecting strips at the ways out of a dark zone
var _trolleys: Array[Node3D] = []      ## null where the map brings none
var _zip_busy: Array[bool] = []        ## in use or cooling down when last looked at
var _rides: Array[AudioStreamPlayer3D] = []   ## the trolley sings while somebody hangs on it
var _cough := 0.0
var _signals: Array[Dictionary] = []   ## per line {go, wait: Array, stop}
var _howls := {}                       ## screamer -> {t, state}
var _swells := {}                      ## fallen bloater -> {t, ring, teeth}
var _rings: Array[Dictionary] = []     ## waves over the floor {node, mat, t, reach, speed}
var _bits: Array[Dictionary] = []      ## pieces of a burst belly {node, seed, t}

func setup(match_: Node, site: Node3D, _plan: Dictionary) -> void:
	_match = match_
	_site = site
	_match.special.connect(_on_special)
	for i in _match.breakers.size():
		_breaker(_match.breakers[i], i)
	var board := _node("JobText")
	if board is Label3D:
		_board = board
	for i in _match.zips.size():
		var line: Dictionary = _match.zips[i]
		var frame := _frame({"pos": line.mount, "yaw": line.mount_yaw})
		_site._station(&"zip", i, frame * Vector3(0, 1.5, 0.0), frame.basis.z, 1.2)
		_trolleys.append(_node("%s_Trolley" % line.id))
		_zip_busy.append(true)
		_signals.append(_signal(frame, POSTS.get(line.id, -0.3)))
		var voice := AudioStreamPlayer3D.new()
		add_child(voice)
		_rides.append(voice)
	for i in 3:
		_marks.append(_mark())
	for i in 4:
		var t := MeshInstance3D.new()
		t.mesh = _ticket()
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t.visible = false
		add_child(t)
		_tickets.append(t)

func _node(path: String) -> Node3D:
	var root: Node = _match.map.find_child("Stations", true, false)
	if root == null:
		return null
	return (root.get_node_or_null(path) if path.contains("/") else root.find_child(path, true, false)) as Node3D

func _frame(entry: Dictionary) -> Transform3D:
	return _match.map.global_transform * Transform3D(Basis(Vector3.UP, entry.yaw), entry.pos)

func _breaker(b: Dictionary, index: int) -> void:
	var frame := _frame(b)
	var lever := _node("%s/Lever" % b.id)
	var lamp := _node("%s/Lamp" % b.id) as MeshInstance3D
	if lever == null:
		var root := Node3D.new()
		add_child(root)
		root.global_transform = frame
		_site._box(root, Vector3(0, 0.1, 0.1), Vector3(0.9, 1.7, 0.3), &"paint_green")
		lever = Node3D.new()
		lever.position = Vector3(0.2, 1.0, 0.28)
		root.add_child(lever)
		_site._box(lever, Vector3.ZERO, Vector3(0.08, 0.4, 0.08), &"steel_light")
		lamp = _site._box(root, Vector3(-0.2, 1.4, 0.27), Vector3(0.2, 0.14, 0.05), &"lamp_red", false)
	var shine: OmniLight3D = _site._lamp(self, to_local(frame * Vector3(0.3, 1.7, 0.5)), Color("ff5a3c"), 3.2, 0.7)
	_breakers.append({"lever": lever, "lamp": lamp, "shine": shine, "lit": null})
	_site._station(&"breaker", index, frame * Vector3(0.1, 1.3, 0.3), frame.basis.z, 1.0)

## Power is back: the depot goes dark for a blink and lights up again zone by zone, starting at the switch, over two seconds.
func _wake() -> void:
	if not _match.map.has_method(&"set_zone_dark"):
		return
	var from: Vector3 = _match.map.to_local(_match.power_at())
	var ids: Array = _match.zones.keys()
	var far := func(id: StringName) -> float: return (_match.zones[id].boxes[0] as AABB).get_center().distance_squared_to(from)
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return far.call(a) < far.call(b))
	for i in ids.size():
		if not _is_dark(ids[i]):
			_match.map.set_zone_dark(ids[i], true)
			_waking.append([0.35 + 1.8 * i / ids.size(), ids[i]])

func _is_dark(id: StringName) -> bool:
	return _match.events.dark(id) or (id == _power_zone and not _match.power)

func _mark() -> Node3D:
	var root := Node3D.new()
	root.visible = false
	add_child(root)
	var ring := TorusMesh.new()
	ring.outer_radius = 0.95
	ring.inner_radius = 0.82
	ring.rings = 28
	ring.ring_segments = 4
	ring.material = _site._glow(UiStyle.ACCENT, 1.4)
	var mi := MeshInstance3D.new()
	mi.mesh = ring
	mi.scale.y = 0.35
	mi.position.y = 0.03
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return root

## A folded metal ticket, 0.42 m, dark back plate: the sign of the running job in the world and on the minimap.
static func _ticket() -> ArrayMesh:
	var st := SurfaceTool.new()
	var out := ArrayMesh.new()
	for layer: Array in [[Color("202131"), 0.0, 1.16, 0.0], [Color("e8b13f"), 0.03, 1.0, 0.7]]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side: float in [-1.0, 1.0]:
			var box := BoxMesh.new()
			box.size = Vector3(0.21, 0.3, 0.02) * layer[2]
			st.append_from(box, 0, Transform3D(Basis(Vector3.UP, side * -0.42), Vector3(side * 0.098 * layer[2], 0, layer[1])))
		st.generate_normals()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = layer[0]
		mat.roughness = 0.7
		if layer[3] > 0.0:
			mat.emission_enabled = true
			mat.emission = layer[0]
			mat.emission_energy_multiplier = layer[3]
		st.set_material(mat)
		st.commit(out)
	return out

# ---- state to picture -----------------------------------------------------------------------------------------------
func animate(dt: float) -> void:
	_age += dt
	_since += dt
	# While nothing here moves, every fourth tick is enough to notice that something begins.
	if Engine.get_physics_frames() % 4 != 0 and not _moves():
		_mark_lively()
		return
	dt = _since
	_since = 0.0
	_levers = false
	for i in _breakers.size():
		var on: bool = _match.breakers[i].on
		var b := _breakers[i]
		_levers = _site.turn(b.lever, 1.9 if on else 0.0, dt * 8.6) or _levers
		if b.lit != on:
			b.lit = on
			b.shine.light_color = Color("5cf0a0") if on else Color("ff5a3c")
			if b.lamp != null:
				b.lamp.material_override = ChunkMats.get_mat(&"lamp_green" if on else &"lamp_red")
	if _match.power != _was_power:
		_was_power = _match.power
		if _was_power:
			_wake()
		elif _match.map.has_method(&"set_zone_dark"):
			_power_zone = _match.zone_at(_match.power_at())
			if _power_zone != &"":
				_match.map.set_zone_dark(_power_zone, true)
	for i in range(_waking.size() - 1, -1, -1):
		_waking[i][0] -= dt
		if _waking[i][0] <= 0.0:
			if not _is_dark(_waking[i][1]):
				_match.map.set_zone_dark(_waking[i][1], false)
			_waking.remove_at(i)
	var jobs: Jobs = _match.jobs
	if _board != null and (_shown == "" or Engine.get_physics_frames() % 4 == 0):
		var text := "NO JOB\nTHIS ROUND" if jobs.state == Jobs.State.NONE else "%s\n%s\n+%d" % [jobs.title(), jobs.progress(), jobs.pay]
		if text != _shown:
			_shown = text
			_board.text = text
	for i in _marks.size():
		var on := jobs.open() and jobs.kind == Jobs.Kind.MARKS and jobs.reached & (1 << i) == 0
		_marks[i].visible = on
		if on:
			_marks[i].global_position = _match.windows[jobs.spots[i]].inside
	_show_tickets(jobs)
	_show_specials(dt)
	_show_zips()
	_show_gas(dt)
	_show_dark()

var _since := 0.0                      ## s since the last full look
var _levers := false                   ## a breaker is on its way

func _moves() -> bool:
	return _levers or _gas != null or _tickets[0].visible or _zip_busy.has(true) or not (_howls.is_empty() and _swells.is_empty()
			and _rings.is_empty() and _bits.is_empty() and _waking.is_empty())

func _show_tickets(jobs: Jobs) -> void:
	var at := jobs.places()
	var cam := get_viewport().get_camera_3d()
	if cam != null and at.size() > _tickets.size():
		var me := cam.global_position
		at.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(me) < b.distance_squared_to(me))
	for i in _tickets.size():
		var t := _tickets[i]
		t.visible = i < at.size()
		if not t.visible:
			continue
		var p := at[i] + Vector3.UP * (2.15 + 0.06 * sin(_age * TAU / 1.4 + i))
		var yaw := atan2(cam.global_position.x - p.x, cam.global_position.z - p.z) if cam != null else 0.0
		t.global_transform = Transform3D(Basis(Vector3.UP, yaw), p)

# ---- special zombies ------------------------------------------------------------------------------------------------
func _on_special(what: StringName, unit: Node3D, at: Vector3) -> void:
	var body := unit as Rifleman if is_instance_valid(unit) else null
	match what:
		&"howl":
			if body != null:
				_howls[body] = {"t": 0.0, "state": what}
				if body.anim is InfectedAnim:
					body.anim.act(&"boss_roar", false, body.anim.length_of(&"boss_roar") / (Rules.TUNE.scream_windup + 0.9))
		&"choke", &"scream":
			if body != null and _howls.has(body):
				_howls[body] = {"t": 0.0, "state": what}
			if what == &"scream":
				_wave(at, Rules.TUNE.scream_reach, Special.CHALK, 0.3)
		&"swell":
			if body != null:
				var ring := _burst_ring()
				ring.global_position = at + Vector3.UP * 0.05
				_swells[body] = {"t": 0.0, "ring": ring}
		&"ignite":
			_burn(at)
		&"burst":
			if body != null:
				Special.swell(body, 0.0)
				if _swells.has(body):
					_swells[body].ring.queue_free()
					_swells.erase(body)
				for zone: StringName in [&"arm_l", &"arm_r"]:
					body.trauma.sever(body, zone, &"blast", Vector3(randf_range(-1, 1), 0.7, randf_range(-1, 1)).normalized(), 1.4)
				Chunks.scatter(body, at + Vector3.UP * 0.4, Vector3.UP, 1.5, [Chunks.GUT, Chunks.GUT, Chunks.FLESH, Chunks.FLESH, Chunks.FLESH, Chunks.FLESH, Chunks.RIB, Chunks.RIB])
			_wave(at, Rules.TUNE.burst_radius, Special.EYES, 0.25)
			_pop(at)
	_match.play_cue(what, at)

func _show_specials(dt: float) -> void:
	for unit: Variant in _howls.keys():
		if not is_instance_valid(unit) or unit.is_dead():
			if is_instance_valid(unit):
				Special.collar(unit, 0.0)
			_howls.erase(unit)
			continue
		var h: Dictionary = _howls[unit]
		h.t += dt
		match h.state:
			&"howl": Special.collar(unit, smoothstep(0.0, 1.0, h.t / Rules.TUNE.scream_windup))
			&"scream": Special.collar(unit, (1.0 + 0.06 * sin(h.t * 60.0)) * (1.0 - smoothstep(0.8, 1.2, h.t)))
			&"choke": Special.collar(unit, maxf(0.0, 1.0 - h.t / 0.08))
		if h.t > 1.6:
			_howls.erase(unit)
	for unit: Variant in _swells.keys():
		var w: Dictionary = _swells[unit]
		w.t += dt
		if not is_instance_valid(unit) or w.t > 1.5:
			w.ring.queue_free()
			_swells.erase(unit)
			continue
		var share: float = clampf(w.t / (Rules.TUNE.burst_delay - 0.1), 0.0, 1.0)
		Special.swell(unit, 1.0 + 0.45 * share * share + 0.03 * sin(w.t * 70.0) * share)
		var at: Vector3 = _match.crew.corpse_at(unit)
		w.ring.global_position = _floor_under(at) + Vector3.UP * 0.05
		for tooth: Node3D in w.ring.get_child(1).get_children():
			tooth.position = tooth.position.normalized() * lerpf(2.7, 1.1, share)
	# Eyes and bellies: every fourth tick a look at everybody, in between only at those whose sign changes from tick to tick.
	if Engine.get_physics_frames() % 4 == 0:
		_marked = _match.crew.units().filter(_mark_special)
	else:
		_mark_lively()
	for i in range(_rings.size() - 1, -1, -1):
		_grow(_rings[i], dt)
		if _rings[i].t >= 1.0:
			_rings[i].node.queue_free()
			_rings.remove_at(i)
	for i in range(_bits.size() - 1, -1, -1):
		_fly(_bits[i], dt)
		if _bits[i].t >= 1.0:
			_bits[i].node.queue_free()
			_bits.remove_at(i)

var _marked: Array = []                ## driven zombies and bloaters

func _mark_lively() -> void:
	for unit: Variant in _marked:
		if is_instance_valid(unit) and not unit.is_dead():
			_mark_special(unit)

## Eyes and belly of one zombie. True while they change from tick to tick.
func _mark_special(unit: Node3D) -> bool:
	if not unit is Rifleman:
		return false
	var left: float = float(unit.get_meta(_match.URGED, -1.0)) - _match.clock
	if left > 0.0:
		Special.eyes(unit, Color(Special.EYES, clampf(left / 0.5, 0.0, 1.0)))
	elif _dark != &"" and _match.zone_at(unit.global_position) == _dark:
		Special.eyes(unit, Special.PALE)
	elif unit.has_meta(&"net_eyes"):
		Special.eyes(unit, Color(0, 0, 0, 0))
	if _match.crew.kind_of(unit) != Rules.Kind.BLOATER:
		return left > 0.0
	Special.swell(unit, 1.0 + 0.035 * sin(_age * TAU / 1.6 + unit.get_instance_id() % 7))
	return true

func _floor_under(at: Vector3) -> Vector3:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, at + Vector3.DOWN * 3.0, 1))
	return hit.position if not hit.is_empty() else at

static func _flat_paint(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.disable_receive_shadows = true
	return mat

static func _hoop(inner: float, outer: float, sides: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in sides:
		var a := Vector3(sin(TAU * i / sides), 0, cos(TAU * i / sides))
		var b := Vector3(sin(TAU * (i + 1) / sides), 0, cos(TAU * (i + 1) / sides))
		for p: Vector3 in [a * inner, b * inner, a * outer, b * inner, b * outer, a * outer]:
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
	return st.commit()

static var _ring_mesh: ArrayMesh
static var _tooth_mesh: ArrayMesh
## The exact reach of a burst, drawn on the floor from the moment the bloater falls. The teeth run inwards as a clock.
func _burst_ring() -> Node3D:
	if _ring_mesh == null:
		_ring_mesh = _hoop(Rules.TUNE.burst_radius - 0.09, Rules.TUNE.burst_radius, 40)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for p: Vector3 in [Vector3(-0.17, 0, 0.16), Vector3(0, 0, -0.26), Vector3(0.17, 0, 0.16)]:
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
		_tooth_mesh = st.commit()
	var root := Node3D.new()
	add_child(root)
	var mat := _flat_paint(Color(Special.EYES, 0.95))
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var hoop := MeshInstance3D.new()
	hoop.mesh = _ring_mesh
	hoop.material_override = mat
	hoop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(hoop)
	var teeth := Node3D.new()
	root.add_child(teeth)
	for i in 8:
		var tooth := MeshInstance3D.new()
		tooth.mesh = _tooth_mesh
		tooth.material_override = mat
		tooth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tooth.rotation.y = TAU * i / 8.0
		tooth.position = Vector3(sin(TAU * i / 8.0), 0, cos(TAU * i / 8.0)) * 2.7
		teeth.add_child(tooth)
	return root

## Twelve angular pieces of the belly fly out in a flat fan and shrink away.
func _pop(at: Vector3) -> void:
	for i in 12:
		var mi := MeshInstance3D.new()
		mi.mesh = Special._mesh("eye")
		mi.material_override = _site._glow([Special.SKIN, Special.PLUM, Special.CORAL][i % 3], 0.25)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_position = at + Vector3.UP * 0.5
		var turn := TAU * (i + randf() * 0.6) / 12.0
		_bits.append({"node": mi, "from": at + Vector3.UP * 0.5, "way": Vector3(sin(turn), randf_range(0.15, 0.7), cos(turn)) * randf_range(1.8, 3.0), "t": 0.0, "size": randf_range(7.0, 13.0)})

func _fly(b: Dictionary, dt: float) -> void:
	b.t = minf(1.0, b.t + dt / 0.35)
	var out: float = 1.0 - pow(1.0 - b.t, 2.2)
	b.node.global_position = b.from + b.way * out + Vector3.DOWN * b.t * b.t * 0.9
	b.node.rotation = Vector3(b.t * 9.0, b.size + b.t * 5.0, 0.0)
	b.node.scale = Vector3.ONE * b.size * (1.0 - b.t * b.t * 0.8)

func _wave(at: Vector3, reach: float, color: Color, seconds: float) -> void:
	var node := MeshInstance3D.new()
	node.mesh = _hoop(0.95, 1.0, 40)
	var mat := _flat_paint(color)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.global_position = _floor_under(at) + Vector3.UP * 0.1
	_rings.append({"node": node, "mat": mat, "t": 0.0, "reach": reach, "speed": 1.0 / seconds})
	_grow(_rings[-1], 0.0)

func _grow(w: Dictionary, dt: float) -> void:
	w.t = minf(1.0, w.t + dt * w.speed)
	var size: float = maxf(0.05, w.reach * w.t)
	w.node.scale = Vector3(size, 1.0, size)
	w.mat.albedo_color.a = 0.85 * (1.0 - w.t * w.t)

# ---- gas ------------------------------------------------------------------------------------------------------------
## Low faceted clouds crawl over the floor of the zone. Every passage gets a pale line and a curtain of vapour, so that the
## border is plain to see from both sides. Thin while it still warns, gone within a second at the end.
func _show_gas(dt: float) -> void:
	var ev: ZoneEvents = _match.events
	var zone := ev.zone if ev.kind == ZoneEvents.Kind.GAS else &""
	if zone != &"" and zone != _gas_zone:
		_drop_gas()
		_gas_zone = zone
		_build_gas(zone)
	if _gas == null:
		return
	_cough -= dt
	if ev.running() and zone != &"" and _cough <= 0.0 and ev.inside(NetShare.seat()) and not _match.down[NetShare.seat()]:
		_cough = randf_range(2.4, 4.2)
		Sfx.play(&"zom_gas_cough", 0.04)
	if _gas_fire > 0.0:
		_show_fire(dt)
		return
	var want := 0.0
	if zone != &"":
		want = 1.0 if ev.warn <= 0.0 else 0.3 * (1.0 - ev.warn / Rules.TUNE.event_warning)
	_gas_full = move_toward(_gas_full, want, dt)
	if _gas_full <= 0.0 and zone == &"":
		_drop_gas()
		return
	for i in _gas_seat.size():
		var s := _gas_seat[i]
		var drift := Vector3(sin(_age * 0.23 + i * 1.7) * 1.5, sin(_age * 0.6 + i) * 0.12, cos(_age * 0.19 + i * 2.3) * 1.5)
		var form := Basis(Vector3.UP, _age * 0.1 + i).scaled(Vector3(s.w, s.w * 0.36, s.w) * maxf(0.02, _gas_full))
		_gas.multimesh.set_instance_transform(i, Transform3D(form, Vector3(s.x, s.y, s.z) + drift))
	if _gas_edge != null:
		for n in _gas_edge.get_child_count():
			var sheet := _gas_edge.get_child(n) as Node3D
			if sheet.has_meta(&"tall"):
				sheet.scale.y = maxf(0.02, _gas_full * (0.85 + 0.15 * sin(_age * 2.3 + n * 1.9)))

func _drop_gas() -> void:
	for n: Node in [_gas, _gas_edge]:
		if n != null:
			n.queue_free()
	_gas = null
	_gas_edge = null
	_gas_zone = &""
	_gas_full = 0.0
	_gas_fire = 0.0
	if _gas_glow != null:
		_gas_glow.queue_free()
		_gas_glow = null

const FIRE_SECONDS := 1.1
## The lit gas: every cloud flares up, from the middle to the walls, towers for a moment and sinks into dark smoke.
func _show_fire(dt: float) -> void:
	_gas_fire -= dt
	if _gas_fire <= 0.0:
		_drop_gas()
		return
	var age := FIRE_SECONDS - _gas_fire
	var calm := bool(FxQuality.read_setting(&"flash_reduction"))
	var middle: Vector3 = (_match.zones[_gas_zone].boxes[0] as AABB).get_center()
	for i in _gas_seat.size():
		var s := _gas_seat[i]
		var t := clampf((age - Vector2(s.x - middle.x, s.z - middle.z).length() * 0.014) / 0.75, 0.0, 1.0)
		var rise := sin(minf(1.0, t * 1.25) * PI)
		var wide := s.w * (1.0 + 0.25 * rise) * (1.0 - smoothstep(0.7, 1.0, t))
		_gas.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _age * 0.6 + i).scaled(Vector3(wide, s.w * (0.36 + 0.95 * rise) * (1.0 - smoothstep(0.75, 1.0, t)), wide) + Vector3.ONE * 0.01),
				Vector3(s.x, s.y + rise * 0.9, s.z)))
		_gas.multimesh.set_instance_color(i, _heat(t, calm))
	_gas_vapour.albedo_color.a = 0.3 * maxf(0.0, 1.0 - age * 6.0)
	var share := age / FIRE_SECONDS
	var glow := Color(1.7, 1.7, 1.7) if not calm else Color(1, 1, 1)
	_gas_tongues.albedo_color = Color(glow.lerp(Color(0.6, 0.22, 0.2), smoothstep(0.5, 0.9, share)), 1.0 - smoothstep(0.65, 0.95, share))
	for sheet: Node3D in _gas_edge.get_children():
		if sheet.has_meta(&"tongue"):
			var i: int = sheet.get_meta(&"tongue")
			sheet.scale.y = 0.02 + sin(minf(1.0, share * 1.15) * PI) * (1.0 + 0.16 * sin(age * (17.0 + i * 5.0) + i * 2.0))
	_gas_glow.light_energy = (3.0 if calm else 7.0) * sin(clampf(age / FIRE_SECONDS, 0.0, 1.0) * PI)

static var _flames: StandardMaterial3D
static func _fire_paint() -> StandardMaterial3D:
	if _flames == null:
		_flames = StandardMaterial3D.new()
		_flames.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flames.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flames.vertex_color_use_as_albedo = true
		_flames.render_priority = 1               # over the lettering on the walls behind it
	return _flames

## One cloud of nothing in the fire paint: the driver meets it during the warning and not in the moment of the bang.
func _prepare_fire() -> void:
	var spare := MultiMeshInstance3D.new()
	spare.multimesh = MultiMesh.new()
	spare.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	spare.multimesh.use_colors = true
	spare.multimesh.mesh = _cloud_mesh()
	spare.multimesh.instance_count = 1
	spare.multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.01), Vector3.ZERO))
	spare.multimesh.set_instance_color(0, Color(0, 0, 0, 0))
	spare.material_override = _fire_paint()
	spare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spare.custom_aabb = AABB(Vector3.ONE * -500.0, Vector3.ONE * 1000.0)      # never left out of view
	_gas.add_child(spare)

static func _heat(t: float, calm: bool) -> Color:
	var top := Color(1.7, 0.86, 0.16, 0.95) if not calm else Color(0.95, 0.56, 0.2, 0.9)
	var mid := Color(1.4, 0.4, 0.08, 0.9) if not calm else Color(0.85, 0.34, 0.12, 0.8)
	return top.lerp(mid, minf(1.0, t / 0.45)) if t < 0.45 else mid.lerp(Color(0.13, 0.11, 0.14, 0.0), smoothstep(0.45, 1.0, t))

static var _cloud: ArrayMesh
static var _cloud_paint: StandardMaterial3D
static func _cloud_mesh() -> ArrayMesh:
	if _cloud == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var at := func(i: int, j: int) -> Vector3:
			var v := PI * j / 4.0
			var u := TAU * (i + 0.5 * (j % 2)) / 7.0
			return Vector3(sin(u) * sin(v), cos(v), cos(u) * sin(v)) * (1.0 + 0.14 * sin(i * 2.1 + j * 1.3))
		for j in 4:
			for i in 7:
				var tone := 0.88 + 0.12 * sin(i * 2.7 + j * 4.1)      # read by the fire only: every facet its own tone, hot below and red above
				for p: Vector3 in [at.call(i, j), at.call(i, j + 1), at.call(i + 1, j), at.call(i + 1, j), at.call(i, j + 1), at.call(i + 1, j + 1)]:
					st.set_color(Color(1.0, 0.9, 0.7).lerp(Color(0.72, 0.36, 0.3), clampf(0.35 + 0.65 * p.y, 0.0, 1.0)) * Color(tone, tone, tone))
					st.set_smooth_group(-1)
					st.add_vertex(p)
		st.generate_normals()
		_cloud_paint = StandardMaterial3D.new()
		_cloud_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_cloud_paint.albedo_color = Color("9da66b", 0.34)
		_cloud_paint.roughness = 1.0
		_cloud_paint.proximity_fade_enabled = true
		_cloud_paint.proximity_fade_distance = 0.6
		_cloud_paint.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA   # never a green wall right before the eye
		_cloud_paint.distance_fade_min_distance = 0.6
		_cloud_paint.distance_fade_max_distance = 3.5
		st.set_material(_cloud_paint)
		_cloud = st.commit()
	return _cloud

func _build_gas(zone: StringName) -> void:
	_gas_seat.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(zone)
	for box: AABB in _match.zones[zone].boxes:
		for i in clampi(roundi(box.size.x * box.size.z / 24.0), 8, 48):
			var at := box.position + Vector3(rng.randf_range(0.1, 0.9) * box.size.x, 0.0, rng.randf_range(0.1, 0.9) * box.size.z)
			_gas_seat.append(Vector4(at.x, maxf(0.0, box.position.y + 1.0) + 0.42, at.z, rng.randf_range(1.6, 3.4)))
	_gas = MultiMeshInstance3D.new()
	_gas.multimesh = MultiMesh.new()
	_gas.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_gas.multimesh.use_colors = true          # only the fire reads them
	_gas.multimesh.mesh = _cloud_mesh()
	_gas.multimesh.instance_count = _gas_seat.size()
	_gas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gas.custom_aabb = AABB(Vector3(-70, -5, -70), Vector3(140, 20, 140))
	add_child(_gas)
	_gas.global_transform = _match.map.global_transform
	_prepare_fire()
	_gas_edge = Node3D.new()
	add_child(_gas_edge)
	var line := _flat_paint(Color("d3cf91", 0.9))
	var vapour := _flat_paint(Color("b9be84", 0.3))
	vapour.cull_mode = BaseMaterial3D.CULL_DISABLED
	_gas_vapour = vapour
	_gas_tongues = _flat_paint(Color(1, 1, 1, 0))
	_gas_tongues.vertex_color_use_as_albedo = true
	_gas_tongues.cull_mode = BaseMaterial3D.CULL_DISABLED
	_gas_tongues.render_priority = 2
	for d: Dictionary in _match.doors:
		if not zone in d.zones:
			continue
		var wide: float = d.size.x
		var at := _border(d, zone)
		_strip(_gas_edge, at, Vector3(wide, 0.02, 0.12), Vector3(0, 0.03, 0), line)
		for i in 3:
			var sheet := MeshInstance3D.new()
			sheet.mesh = _curtain(wide, i)
			sheet.material_override = vapour
			sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sheet.set_meta(&"tall", true)
			_gas_edge.add_child(sheet)
			sheet.global_transform = at * Transform3D(Basis.IDENTITY, Vector3(0, 0, (i - 1) * 0.14))
			var fire := MeshInstance3D.new()
			fire.mesh = _tongues(wide, i)
			fire.material_override = _gas_tongues
			fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fire.set_meta(&"tongue", i)
			_gas_edge.add_child(fire)
			fire.global_transform = at * Transform3D(Basis.IDENTITY.scaled(Vector3(1, 0.02, 1)), Vector3(0, 0, (i - 1) * 0.3))

## Place of a passage on the side of the zone, x across the opening.
func _border(d: Dictionary, zone: StringName) -> Transform3D:
	var frame := Transform3D(Basis(Vector3.UP, d.yaw), d.pos)
	var to: Vector3 = (_match.zones[zone].boxes[0] as AABB).get_center() - d.pos
	frame.origin += frame.basis.z * (signf(to.dot(frame.basis.z)) * 0.3)
	return _match.map.global_transform * frame

func _strip(parent: Node3D, at: Transform3D, size: Vector3, offset: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_transform = at * Transform3D(Basis.IDENTITY, offset)

## Row of flames in a passage: slim leaves that lean, highest in the middle, yellow at the foot and red at the tip. Up to 2.3 m.
static func _tongues(wide: float, pick: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	var hot := [Color(1.0, 0.68, 0.18), Color(0.94, 0.36, 0.06), Color(0.68, 0.12, 0.035)]      # the paint makes it 1.7 times as bright
	var count := maxi(4, ceili(wide / 0.42))
	for i in count:
		var x := wide * 0.8 * ((i + 0.5 + 0.22 * sin(i * 2.3 + pick)) / count - 0.5)
		var tall := (0.85 + 0.75 * absf(sin(i * 1.7 + pick * 2.4))) * (1.42 - 1.7 * absf(x) / wide)
		var half := 0.2 + 0.12 * absf(sin(i * 3.1 + pick))
		var lean := 0.16 * sin(i * 2.9 + pick * 1.3)
		# foot, belly, neck, tip
		var ring := [[x - half * 0.75, x + half * 0.75, 0.0, hot[0]], [x - half + lean * 0.2, x + half + lean * 0.2, tall * 0.28, hot[0]],
				[x - half * 0.5 + lean, x + half * 0.42 + lean, tall * 0.64, hot[1]], [x + lean * 1.9, x + lean * 1.9, tall, hot[2]]]
		for k in 3:
			var a: Array = ring[k]
			var b: Array = ring[k + 1]
			for v: Array in [[a[0], a[2], a[3]], [b[0], b[2], b[3]], [a[1], a[2], a[3]], [a[1], a[2], a[3]], [b[0], b[2], b[3]], [b[1], b[2], b[3]]]:
				st.set_color(v[2])
				st.add_vertex(Vector3(v[0], v[1], 0))
	return st.commit()

## Jagged sheet, 1.2 m high at its tips.
static func _curtain(wide: float, pick: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := maxi(4, ceili(wide / 0.45))
	var high := func(i: int) -> float: return 0.55 + 0.65 * absf(sin(i * 1.9 + pick * 2.1))
	for i in steps:
		var a := wide * (float(i) / steps - 0.5)
		var b := wide * (float(i + 1) / steps - 0.5)
		for p: Vector3 in [Vector3(a, 0, 0), Vector3(a, high.call(i), 0), Vector3(b, 0, 0), Vector3(b, 0, 0), Vector3(a, high.call(i), 0), Vector3(b, high.call(i + 1), 0)]:
			st.set_normal(Vector3.BACK)
			st.add_vertex(p)
	return st.commit()

# ---- blackout -------------------------------------------------------------------------------------------------------
func _show_dark() -> void:
	var ev: ZoneEvents = _match.events
	var zone := ev.zone if ev.dark(ev.zone) else &""
	# The lamps dip twice before they go out.
	var dip := ev.kind == ZoneEvents.Kind.BLACKOUT and ((ev.warn > 4.85 and ev.warn < 5.0) or (ev.warn > 1.85 and ev.warn < 2.0)) and not bool(FxQuality.read_setting(&"flash_reduction"))
	var want := ev.zone if zone != &"" or dip else &""
	if want == _dark:
		return
	if _match.map.has_method(&"set_zone_dark"):      # the map owns its lamps, it also hides them out of view
		for id: StringName in [_dark, want]:
			if id != &"":
				_match.map.set_zone_dark(id, id == want or _is_dark(id))
	_dark = want
	_site.refresh()
	for p: Dictionary in _site._perks:
		if _dark != &"" and _match.zone_at(p.lamp.global_position) == _dark:
			p.glow.emission_energy_multiplier = 0.0
			p.lamp.light_energy = 0.0
	for b: Dictionary in _site._boards:              # its stations are shut
		var off: bool = _dark != &"" and _match.zone_at(b.lamp.global_position) == _dark
		b.lamp.visible = not off
		b.glass.material_override = ChunkMats.get_mat(&"trim_light") if off else null
	if _strips != null:
		_strips.queue_free()
		_strips = null
	if zone != &"":
		_strips = Node3D.new()
		add_child(_strips)
		var pale := _site._glow(Color("b6bdd0"), 0.55) as StandardMaterial3D
		for d: Dictionary in _match.doors:
			if zone in d.zones and d.open:
				for side: float in [-1.0, 1.0]:
					_strip(_strips, _border(d, zone), Vector3(0.15, 2.4, 0.04), Vector3(side * (d.size.x * 0.5 - 0.1), 1.2, 0), pale)

## The gas burns: a dozen fire bursts run over the floor from the middle to the walls.
func _burn(at: Vector3) -> void:
	var fx := get_node_or_null(^"/root/FxDirector")
	var zone: StringName = _match.zone_at(at)
	if zone == &"" or fx == null:
		return
	var box: AABB = _match.zones[zone].boxes[0]
	if _gas != null and _gas_zone == zone:
		_gas_fire = FIRE_SECONDS
		_gas.material_override = _fire_paint()
		_gas_glow = OmniLight3D.new()
		_gas_glow.light_color = Color("ff8a3c")
		_gas_glow.omni_range = maxf(box.size.x, box.size.z) * 0.75
		_gas_glow.light_energy = 0.0
		add_child(_gas_glow)
		_gas_glow.global_position = _match.map.to_global(box.get_center() * Vector3(1, 0, 1) + Vector3.UP * 3.0)
	for i in 9:
		var turn := i * 2.4
		var far := sqrt(i / 9.0) * 0.42
		var p: Vector3 = _match.map.to_global(box.get_center() * Vector3(1, 0, 1) + Vector3(sin(turn) * far * box.size.x, maxf(0.0, box.position.y + 1.0) + 0.5, cos(turn) * far * box.size.z))
		get_tree().create_timer(i * 0.05, false).timeout.connect(func() -> void:
			if is_inside_tree():
				fx.blast(p))

# ---- zip lines ------------------------------------------------------------------------------------------------------
const POSTS := {&"Zip_HallRail": -0.25, &"Zip_PowerDock": -0.85}      ## depth of the right post behind the mount

## Signal on the post: green disc = go, ochre clock = rolls back, red cross = the way is still shut.
func _signal(frame: Transform3D, depth: float) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	root.global_transform = frame * Transform3D(Basis.IDENTITY, Vector3(0.98, 1.86, depth + 0.16))
	_site._box(root, Vector3(0, -0.29, -0.05), Vector3(0.58, 0.58, 0.16), &"trim", false)
	_site._box(root, Vector3(0, 0.29, 0.04), Vector3(0.64, 0.05, 0.34), &"trim", false)         # hood
	_site._box(root, Vector3(0, -0.36, -0.08), Vector3(0.3, 0.09, 0.2), &"steel_light", false)   # clamp
	var out := {"wait": []}
	out.go = _plate(root, _hoop(0.0, 0.2, 20), Color("5cf0a0"), 1.9)
	for i in 8:
		var part := _plate(root, _wedge(0.09, 0.21, TAU * i / 8.0 + 0.06, TAU * (i + 1) / 8.0 - 0.06), Color("e0a13a"), 1.5)
		out.wait.append(part)
	var cross := Node3D.new()
	root.add_child(cross)
	for side: float in [-1.0, 1.0]:
		var bar: MeshInstance3D = _site._box(cross, Vector3.ZERO, Vector3(0.44, 0.09, 0.02), _site._glow(Color("ff5a3c"), 1.8), false)
		bar.position = Vector3(0, 0, 0.055)
		bar.rotation.z = side * PI * 0.25
	out.stop = cross
	return out

func _plate(parent: Node3D, mesh: ArrayMesh, color: Color, energy: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat: StandardMaterial3D = _site._glow(color, energy)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.z = 0.055
	mi.rotation.x = PI * 0.5            # the hoop lies flat, the plate faces the player
	parent.add_child(mi)
	return mi

static func _wedge(inner: float, outer: float, from: float, to: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var a := lerpf(from, to, i / 3.0)
		var b := lerpf(from, to, (i + 1) / 3.0)
		var u := Vector3(sin(a), 0, -cos(a))
		var v := Vector3(sin(b), 0, -cos(b))
		for p: Vector3 in [u * inner, v * inner, u * outer, v * inner, v * outer, u * outer]:
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
	return st.commit()

func _show_zips() -> void:
	var tick := Engine.get_physics_frames()
	for i in _trolleys.size():
		var line: Dictionary = _match.zips[i]
		# A line at rest only waits for a door or the power, every other look is enough.
		if line.left <= 0.0 and line.cool <= 0.0 and not _zip_busy[i] and (tick / 4 + i) % 2 != 0:
			continue
		_zip_busy[i] = line.left > 0.0 or line.cool > 0.0
		var open: bool = _match.awake(line.id) and line.zones.all(func(id: StringName) -> bool: return _match.zone_open(id))
		var free: bool = open and line.left <= 0.0 and line.cool <= 0.0
		var s := _signals[i]
		s.go.visible = free
		s.stop.visible = not open
		var share: float = 1.0 - line.cool / Rules.TUNE.zip_pause if line.left <= 0.0 else 0.0
		for n in s.wait.size():
			s.wait[n].visible = open and not free and share * 8.0 >= n
		if _trolleys[i] == null:
			continue
		# Rides with the player, waits below, then rolls back up in the second half of the pause.
		var way := 0.0
		if line.left > 0.0:
			way = _match.zip_way(line)
		elif line.cool > 0.0:
			way = line.length * clampf(line.cool / (Rules.TUNE.zip_pause * 0.5), 0.0, 1.0)
		_trolleys[i].global_position = _match.zip_point(line, way)[0]
		_rides[i].global_position = _trolleys[i].global_position
		if line.left > 0.0 and not _rides[i].playing:
			Sfx.play_at(self, _rides[i].global_position, &"zom_zip_ride", &"", 0.0, 0.0, 1.0, _rides[i])
		elif line.left <= 0.0 and _rides[i].playing:
			_rides[i].stop()
