extends Node3D
## Station visuals and interaction points at the transforms of the map contract (docs/ZOMBIE.md). Draws state only,
## rules live in survival_match.gd. Local +Z of every station faces the player.
const Rules := preload("res://game/modes/survival_rules.gd")
const Kiln := preload("res://game/weapons/kiln_arsenal.gd")
const Chalk := preload("res://game/world/survival_chalk.gd")
const Machine := preload("res://game/world/kiln_machine.gd")
const Tasks := preload("res://game/world/survival_tasks.gd")
const Shell := preload("res://game/fx/grenade_visual.gd")

const PRESS_FRAME := "res://assets/models/oms_zombie/trap_press_frame.glb"

var _match: Node
var tasks: Tasks
var _guns := {}
var _perks: Array[Dictionary] = []     ## {glow: material, lamp, sign}
var _boards: Array[Dictionary] = []    ## lamps over the wall guns {glass, lamp}
var _crates: Array[Dictionary] = []    ## {root, lid, tray, beam, lamp, down}
var _tray_model: Node3D
var _tray_gun := -2
var _press: Machine
var _press_lamp: OmniLight3D
var _press_art: Node3D
var _press_glow: StandardMaterial3D
var _press_left := 0.0
var _switch: Dictionary = {}
var _traps: Array[Dictionary] = []
var _warnings: Array[Dictionary] = []
var _tags: Array[Dictionary] = []      ## door price tags {node, door}
var _age := 0.0

func setup(match_: Node, plan: Dictionary) -> void:
	_match = match_
	ChunkMats.warm()
	for i in _match.doors.size():
		_door(i)
	var used := {}
	for w: Dictionary in plan.wallbuys:
		var nth := int(used.get(w.tier, 0))
		used[w.tier] = nth + 1
		var item := Rules.wall_gun(w.tier, nth)
		if item == Rules.GRENADE:
			_wall_grenade(w)
		else:
			_wall_gun(w, item)
	for i in mini(Rules.PERKS.size(), plan.perk_slots.size()):
		_perk(plan.perk_slots[i], i)
	for i in plan.box_spots.size():
		_crate(plan.box_spots[i], i)
	_power(plan.power)
	_upgrade(plan.upgrade)
	for i in _match.traps.size():
		_trap(_match.traps[i], i)
	for i in _match.windows.size():
		var gate: Node3D = _match.windows[i].gate
		_station(&"window", i, gate.global_position + Vector3.UP * 0.84 + gate.global_basis.z * 0.12, gate.global_basis.z, 0.95)
	tasks = Tasks.new()
	tasks.name = "Tasks"
	add_child(tasks)
	tasks.setup(_match, self, plan)

func gun(id: StringName) -> WeaponDef:
	if not _guns.has(id):
		_guns[id] = Kiln.stock(id)
	return _guns[id]

func box_count() -> int:
	return _crates.size()

func _station(kind: StringName, ref: int, at: Vector3, normal: Vector3, radius: float) -> Dictionary:
	var s := {"kind": kind, "ref": ref, "at": at, "normal": normal, "radius": radius, "zone": _match.zone_at(at + normal)}
	_match.stations.append(s)
	return s

func _frame(entry: Dictionary, name_: String) -> Node3D:
	var root := Node3D.new()
	root.name = name_
	add_child(root)
	root.global_transform = _match.map.global_transform * Transform3D(Basis(Vector3.UP, entry.yaw), entry.pos)
	return root

