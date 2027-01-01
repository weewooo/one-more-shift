extends Node3D
## The way on is green in every room, in a form that belongs there: lamps in the door frame, signal posts beside a street or track,
## lanterns on posts in the desert and in the wood, parapet lamps under a light beam on a roof. Design: Astra, 2026-12-29.
## The gate that closes behind the player is red (route_seal.gd). A gate in the same opening puts this light out.
## One node per exit, made with the moving parts of the room. The meshes are shared by all rooms.
const GREEN := Color("8adbac")
## Per form: parts [material, size, middle] for the right side, mirrored to the left. x across, y up, z into the room, from the threshold.
## "wide" are parts over the whole opening. lamp = [position, range, energy].
const FORMS := {
	&"door": {"parts": [[&"trim", Vector3(0.34, 2.25, 0.16), Vector3(1.68, 2.38, 0.58)], [&"lamp_green", Vector3(0.19, 1.8, 0.05), Vector3(1.68, 2.4, 0.685)],
		[&"steel", Vector3(0.38, 0.14, 0.28), Vector3(1.69, 3.424, 0.64)], [&"steel", Vector3(0.36, 0.22, 0.22), Vector3(1.68, 1.37, 0.61)]],
		"wide": [[&"trim", Vector3(3.4, 0.28, 0.14), Vector3(0, 3.65, 0.57)], [&"lamp_green", Vector3(2.76, 0.12, 0.05), Vector3(0, 3.66, 0.67)]], "lamp": [Vector3(0, 3.15, 1.2), 4.5, 0.65]},
	# On the front of HallKit.mine_gate: posts 0.81, lintel 0.87, braces 0.94 deep, the open leaves begin at 1.93 beside the posts.
	&"timber": {"parts": [[&"trim", Vector3(0.34, 2.25, 0.3), Vector3(1.66, 2.0, 0.93)], [&"lamp_green", Vector3(0.19, 1.9, 0.05), Vector3(1.66, 2.0, 1.1)],
		[&"steel", Vector3(0.38, 0.14, 0.4), Vector3(1.66, 3.19, 0.98)], [&"steel", Vector3(0.36, 0.16, 0.34), Vector3(1.66, 0.8, 0.95)]],
		"wide": [[&"trim", Vector3(3.5, 0.28, 0.2), Vector3(0, 3.75, 0.95)], [&"lamp_green", Vector3(2.9, 0.13, 0.05), Vector3(0, 3.75, 1.07)]], "lamp": [Vector3(0, 3.0, 1.7), 4.5, 0.65]},
	&"signal": {"parts": [[&"concrete", Vector3(0.72, 0.48, 0.8), Vector3(0, 0.24, 0)], [&"steel", Vector3(0.28, 3.5, 0.3), Vector3(0, 2.23, 0)], [&"trim", Vector3(0.6, 1.9, 0.36), Vector3(0, 2.95, 0.2)],
		[&"lamp_green", Vector3(0.32, 1.45, 0.06), Vector3(0, 2.95, 0.41)], [&"trim", Vector3(0.68, 0.14, 0.65), Vector3(0, 3.96, 0.29)], [&"paint_white", Vector3(0.31, 0.18, 0.33), Vector3(0, 1.28, 0)],
		[&"steel_light", Vector3(0.48, 1.66, 0.03), Vector3(0, 2.95, 0.012)]],                 # back plate: from the next room it is a cabinet, no dead lamp
		"foot": Vector3(0.72, 3.9, 0.8), "lamp": [Vector3(-4.8, 2.5, 1.4), 4.5, 0.55]},
	&"desert": {"parts": [[&"wood_old", Vector3(0.32, 3.7, 0.32), Vector3(0, 1.65, 0)], [&"wood_old", Vector3(0.62, 1.85, 0.16), Vector3(0, 2.5, 0.24)], [&"trim", Vector3(0.52, 1.65, 0.18), Vector3(0, 2.5, 0.41)],
		[&"lamp_green", Vector3(0.32, 1.3, 0.06), Vector3(0, 2.5, 0.53)], [&"canvas", Vector3(0.82, 0.12, 0.95), Vector3(0, 3.46, 0.32)], [&"pipe_brass", Vector3(0.56, 0.14, 0.24), Vector3(0, 1.74, 0.41)]],
		"foot": Vector3(0.36, 3.4, 0.36), "lamp": [Vector3(4.8, 2.1, 1.4), 4.0, 0.45]},
	&"wood": {"parts": [[&"log", Vector3(0.34, 3.3, 0.34), Vector3(0, 1.5, 0)], [&"wood_old", Vector3(0.6, 1.75, 0.16), Vector3(0, 2.15, 0.25)], [&"trim", Vector3(0.5, 1.56, 0.22), Vector3(0, 2.15, 0.44)],
		[&"lamp_green", Vector3(0.28, 1.2, 0.06), Vector3(0, 2.15, 0.58)], [&"wood_old", Vector3(0.74, 0.16, 0.76), Vector3(0, 3.08, 0.3)], [&"steel", Vector3(0.54, 0.18, 0.28), Vector3(0, 1.42, 0.44)]],
		"foot": Vector3(0.36, 3.1, 0.36), "lamp": [Vector3(-2.6, 1.85, 1.4), 3.5, 0.5]},
	# The beam stands above sheds and boxes: at 1 to 3 m both lamps were hidden from the middle of rooftop_run_b.
	&"roof": {"parts": [[&"steel", Vector3(0.2, 2.2, 0.2), Vector3(0, 3.8, 0.0)], [&"steel", Vector3(0.36, 0.6, 0.42), Vector3(0, 5.0, 0.0)],
		[&"concrete", Vector3(0.76, 1.1, 1.2), Vector3(0, 0.55, 0.1)], [&"steel_light", Vector3(0.8, 0.12, 1.24), Vector3(0, 1.16, 0.1)], [&"steel", Vector3(0.52, 1.45, 0.48), Vector3(0, 1.945, -0.12)],
		[&"trim", Vector3(0.64, 1.44, 0.24), Vector3(0, 1.94, 0.24)], [&"lamp_green", Vector3(0.34, 1.1, 0.06), Vector3(0, 1.94, 0.39)], [&"trim", Vector3(0.72, 0.14, 0.82), Vector3(0, 2.74, 0.05)]],
		"wide": [[&"trim", Vector3(7.3, 0.4, 0.28), Vector3(0, 5.0, 0.0)], [&"lamp_green", Vector3(6.3, 0.18, 0.06), Vector3(0, 5.0, 0.17)]],
		"foot": Vector3(0.76, 2.7, 1.2), "lamp": [Vector3(3.6, 1.65, 1.6), 3.8, 0.5]},
}
const REACH := {&"signal": 4.8, &"desert": 4.85, &"wood": 2.6, &"roof": 3.62}
const DESERT: Array[StringName] = [&"push_dry", &"push_dust", &"quarry"]
static var _cache := {}
var port := Vector3.ZERO
var form := &""

