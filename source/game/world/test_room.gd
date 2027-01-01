extends Node3D
## Industrial test room (~40x40 m), built at load. Tall walls carry group "wallrun" (wallrun + walljump surfaces).

const DUMMY := preload("res://game/world/dummy.tscn")
const SIZE := 40.0
const WALL_H := 8.0

const STARVE_TIME := 2.0
const TRAINING_META := &"training_mode"   ## SceneTree meta: set when the player chose Training (title_screen / ui_root)
var _starved := 0.0
var _kit: ChunkBase

func _ready() -> void:
	ChunkMats.warm()
	_kit = ChunkBase.new()
	var half := SIZE * 0.5
	_box("Floor", Vector3(0, -0.5, 0), Vector3(SIZE, 1.0, SIZE))
	# perimeter walls (wallrun surfaces)
	_box("WallN", Vector3(0, WALL_H * 0.5, -half - 0.5), Vector3(SIZE + 2, WALL_H, 1), true)
	_box("WallS", Vector3(0, WALL_H * 0.5, half + 0.5), Vector3(SIZE + 2, WALL_H, 1), true)
	_box("WallE", Vector3(half + 0.5, WALL_H * 0.5, 0), Vector3(1, WALL_H, SIZE), true)
	_box("WallW", Vector3(-half - 0.5, WALL_H * 0.5, 0), Vector3(1, WALL_H, SIZE), true)
	# interior wallrun wall
	_box("RunWall", Vector3(-6, 2.5, 4), Vector3(0.5, 5, 14), true)
	# wallrun sandbox: a 4 m corridor (RunWall + RunWallW) for walljump chains, two long walls with a 2.5 m gap on the east side
	_box("RunWallW", Vector3(-10.5, 2.5, 4), Vector3(0.5, 5, 10), true)
	_box("RunWallE1", Vector3(17, 2.5, 2), Vector3(0.5, 5, 8), true)
	_box("RunWallE2", Vector3(17, 2.5, 12.5), Vector3(0.5, 5, 8), true)
	# mantle sandbox: ledges 1.5 m, 1.9 m (mantle from the ground), 2.3 m (jump + mantle), 4.0 m (too high), low vault block 0.8 m
	_box("Ledge1", Vector3(6, 0.75, 14), Vector3(3, 1.5, 2))
	_box("Ledge2", Vector3(10, 0.95, 14), Vector3(3, 1.9, 2))
	_box("Ledge3", Vector3(14, 1.15, 14), Vector3(3, 2.3, 2))
	_box("Ledge4", Vector3(-14, 2.0, 17), Vector3(3, 4.0, 2))
	_ramp("SlideRamp", Vector3(-17, 0.0, 17.0), Vector3(-17, 2.5, 7.0), 3.0)   # 14 deg: slide downhill toward +Z
	_box("VaultBlock", Vector3(-8, 0.4, 16), Vector3(3, 0.8, 0.6))
	# cover boxes
	_box("Cover1", Vector3(4, 0.6, 6), Vector3(2.5, 1.2, 1.0))
	_box("Cover2", Vector3(-3, 0.9, -2), Vector3(1.5, 1.8, 1.5))
	_box("Cover3", Vector3(9, 0.5, -3), Vector3(3.0, 1.0, 1.0))
	_box("Cover4", Vector3(-10, 0.6, -8), Vector3(1.2, 1.2, 4.0))
	_box("Cover5", Vector3(0, 0.45, -10), Vector3(2.0, 0.9, 2.0))
	_box("Cover6", Vector3(13, 1.0, 8), Vector3(1.0, 2.0, 5.0))
	# raised platform (2 m) NE with a ramp
	_box("Platform", Vector3(14, 1.0, -14), Vector3(10, 2.0, 8))
	_ramp("Ramp", Vector3(14, 0.0, -4.0), Vector3(14, 2.0, -10.0), 4.0)
	# grapple sandbox: high beam between two pillars (swing from it), an overhang to swing under, a 10 m gap between two towers
	_box("GrapplePillarW", Vector3(-3, 5.2, 0), Vector3(1, 10.4, 1))
	_box("GrapplePillarE", Vector3(9, 5.2, 0), Vector3(1, 10.4, 1))
	_box("GrappleBeam", Vector3(3, 10.7, 0), Vector3(13, 0.6, 0.6))
	_box("GrappleOverhang", Vector3(-12, 6.5, -17.5), Vector3(10, 0.6, 5))
	_box("GapTowerA", Vector3(-18, 1.5, -10), Vector3(3, 3, 4))
	_box("GapTowerB", Vector3(-18, 1.5, 4), Vector3(3, 3, 4))
	_box("GapPostA", Vector3(-18, 6, -10), Vector3(0.8, 6, 0.8))
	_box("GapPostB", Vector3(-18, 6, 4), Vector3(0.8, 6, 0.8))
	_box("GapBeam", Vector3(-18, 9.25, -3), Vector3(0.8, 0.5, 15))
	# combat sandbox: spike wall on the north wall (kick / lash a dummy into it), two chained explosive barrels, lashable crates
	var spikes := Hazard.new()
	spikes.name = "SpikeWall"
	spikes.hazard_type = "spikes"
	spikes.size = Vector3(8.0, 3.2, 0.9)
	spikes.position = Vector3(2, 1.6, -19.6)
	add_child(spikes)
	for bp in [Vector3(7.0, 0.55, -6.0), Vector3(8.15, 0.55, -6.0), Vector3(-2.0, 0.55, -12.5)]:
		var b := ExplosiveBarrel.new()
		b.name = "Barrel%d" % get_child_count()
		b.position = bp
		add_child(b)
	for cp in [Vector3(-6.0, 0.4, -6.0), Vector3(-7.2, 0.4, -6.0)]:
		var c := LashableProp.new()
		c.name = "Crate%d" % get_child_count()
		c.position = cp
		add_child(c)
	# target dummies
	var spots := [Vector3(-4, 0, -14), Vector3(2, 0, -16), Vector3(8, 0, -12), Vector3(-14, 0, -4), Vector3(-12, 0, 10), Vector3(14, 2, -14)]
	var i := 0
	for p in spots:
		var d := DUMMY.instantiate() as Node3D
		d.name = "Dummy%d" % i
		d.position = p
		d.rotation.y = atan2(-p.x, 15.0 - p.z)
		add_child(d)
		i += 1
	preload("res://game/world/industrial.gd").new().finish(self, SIZE, SIZE, WALL_H)
	_fit_range()
	var net := get_node_or_null("/root/Net")
	if net != null and net.active:
		var maps := preload("res://game/world/online_maps.gd")
		var map := int(net.options.get("map", 0))
		maps.build(self, map if map != 0 else maps.RING)
	FallGuard.add_clip_box(self, AABB(Vector3(-SIZE * 0.5, -1.0, -SIZE * 0.5), Vector3(SIZE, 16.0, SIZE)))
	_attach_fall_guard.call_deferred()
	# aim-trainer layer only in the real Training mode (title "Training" / `--training` / pause "switch room" set the tree meta);
	# smokes and tools that load main.tscn directly keep the fixed Dummy* nodes
	if get_tree().has_meta(TRAINING_META):
		var tr := preload("res://game/modes/training_range.gd").new() as Node3D
		tr.name = "TrainingRange"
		tr.add_to_group(&"training_range")
		add_child(tr)
	if net != null and net.active:   # multiplayer: the local player lives in the parent scene (main.tscn); the net layer spawns the others
		var host_scene := get_parent()
		net.world_ready.call_deferred(host_scene, host_scene.get_node_or_null("Player"), "test_room")