func _box(parent: Node3D, base: Vector3, size: Vector3, mat: Variant, shadow := true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = ChunkMats.get_mat(mat) if mat is StringName else mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = base + Vector3.UP * size.y * 0.5
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

## Fixed bars of one plain colour as a single mesh, one draw instead of one per bar. Bars: [size, transform of the centre]. Not for
## painted materials, their pattern starts at the middle of every mesh.
func _bars(parent: Node3D, bars: Array, mat: Material) -> void:
	var st := SurfaceTool.new()
	for bar: Array in bars:
		var box := BoxMesh.new()
		box.size = bar[0]
		st.append_from(box, 0, bar[1])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func _solid(parent: Node3D, base: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group(&"surface_metal")
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = base + Vector3.UP * size.y * 0.5
	body.add_child(cs)
	body.set_meta(BulletRay.LOOKS, parent)
	parent.add_child(body)

const MODELS := "res://assets/models/oms_zombie/%s.glb"

## Art model when it exists. Its `glow` materials are swapped for `glow`, so power can switch them.
static func model(parent: Node3D, name_: String, glow: Material = null) -> Node3D:
	var path := MODELS % name_
	if not ResourceLoader.exists(path):
		return null
	var node := (load(path) as PackedScene).instantiate() as Node3D
	parent.add_child(node)
	ChunkLvl._strip_bodies(node)
	if glow != null:
		for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(i)
				if m != null and String(m.resource_name).to_lower().contains("glow"):
					mi.set_surface_override_material(i, glow)
	return node

static func part(node: Node3D, name_: String) -> Node3D:
	return node.find_child(name_, true, false) as Node3D if node != null else null

func _glow(color: Color, energy := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color.darkened(0.35)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.6
	return m

func _text(parent: Node3D, text: String, at: Vector3, height: float, color := Color("f5e4ad"), reach := 26.0) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = UiStyle.head_font()
	label.font_size = 96
	label.pixel_size = height / 96.0
	label.outline_size = 0
	label.modulate = color
	label.position = at
	label.visibility_range_end = reach
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(label)
	return label

func _lamp(parent: Node3D, at: Vector3, color: Color, range_: float, energy: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.omni_range = range_
	l.light_energy = energy
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 30.0
	l.distance_fade_length = 10.0
	parent.add_child(l)
	return l

# ---- doors ----------------------------------------------------------------------------------------------------------
func _door(index: int) -> void:
	var d: Dictionary = _match.doors[index]
	var root := _frame(d, "Tag_%s" % d.id)
	for side: float in [1.0, -1.0]:
		var normal := root.global_basis.z * side
		_station(&"door", index, root.global_position + Vector3.UP * 1.35 + normal * 0.52, normal, 1.35)
		var plate := Node3D.new()
		plate.position = Vector3(0, 1.62, side * 0.62)
		plate.rotation.y = 0.0 if side > 0.0 else PI
		root.add_child(plate)
		_box(plate, Vector3(0, -0.21, -0.03), Vector3(1.05, 0.42, 0.04), &"cable", false)
		_text(plate, str(d.cost), Vector3(0, 0, 0.0), 0.3, UiStyle.ACCENT)
	_tags.append({"node": root, "door": index})

# ---- wall guns ------------------------------------------------------------------------------------------------------
func _wall_board(entry: Dictionary, name_: String, label: String) -> Node3D:
	var root := _frame(entry, name_)
	var frame := model(root, "wall_buy_frame")
	if frame != null:
		frame.position.y = 1.55
	else:
		_box(root, Vector3(0, 1.12, 0.0), Vector3(1.86, 0.86, 0.04), &"trim")
		for y: float in [1.09, 1.97]:
			_box(root, Vector3(0, y, 0.012), Vector3(1.92, 0.035, 0.05), &"steel_light", false)
	_text(root, label, Vector3(0, 1.22, 0.032), 0.13, UiStyle.ACCENT)
	var glass := _box(root, Vector3(0, 2.05, 0.1), Vector3(1.3, 0.05, 0.09), &"lamp_white", false)
	_boards.append({"glass": glass, "lamp": _lamp(root, Vector3(0, 1.9, 0.55), Color("ffe6bd"), 2.8, 0.9)})
	return root

func _wall_grenade(entry: Dictionary) -> void:
	var root := _wall_board(entry, "Wall_grenade", "GRENADE   %d" % Rules.TUNE.grenade_cost)
	for x: float in [-0.42, 0.0, 0.42]:
		var shell := Shell.display(root)
		shell.position = Vector3(x, 1.62, 0.13)
		shell.scale = Vector3.ONE * 1.5
		shell.rotation = Vector3(0.0, 0.5 - x, 0.12)
	_station(&"grenade", 0, root.to_global(Vector3(0, 1.5, 0.08)), root.global_basis.z, 1.0)

func _wall_gun(entry: Dictionary, id: StringName) -> void:
	var root := _wall_board(entry, "Wall_%s" % id, "%s   %d" % [gun(id).display_name.to_upper(), Rules.GUN_COST[id]])
	var outline := MeshInstance3D.new()
	outline.mesh = Chalk.outline(id)
	var bounds := outline.mesh.get_aabb()
	var fit := minf(1.5 / bounds.size.x, 0.5 / bounds.size.y)
	outline.scale = Vector3.ONE * fit
	outline.position = Vector3(0, 1.6, 0.03) - bounds.get_center() * fit
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(outline)
	_station(&"gun", 0, root.to_global(Vector3(0, 1.5, 0.08)), root.global_basis.z, 1.0)["id"] = id

# ---- perk machines --------------------------------------------------------------------------------------------------
func _perk(entry: Dictionary, index: int) -> void:
	var perk: Dictionary = Rules.PERKS[index]
	var root := _frame(entry, "Perk_%s" % perk.id)
	var glow := _glow(Color("f2cf98"), 0.0)
	_solid(root, Vector3.ZERO, Vector3(1.05, 2.15, 0.86))
	var art := model(root, {&"bulwark": "perk_health", &"quickload": "perk_reload", &"rapid": "perk_firerate", &"wind": "perk_revive", &"longhaul": "perk_speed"}[perk.id], glow)
	if art == null:
		_box(root, Vector3.ZERO, Vector3(1.05, 0.14, 0.86), &"trim")
		_box(root, Vector3(0, 0.14, -0.03), Vector3(0.98, 1.9, 0.76), perk.paint)
		_box(root, Vector3(0, 2.04, 0), Vector3(1.05, 0.11, 0.86), &"trim")
		for side: float in [-1.0, 1.0]:
			_box(root, Vector3(side * 0.485, 0.14, 0.35), Vector3(0.07, 1.9, 0.08), &"trim_light")
			for y: float in [0.5, 1.0]:
				_box(root, Vector3(side * 0.5, y, -0.05), Vector3(0.03, 0.05, 0.5), &"trim")
		_box(root, Vector3(0, 1.62, 0.37), Vector3(0.88, 0.36, 0.05), &"trim")
		_box(root, Vector3(0, 0.84, 0.365), Vector3(0.88, 0.7, 0.04), &"trim")
		var emblem := Node3D.new()
		emblem.position = Vector3(0, 1.24, 0.395)
		root.add_child(emblem)
		_emblem(emblem, perk.id, ChunkMats.get_mat(&"paint_white"))
		_box(root, Vector3(0, 0.26, 0.36), Vector3(0.62, 0.28, 0.05), &"cable", false)
		_box(root, Vector3(0, 0.22, 0.42), Vector3(0.7, 0.04, 0.1), &"steel_light", false)
		_box(root, Vector3(0, 2.0, 0.42), Vector3(0.7, 0.05, 0.06), glow, false)
	_text(root, perk.name, Vector3(0, 1.8, 0.41), 0.15)
	_text(root, str(perk.cost), Vector3(0, 0.8, 0.43), 0.11)
	var lamp := _lamp(root, Vector3(0, 1.9, 0.8), Color("ffd8a1"), 4.0, 0.0)
	_perks.append({"glow": glow, "lamp": lamp, "id": perk.id})
	_station(&"perk", index, root.to_global(Vector3(0, 1.3, 0.5)), root.global_basis.z, 0.85)

## Five simple raised signs, readable without text and reused by the HUD: [centre, size, turn] in a unit field.
const EMBLEMS := {
	&"bulwark": [[Vector2(0, 0), Vector2(0.12, 0.44), 0.0], [Vector2(0, 0), Vector2(0.44, 0.12), 0.0]],
	&"quickload": [[Vector2(-0.16, 0), Vector2(0.09, 0.4), 0.0], [Vector2(0, 0), Vector2(0.09, 0.4), 0.0], [Vector2(0.16, 0), Vector2(0.09, 0.4), 0.0]],
	&"rapid": [[Vector2(-0.16, 0.08), Vector2(0.06, 0.2), -0.6], [Vector2(-0.16, -0.08), Vector2(0.06, 0.2), 0.6], [Vector2(0, 0.08), Vector2(0.06, 0.2), -0.6],
		[Vector2(0, -0.08), Vector2(0.06, 0.2), 0.6], [Vector2(0.16, 0.08), Vector2(0.06, 0.2), -0.6], [Vector2(0.16, -0.08), Vector2(0.06, 0.2), 0.6]],
	&"wind": [[Vector2(0, -0.14), Vector2(0.4, 0.07), 0.0], [Vector2(0, 0.02), Vector2(0.07, 0.3), 0.0], [Vector2(-0.08, 0.13), Vector2(0.07, 0.2), -0.8], [Vector2(0.08, 0.13), Vector2(0.07, 0.2), 0.8]],
	&"longhaul": [[Vector2(-0.1, 0.08), Vector2(0.07, 0.24), 0.8], [Vector2(-0.1, -0.08), Vector2(0.07, 0.24), -0.8], [Vector2(0.1, 0.08), Vector2(0.07, 0.24), 0.8], [Vector2(0.1, -0.08), Vector2(0.07, 0.24), -0.8]],
}

func _emblem(root: Node3D, id: StringName, glow: Material) -> void:
	for bar: Array in EMBLEMS[id]:
		var stroke := _box(root, Vector3.ZERO, Vector3(bar[1].x, bar[1].y, 0.03), glow, false)
		stroke.position = Vector3(bar[0].x, bar[0].y, 0)
		stroke.rotation.z = bar[2]

# ---- supply crate ---------------------------------------------------------------------------------------------------
func _crate(entry: Dictionary, index: int) -> void:
	var root := _frame(entry, "Crate_%d" % index)
	var c := {}
	_box(root, Vector3.ZERO, Vector3(1.9, 0.09, 0.9), &"wood")          # the pallet stays when the crate leaves
	var body := Node3D.new()
	root.add_child(body)
	_solid(root, Vector3.ZERO, Vector3(1.7, 0.78, 0.76))
	var art := model(body, "weapon_box")
	if art == null:
		_box(body, Vector3(0, 0.09, 0), Vector3(1.7, 0.6, 0.76), &"paint_blue")
		for side: float in [-1.0, 1.0]:
			_box(body, Vector3(side * 0.62, 0.09, 0), Vector3(0.1, 0.62, 0.8), &"steel_light")
		_box(body, Vector3(0, 0.3, 0.385), Vector3(0.7, 0.2, 0.02), &"paint_yellow", false)
	_text(body, "SUPPLY   %d" % Rules.TUNE.box_cost, Vector3(0, 0.4, 0.40), 0.12, Color("10181a") if art == null else Color("f5e4ad"))
	var hinge := part(art, "lid")
	if hinge == null:
		hinge = Node3D.new()
		hinge.position = Vector3(0, 0.69, -0.38)
		body.add_child(hinge)
		if art == null:
			_box(hinge, Vector3(0, 0, 0.38), Vector3(1.74, 0.09, 0.8), &"trim_light")
			_box(hinge, Vector3(0, 0.03, 0.77), Vector3(0.4, 0.1, 0.05), &"paint_yellow", false)
	var tray := Node3D.new()
	tray.position = Vector3(0, 0.6, 0)
	body.add_child(tray)
	# A mast with a lamp head: visible over cover, no light column.
	for x: float in [-0.78, 0.78]:
		_box(body, Vector3(x, 0.09, -0.34), Vector3(0.07, 2.75, 0.07), &"steel_light")
	_box(body, Vector3(0, 2.78, -0.34), Vector3(1.7, 0.32, 0.09), &"trim")
	_box(body, Vector3(0, 2.72, -0.29), Vector3(1.3, 0.06, 0.12), &"lamp_cool", false)
	_text(body, "SUPPLY", Vector3(0, 2.95, -0.285), 0.2, Color("f5e4ad"), 45.0)
	c.root = body
	c.lid = hinge
	c.tray = tray
	c.lamp = _lamp(body, Vector3(0, 2.5, 0.3), Color("b9d5ff"), 6.0, 1.8)
	c.lamp.distance_fade_begin = 45.0
	_crates.append(c)
	_station(&"box", index, root.to_global(Vector3(0, 0.86, 0.2)), root.global_basis.z, 1.0)

func _show_tray(crate: Dictionary, index: int) -> void:
	if _tray_gun == index:
		return
	_tray_gun = index
	if is_instance_valid(_tray_model):
		_tray_model.queue_free()
	_tray_model = null
	if index < 0:
		return
	var id: StringName = Rules.BOX_POOL.keys()[index]
	var view = load("res://game/weapons/revolver_view.gd")
	_tray_model = view.weapon_model(id)
	view.apply_sights(_tray_model, view.KilnView.RIG.get(id, id), gun(id).optic)
	_tray_model.rotate_y(PI / 2)
	var b := ChunkBase.model_aabb(_tray_model)
	_tray_model.scale *= minf(1.6, 1.3 / maxf(0.01, b.size.x))
	b = ChunkBase.model_aabb(_tray_model)
	_tray_model.position -= b.get_center()
	crate.tray.add_child(_tray_model)

# ---- power and press ------------------------------------------------------------------------------------------------
func _power(entry: Dictionary) -> void:
	var root := _frame(entry, "PowerSwitch")
	_solid(root, Vector3.ZERO, Vector3(1.4, 2.0, 0.6))
	var glow := _glow(Color("ff5a3c"), 1.6)
	var art := model(root, "power_switch", glow)
	var hinge := part(art, "lever")
	if art == null:
		_box(root, Vector3.ZERO, Vector3(1.4, 0.14, 0.62), &"trim")
		_box(root, Vector3(0, 0.14, 0), Vector3(1.34, 1.8, 0.54), &"paint_yellow")
		_box(root, Vector3(0, 0.5, 0.275), Vector3(1.1, 1.1, 0.03), &"cable", false)
		_box(root, Vector3(0, 1.94, 0), Vector3(1.42, 0.08, 0.6), &"steel_light")
		_box(root, Vector3(0, 0.62, 0.3), Vector3(0.9, 0.07, 0.03), glow, false)
		_text(root, "MAIN POWER", Vector3(0, 1.76, 0.28), 0.16, Color("10181a"))
	if hinge == null:
		hinge = Node3D.new()
		hinge.position = Vector3(0, 0.98, 0.31)
		root.add_child(hinge)
		if art == null:
			_box(hinge, Vector3(0, 0, 0.03), Vector3(0.1, 0.46, 0.07), &"steel_light")
			_box(hinge, Vector3(0, 0.42, 0.05), Vector3(0.42, 0.1, 0.1), &"paint_red")
	hinge.rotation.x = -0.35
	_switch = {"lever": hinge, "glow": glow, "lamp": _lamp(root, Vector3(0, 1.6, 1.0), Color("ff7a50"), 4.0, 1.0)}
	_station(&"power", 0, root.to_global(Vector3(0, 1.25, 0.42)), root.global_basis.z, 1.1)

func _upgrade(entry: Dictionary) -> void:
	var root := _frame(entry, "OverhaulPress")
	_press_glow = _glow(Color("ff8a3c"), 0.0)
	_press_art = model(root, "upgrade_press", _press_glow)
	if _press_art == null:
		# The press frame is authored for a chunk mesh batch. Bake it into its own small chunk.
		var shell := ChunkBase.new()
		shell.name = "PressShell"
		shell.chunk_id = &"overhaul_press"
		root.add_child(shell)
		shell.set_bounds(-2, 2, 0, 3, -2, 2)
		_press = Machine.new()
		_press._frame(shell)
		shell._flush_mesh()
		_press.name = "Press"
		shell.position.z = -0.45
		_press.position.z = -0.45
		root.add_child(_press)
	_solid(root, Vector3.ZERO, Vector3(2.4, 2.55, 1.0))
	_press_lamp = _lamp(root, Vector3(0, 2.0, 1.6), Color("ffd8a1"), 6.0, 0.0)
	_station(&"upgrade", 0, root.to_global(Vector3(0, 1.35, 0.62)), root.global_basis.z, 1.15)

func press_start(def: WeaponDef, tier: int, seconds: float) -> void:
	if _press != null:
		_press.activate(def, tier, seconds)
	_press_left = seconds

func press_cancel() -> void:
	if _press != null:
		_press.cancel()
	_press_left = 0.0

func press_done(tier: int) -> void:
	if _press != null:
		_press.set_tier(tier)
	_press_left = 0.0

# ---- traps ----------------------------------------------------------------------------------------------------------
## What a player reads from afar: dark without power, green = can be started, orange = running, red = cooling down.
const SIGNAL := {"off": Color("3a4448"), "ready": Color("5cf0a0"), "on": Color("ff9a3c"), "cool": Color("ff4a36")}
const TRAP_COLOR := {&"arc": Color("bcdcff"), &"press": Color("f2cf98"), &"fire": Color("ffb27a")}

func _trap(t: Dictionary, index: int) -> void:
	var root := _frame({"pos": t.switch_pos, "yaw": t.switch_yaw}, "TrapSwitch_%s" % t.id)
	var color: Color = TRAP_COLOR.get(t.kind, Color.WHITE)
	var glow := _glow(color, 0.2)
	var art := model(root, "trap_switch", glow)
	if art != null:
		art.position.y = 1.38
	else:
		_box(root, Vector3(0, 1.05, 0.05), Vector3(0.46, 0.66, 0.12), &"paint_yellow")
		_box(root, Vector3(0, 1.12, 0.12), Vector3(0.34, 0.3, 0.02), &"cable", false)
		_box(root, Vector3(0, 1.52, 0.12), Vector3(0.34, 0.1, 0.03), glow, false)
	_text(root, str(Rules.TUNE.trap_cost), Vector3(0, 1.27, 0.14), 0.13, UiStyle.ACCENT, 12.0)
	# One signal for the whole machine, over the switch and on the trap itself, see SIGNAL.
	var lamp_mat := _glow(SIGNAL.off, 0.1)
	_box(root, Vector3(0, 1.76, 0.03), Vector3(0.5, 0.16, 0.16), &"trim", false)
	_box(root, Vector3(0, 1.79, 0.1), Vector3(0.42, 0.1, 0.06), lamp_mat, false)
	_station(&"trap", index, root.to_global(Vector3(0, 1.35, 0.16)), root.global_basis.z, 0.6)
	_trap_sign(root, Vector3(0, 2.13, 0.05), t.kind)
	# The danger area is always outlined on the floor, so nobody has to guess where it strikes.
	var area: AABB = t.area
	var field := Node3D.new()
	field.name = "TrapField_%s" % t.id
	add_child(field)
	field.global_transform = _match.map.global_transform * Transform3D(Basis.IDENTITY, area.position + Vector3(area.size.x * 0.5, 0, area.size.z * 0.5))
	var w := area.size.x
	var d := area.size.z
	# Worn hand-painted corner brackets in a muted yellow, brushed on in uneven strokes.
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("9b8350")
	paint.roughness = 0.85
	var brush := RandomNumberGenerator.new()
	brush.seed = hash(t.id)
	var strokes := []
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			for along: Vector3 in [Vector3(-sx, 0, 0), Vector3(0, 0, -sz)]:
				var reach := 0.0
				for k in 3:
					var stroke := brush.randf_range(0.22, 0.42)
					var size := Vector3(stroke, 0.006, brush.randf_range(0.07, 0.11))
					var at := Vector3(sx * w * 0.5, 0.012 + 0.001 * k, sz * d * 0.5) + along * (reach + stroke * 0.5) + along.cross(Vector3.UP) * brush.randf_range(-0.015, 0.015)
					strokes.append([size, Transform3D(Basis(Vector3.UP, (0.0 if along.x != 0.0 else PI * 0.5) + brush.randf_range(-0.035, 0.035)), at)])
					reach += stroke + brush.randf_range(-0.03, 0.09)
	_bars(field, strokes, paint)
	_trap_sign(field, _feed(root, area, field, lamp_mat) + Vector3.UP * 0.62, t.kind)
	var live := Node3D.new()
	field.add_child(live)
	var parts: Array[Node3D] = []
	match t.kind:
		&"press":
			if ResourceLoader.exists(PRESS_FRAME):
				for side: float in [-1.5, 1.5]:
					var portal := model(field, "trap_press_frame", glow)
					portal.position.x = side
					for post: float in [-1.355, 1.355]:
						_solid(portal, Vector3(post, 0, 0), Vector3(0.3, 3.1, 0.56))
					parts.append(part(portal, "ram"))
				_traps.append({"glow": glow, "live": live, "parts": parts, "signal": lamp_mat, "size": area.size, "kind": t.kind, "lever": part(art, "lever"),
					"rams": true, "lamp": _lamp(field, Vector3(0, 1.4, 0), color, 6.0, 0.0)})
				return
			var slab := Node3D.new()
			field.add_child(slab)
			var plate := model(slab, "trap_press")
			if plate != null:
				plate.scale = Vector3(w - 0.4, 1.0, d - 0.4)
			else:
				_box(slab, Vector3.ZERO, Vector3(w - 0.4, 0.35, d - 0.4), &"rust")
				_box(slab, Vector3(0, 0.0, 0), Vector3(w - 0.36, 0.06, d - 0.36), &"hazard", false)
			_box(slab, Vector3(0, 0.35, 0), Vector3(0.4, 1.6, 0.4), &"steel_light")
			slab.position.y = area.size.y
			parts.append(slab)
		&"arc":
			for ix in 2:
				# A gate of two pylons. Nothing lies on the floor between them.
				var pylon := model(field, "trap_arc_pylon")
				if pylon != null:
					pylon.position = Vector3((ix - 0.5) * (w - 0.3), 0, 0)
					pylon.rotation.y = PI * 0.5 if ix == 0 else -PI * 0.5
			# Three jagged bolts between the pylons, six straight pieces each.
			for i in 18:
				parts.append(_box(live, Vector3.ZERO, Vector3(1.0, 0.045, 0.045), glow, false))
		_:
			_grate(field, w, d, lamp_mat)
			# Faceted shards rise and shrink, pale at the grate, deeper orange above.
			for ix in 3:
				for iz in 3:
					var jet := Node3D.new()
					jet.position = Vector3((ix - 1) * w * 0.32, 0.03, (iz - 1) * d * 0.32)
					live.add_child(jet)
					parts.append(jet)
					for k in 11:
						var shard := MeshInstance3D.new()
						shard.mesh = _flame_shard(k)
						shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						jet.add_child(shard)
	live.visible = false
	_traps.append({"glow": glow, "live": live, "parts": parts, "signal": lamp_mat, "size": area.size, "kind": t.kind, "lever": part(art, "lever"),
		"lamp": _lamp(field, Vector3(0, 1.4, 0), color, 6.0, 0.0)})

## One long grate over three burner pipes: a single object, not a field of plates.
func _grate(field: Node3D, w: float, d: float, lamp_mat: Material) -> void:
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.5, 0.5]:
			_box(field, Vector3(sx * (w - 0.5), 0, sz * (d - 0.5)), Vector3(0.34, 0.12, 0.34), &"trim", false)
			_box(field, Vector3(sx * (w - 0.5), 0.12, sz * (d - 0.5)), Vector3(0.22, 0.05, 0.22), lamp_mat, false)
	_box(field, Vector3.ZERO, Vector3(w - 0.5, 0.022, d - 0.5), &"cable", false)
	for e: float in [-1.0, 1.0]:
		_box(field, Vector3(0, 0, e * (d - 0.5) * 0.5), Vector3(w - 0.3, 0.05, 0.2), &"trim", false)
		_box(field, Vector3(e * (w - 0.5) * 0.5, 0, 0), Vector3(0.2, 0.049, d - 0.5), &"trim", false)
	for iz in 3:
		_box(field, Vector3(0, 0, (iz - 1) * d * 0.32), Vector3(w - 0.7, 0.03, 0.16), &"crane_worn", false)
	var bar := BoxMesh.new()
	bar.size = Vector3(0.06, 0.016, d - 0.7)
	bar.material = ChunkMats.get_mat(&"steel")
	var bars := MultiMesh.new()
	bars.transform_format = MultiMesh.TRANSFORM_3D
	bars.mesh = bar
	bars.instance_count = int((w - 0.7) / 0.3)
	for i in bars.instance_count:
		bars.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3((i - (bars.instance_count - 1) * 0.5) * 0.3, 0.038, 0)))
	var grate := MultiMeshInstance3D.new()
	grate.multimesh = bars
	grate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	field.add_child(grate)

## Thick pipe from the switch along the floor into a valve box at the edge of the danger area, so that switch and trap read as one machine.
func _feed(root: Node3D, area: AABB, field: Node3D, lamp_mat: Material) -> Vector3:
	var half := area.size * 0.5
	var from := field.to_local(root.to_global(Vector3(0, 0, 0.05)))
	var bend := Vector3(clampf(from.x, -half.x, half.x), 0, from.z)
	var end := Vector3(bend.x, 0, clampf(from.z, -half.z, half.z))
	_box(root, Vector3(0, 0, 0.05), Vector3(0.12, 1.05, 0.1), &"crane_yellow", false)
	_box(field, end, Vector3(0.46, 0.26, 0.46), &"trim")
	_box(field, end + Vector3.UP * 0.26, Vector3(0.3, 0.05, 0.3), lamp_mat, false)
	for leg: Array in [[from, bend], [bend, end]]:
		var a: Vector3 = leg[0]
		var b: Vector3 = leg[1]
		if a.distance_to(b) > 0.15:
			_box(field, Vector3((a.x + b.x) * 0.5, 0, (a.z + b.z) * 0.5), Vector3(absf(a.x - b.x) + (0.122 if absf(a.x - b.x) > absf(a.z - b.z) else 0.13), 0.1 if absf(a.x - b.x) > absf(a.z - b.z) else 0.096, absf(a.z - b.z) + (0.126 if absf(a.x - b.x) > absf(a.z - b.z) else 0.118)), &"crane_yellow", false)
	return end

## What the switch controls, as a sign that needs no words: lightning, a block that comes down, a flame. The same one hangs over
## the switch and stands on the valve box of the trap. Bars: [centre, size, turn].
const TRAP_SIGNS := {
	&"arc": [[Vector2(0.005, 0.07), Vector2(0.045, 0.15), -0.6], [Vector2(0.0, 0.0), Vector2(0.12, 0.042), 0.0], [Vector2(-0.005, -0.07), Vector2(0.045, 0.15), -0.6]],
	&"press": [[Vector2(0.0, 0.09), Vector2(0.22, 0.09), 0.0], [Vector2(-0.042, -0.05), Vector2(0.045, 0.15), 0.72], [Vector2(0.042, -0.05), Vector2(0.045, 0.15), -0.72]],
	&"fire": [[Vector2(0.0, 0.0), Vector2(0.08, 0.22), 0.0], [Vector2(-0.062, -0.05), Vector2(0.055, 0.12), 0.32], [Vector2(0.062, -0.035), Vector2(0.055, 0.15), -0.32]],
}
func _trap_sign(parent: Node3D, at: Vector3, kind: StringName) -> void:
	var board := Node3D.new()
	board.position = at
	parent.add_child(board)
	_box(board, Vector3(0, -0.18, 0), Vector3(0.36, 0.36, 0.04), &"cable", false)
	_box(board, Vector3(0, -0.36, 0), Vector3(0.06, 0.2, 0.03), &"trim", false)      # bracket down to the lamp or the valve box
	var tone := _glow(TRAP_COLOR.get(kind, Color.WHITE), 0.7)
	var bits := []
	for bar: Array in TRAP_SIGNS.get(kind, []):
		for side: float in [-1.0, 1.0]:
			bits.append([Vector3(bar[1].x, bar[1].y, 0.014), Transform3D(Basis(Vector3.BACK, float(bar[2]) * side), Vector3(bar[0].x * side, bar[0].y, side * 0.027))])
	_bars(board, bits, tone)

static var _shards := {}
static func _flame_shard(k: int) -> SphereMesh:
	var tone: Color = [Color("ffd7a0"), Color("f0a04b"), Color("e2792f"), Color("c9552c")][k % 4]
	if not _shards.has(tone):
		var mesh := SphereMesh.new()
		mesh.radius = 0.5
		mesh.height = 1.0
		mesh.radial_segments = 5
		mesh.rings = 1
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = tone
		mesh.material = mat
		_shards[tone] = mesh
	return _shards[tone]

# ---- risers ---------------------------------------------------------------------------------------------------------
## The ground breaks: angular slabs lift and chips hop until the arrival comes through.
func warn_riser(at: Vector3) -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_position = at
	for i in 9:
		var slab := _box(root, Vector3.ZERO, Vector3(0.34, 0.07, 0.3) if i < 5 else Vector3(0.12, 0.09, 0.1), &"concrete_dark")
		slab.rotation.y = TAU * i / 5.0 + 0.4
	_warnings.append({"root": root, "t": 0.0})
	Sfx.play_at(self, at, &"panel_rattle", &"impact_metal", 0.05)

# ---- state to picture -----------------------------------------------------------------------------------------------
func refresh() -> void:
	for tag in _tags:
		if is_instance_valid(tag.node) and _match.doors[tag.door].open:
			tag.node.queue_free()
	for p in _perks:
		var on: bool = _match.power or (p.id == &"wind" and _match.crew.seats() == 1)
		p.glow.emission_energy_multiplier = 2.4 if on else 0.0
		p.lamp.light_energy = 1.5 if on else 0.0
	_press_lamp.light_energy = 1.5 if _match.power else 0.0
	_press_glow.emission_energy_multiplier = 0.6 if _match.power else 0.0
	_switch.glow.emission = Color("5cf0a0") if _match.power else Color("ff5a3c")
	_switch.lamp.light_color = Color("ffd8a1") if _match.power else Color("ff7a50")
	for i in _crates.size():
		_crates[i].root.visible = i == int(_match.box.spot)

## Turns a lever or a lid towards `to`. At rest nothing is written: every write moves the node and all below it once more.
static func turn(n: Node3D, to: float, step: float) -> bool:
	var now := n.rotation.x
	if is_equal_approx(now, to):
		return false
	n.rotation.x = move_toward(now, to, step)
	return true

var _ram_moves := false

func animate(dt: float) -> void:
	_age += dt
	turn(_switch.lever, 2.4 if _match.power else -0.35, dt * 7.0)
	tasks.animate(dt)
	_animate_crate(dt)
	_press_left = maxf(0.0, _press_left - dt)
	if _press_left > 0.0 or _ram_moves:
		_ram_moves = _press_left > 0.0
		var ram := part(_press_art, "ram")
		if ram != null:
			if not ram.has_meta(&"rest"):
				ram.set_meta(&"rest", ram.position.y)
			ram.position.y = float(ram.get_meta(&"rest")) - (0.6 * absf(sin(_age * 6.0)) if _press_left > 0.0 else 0.0)
	for i in _traps.size():
		_animate_trap(_traps[i], _match.traps[i], dt)
	for i in range(_warnings.size() - 1, -1, -1):
		var w := _warnings[i]
		w.t += dt
		var lift := minf(1.0, w.t / Rules.TUNE.riser_warning)
		var settle := 1.0 - smoothstep(Rules.TUNE.riser_warning + 0.5, Rules.TUNE.riser_warning + 1.2, w.t)
		for n in w.root.get_child_count():
			var slab := w.root.get_child(n) as Node3D
			var around := Vector3.FORWARD.rotated(Vector3.UP, TAU * n / 5.0 + 0.4)
			var hop := absf(sin(w.t * 11.0 + n * 1.9)) * (0.05 if n < 5 else 0.3) * lift * settle
			slab.position = around * (0.26 + 0.2 * lift + (0.18 if n >= 5 else 0.0)) + Vector3.UP * (hop + 0.02 * settle)
			slab.rotation.x = 0.45 * lift * settle
		if w.t > Rules.TUNE.riser_warning + 1.2:
			w.root.queue_free()
			_warnings.remove_at(i)

func _animate_crate(dt: float) -> void:
	var state: Dictionary = _match.box
	for i in _crates.size():
		var c := _crates[i]
		var here := i == int(state.spot)
		c.root.visible = here
		if not here:
			if c.root.position.y != 0.0 or c.lid.rotation.x != 0.0:
				c.root.position.y = 0.0
				c.lid.rotation.x = 0.0
			continue
		var busy: bool = state.state in [1, 2]
		turn(c.lid, -1.75 if busy or state.state == 3 else 0.0, dt * 5.0)
		if state.state == 1:
			# The tray flips through the pool, slower towards the end. An empty crate shows nothing at the end.
			var left: float = Rules.TUNE.box_roll - state.t
			var step := int(state.t * lerpf(4.0, 11.0, clampf(left / Rules.TUNE.box_roll, 0.0, 1.0)))
			var shown := (step * 7 + 3) % Rules.BOX_POOL.size()
			_show_tray(c, (int(state.gun) if left < 0.25 else shown))
			c.tray.position.y = move_toward(c.tray.position.y, 1.15, dt * 0.9)
		elif state.state == 2:
			_show_tray(c, int(state.gun))
			c.tray.position.y = lerpf(1.15, 0.7, clampf(state.t / Rules.TUNE.box_claim, 0.0, 1.0))
		else:
			_show_tray(c, -1)
			c.tray.position.y = 0.6
		c.root.position.y = 5.0 * pow(clampf(state.t / Rules.TUNE.box_move, 0.0, 1.0), 3.0) if state.state == 3 else 0.0
		if is_instance_valid(_tray_model):
			_tray_model.get_parent().rotation.y = sin(_age * 0.9) * 0.16

func _animate_trap(t: Dictionary, state: Dictionary, dt: float) -> void:
	var on: bool = state.left > 0.0
	var ready: bool = _match.power and not on and state.cool <= 0.0
	# Lever, ram and lamps are at rest a second after the last change. Until the next one there is nothing to write.
	var now := [on, ready, _match.power]
	t.still = float(t.get("still", 0.0)) + dt if t.get("was") == now else 0.0
	t.was = now
	if not on and t.still > 1.0:
		return
	t.glow.emission_energy_multiplier = 2.4 if on else (1.2 if ready else 0.1)
	t.live.visible = on
	var tone: Color = SIGNAL.off if not _match.power else (SIGNAL.on if on else (SIGNAL.ready if ready else SIGNAL.cool))
	if t.signal.emission != tone:
		t.signal.emission = tone
		t.signal.albedo_color = tone.darkened(0.35)
		t.signal.emission_energy_multiplier = 1.7 if _match.power else 0.1
	if t.lever != null:
		t.lever.rotation.x = move_toward(t.lever.rotation.x, 1.1 if on else 0.0, dt * 7.0)
	t.lamp.light_energy = 0.0
	if t.has("rams"):
		for i in t.parts.size():
			var beat := fmod(_age + i * 0.6, 1.2) / 1.2
			var drop := smoothstep(0.0, 0.14, beat) - smoothstep(0.4, 1.0, beat) if on else 0.0
			t.parts[i].position.y = move_toward(t.parts[i].position.y, lerpf(2.24, 0.05, drop), dt * 24.0)
		return
	if t.kind == &"press":
		var slab: Node3D = t.parts[0]
		var phase := fmod(_age, 1.2) / 1.2
		var y: float = t.size.y
		if on:
			y = lerpf(t.size.y, 0.05, smoothstep(0.0, 0.18, phase) - smoothstep(0.4, 1.0, phase))
		slab.position.y = move_toward(slab.position.y, y, dt * 22.0)
		return
	if not on:
		return
	var calm := bool(FxQuality.read_setting(&"flash_reduction"))
	t.lamp.light_energy = 1.8 if calm else 1.7 + 0.5 * sin(_age * 31.0) * sin(_age * 17.0)
	if t.kind == &"arc":
		# New bolt shape about 14 times a second, 3 with reduced flashes.
		var beat := int(_age * (3.0 if calm else 14.0))
		if t.get("beat", -1) == beat:
			return
		t.beat = beat
		var half: float = t.size.x * 0.5 - 0.2
		for bolt in 3:
			var from := Vector3(-half, 0.75 + bolt * 0.55, 0)
			var last := from
			for i in 6:
				var next := Vector3(lerpf(-half, half, (i + 1) / 6.0), from.y, 0)
				if i < 5:
					next += Vector3(0, float(posmod(hash([beat, bolt, i]), 100)) / 100.0 - 0.5, float(posmod(hash([beat, i, bolt, 7]), 100)) / 100.0 - 0.5) * 0.7
				var piece: Node3D = t.parts[bolt * 6 + i]
				piece.transform = Transform3D(Basis.looking_at(next - last, Vector3.UP) * Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(last.distance_to(next), 1, 1)), (last + next) * 0.5)
				last = next
		return
	for i in t.parts.size():
		var jet: Node3D = t.parts[i]
		var flicker := sin(_age * (3.0 if calm else 15.0) + i * 2.1)
		for k in jet.get_child_count():
			var shard := jet.get_child(k) as MeshInstance3D
			var rise := fposmod(_age * (0.7 if calm else 1.5) + k / 11.0 + i * 0.37, 1.0)
			shard.mesh = _flame_shard(clampi(int(rise * 4.6), 0, 3))
			var girth := (0.17 + 0.07 * sin(k * 2.3 + i)) * (1.0 - rise * rise) * (0.6 + minf(rise * 5.0, 1.0) * 0.4)
			shard.position = Vector3(sin(k * 2.4 + i) * 0.17 * (1.0 - rise * 0.5), 0.1 + rise * 1.35, cos(k * 2.4 + i) * 0.17 * (1.0 - rise * 0.5))
			shard.scale = Vector3(girth, girth * 2.1, girth) * 2.0
			shard.rotation = Vector3(flicker * 0.12, _age * 1.7 + k, 0)