static func form_of(room: ChunkBase, way: ConnectorDef) -> StringName:
	for gate: Vector3 in room.get_meta(&"mine_gates", []):
		if gate.distance_to(way.pos) < 1.0:
			return &"timber"
	var fx := _director
	if fx == null and OS.get_thread_caller_id() == OS.get_main_thread_id():
		fx = (Engine.get_main_loop() as SceneTree).root.get_node_or_null(^"FxDirector")
		_director = fx
	var look: StringName = fx.call(&"look_of", room) if fx != null else room.fx_biome()
	var side := way.facing.cross(Vector3.UP)
	var framed := way.type != ConnectorDef.STREET and way.type != ConnectorDef.ROOFTOP
	for s: float in [-1.0, 1.0]:
		framed = framed and room._solid_at(way.pos + side * s * 1.62 - way.facing * 0.25 + Vector3.UP * 1.7)
	if framed:
		return &"door"
	if look == &"forest":
		return &"wood"
	if look in DESERT:
		return &"desert"
	return &"roof" if room.fx_biome() == &"roof" else &"signal"

static var _director: Node            ## found by the first sign

## Form and places of the sign, worked out while the room is being built on its thread: looking for free ground takes up to 5 ms.
## Empty as long as no sign has stood yet, then mount() does it.
static func plan_for(room: ChunkBase, way: ConnectorDef) -> Dictionary:
	if not is_instance_valid(_director):
		return {}
	var form_ := form_of(room, way)
	return {"form": form_, "spots": _spots(room, way, form_) if REACH.has(form_) else {}}

static func _facing(way: ConnectorDef) -> Basis:
	var into := -way.facing               # local +Z points back into the room
	return Basis(Vector3.UP, atan2(into.x, into.z))

