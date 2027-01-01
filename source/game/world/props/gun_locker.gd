extends Node3D
## Open gun locker between two Push sectors: two guns on lit shelves, everybody may take one, then the other shelf rolls
## shut for him. For two players each PC closes its own shelf, the host makes sure that nobody gets both.
## Origin on the floor at the wall, +Z points into the room. The guns are ordinary weapon drops marked as display.

const WeaponDrop := preload("res://game/combat/weapon_drop.gd")
const ScarceAmmo := preload("res://game/combat/scarce_ammo.gd")
const W := 1.7
const H := 2.15
const D := 0.42
const OFF_WALL := 0.274            ## columns, sills and pipes of the room stay behind the cabinet
const SHELVES := [1.42, 0.78]      ## floor of each shelf (m)
const SHELF_H := 0.56

static var _shell: ArrayMesh
static var _slat: ArrayMesh
var guns: Array[RigidBody3D] = []
var _shutters: Array[Node3D] = []
var _signs: Array[Label3D] = []
var used := false              ## the player of this PC has chosen
var _served: Array[int] = []   ## host: seats that took a gun

func _ready() -> void:
	_build_meshes()
	var shell := MeshInstance3D.new()
	shell.name = "Shell"
	shell.mesh = _shell
	add_child(shell)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group(&"surface_metal")
	for part: Array in [[Vector3(0, H * 0.5, 0.06), Vector3(W, H, 0.12)], [Vector3(0, 0.33, D * 0.5), Vector3(W, 0.66, D)],
			[Vector3(0, H - 0.05, D * 0.5), Vector3(W, 0.1, D)]]:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = part[1]
		cs.shape = box
		cs.position = part[0]
		body.add_child(cs)
	add_child(body)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 1.75, 0.95)
	lamp.omni_range = 3.6
	lamp.light_energy = 1.5
	lamp.light_color = Color("ffd7a0")
	lamp.light_specular = 0.2
	add_child(lamp)

## `ids` are the guns on offer, best shelf first. `key` names this locker on both PCs.
func stock(ids: Array[StringName], key: String) -> void:
	for i in mini(ids.size(), SHELVES.size()):
		var def := ScarceAmmo.limit((load(Loadout.def_path(ids[i])) as WeaponDef).duplicate() as WeaponDef)
		var gun := WeaponDrop.new()
		gun.name = "Offer%d" % i
		gun.freeze = true
		gun.collision_layer = 0
		gun.collision_mask = 0
		add_child(gun)
		var model := EnemySkin.gun(def.id)
		gun.add_child(model)
		model.rotation.y = PI * 0.5                      # barrel along the shelf
		var box: AABB = WeaponDrop.bounds_of(model, gun)
		var scale_ := minf(1.0, (W - 0.24) / maxf(box.size.x, 0.01))
		model.scale = Vector3.ONE * scale_
		var centre := box.get_center() * scale_
		model.position = Vector3(-centre.x, SHELF_H * 0.5 - 0.02 - centre.y, -centre.z)
		gun.position = Vector3(0, SHELVES[i], D * 0.58)
		gun.weapon = def
		gun.center = Vector3(0, SHELF_H * 0.5, 0)
		gun.display = true
		gun.rounds = def.mag_size + ScarceAmmo.start_reserve(def, ScarceAmmo.paired(get_tree()))
		gun.add_to_group(WeaponDrop.GROUP)
		gun.allow = _may_take
		gun.taken.connect(func(who: Node) -> void: _served.append(NetShare.seat_of(who)))
		gun.handed.connect(_on_handed.bind(i))
		gun.share(StringName("%s_%d" % [key, i]))
		guns.append(gun)
		var sign := _label(def.display_name.to_upper())
		sign.position = Vector3(0, SHELVES[i] - 0.045, D + 0.012)
		add_child(sign)
		_signs.append(sign)

static func _label(title: String) -> Label3D:
	var sign := Label3D.new()
	sign.text = title
	sign.font = UiStyle.head_font()
	sign.font_size = 64
	sign.pixel_size = 0.0014
	sign.modulate = UiStyle.INK
	sign.outline_size = 0
	return sign

## Use only render nodes on the warm-up stage. No drops, physics or network IDs.
static func warm_nodes() -> Array[GeometryInstance3D]:
	_build_meshes()
	var nodes: Array[GeometryInstance3D] = []
	for mesh: ArrayMesh in [_shell, _slat]:
		var sample := MeshInstance3D.new()
		sample.mesh = mesh
		nodes.append(sample)
	var sign := _label("ABCDEFGHIJKLMNOPQRSTUVWXYZ 0123456789-")
	sign.position = Vector3(0, 1, 0.5)
	nodes.append(sign)
	return nodes

func _may_take(who: Node) -> bool:
	return not _served.has(NetShare.seat_of(who))

func _on_handed(index: int) -> void:
	if used:
		return
	used = true
	for i in guns.size():
		if i == index or not is_instance_valid(guns[i]) or guns[i].gone:
			continue
		guns[i].remove_from_group(WeaponDrop.GROUP)
		var gate := MeshInstance3D.new()
		gate.mesh = _slat
		gate.position = Vector3(0, SHELVES[i] + SHELF_H, D - 0.03)
		gate.scale.y = 0.05
		add_child(gate)
		_shutters.append(gate)
		var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_interval(0.25)
		tw.tween_property(gate, "scale:y", 1.0, 0.32)
		Sfx.play_at(self, to_global(Vector3(0, SHELVES[i], D)), &"door_open", &"hit_body", 0.04, -9.0)

