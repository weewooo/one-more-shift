extends RefCounted
## Looks of the special zombies, for solo, host and guest. Everything hangs on the bones, so it follows every pose and falls
## with the body. Numbers and behaviour: survival_rules.gd and survival_match.gd. Design: Astra, 2026-12-29.
## Metas that begin with net_ stay on this PC: the guest dresses his own copies.
## Crawler: pale fins over a dark back. Bloater: a pear of three sacs. Screamer: tall and thin, a split collar that opens.
const Rules := preload("res://game/modes/survival_rules.gd")

const BONE := Color("c4bca2")
const BACK := Color("393950")
const PLUM := Color("805068")
const SKIN := Color("d49a85")
const SEAM := Color("442d46")
const CHALK := Color("d6cdb8")
const CORAL := Color("d66a60")
const EYES := Color("ff8269")
const PALE := Color("dfe6ff")
const FOLDED := -0.16                ## rad, petals lean over the head
const UNFOLDED := 1.12

static var _paint: StandardMaterial3D
static var _meshes := {}
static var _eyes := {}

## Before the zombie enters the tree: which body it wears.
static func prepare(unit: Node3D, kind: int) -> void:
	match kind:
		Rules.Kind.BLOATER:
			unit.set_meta(&"infected_body", "elite_bloat")
			unit.set_meta(&"infected_look", 1)
		Rules.Kind.SCREAMER:
			unit.set_meta(&"infected_body", "elite_lean")
			unit.set_meta(&"infected_look", 4)

## Once it stands in the tree. Safe to repeat.
static func dress(unit: Node3D, kind: int) -> void:
	if unit.has_meta(&"net_dressed"):
		return
	unit.set_meta(&"net_dressed", true)
	match kind:
		Rules.Kind.CRAWLER:
			var back := _socket(unit, "Spine2", Vector3(0, 0.02, 0.13))
			if back == null:
				return
			_part(back, "back", Transform3D.IDENTITY)
			for side: float in [-1.0, 1.0]:
				_part(back, "fin", Transform3D(Basis(Vector3.UP, side * 0.32) * Basis(Vector3.FORWARD, side * -0.2), Vector3(side * 0.13, 0.03, 0.02)))
		Rules.Kind.BLOATER:
			var sacs: Array = []
			for spec: Array in [["Spine", Vector3(0.0, 0.03, -0.17), 0.37], ["Spine1", Vector3(0.23, 0.02, -0.04), 0.27], ["Spine1", Vector3(-0.23, -0.02, -0.02), 0.29]]:
				var at := _socket(unit, spec[0], spec[1])
				if at == null:
					continue
				var sac := _part(at, "sac", Transform3D(Basis.from_scale(Vector3(1.0, 1.08, 0.94) * float(spec[2])), Vector3.ZERO))
				sac.set_meta(&"size", sac.scale)
				sacs.append(sac)
				_hit_ball(at, unit, float(spec[2]) * 0.92)
			unit.set_meta(&"net_sacs", sacs)
		Rules.Kind.SCREAMER:
			var neck := _socket(unit, "Neck", Vector3(0, 0.0, 0.01))
			if neck == null:
				return
			var petals: Array = []
			for i in 4:
				var hinge := Node3D.new()
				neck.add_child(hinge)
				hinge.basis = Basis(Vector3.UP, PI * (0.25 + 0.5 * i))
				var leaf := Node3D.new()
				leaf.position = Vector3(0, 0, 0.105)
				hinge.add_child(leaf)
				_part(leaf, "petal", Transform3D.IDENTITY)
				petals.append(leaf)
			unit.set_meta(&"net_petals", petals)
			collar(unit, 0.0)

## Collar of the screamer, 0 folded, 1 wide open.
static func collar(unit: Node3D, open: float) -> void:
	for leaf: Variant in unit.get_meta(&"net_petals", []):
		if is_instance_valid(leaf):
			leaf.rotation.x = lerpf(FOLDED, UNFOLDED, open)

## Sacs of the bloater: 1 as it walks, 1.45 right before it bursts, 0 afterwards.
static func swell(unit: Node3D, size: float) -> void:
	for sac: Variant in unit.get_meta(&"net_sacs", []):
		if is_instance_valid(sac):
			sac.visible = size > 0.0
			sac.scale = (sac.get_meta(&"size") as Vector3) * maxf(size, 0.01)