## Anti-softlock: with no rounds left anywhere, no drop on the floor and nothing to kill, a single starter drop appears near the spawn.
func _physics_process(dt: float) -> void:
	var holder: WeaponHolder = null
	for p in get_tree().get_nodes_in_group(&"player"):
		holder = p.get("weapon_holder")
	if holder == null or holder.total_ammo() > 0 or not get_tree().get_nodes_in_group(&"ammo_drop").is_empty():
		_starved = 0.0
		return
	_starved += dt
	if _starved >= STARVE_TIME:
		_starved = 0.0
		var d := AmmoDrop.new()
		d.name = "AmmoDropStarter"
		add_child(d)
		d.global_position = Vector3(0, 0.05, 12)

func _body(node_name: String, xf: Transform3D, size: Vector3, wallrun: bool) -> void:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.collision_layer = 1
	sb.transform = xf
	if wallrun:
		sb.add_to_group("wallrun")
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	if node_name.begins_with("Cover"):
		sb.add_to_group(&"metal_floor")
		_cover(node_name, xf.origin - Vector3.UP * size.y * 0.5, size)
	else:
		mi.mesh = mesh
	sb.add_child(mi)
	add_child(sb)

func _box(node_name: String, pos: Vector3, size: Vector3, wallrun := false) -> void:
	_body(node_name, Transform3D(Basis.IDENTITY, pos), size, wallrun)