static func _build_meshes() -> void:
	if _shell != null:
		return
	ChunkMats.warm()
	var c := ChunkBase.new()
	# carcass: back, two cheeks, plinth and head in the dark trim, one light face frame. The back stays inside the cheeks and all
	# of them under the head: no two paints in one plane.
	c.vbox(Vector3(0, 0, 0.1 - OFF_WALL), Vector3(W - 0.02, H - 0.03, OFF_WALL * 2.0 - 0.2), &"trim")
	c.vbox(Vector3(0, 0, 0.05), Vector3(W - 0.12, H - 0.03, 0.1), &"trim")
	for s: float in [-1.0, 1.0]:
		ChunkDress.bevel_box(c, Vector3(s * (W * 0.5 - 0.04), H * 0.5 - 0.01, (D - OFF_WALL) * 0.5), Vector3(0.08, H - 0.02, D + OFF_WALL), &"panel_green", 0.015)
		# doors stand open, a little past the square
		var hinge := Basis(Vector3.UP, s * 0.22)
		var at := Vector3(s * (W * 0.5 + 0.03), 0, D)
		var out := hinge * Vector3(0, 0, 0.31)
		ChunkDress.bevel_box(c, at + out + Vector3.UP * (H * 0.5 + 0.35), Vector3(0.045, H - 0.86, 0.6), &"panel_green", 0.012, hinge)
		c.vboxc(at + out + Vector3(-s * 0.026, H * 0.5 + 0.35, 0), Vector3(0.012, H - 1.1, 0.42), &"trim", hinge)
	ChunkDress.bevel_box(c, Vector3(0, 0.33, D * 0.5), Vector3(W - 0.16, 0.66, D - 0.02), &"panel_green", 0.015)
	for x: float in [-0.38, 0.38]:
		c.vboxc(Vector3(x, 0.34, D - 0.004), Vector3(0.66, 0.46, 0.014), &"trim")
		c.vboxc(Vector3(x, 0.46, D + 0.012), Vector3(0.22, 0.035, 0.03), &"steel_light")
	ChunkDress.bevel_box(c, Vector3(0, H - 0.05, D * 0.5 + 0.02), Vector3(W + 0.06, 0.1, D + 0.06), &"trim_light", 0.018)
	c.vboxc(Vector3(0, H - 0.115, D - 0.06), Vector3(W - 0.3, 0.03, 0.06), &"lamp_warm")
	for y: float in SHELVES:
		c.vboxc(Vector3(0, y - 0.045, D * 0.5 + 0.02), Vector3(W - 0.16, 0.09, D - 0.03), &"trim_light")
		c.vboxc(Vector3(0, y + SHELF_H * 0.5, 0.108), Vector3(W - 0.2, SHELF_H - 0.12, 0.02), &"wood")
	c._flush_mesh()
	_shell = (c.get_node("Mesh") as MeshInstance3D).mesh as ArrayMesh
	c.free()
	var g := ChunkBase.new()
	for i in 6:
		ChunkDress.bevel_box(g, Vector3(0, -SHELF_H * (i + 0.5) / 6.0, 0), Vector3(W - 0.17, SHELF_H / 6.0 - 0.008, 0.035), &"steel", 0.01)
	g._flush_mesh()
	_slat = (g.get_node("Mesh") as MeshInstance3D).mesh as ArrayMesh
	g.free()

## Flat free wall beside the way through `room`: {xform} in room space, or {}. The best one is near the entrance.
static func find_wall(room: ChunkBase) -> Dictionary:
	if room.has_meta(&"locker_spot"):              # rooms without a level wall name the place themselves
		return {"xform": room.get_meta(&"locker_spot")}
	var space := room.get_world_3d().direct_space_state
	var best := {}
	var best_score := INF
	var z := -2.2
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = 1
	# The two indoor links have continuous side walls at +/-2.5 m.
	# No candidate beyond the centre can win once even a bare wall loses.
	var max_x := 2.501 if room.chunk_id in [&"corridor_straight", &"service_tunnel"] else 9.001
	while z > room.bounds.position.z + 2.0:
		if z < -5.0 and absf(z + 5.0) - max_x >= best_score:
			break
		for side: float in [-1.0, 1.0]:
			var x := INF
			var flat := true
			for dz: float in [-0.95, 0.0, 0.95]:
				for y: float in [0.5, 1.9]:
					query.from = room.to_global(Vector3(0, y, z + dz))
					query.to = room.to_global(Vector3(side * 9.0, y, z + dz))
					var hit := space.intersect_ray(query)
					if hit.is_empty():
						flat = false
						break
					var at := absf(room.to_local(hit.position).x)
					if is_inf(x):
						x = at
					elif absf(at - x) > 0.04:
						flat = false
						break
				if not flat:
					break
			if not flat or x < 2.0:
				continue
			var score := absf(z + 5.0) - x
			if score >= best_score:
				continue
			var foot := Vector3(side * (x - 0.6), 0, z)
			var y0 := room._floor_y(foot + Vector3.UP * 0.6)
			if is_nan(y0) or absf(y0) > 0.12:
				continue
			best_score = score
			best = {"xform": Transform3D(Basis(Vector3.UP, -side * PI * 0.5), Vector3(side * (x - OFF_WALL), y0, z))}
		z -= 0.35
	return best