static func _spots(room: ChunkBase, way: ConnectorDef, form_: StringName) -> Dictionary:
	var spots := {}
	# Narrower where a parapet or a wall stands in the usual place, never closer than 2.8 m unless the form is.
	for cut: float in [0.0, 0.4, 0.8, 1.2, 1.8]:
		var reach: float = REACH[form_] - cut
		if cut > 0.0 and reach < 2.8:
			break
		var found := {}
		for s: float in [-1.0, 1.0]:
			var y := _ground(room, way.pos, _facing(way), s * reach, FORMS[form_].foot)
			if not is_nan(y):
				found[s] = Vector3(s * reach, y, 0.75)
		if found.size() > spots.size():
			spots = found
		if spots.size() == 2:
			break
	return spots

static func mount(room: ChunkBase, way: ConnectorDef, ready_plan := {}) -> Node3D:
	var sign := new()
	sign.name = "ExitSign"
	sign.port = way.pos
	sign.form = ready_plan.form if not ready_plan.is_empty() else form_of(room, way)
	sign.transform = Transform3D(_facing(way), way.pos)
	var plan: Dictionary = FORMS[sign.form]
	if not REACH.has(sign.form):
		sign._show(sign.form, plan.parts, plan.wide, Vector3.ZERO)
	else:
		var spots: Dictionary = ready_plan.spots if not ready_plan.is_empty() else _spots(room, way, sign.form)
		for at: Vector3 in spots.values():
			sign._show(sign.form, plan.parts, [], at)
			sign._body(at, plan.foot)
		if plan.has("wide") and spots.size() == 2:
			sign._show(StringName(sign.form + "_wide"), [], plan.wide, Vector3(0, 0, 0.75))
			(sign.get_child(-1) as Node3D).scale.x = spots[1.0].x / REACH[sign.form]
	var lamp := OmniLight3D.new()
	lamp.position = plan.lamp[0]
	lamp.omni_range = plan.lamp[1]
	lamp.light_energy = plan.lamp[2]
	lamp.light_color = GREEN
	lamp.light_specular = 0.2
	lamp.shadow_enabled = false
	sign.add_child(lamp)
	return sign

## Height of the ground for a post x beside the middle, against the threshold. NAN: no ground, or something stands there.
static func _ground(room: ChunkBase, way: Vector3, basis: Basis, x: float, foot: Vector3) -> float:
	var y := NAN
	for dx: float in [0.0, -0.45, 0.45]:
		var here := room._floor_y(way + basis * Vector3(x + dx * foot.x, 0, 0.75))
		if is_nan(here):
			return NAN
		if dx == 0.0:
			y = here - way.y
	return NAN if _behind_wall(room, way + basis * Vector3(0, 0, 0.75), way + basis * Vector3(x, 0, 0.75)) else y

## Looked at above the props, so that only walls count.
static func _behind_wall(room: ChunkBase, from: Vector3, to: Vector3) -> bool:
	var steps := ceili(from.distance_to(to) / 0.2)
	for i in steps + 1:
		if room._solid_at(from.lerp(to, float(i) / steps) + Vector3.UP * 2.8):
			return true
	return false

func _body(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group(&"surface_metal")
	var box := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	box.shape = shape
	box.position = at + Vector3.UP * size.y * 0.5
	body.add_child(box)
	body.set_meta(BulletRay.LOOKS, self)
	add_child(body)

func _show(key: StringName, parts: Array, wide: Array, at: Vector3) -> void:
	var view := MeshInstance3D.new()
	view.mesh = _mesh(key, parts, wide)
	view.position = at
	add_child(view)

static func _mesh(key: StringName, parts: Array, wide: Array) -> ArrayMesh:
	if not _cache.has(key):
		ChunkMats.warm()
		var c := ChunkBase.new()
		for part: Array in parts:
			c.vboxc(part[2], part[1], part[0])
			if part[2].x != 0.0:
				c.vboxc(part[2] * Vector3(-1, 1, 1), part[1], part[0])
		for part: Array in wide:
			c.vboxc(part[2], part[1], part[0])
		c._flush_mesh()
		_cache[key] = (c.get_node("Mesh") as MeshInstance3D).mesh as ArrayMesh
		c.free()
	return _cache[key]

## A gate in this opening: nothing leads on here.
static func put_out(room: ChunkBase, at: Vector3) -> void:
	if room == null or not is_instance_valid(room._dyn):
		return
	for sign: Node in room._dyn.get_children():
		if sign.get("port") is Vector3 and (sign.get("port") as Vector3).distance_to(at) < 1.0 and sign.get("form") != null:
			sign.queue_free()