func _ramp(node_name: String, from: Vector3, to: Vector3, width: float) -> void:
	var dir := to - from
	var len := dir.length()
	var b := Basis.looking_at(dir.normalized(), Vector3.UP)
	var thick := 0.4
	var center := (from + to) * 0.5 - b.y * (thick * 0.5)
	_body(node_name, Transform3D(b, center), Vector3(width, thick, len), false)

func _attach_fall_guard() -> void:
	for p in get_tree().get_nodes_in_group(&"player"):
		if p is CharacterBody3D:
			FallGuard.attach(self, p as CharacterBody3D)
			return

# Keep the original movement-test collision envelopes and pack them with matching props.
func _cover(id: String, base: Vector3, size: Vector3) -> void:
	var sideways := size.z > size.x
	var pieces := 1
	var prop := &"pallet_boxes"
	match id:
		"Cover1":
			prop = &"ibc_tote"
			pieces = 2
		"Cover3":
			prop = &"tool_chest"
			pieces = 2
		"Cover4":
			prop = &"pallet_drums"
			pieces = 3
		"Cover5":
			for z in [-0.5, 0.5]:
				ChunkDress.kit(_kit, &"crate_wood_long", base + Vector3(0, 0, z), Vector3(2, 0.9, 1))
			return
		"Cover6":
			prop = &"electrical_cabinet_wide"
			pieces = 4
	var step := Vector3(0, 0, size.z / pieces) if sideways else Vector3(size.x / pieces, 0, 0)
	var unit := size - step * (pieces - 1)
	for i in pieces:
		ChunkDress.kit(_kit, prop, base + step * (i - (pieces - 1) * 0.5), unit, sideways)

func _stencil(text: String, at: Vector3, height: float, floor_mark := false, yaw := 0.0) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = UiStyle.head_font()
	label.font_size = 128
	label.pixel_size = height / 96.0
	label.outline_size = 0
	label.modulate = Color("c9c7b9")
	label.position = at
	label.rotation.x = -PI * 0.5 if floor_mark else 0.0
	label.rotation.y = yaw
	label.shaded = true
	label.double_sided = false
	_kit.add_child(label)