## Two lit facets in the face. `tone` alpha 0 = none. Zombies under a scream burn orange, in a blackout they show pale.
static func eyes(unit: Node3D, tone: Color) -> void:
	var pair := unit.get_meta(&"net_eyes", null) as Node3D if unit.has_meta(&"net_eyes") else null
	if pair == null:
		if tone.a <= 0.0:
			return
		pair = _socket(unit, "Head", Vector3(0, 0.085, -0.108))
		if pair == null:
			return
		for side: float in [-1.0, 1.0]:
			var mi := MeshInstance3D.new()
			mi.mesh = _mesh("eye")
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position.x = side * 0.034
			pair.add_child(mi)
		unit.set_meta(&"net_eyes", pair)
	# Asked for every zombie in every tick, but the light only has these few steps.
	var step := Color(tone, ceilf(tone.a * 4.0))
	if pair.has_meta(&"tone") and pair.get_meta(&"tone") == step:
		return
	pair.set_meta(&"tone", step)
	pair.visible = tone.a > 0.0
	if pair.visible:
		for mi: MeshInstance3D in pair.get_children():
			mi.material_override = _eye(tone)
			mi.scale = Vector3.ONE * (1.4 if tone == PALE else 1.0)      # in the dark they are all one sees from far away

static func _eye(tone: Color) -> StandardMaterial3D:
	var key := tone.to_html(false) + str(ceili(tone.a * 4.0))
	if not _eyes.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(tone, 1.0).darkened(0.3)
		m.emission_enabled = true
		m.emission = Color(tone, 1.0)
		m.emission_energy_multiplier = 3.0 * ceili(tone.a * 4.0) / 4.0
		_eyes[key] = m
	return _eyes[key]

## A place on a bone whose axes are those of the body: x to its right, y up, -z ahead. `at` in metres from the joint.
static func _socket(unit: Node3D, bone: String, at: Vector3) -> Node3D:
	var skeleton: Skeleton3D = unit.skeleton
	var index := skeleton.find_bone(EnemyRig.P + bone)
	if index < 0:
		return null
	var hold := BoneAttachment3D.new()
	hold.bone_name = EnemyRig.P + bone
	skeleton.add_child(hold)
	var place := Node3D.new()
	# The rig may be scaled and turned: undo both in the rest pose, so that sizes are real metres.
	var rest := skeleton.global_transform * skeleton.get_bone_global_rest(index)
	var axes := unit.global_basis.orthonormalized()
	place.transform = rest.affine_inverse() * Transform3D(axes, rest.origin + axes * at)
	hold.add_child(place)
	return place

static func _part(parent: Node3D, shape: String, at: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(shape)
	mi.transform = at
	parent.add_child(mi)
	return mi

## The belly sticks out of the body's own hit zones. A shot that lands on it counts as one in the trunk.
static func _hit_ball(parent: Node3D, unit: Node3D, radius: float) -> void:
	var box := Hitbox.new()
	box.damageable = unit.damageable
	var cs := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = radius
	cs.shape = ball
	box.add_child(cs)
	parent.get_parent().add_child(box)       # directly under the bone, so a hit knows which one it was
	box.transform = parent.transform
	box.add_to_group(&"aim_target")

# ---- shapes ---------------------------------------------------------------------------------------------------------
static func _mesh(shape: String) -> ArrayMesh:
	if not _meshes.has(shape):
		if _paint == null:
			_paint = StandardMaterial3D.new()
			_paint.vertex_color_use_as_albedo = true
			_paint.vertex_color_is_srgb = true
			_paint.roughness = 0.75
			_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		match shape:
			"fin": _fin(st)
			"back": _back(st)
			"sac": _sac(st)
			"petal": _petal(st)
			"eye": _slab(st, [Vector2(-0.024, 0.006), Vector2(0.0, 0.015), Vector2(0.024, 0.004), Vector2(0.0, -0.013)], 0.012, Color.WHITE, Color.WHITE)
		st.generate_normals()
		st.set_material(_paint)
		_meshes[shape] = st.commit()
	return _meshes[shape]

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tone: Color) -> void:
	for p: Vector3 in [a, b, c]:
		st.set_color(tone)
		st.set_smooth_group(-1)
		st.add_vertex(p)