func _fit_range() -> void:
	_kit.name = "RangeFixtures"
	# Spaced acoustic baffles, with a clamped steel header and lit bay identifiers.
	for i in 8:
		var x := -17.5 + 5.0 * i
		for j in 10:
			_kit.vbox(Vector3(x + (j - 4.5) * 0.47, 0, -19.94), Vector3(0.44, 4.6, 0.12), &"rubber")
		_kit.vbox(Vector3(x, 4.6, -19.9), Vector3(4.78, 1.65, 0.2), &"paint_blue")
		_kit.vbox(Vector3(x, 6.25, -19.84), Vector3(4.8, 0.12, 0.32), &"trim")
		_kit.vbox(Vector3(x, 6.22, -19.69), Vector3(1.65, 0.035, 0.12), &"lamp_warm")
		_stencil("%02d" % (i + 1), Vector3(x, 5.43, -19.79), 1.0)
	ChunkDress.conduit(_kit, Vector3(-20, 6.62, -19.86), Vector3(20, 6.62, -19.86), 0.055)
	for side in [-1, 1]:
		ChunkDress.side_wall(_kit, side * 20.0, -side, -20.0, 20.0, 0, 8, &"paint_blue", 1.4, 5.0)
		# Utility lines sit above the wallrun surface on brackets at every structural bay.
		var px: float = side * 19.55
		ChunkDress.pipe_collars(_kit, Vector3(px, 8.44, -20.54), Vector3(px, 8.44, 20.54), 0.2, &"rust", 4.8)
		ChunkDress.pipe_collars(_kit, Vector3(px, 8.95, -20.54), Vector3(px, 8.95, 20.54), 0.12, &"steel_light", 4.8)
		for z in range(-20, 21, 5):
			_kit.vbox(Vector3(side * 19.63, 8.14, z), Vector3(0.82, 0.12, 0.14), &"trim")
			_kit.vbox(Vector3(side * 19.8, 8.19, z), Vector3(0.12, 0.96, 0.08), &"trim")
		# Flush paint stays clear of the capsule in both wallrun lanes.
		var wx: float = -6.0 + side * 0.255
		_kit.vbox(Vector3(wx, 2.45, 4), Vector3(0.01, 1.22, 14), &"paint_blue")
		_stencil("WALL RUN", Vector3(wx + side * 0.012, 3.06, 5.3), 0.74, false, side * PI * 0.5)
		for z in [0.0, 0.8, 1.6]:
			for dy in [-0.32, 0.32]:
				_kit.vbar(Vector3(wx + side * 0.012, 3.06, z), Vector3(wx + side * 0.012, 3.06 + dy, z + 0.42), 0.01, &"paint_white", 0.12)
		for z in range(-15, 16, 5):
			_kit.vbox(Vector3(side * 2.0, 0.003, z), Vector3(1.15, 0.004, 0.1), &"paint_white")
	# The start marker is the firing line. Distances are measured along the centre strip.
	_kit.vbox(Vector3(0, 0.004, 15), Vector3(5.2, 0.004, 0.14), &"hazard")
	for dist in range(5, 31, 5):
		_stencil("%d M" % dist, Vector3(-1.65 if dist == 25 else 0.0, 0.013, 15 - dist + 0.53), 0.48, true)
	for x in [-3.0, 9.0]:
		for y in [0.14, 1.64, 9.4]:
			_kit.vbox(Vector3(x, y, 0), Vector3(1.045, 0.32, 1.045), &"hazard" if y < 1.0 else &"trim")
		for side in [-1, 1]:
			_kit.vbox(Vector3(x + side * 0.48, 0.5, 0), Vector3(0.09, 1.1, 1.06), &"trim")
	# Both overhangs need actual support.
	for x in [-16.4, -12.0, -7.6]:
		_kit.vbar(Vector3(x, 6.8, -15.0), Vector3(x, 13.85, -15.0), 0.095, &"steel")
	for x in [-18.25, -15.75]:
		_kit.vbar(Vector3(x, 0, 7.15), Vector3(x, 2.25, 7.15), 0.18, &"steel")
	# The roof stays open over the middle only: one pool of sun on the range instead of stripes over everything.
	for z in range(-20, 21, 5):
		if z < 5 or z > 15:
			_kit.vbox(Vector3(0, 15.24, z), Vector3(41, 0.2, 1.9), &"roof_dark")
		else:
			_kit.vbox(Vector3(-17.0, 15.24, z), Vector3(7, 0.2, 1.9), &"roof_dark")
			_kit.vbox(Vector3(9.0, 15.24, z), Vector3(23, 0.2, 1.9), &"roof_dark")
	_kit.build_static()
	add_child(_kit)
	for corner: Vector3 in [Vector3(-13, 6.5, -13), Vector3(13, 6.5, -13), Vector3(-13, 6.5, 13), Vector3(13, 6.5, 13)]:
		var wash := OmniLight3D.new()
		wash.position = corner
		wash.light_color = Color("cfe6ee")
		wash.light_energy = 2.2
		wash.omni_range = 14.0
		_kit.add_child(wash)
	# Pools of warm light below the existing hanging lamps.
	for z in [-10, 10]:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, 10.1, z)
		lamp.light_color = Color("ffd8a1")
		lamp.light_energy = 3.2
		lamp.omni_range = 16.0
		add_child(lamp)