## Flat plate from an outline in x and y, `deep` thick along z, front (-z) and back in their own colours.
static func _slab(st: SurfaceTool, outline: Array, deep: float, front: Color, behind: Color, bend := Callable()) -> void:
	var at := func(p: Vector2, z: float) -> Vector3:
		return Vector3(p.x, p.y, z + (float(bend.call(p)) if bend.is_valid() else 0.0))
	var mid := Vector2.ZERO
	for p: Vector2 in outline:
		mid += p / outline.size()
	for i in outline.size():
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[(i + 1) % outline.size()]
		_tri(st, at.call(mid, -deep * 0.5), at.call(a, -deep * 0.5), at.call(b, -deep * 0.5), front)
		_tri(st, at.call(mid, deep * 0.5), at.call(b, deep * 0.5), at.call(a, deep * 0.5), behind)
		_tri(st, at.call(a, -deep * 0.5), at.call(a, deep * 0.5), at.call(b, deep * 0.5), behind)
		_tri(st, at.call(a, -deep * 0.5), at.call(b, deep * 0.5), at.call(b, -deep * 0.5), behind)

## Shoulder blade, 0.32 along the back and 0.46 out of it. It lies in the y-z plane: on a crawling body +z points at the sky.
static func _fin(st: SurfaceTool) -> void:
	var side := SurfaceTool.new()
	side.begin(Mesh.PRIMITIVE_TRIANGLES)
	side.set_smooth_group(-1)
	_slab(side, [Vector2(0.0, -0.16), Vector2(0.18, -0.13), Vector2(0.40, 0.02), Vector2(0.46, 0.16), Vector2(0.30, 0.17), Vector2(0.0, 0.16)], 0.045, BONE, BONE.darkened(0.16))
	st.append_from(side.commit(), 0, Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3.ZERO))

static func _back(st: SurfaceTool) -> void:
	_slab(st, [Vector2(-0.12, -0.3), Vector2(0.12, -0.3), Vector2(0.24, 0.0), Vector2(0.2, 0.17), Vector2(-0.2, 0.17), Vector2(-0.24, 0.0)], 0.07, BACK, BACK,
			func(p: Vector2) -> float: return -absf(p.x) * 0.34)

## Unit ball of flat facets: plum below, stretched pale skin where it bulges, dark seams between.
static func _sac(st: SurfaceTool) -> void:
	const AROUND := 9
	const DOWN := 5
	var at := func(i: int, j: int) -> Vector3:
		var v := PI * j / DOWN
		var u := TAU * (i + 0.5 * (j % 2)) / AROUND
		var r := 1.0 + 0.06 * sin(i * 2.4 + j * 1.7)
		return Vector3(sin(u) * sin(v), cos(v), -cos(u) * sin(v)) * r
	for j in DOWN:
		for i in AROUND:
			var a: Vector3 = at.call(i, j)
			var b: Vector3 = at.call(i + 1, j)
			var c: Vector3 = at.call(i, j + 1)
			var d: Vector3 = at.call(i + 1, j + 1)
			var pick := (i * 3 + j * 5) % 7
			var tone := SKIN if pick in [0, 3] and j in [1, 2, 3] else (SEAM if pick == 5 else PLUM.lightened(0.05 * (pick % 3)))
			if j > 0:
				_tri(st, a, b, c if j % 2 == 0 else d, tone)
			if j < DOWN - 1:
				_tri(st, b if j % 2 == 0 else a, d, c, tone)

## Leaf of the collar, 0.55 m, hinge at the bottom, outside +z.
static func _petal(st: SurfaceTool) -> void:
	_slab(st, [Vector2(-0.06, 0.0), Vector2(0.06, 0.0), Vector2(0.155, 0.22), Vector2(0.13, 0.42), Vector2(0.03, 0.55), Vector2(-0.05, 0.5), Vector2(-0.15, 0.36), Vector2(-0.145, 0.2)], 0.02,
			CORAL, CHALK, func(p: Vector2) -> float: return 0.09 * sin(clampf(p.y / 0.55, 0.0, 1.0) * PI) - absf(p.x) * 0.45)
