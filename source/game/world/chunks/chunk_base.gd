class_name ChunkBase
extends Node3D
## Base of every graybox chunk scene. Subclasses implement `_layout()` using the helpers below (boxes merge into one mesh per
## material, collision lives in two bodies: "Solid" and "WallrunSolid" (group wallrun)). `build_static()` is thread-safe
## (nodes are only created, never added to the tree); `build_dynamic()` adds the small interactive set (glass, shutters,
## fixtures, barrels) on the main thread and `clear_dynamic()` removes it so pooled chunks come back clean.

@export var chunk_id: StringName = &""
@export var variant := ""

const ShadowMesh := preload("res://game/fx/shadow_mesh.gd")
const LOOSE := "res://game/world/props/loose_fill.gd"      ## things to kick, last of all, on the finished room
const Picture := preload("res://game/world/room_picture.gd")
const DOOR_W := 3.0
const DOOR_H := 3.5

var built := false
var bare := false                     ## the room has a file in chunks/places/ that replaces its loose goods and guide lines
var def_data := {}                    ## filled by _layout via helpers
var _ent: Array = []
var _ext: Array = []
var _slots: Array = []
var _covers := PackedVector3Array()
var _anchors := PackedVector3Array()
var _hazards: Array = []
var _alts := PackedStringArray()
var _wallrun_n := 0
var _meshes := {}                     ## key -> {v, n, i} and optional uv
var _solid: StaticBody3D
var _wall: StaticBody3D
var _dyn_specs: Array = []            ## [{kind, ...}] instantiated by build_dynamic
var _dyn: Node3D
var _dyn_i := 0                       ## next spec to build (budgeted build)
var _dyn_state := 0                   ## 0 idle, 1 building, 2 finished
var bounds := AABB()
var _sky := {}                        ## {ground_y, x_in} visual skyline backdrop (outdoor chunks)
var _nav_v := PackedVector3Array()    ## collision triangles (chunk space) for the shared navmesh bake
var _cols: Array = []                 ## [inverse xf, half size] of every collision box (marker validation, chunk space)
var stair_runs: Array = []            ## [{a, b, width}] chunk-space stair flights (QA: tests/smoke_stairs walks every one)
var _kits: Array = []                 ## [{model, id}] dressed prop models, validated against walls after _layout (GP-WLD)
var _prop_cols := {}                  ## _cols index -> true for cover boxes (props, not structure)
var _openings: Array = []             ## [middle of the threshold, along x, width] of every door in a wall: loose_fill.gd keeps them free
var _backfill: Array = []             ## AABBs of collision-only slabs under bottom-level floors (no tunnelling through thin ground)
var _picture := Picture.new()          ## what is drawn here, for bullets
## Checks only (tests/qa_clean.gd): remember which line of code drew what. Off in the game.
static var tracing := false
var door_marks: Array = []              ## [middle of the threshold, along x, width, height] of every wall opening. Wall trim keeps out of them
var skipped_kits := PackedStringArray()   ## kit props removed because they could not be moved out of a wall

# ---- subclass API -------------------------------------------------------------------------------------------------
func _layout() -> void:
	pass

func set_bounds(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
	bounds = AABB(Vector3(x0, y0, z0), Vector3(x1 - x0, y1 - y0, z1 - z0))

func entry(pos: Vector3, type: StringName = ConnectorDef.DOOR) -> void:
	_ent.append(ConnectorDef.make(type, true, pos, Vector3(0, 0, 1)))

func exit_(pos: Vector3, facing := Vector3(0, 0, -1), type: StringName = ConnectorDef.DOOR) -> void:
	_ext.append(ConnectorDef.make(type, false, pos, facing))

## Green lamps belong to the ways out only.
func is_way_in(foot: Vector3) -> bool:
	for e: ConnectorDef in _ent:
		if e.pos.distance_to(foot) < 1.6:
			return true
	return false

func slot(pos: Vector3, role: StringName = &"ground") -> void:
	_slots.append({"pos": pos, "role": role})

func alt(name_: String) -> void:
	if not _alts.has(name_):
		_alts.append(name_)

const HAZARD_SCENES := {
	&"electric": "res://game/world/hazards/fuse_cabinet.tscn",
	&"electric_closed": "res://game/world/hazards/fuse_cabinet_closed.tscn",
	&"live_wire": "res://game/world/hazards/hv_fence.tscn",
	&"fan": "res://game/world/hazards/wall_fan.tscn",
	&"press": "res://game/world/hazards/hydraulic_press.tscn",
	&"void": "res://game/world/hazards/drop_edge.tscn",
	&"spikes": "res://game/world/hazards/spike_wall.tscn",
	&"roller": "res://game/world/hazards/scrap_roller.tscn",
	&"press_feed": "res://game/world/hazards/press_feed.tscn",
	&"transformer": "res://game/world/hazards/transformer.tscn",
	&"gas_tank": "res://game/world/hazards/gas_tank.tscn",
	&"rebar": "res://game/world/hazards/rebar.tscn",
	&"saw_bench": "res://game/world/hazards/saw_bench.tscn",
	&"furnace_mouth": "res://game/world/hazards/furnace_mouth.tscn",
	&"live_puddle": "res://game/world/hazards/live_puddle.tscn",
	&"meat_hooks": "res://game/world/hazards/meat_hooks.tscn",
	&"forklift": "res://game/world/hazards/forklift.tscn",
	&"chipper": "res://game/world/hazards/chipper.tscn",
	&"shop_window": "res://game/world/hazards/shop_window.tscn",
	&"car_alarm": "res://game/world/hazards/car_alarm.tscn",
}

## Older layouts give the floor point. Spike scenes use the centre of the contact box.
func hazard(pos: Vector3, kind: StringName) -> void:
	hazard_scene(kind, pos + Vector3.UP * 0.95 if kind == &"spikes" else pos)

## One slot and one budgeted scene per hazard, with the local +Z entry direction retained for spawns.
## Machines that stand on the floor: middle and size of what a body bumps into. They come in as scenes after the navigation is
## baked, without this everybody plans his way straight through them.
const HAZARD_BODY := {
	&"chipper": [Vector3(0, 0.85, 0), Vector3(2.0, 1.7, 2.7)], &"forklift": [Vector3(0, 0.8, -0.05), Vector3(1.2, 1.6, 2.9)],
	&"saw_bench": [Vector3(0, 0.6, 0), Vector3(2.45, 1.2, 1.4)], &"gas_tank": [Vector3(0, 0.7, 0), Vector3(1.2, 1.4, 2.5)],
	&"transformer": [Vector3(0, 0.9, 0), Vector3(1.9, 1.8, 1.8)], &"car_alarm": [Vector3(0, 0.8, 0), Vector3(1.8, 1.6, 4.4)],
	&"rebar": [Vector3(0, 0.6, 0), Vector3(2.0, 1.2, 1.0)], &"electric": [Vector3(0, 1.0, 0), Vector3(1.0, 1.95, 0.45)],
	&"electric_closed": [Vector3(0, 1.0, 0), Vector3(1.0, 1.95, 0.45)],
}

func hazard_scene(kind: StringName, pos: Vector3, yaw := 0.0) -> void:
	if not HAZARD_SCENES.has(kind):
		push_error("Unknown hazard " + kind)
		return
	for existing in _hazards:
		if existing.kind == kind and pos.distance_squared_to(existing.pos) < 0.04:
			return
	_hazards.append({"pos": pos, "kind": kind, "yaw": yaw})
	_dyn_specs.append({"kind": &"hazard_scene", "type": kind, "pos": pos, "yaw": yaw})
	if HAZARD_BODY.has(kind):
		_nav_box(Transform3D(Basis(Vector3.UP, yaw), pos).translated_local(HAZARD_BODY[kind][0]), HAZARD_BODY[kind][1])

func anchor(pos: Vector3) -> void:
	_anchors.append(pos)

## Box with its bottom-center at `base` (y = floor of the box), merged into the chunk mesh.
func box(base: Vector3, size: Vector3, mat: StringName, wallrun := false, collide := true) -> void:
	boxc(base + Vector3(0, size.y * 0.5, 0), size, mat, wallrun, collide)

## Box centered at `c`.
func boxc(c: Vector3, size: Vector3, mat: StringName, wallrun := false, collide := true) -> void:
	boxx(Transform3D(Basis.IDENTITY, c), size, mat, wallrun, collide)

func boxx(xf: Transform3D, size: Vector3, mat: StringName, wallrun := false, collide := true) -> void:
	_add_mesh(xf, size, mat)
	if collide:
		_col_xf(xf, size, wallrun)
		(_wall if wallrun else _solid).get_child(-1).set_meta(BulletRay.EXACT, true)

func _col_xf(xf: Transform3D, size: Vector3, wallrun: bool) -> void:
	_nav_box(xf, size)
	_cols.append([xf.affine_inverse(), size * 0.5])
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.transform = xf
	if tracing:
		cs.set_meta(&"from", _drawn_by())
	if wallrun:
		_wall.add_child(cs)
		_wallrun_n += 1
	else:
		_solid.add_child(cs)

## Collision + nav only (same data as box()), the caller draws the visual with v* helpers.
func colbox(base: Vector3, size: Vector3, wallrun := false) -> void:
	_col_xf(Transform3D(Basis.IDENTITY, base + Vector3(0, size.y * 0.5, 0)), size, wallrun)

## Cover block whose look is drawn by the caller (same collision and cover markers as cover()).
func cover_col(base: Vector3, size: Vector3) -> void:
	_prop_cols[_cols.size()] = true
	colbox(base, size)
	_covers.append(base + Vector3(0, 0, size.z * 0.5 + 0.8))
	_covers.append(base + Vector3(0, 0, -size.z * 0.5 - 0.8))

## Cover block (crate, car...) + a `cover_point` marker beside it.
func cover(base: Vector3, size: Vector3, mat: StringName) -> void:
	_prop_cols[_cols.size()] = true
	box(base, size, mat)
	_covers.append(base + Vector3(0, 0, size.z * 0.5 + 0.8))
	_covers.append(base + Vector3(0, 0, -size.z * 0.5 - 0.8))

## Ramp/stairs-like slope from a to b (bottom edge a, top edge b), width along the perpendicular, thickness down.
func ramp(a: Vector3, b: Vector3, width: float, mat: StringName, thick := 0.4) -> void:
	var d := b - a
	var len_ := d.length()
	var fwd := d / len_
	var side := fwd.cross(Vector3.UP).normalized()
	var up := side.cross(fwd).normalized()
	boxx(Transform3D(Basis(side, up, -fwd), (a + b) * 0.5 - up * thick * 0.5), Vector3(width, thick, len_), mat)

## Stairs from a (bottom front) to b (top): one smooth collision slab (the player has no step-up) + non-colliding treads.
## Steel mats render as an open fire-escape stair (thin treads, risers, stringers, rails); others as solid concrete steps.
func stairs(a: Vector3, b: Vector3, width: float, mat: StringName) -> void:
	stair_runs.append({"a": a, "b": b, "width": width})
	var run := Vector3(b.x - a.x, 0, b.z - a.z)
	var rise := b.y - a.y
	var steps := maxi(2, int(absf(rise) / 0.22))
	var dir := run.normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var sx := run.length() / steps
	var sy := rise / steps
	var d := b - a
	var fwd := d.normalized()
	var up := side.cross(fwd).normalized()
	_col_only(Transform3D(Basis(side, up, -fwd), (a + b) * 0.5 - up * 0.3), Vector3(width, 0.6, d.length()))
	var basis := Basis(side, Vector3.UP, -dir)
	if mat == &"steel" or mat == &"steel_light":
		_open_stairs(a, b, width, mat, steps, dir, side, sx, sy, basis)
		return
	var y0 := minf(a.y, b.y) - 0.3
	# The treads are drawn as solid blocks down to the floor. Fill them, or you could walk into the stair from behind.
	var blocks := maxi(2, ceili(run.length() / 0.9))
	for i in blocks:
		var from := a.lerp(b, float(i) / blocks)
		var to := a.lerp(b, float(i + 1) / blocks)
		var tall := minf(from.y, to.y) - 0.32 - y0
		if tall > 0.4:
			_col_only(Transform3D(basis, Vector3((from.x + to.x) * 0.5, y0 + tall * 0.5, (from.z + to.z) * 0.5)), Vector3(width - 0.02, tall, run.length() / blocks))
	for i in steps:
		var center := a + dir * (sx * (i + 0.5))
		var top := a.y + sy * (i + 0.5)
		boxx(Transform3D(basis, Vector3(center.x, (y0 + top) * 0.5, center.z)), Vector3(width, top - y0, sx), mat, false, false)

func _open_stairs(a: Vector3, b: Vector3, width: float, mat: StringName, steps: int, dir: Vector3, side: Vector3, sx: float, sy: float, basis: Basis) -> void:
	for i in steps:
		var front := a + dir * (sx * i)
		var top := a.y + sy * (i + 0.5)
		var mid := a + dir * (sx * (i + 0.5))
		_add_mesh(Transform3D(basis, Vector3(mid.x, top - 0.03, mid.z)), Vector3(width, 0.06, sx + 0.05), mat)
		# Slightly narrower than the tread, otherwise both side faces share one plane.
		_add_mesh(Transform3D(basis, Vector3(front.x, top - sy * 0.5 - 0.03, front.z)), Vector3(width - 0.014, absf(sy), 0.035), &"steel")
	var low := a + Vector3(0, sy * 0.5, 0)
	var high := b + Vector3(0, -sy * 0.5, 0)
	for sgn in [-1.0, 1.0]:
		var off: Vector3 = side * (sgn * (width * 0.5 - 0.027))
		vbar(low + off - Vector3(0, 0.17, 0), high + off - Vector3(0, 0.17, 0), 0.07, &"steel", 0.3)
		vbar(low + off + Vector3(0, 0.95, 0), high + off + Vector3(0, 0.95, 0), 0.05, &"steel", 0.05)
		vbar(low + off + Vector3(0, 0.5, 0), high + off + Vector3(0, 0.5, 0), 0.03, &"steel", 0.03)
		var posts := maxi(2, int(ceil(a.distance_to(b) / 1.6)))
		for k in posts + 1:
			var t := float(k) / posts
			var pp: Vector3 = low.lerp(high, t) + off
			vbar(pp - Vector3(0, 0.12, 0), pp + Vector3(0, 0.95, 0), 0.045, &"steel", 0.045)
func _col_only(xf: Transform3D, size: Vector3) -> void:
	_nav_box(xf, size)
	_cols.append([xf.affine_inverse(), size * 0.5])
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.transform = xf
	if tracing:
		cs.set_meta(&"from", _drawn_by())
	_solid.add_child(cs)

## Window in a wall of plane x (z-span z0..z1): glass of width w centered at zc between sill and top (heights above y0).
func window_x(x: float, z0: float, z1: float, y0: float, y1: float, zc: float, w: float, sill: float, top: float, mat: StringName, thick := 0.5) -> void:
	box(Vector3(x, y0, (z0 + zc - w * 0.5) * 0.5), Vector3(thick, y1 - y0, zc - w * 0.5 - z0), mat, true)
	box(Vector3(x, y0, (z1 + zc + w * 0.5) * 0.5), Vector3(thick, y1 - y0, z1 - zc - w * 0.5), mat, true)
	box(Vector3(x, y0, zc), Vector3(thick, sill, w), mat)
	box(Vector3(x, y0 + top, zc), Vector3(thick, y1 - y0 - top, w), mat)
	glass(Vector3(x, y0 + (sill + top) * 0.5, zc), Vector3(0.12, top - sill, w))

func pillar(base: Vector3, h: float, s := 0.7, mat: StringName = &"steel") -> void:
	box(base, Vector3(s, h, s), mat)

## Floor slab whose top is at y.
func floor_(x0: float, x1: float, z0: float, z1: float, y: float, mat: StringName, thick := 0.5, wallrun := false) -> void:
	mat = {&"steel": &"deck", &"steel_light": &"deck_light"}.get(mat, mat)
	boxc(Vector3((x0 + x1) * 0.5, y - thick * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, thick, z1 - z0), mat, wallrun)
	# bottom-level ground (nothing below it in this chunk): hidden collision backfill so fast falls / seams can't tunnel through
	if not wallrun and thick < BACKING and bounds.has_volume() and (y - thick) - bounds.position.y < 0.8:
		_add_backfill(x0, x1, z0, z1, y - thick, BACKING - thick)

const BACKING := 1.2   ## minimum collision depth under walkable bottom-level ground

func _add_backfill(x0: float, x1: float, z0: float, z1: float, y_bottom: float, h: float) -> void:
	var size := Vector3(x1 - x0, h, z1 - z0)
	var c := Vector3((x0 + x1) * 0.5, y_bottom - h * 0.5, (z0 + z1) * 0.5)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = c
	cs.name = "Backfill"
	_solid.add_child(cs)
	_backfill.append(AABB(c - size * 0.5, size))

## Wall in the plane z, from x0 to x1, with 3 x 3.5 door openings at the given x centers (lintel closes the rest).
func wall_z(z: float, x0: float, x1: float, y0: float, y1: float, doors: Array, mat: StringName, thick := 0.5, wallrun := true, open_w := DOOR_W, open_h := DOOR_H) -> void:
	for dx: float in doors:
		_openings.append([Vector3(dx, y0, z), true, open_w])
	var cur := x0
	var ds := doors.duplicate()
	ds.sort()
	for dx in ds:
		door_marks.append([Vector3(dx, y0, z), true, open_w, open_h])
		var l: float = dx - open_w * 0.5
		var r: float = dx + open_w * 0.5
		if l > cur:
			box(Vector3((cur + l) * 0.5, y0, z), Vector3(l - cur, y1 - y0, thick), mat, wallrun)
		boxc(Vector3(dx, y0 + open_h + (y1 - y0 - open_h) * 0.5, z), Vector3(open_w, y1 - y0 - open_h, thick), mat, false)
		_frame_z(dx, z, y0, open_w, open_h, thick)
		cur = r
	if cur < x1:
		box(Vector3((cur + x1) * 0.5, y0, z), Vector3(x1 - cur, y1 - y0, thick), mat, wallrun)

## Wall in the plane x, from z0 to z1 (z0 < z1), with door openings at the given z centers.
func wall_x(x: float, z0: float, z1: float, y0: float, y1: float, doors: Array, mat: StringName, thick := 0.5, wallrun := true, open_w := DOOR_W, open_h := DOOR_H) -> void:
	for dz: float in doors:
		_openings.append([Vector3(x, y0, dz), false, open_w])
	var cur := z0
	var ds := doors.duplicate()
	ds.sort()
	for dz in ds:
		door_marks.append([Vector3(x, y0, dz), false, open_w, open_h])
		var l: float = dz - open_w * 0.5
		var r: float = dz + open_w * 0.5
		if l > cur:
			box(Vector3(x, y0, (cur + l) * 0.5), Vector3(thick, y1 - y0, l - cur), mat, wallrun)
		boxc(Vector3(x, y0 + open_h + (y1 - y0 - open_h) * 0.5, dz), Vector3(thick, y1 - y0 - open_h, open_w), mat, false)
		cur = r
	if cur < z1:
		box(Vector3(x, y0, (cur + z1) * 0.5), Vector3(thick, y1 - y0, z1 - cur), mat, wallrun)

func _frame_z(dx: float, z: float, y0: float, w: float, h: float, thick: float) -> void:
	box(Vector3(dx - w * 0.5 - 0.09, y0, z), Vector3(0.22, h - 0.006, thick + 0.1), &"steel", false, false)
	box(Vector3(dx + w * 0.5 + 0.09, y0, z), Vector3(0.22, h - 0.006, thick + 0.1), &"steel", false, false)

## Dynamic requests (created on the main thread by build_dynamic)
func glass(c: Vector3, size: Vector3) -> void:
	# The pane's steel frame starts at its outline. Pull it 6 mm out of the reveal so the two never share a plane.
	size = Vector3(size.x - 0.012 if size.x > 0.3 else size.x, size.y - 0.012 if size.y > 0.3 else size.y, size.z - 0.012 if size.z > 0.3 else size.z)
	_dyn_specs.append({"kind": &"glass", "pos": c, "size": size})

func shutter(c: Vector3, size: Vector3) -> void:
	_dyn_specs.append({"kind": &"shutter", "pos": c, "size": size})

func fixture(pos: Vector3, kind: int, length: float) -> void:
	_dyn_specs.append({"kind": &"fixture", "pos": pos, "type": kind, "length": length})

## look &"gas": a heating gas bottle for villages, woods and streets, where a chemical drum has no business.
func barrel(pos: Vector3, look := &"drum") -> void:
	_hazards.append({"pos": pos, "kind": &"barrel"})
	_dyn_specs.append({"kind": &"barrel", "pos": pos, "look": look})
	_nav_box(Transform3D(Basis.IDENTITY, pos + Vector3.UP * 0.5), Vector3(0.6, 1.0, 0.6))

## Unshadowed warm omni (interiors have no sun).
func light(pos: Vector3, range_: float, energy: float, color := Color(1.0, 0.88, 0.7)) -> void:
	_dyn_specs.append({"kind": &"light", "pos": pos, "range": range_, "energy": energy, "color": color})

func reverb(c: Vector3, size: Vector3, preset: StringName) -> void:
	_dyn_specs.append({"kind": &"reverb", "pos": c, "size": size, "preset": preset})

# ---- build --------------------------------------------------------------------------------------------------------
func build_static() -> void:
	if built:
		return
	_solid = StaticBody3D.new()
	_solid.name = "Solid"
	_solid.collision_layer = 1
	_solid.add_to_group(&"surface_concrete")
	_wall = StaticBody3D.new()
	_wall.name = "WallrunSolid"
	_wall.collision_layer = 1
	_wall.add_to_group(&"wallrun")
	_wall.add_to_group(&"surface_concrete")
	add_child(_solid)
	add_child(_wall)
	var key := String(chunk_id) + variant
	_tape = Lifts.of_room(key)
	_layers = _no_layers()
	var fit: GDScript = load("res://game/world/chunks/kit_fit.gd")
	bare = fit.is_bare(chunk_id)
	_layout()
	for way: ConnectorDef in _ext:
		_dyn_specs.append({"kind": &"exit_sign", "pos": way.pos, "way": way})
	fit.furnish(self)
	_resolve_kits()
	_seam_plates()
	_fix_markers()
	_flush_mesh()
	_build_skyline()
	_markers()
	_picture.seal(self, [_solid, _wall])
	for item: Array in (load(LOOSE) as GDScript).things(self):
		_dyn_specs.append({"kind": &"loose", "item": item})
	for spec: Dictionary in _dyn_specs:
		if spec.kind == &"glass":
			BreakableGlass.warm(spec["size"])
		elif spec.kind == &"hazard_scene" and spec.type == &"live_wire":
			HvFence.warm()
		elif spec.kind == &"exit_sign":
			spec["plan"] = (load("res://game/world/chunks/exit_sign.gd") as GDScript).plan_for(self, spec["way"])
	set_meta(&"fx_biome", fx_biome())
	if _tape != null:
		_tape.finish(key)
		_tape = null
		_layers.erase(&"tape")
	built = true

## Collision-only plate under every connector, 0.6 m into the neighbour: two chunks' floors meet exactly on the connector plane,
## and a zero-overlap seam lets rays, small props and ragdolls slip through. Top = connector height, so nothing sticks out.
func _seam_plates() -> void:
	for c in _ent + _ext:
		var cd := c as ConnectorDef
		var f := Vector3(cd.facing.x, 0, cd.facing.z).normalized()
		var across := Vector3(absf(f.z), 0, absf(f.x))
		var size := across * (DOOR_W + 0.8) + Vector3(absf(f.x), 0, absf(f.z)) * 1.2 + Vector3(0, 0.4, 0)
		var xf := Transform3D(Basis.IDENTITY, cd.pos + Vector3(0, -0.2, 0))
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		cs.transform = xf
		cs.name = "SeamPlate"
		_solid.add_child(cs)

## Collision boxes by floor cell. A room asks thousands of times whether a point is free, and a big hall has over a thousand boxes.
const COL_CELL := 2.0
var _col_cells := {}                  ## Vector2i -> PackedInt32Array of _cols indices, ascending
var _col_filed := 0

func _file_cols() -> void:
	while _col_filed < _cols.size():
		var a := _col_aabb(_col_filed).grow(0.01)        # rounding must not lose a point on the very edge
		for x in range(floori(a.position.x / COL_CELL), floori(a.end.x / COL_CELL) + 1):
			for z in range(floori(a.position.z / COL_CELL), floori(a.end.z / COL_CELL) + 1):
				var key := Vector2i(x, z)
				if not _col_cells.has(key):
					_col_cells[key] = PackedInt32Array()
				_col_cells[key].append(_col_filed)
		_col_filed += 1

## Indices of the boxes whose cells `a` touches, ascending.
func _cols_near(a: AABB) -> Array:
	_file_cols()
	var found := {}
	for x in range(floori(a.position.x / COL_CELL), floori(a.end.x / COL_CELL) + 1):
		for z in range(floori(a.position.z / COL_CELL), floori(a.end.z / COL_CELL) + 1):
			for i: int in _col_cells.get(Vector2i(x, z), PackedInt32Array()):
				found[i] = true
	var out := found.keys()
	out.sort()
	return out

## True if chunk-space point p lies inside any collision box.
func _solid_at(p: Vector3) -> bool:
	if _col_filed < _cols.size():
		_file_cols()
	for i: int in _col_cells.get(Vector2i(floori(p.x / COL_CELL), floori(p.z / COL_CELL)), PackedInt32Array()):
		var c: Array = _cols[i]
		var l: Vector3 = (c[0] as Transform3D) * p
		var h: Vector3 = c[1]
		if absf(l.x) <= h.x and absf(l.y) <= h.y and absf(l.z) <= h.z:
			return true
	return false

## Where the end of a line is made fast: at the wall in front of it (`reach` metres), otherwise on a drop from the roof above.
func tie(p: Vector3, out: Vector3, thick := 0.035, mat: StringName = &"cable", reach := 0.75) -> Vector3:
	out.y = 0.0
	for k in int(reach / 0.05) + 1:
		if _solid_at(p + out * 0.05 * k):
			return p + out * (0.05 * k + 0.02)
	if not drop(p, 4.5, thick, mat):
		_stay(p, out, reach, thick, mat)
	return p

## Neither wall nor roof: a short stay to the nearest deck, rail or roof edge ahead, else a slim mast on the floor below.
func _stay(p: Vector3, out: Vector3, reach: float, thick: float, mat: StringName) -> void:
	for k in int(reach / 0.15) + 1:
		for d in range(1, 25):
			var at := p + out * 0.15 * k + Vector3.DOWN * 0.05 * d
			if _solid_at(at):
				vbar(p, at + Vector3.DOWN * 0.03, thick, mat)
				return
	for d in range(25, 170):
		if _solid_at(p + Vector3.DOWN * 0.05 * d):
			vbar(p + Vector3.DOWN * (0.05 * d + 0.02), p + Vector3.UP * 0.08, 0.07, &"steel")
			return

## Rod from `p` up to whatever is above it, `most` metres at most. False under the open sky, then nothing is drawn.
func drop(p: Vector3, most := 3.5, thick := 0.035, mat: StringName = &"cable") -> bool:
	var y := 0.05
	while y < most:
		if _solid_at(p + Vector3.UP * y):
			vbar(p, p + Vector3.UP * (y + 0.03), thick, mat)
			return true
		y += 0.05
	return false

## Floor top under p within +0.6 / -0.8 m (NAN if none).
func _floor_y(p: Vector3) -> float:
	var y := p.y + 0.6
	if _solid_at(Vector3(p.x, y, p.z)):
		return NAN
	while y > p.y - 0.8:
		y -= 0.05
		if _solid_at(Vector3(p.x, y, p.z)):
			return y + 0.05
	return NAN

const _RING := [Vector3.ZERO, Vector3(0.38, 0, 0), Vector3(-0.38, 0, 0), Vector3(0, 0, 0.38), Vector3(0, 0, -0.38),
	Vector3(0.27, 0, 0.27), Vector3(-0.27, 0, 0.27), Vector3(0.27, 0, -0.27), Vector3(-0.27, 0, -0.27)]

## A standing 0.6 x 1.7 m body fits at p (feet) with floor under it.
func _marker_ok(p: Vector3) -> bool:
	if is_nan(_floor_y(p)):
		return false
	for hgt in [0.2, 0.9, 1.75]:
		for o in _RING:
			if _solid_at(p + o + Vector3(0, hgt, 0)):
				return false
	return _body_free(p)

const BODY_R := 0.33                  ## enemies are 0.3 m wide, a hand's breadth of air
const _BODY_Y: Array[float] = [0.45, 0.65, 0.85, 1.05, 1.25, 1.45]
var _rocks := PackedVector3Array()    ## triangles of rock collision (forest_mesh.gd), three points each
var _rock_cells := {}                 ## Vector2i -> first index of the triangles over that floor cell

## Exact test against boxes and rock between the few heights and points sampled above: a rail at chest height, a thin post, a boulder.
func _body_free(p: Vector3) -> bool:
	for i: int in _cols_near(AABB(p - Vector3(BODY_R, 0, BODY_R), Vector3(BODY_R * 2.0, 1.8, BODY_R * 2.0))):
		var inv: Transform3D = _cols[i][0]
		var h: Vector3 = _cols[i][1]
		for y in _BODY_Y:
			if ((inv * (p + Vector3(0, y, 0))).abs() - h).max(Vector3.ZERO).length_squared() < BODY_R * BODY_R:
				return false
	if _rocks.is_empty():
		return true
	if _rock_cells.is_empty():
		_file_rocks()
	var over := INF                   # lowest rock face above the feet: seen from below it is the inside of a boulder
	var inside := false
	for k: int in _rock_cells.get(Vector2i(floori(p.x / COL_CELL), floori(p.z / COL_CELL)), PackedInt32Array()):
		var a := _rocks[k]
		var b := _rocks[k + 1]
		var c := _rocks[k + 2]
		if maxf(a.y, maxf(b.y, c.y)) < p.y + 0.12:
			continue
		var n := (c - a).cross(b - a).normalized()
		for y in _BODY_Y:
			if _to_triangle(p + Vector3(0, y, 0), a, b, c, n) < BODY_R:
				return false
		var hit: Variant = Geometry3D.ray_intersects_triangle(p + Vector3(0, 0.1, 0), Vector3.UP, a, b, c)
		if hit != null and (hit as Vector3).y < over:
			over = (hit as Vector3).y
			inside = n.y > 0.0
	return not inside

func _file_rocks() -> void:
	for k in range(0, _rocks.size(), 3):
		var a := AABB(_rocks[k], Vector3.ZERO).expand(_rocks[k + 1]).expand(_rocks[k + 2]).grow(BODY_R)
		for x in range(floori(a.position.x / COL_CELL), floori(a.end.x / COL_CELL) + 1):
			for z in range(floori(a.position.z / COL_CELL), floori(a.end.z / COL_CELL) + 1):
				var key := Vector2i(x, z)
				if not _rock_cells.has(key):
					_rock_cells[key] = PackedInt32Array()
				_rock_cells[key].append(k)

static func _to_triangle(q: Vector3, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> float:
	var depth := (q - a).dot(n)
	if absf(depth) > BODY_R:
		return INF
	var f := q - n * depth
	var s0 := (b - a).cross(f - a).dot(n)
	var s1 := (c - b).cross(f - b).dot(n)
	var s2 := (a - c).cross(f - c).dot(n)
	if (s0 >= 0.0 and s1 >= 0.0 and s2 >= 0.0) or (s0 <= 0.0 and s1 <= 0.0 and s2 <= 0.0):
		return absf(depth)
	return minf(q.distance_to(Geometry3D.get_closest_point_to_segment(q, a, b)),
		minf(q.distance_to(Geometry3D.get_closest_point_to_segment(q, b, c)), q.distance_to(Geometry3D.get_closest_point_to_segment(q, c, a))))

## Moves spawn slots / cover points that sit inside geometry, past a ledge or over a hole to the nearest valid spot
## (rings up to 2.5 m, floor snapped); drops cover points with no valid spot. Enemies path to these, so a bad one means an
## enemy walking into a wall or off a roof.
func _fix_markers() -> void:
	for s in _slots:
		var p = _valid_near(s["pos"])
		if p != null:
			s["pos"] = p
	var keep := PackedVector3Array()
	for c in _covers:
		var p = _valid_near(c, 1.2)
		if p != null:
			keep.append(p)
	_covers = keep

func _valid_near(p0: Vector3, max_r := 6.0) -> Variant:
	var fy := _floor_y(p0)
	if not is_nan(fy) and _marker_ok(Vector3(p0.x, fy, p0.z)):
		return Vector3(p0.x, fy, p0.z)
	for r in [0.4, 0.8, 1.2, 1.6, 2.0, 2.5, 3.0, 3.5, 4.0, 5.0, 6.0]:
		if r > max_r:
			break
		var n := int(ceil(TAU * r / 0.4))
		for k in n:
			var a := TAU * k / n
			var p := p0 + Vector3(cos(a) * r, 0, sin(a) * r)
			if not bounds.has_volume() or (p.x > bounds.position.x + 0.4 and p.x < bounds.end.x - 0.4 and p.z > bounds.position.z + 0.4 and p.z < bounds.end.z - 0.4):
				var y := _floor_y(p)
				if not is_nan(y) and _marker_ok(Vector3(p.x, y, p.z)):
					return Vector3(p.x, y, p.z)
	return null

const OPAQUE_SHELL := [
	&"concrete", &"concrete_dark", &"concrete_wet", &"brick", &"brick_dark", &"steel", &"deck", &"deck_light",
	&"steel_light", &"trim", &"trim_light", &"panel_blue", &"panel_green", &"corrugated",
	&"corrugated_rust", &"rust", &"asphalt", &"paint_white", &"paint_yellow",
	&"panel_sand", &"wood", &"paint_red", &"paint_blue", &"paint_green", &"hazard", &"earth", &"rock"]

# Per build only. A common plane can hold several structural materials, plus
# painted stripes. Keep touching edges in the same layer, lift only actual
# overlaps. No draw-call, physics, nav or collision changes.
var _layers: Dictionary = {}
const Lifts := preload("res://game/world/chunks/plane_lifts.gd")
var _tape: Lifts                       ## while the room is being built: the stored result of the search, or the one being written down

func _no_layers() -> Dictionary:
	return {} if _tape == null else {&"tape": _tape}

## A face that would share a plane with one already drawn, over any part of it, moves out by STEP. Kept apart: SPLIT, what the
## depth buffer still separates at 120 m (tests/qa_depth.gd). `layers`: plane, filed in cells of 4 mm -> [patch, exact position, ...].
const STEP := 0.0011
const SPLIT := 0.0007

## Position of a drawn face that shares the plane at `place` under the patch `inside`, NAN if there is none. Filed in cells of 4 mm,
## the next cell counts only when its edge is nearer than SPLIT.
static func _shared(layers: Dictionary, plane: Vector3i, inside: Rect2, place: float) -> float:
	var cell := floori(place * 250.0)
	var rest := place * 250.0 - cell
	for look in 2:
		if look == 1:
			if rest < 0.18:
				cell -= 1
			elif rest > 0.82:
				cell += 1
			else:
				break
		var bucket: Variant = layers.get(Vector4i(plane.x, plane.y, plane.z, cell))
		if bucket != null:
			for index in range(0, bucket.size(), 2):
				if absf(bucket[index + 1] - place) < SPLIT and inside.intersects(bucket[index]):
					return bucket[index + 1]
	return NAN

static func _free_place(layers: Dictionary, plane: Vector3i, patch: Rect2, at: float, out: float) -> float:
	var inside := patch.grow(-0.0001)
	var place := at
	for attempt in 9:
		var other := _shared(layers, plane, inside, place)
		if is_nan(other):
			break
		place = other + out * STEP
	var key := Vector4i(plane.x, plane.y, plane.z, floori(place * 250.0))
	var bucket: Variant = layers.get(key)
	if bucket == null:
		layers[key] = [patch, place]
	else:
		bucket.append(patch)
		bucket.append(place)
	var tape: Lifts = layers.get(&"tape")
	return (place - at) * out if tape == null else tape.note((place - at) * out)

## Side 0 to 5 = +x -x +y -y +z -z, `face` flat along that axis.
static func _face_lift(layers: Dictionary, side: int, face: AABB) -> float:
	var tape: Lifts = layers.get(&"tape")
	if tape != null and tape.reading:
		return tape.next()
	var axis := side >> 1
	var u := (axis + 1) % 3
	var v := (axis + 2) % 3
	return _free_place(layers, Vector3i(9999, side, 0), Rect2(face.position[u], face.position[v], face.size[u], face.size[v]), face.position[axis], -1.0 if side & 1 else 1.0)

## The same for a face in any direction (splayed walls, braces, tilted plates), given by its middle and two half edges.
static func plane_lift(layers: Dictionary, n: Vector3, center: Vector3, a: Vector3, b: Vector3) -> float:
	var tape: Lifts = layers.get(&"tape")
	if tape != null and tape.reading:
		return tape.next()
	var axis := n.abs().max_axis_index()
	if absf(n[axis]) > 0.999999:           # the cheek of a ramp lies in the plane of the block it leans on
		var reach := a.abs() + b.abs()
		reach[axis] = 0.0
		return _face_lift(layers, axis * 2 + int(n[axis] < 0.0), AABB(center - reach, reach * 2.0))
	var t := n.cross(Vector3.UP if absf(n.y) < 0.99 else Vector3.RIGHT).normalized()
	var w := n.cross(t)
	var half := Vector2(absf(a.dot(t)) + absf(b.dot(t)), absf(a.dot(w)) + absf(b.dot(w)))
	return _free_place(layers, Vector3i((n * 400.0).round()), Rect2(Vector2(center.dot(t), center.dot(w)) - half, half * 2.0), n.dot(center), 1.0)

## Blended or cut-out surfaces keep their authored draw order. Everything else joins the shared plane layers.
const NO_LIFT := [&"contact", &"grime", &"grime_heavy", &"stain", &"stain_heavy", &"wet_film", &"soil_soft", &"moss_soft", &"sand_soft", &"pane_warm", &"pane_cool"]

func _add_mesh(xf: Transform3D, size: Vector3, mat: StringName) -> void:
	# A bar along X or Z arrives with permuted axes. As a plain box it takes part in the plane layers too.
	if xf.basis != Basis.IDENTITY and mat not in NO_LIFT:
		var b := xf.basis
		if absf(b.x.x) + absf(b.x.y) + absf(b.x.z) < 1.00002 and absf(b.y.x) + absf(b.y.y) + absf(b.y.z) < 1.00002 \
				and absf(b.x.length_squared() - 1.0) < 0.00002 and absf(b.y.length_squared() - 1.0) < 0.00002 and absf(b.z.length_squared() - 1.0) < 0.00002:
			size = (b.x.abs() * size.x + b.y.abs() * size.y + b.z.abs() * size.z)
			xf = Transform3D(Basis.IDENTITY, xf.origin)
	var e: Dictionary = _meshes.get(mat, {})
	if e.is_empty():
		e = {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
		_meshes[mat] = e
		# Glazed box faces and ChunkDress._mask_quad share one material
		# batch. Supply UVs even when a box is the first pane in the room.
		if mat == &"pane_warm" or mat == &"pane_cool":
			e["uv"] = PackedVector2Array()
	if tracing:
		_trace(e)
	# Only compare opaque axis-aligned box faces in this room and material.
	# Alpha layers, glass and the skyline retain their authored draw order.
	if xf.basis == Basis.IDENTITY and not e.has("planes") and mat in OPAQUE_SHELL:
		e["planes"] = [{}, {}, {}, {}, {}, {}]
	if not e.has("layers") and mat not in NO_LIFT:
		e["layers"] = _layers
	ChunkBase.append_box(e, xf, size)

## Appends the 6 faces of a box (centered at xf origin) to a {v, n, i} surface dictionary.
static func append_box(e: Dictionary, xf: Transform3D, size: Vector3, skip_bottom := false) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3.RIGHT, Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, -h.y, h.z)],
		[Vector3.LEFT, Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z), Vector3(-h.x, -h.y, -h.z)],
		[Vector3.UP, Vector3(-h.x, h.y, -h.z), Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z)],
		[Vector3.DOWN, Vector3(-h.x, -h.y, h.z), Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z)],
		[Vector3.BACK, Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)],
		[Vector3.FORWARD, Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z)],
	]
	var v: PackedVector3Array = e["v"]
	var nn: PackedVector3Array = e["n"]
	var ii: PackedInt32Array = e["i"]
	var compare := xf.basis == Basis.IDENTITY and e.has("layers")
	var planes: Array = e.get("planes", [])
	var turned := not compare and e.has("layers")
	var level := turned and xf.basis.y == Vector3.UP
	for fi in faces.size():
		if skip_bottom and fi == 3:
			continue
		var f: Array = faces[fi]
		var lift := Vector3.ZERO
		if compare:
			# Separate normal buckets preserve both sides of touching solids. Equal
			# centre and full span alone imply equal corners for an axis-aligned face.
			var axis: Vector3 = f[0]
			var span := size * (Vector3.ONE - axis.abs())
			var key := AABB(xf.origin + axis * h - span * 0.5, span)
			if not planes.is_empty():
				var seen: Dictionary = planes[fi]
				if seen.has(key):
					continue
				seen[key] = true
			lift = axis * _face_lift(e.layers, fi, key)
		var base := v.size()
		var n: Vector3 = (xf.basis * (f[0] as Vector3)).normalized()
		if level and (fi == 2 or fi == 3):
			# Bounding rectangle of the turned face: a few faces move without need, by a millimetre.
			var reach := xf.basis.x.abs() * h.x + xf.basis.z.abs() * h.z
			lift = n * _face_lift(e.layers, fi, AABB(xf.origin + n * h.y - reach, reach * 2.0))
		elif turned:
			var ax := fi >> 1
			var u := (ax + 1) % 3
			var w := (ax + 2) % 3
			if minf(h[u], h[w]) > 0.01:
				lift = n * plane_lift(e.layers, n, xf.origin + n * h[ax] * xf.basis[ax].length(), xf.basis[u] * h[u], xf.basis[w] * h[w])
		for k in 4:
			v.append(xf * (f[k + 1] as Vector3) + lift)
			nn.append(n)
		if e.has("uv"):
			# The +/-X faces start with a vertical edge, the others with
			# a horizontal one. Append only after the face survives culling.
			if fi < 2:
				e["uv"].append_array(PackedVector2Array([Vector2.DOWN, Vector2.ZERO, Vector2.RIGHT, Vector2.ONE]))
			else:
				e["uv"].append_array(PackedVector2Array([Vector2.DOWN, Vector2.ONE, Vector2.RIGHT, Vector2.ZERO]))
		ii.append_array(PackedInt32Array([base, base + 2, base + 1, base, base + 3, base + 2]))
	e["v"] = v
	e["n"] = nn
	e["i"] = ii

## Frustum / cylinder along local Y (centered at xf origin), smooth side normals, optional caps.
static func append_cyl(e: Dictionary, xf: Transform3D, r_bot: float, r_top: float, height: float, seg: int, caps := true) -> void:
	var v: PackedVector3Array = e["v"]
	var nn: PackedVector3Array = e["n"]
	var ii: PackedInt32Array = e["i"]
	var hh := height * 0.5
	var base := v.size()
	var slope := (r_bot - r_top) / maxf(height, 0.0001)
	for k in seg + 1:
		var a := TAU * float(k) / seg
		var dir := Vector3(cos(a), 0, sin(a))
		var n := (xf.basis * (dir + Vector3(0, slope, 0))).normalized()
		v.append(xf * (dir * r_bot + Vector3(0, -hh, 0)))
		nn.append(n)
		v.append(xf * (dir * r_top + Vector3(0, hh, 0)))
		nn.append(n)
	for k in seg:
		var i0 := base + k * 2
		ii.append_array(PackedInt32Array([i0, i0 + 2, i0 + 1, i0 + 1, i0 + 2, i0 + 3]))
	if caps:
		for top in [false, true]:
			var c := v.size()
			var y := hh if top else -hh
			var r := r_top if top else r_bot
			var n := (xf.basis * Vector3(0, 1 if top else -1, 0)).normalized()
			v.append(xf * Vector3(0, y, 0))
			nn.append(n)
			for k in seg + 1:
				var a := TAU * float(k) / seg
				v.append(xf * Vector3(cos(a) * r, y, sin(a) * r))
				nn.append(n)
			for k in seg:
				if top:
					ii.append_array(PackedInt32Array([c, c + 1 + k, c + 2 + k]))
				else:
					ii.append_array(PackedInt32Array([c, c + 2 + k, c + 1 + k]))
	if e.has("uv"):                    # bottles and tubes of window glass share the surface of the panes: the clear middle of a pane
		var uv: PackedVector2Array = e["uv"]
		var from := uv.size()
		uv.resize(v.size())
		for k in range(from, v.size()):
			uv[k] = Vector2(0.5, 0.5)
		e["uv"] = uv
	e["v"] = v
	e["n"] = nn
	e["i"] = ii

func _surf(mat: StringName) -> Dictionary:
	var e: Dictionary = _meshes.get(mat, {})
	if e.is_empty():
		e = {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
		_meshes[mat] = e
		if mat == &"pane_warm" or mat == &"pane_cool":        # as in _vbox_xf: panes carry coordinates from the first piece on
			e["uv"] = PackedVector2Array()
	if not e.has("layers") and mat not in NO_LIFT:
		e["layers"] = _layers
	if tracing:
		_trace(e)
	return e

## From this vertex on the surface was drawn by this line.
static func _trace(e: Dictionary) -> void:
	e.get_or_add("from", []).append([e["v"].size(), _drawn_by()])

## The calls below the drawing helpers, innermost first: "hall_kit.gd:120 crates < hall_fill.gd:66 run < ...".
static func _drawn_by() -> String:
	var out := PackedStringArray()
	for f: Dictionary in get_stack():
		if f.function == &"build_node" or out.size() >= 9:
			break
		if not String(f.source).ends_with("chunk_base.gd"):
			out.append("%s:%d %s" % [String(f.source).get_file(), f.line, f.function])
	return " < ".join(out)

# ---- visual-only helpers (no collision, no nav, no markers) ---------------------------------------------------------
## Box, bottom-center at `base`, rotated `yaw` around Y.
func vbox(base: Vector3, size: Vector3, mat: StringName, yaw := 0.0) -> void:
	_add_mesh(Transform3D(Basis(Vector3.UP, yaw), base + Vector3(0, size.y * 0.5, 0)), size, mat)

func vboxc(c: Vector3, size: Vector3, mat: StringName, basis := Basis.IDENTITY) -> void:
	_add_mesh(Transform3D(basis, c), size, mat)

## Cylinder / frustum standing on `base` (axis +Y), rotated by `basis`.
func vcyl(base: Vector3, r: float, h: float, mat: StringName, seg := 12, basis := Basis.IDENTITY, r_top := -1.0) -> void:
	var xf := Transform3D(basis, base + basis * Vector3(0, h * 0.5, 0))
	if basis == Basis.IDENTITY and mat not in NO_LIFT:
		# Collars, tanks and hoods often start on the same level: keep their end caps on separate planes too.
		var rt := r if r_top < 0.0 else r_top
		var low := 0.0 if r <= 0.0 else ChunkBase._face_lift(_layers, 3, AABB(base - Vector3(r, 0, r), Vector3(r, 0, r) * 2.0))
		var high := 0.0 if rt <= 0.0 else ChunkBase._face_lift(_layers, 2, AABB(base + Vector3(-rt, h, -rt), Vector3(rt, 0, rt) * 2.0))
		xf.origin.y += (high - low) * 0.5
		h += high + low
	append_cyl(_surf(mat), xf, r, r if r_top < 0.0 else r_top, h, seg)

## Square bar from a to b.
func vbar(a: Vector3, b: Vector3, thick: float, mat: StringName, thick2 := -1.0) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return
	var fwd := d / l
	var ref := Vector3.UP if absf(fwd.y) < 0.95 else Vector3.RIGHT
	var side := fwd.cross(ref).normalized()
	var up := side.cross(fwd).normalized()
	_add_mesh(Transform3D(Basis(side, up, -fwd), (a + b) * 0.5), Vector3(thick, thick if thick2 < 0.0 else thick2, l), mat)

## Round pipe from a to b.
func vpipe(a: Vector3, b: Vector3, r: float, mat: StringName, seg := 8) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return
	var y := d / l
	var ref := Vector3.RIGHT if absf(y.x) < 0.95 else Vector3.FORWARD
	var x := ref.cross(y).normalized()
	var z := x.cross(y).normalized()
	append_cyl(_surf(mat), Transform3D(Basis(x, y, z), (a + b) * 0.5), r, r, l, seg)

## Stains, shadows and panes lie on something. When they were drawn into its very plane, or a stripe came to lie in theirs,
## they move just in front of it. After all opaque faces, because only then it is known what lies there.
func _settle_soft() -> void:
	if _tape != null and _tape.reading:
		_tape.settle(_meshes, NO_LIFT)
		return
	for mat: StringName in NO_LIFT:
		if not _meshes.has(mat):
			continue
		var e: Dictionary = _meshes[mat]
		var v: PackedVector3Array = e["v"]
		var ii: PackedInt32Array = e["i"]
		for k in range(0, ii.size() - 5, 6):
			var b := ii[k]
			if ii[k + 1] != b + 2 or ii[k + 2] != b + 1 or ii[k + 3] != b or ii[k + 4] != b + 3 or ii[k + 5] != b + 2:
				continue                       # no four-cornered face
			var box := AABB(v[b], Vector3.ZERO).expand(v[b + 1]).expand(v[b + 2]).expand(v[b + 3])
			var axis := box.size.min_axis_index()
			if box.size[axis] > 0.0005:
				continue
			var u := (axis + 1) % 3
			var w := (axis + 2) % 3
			var inside := Rect2(box.position[u], box.position[w], box.size[u], box.size[w]).grow(-0.0001)
			var at := box.position[axis]
			var place := at
			for side: int in [axis * 2, axis * 2 + 1]:
				var out := -1.0 if side & 1 else 1.0
				for round_ in 8:
					var other := _shared(_layers, Vector3i(9999, side, 0), inside, place)
					if is_nan(other):
						break
					place = other + out * 0.0008
				if place != at:
					break
			if place != at:
				var by := place - at if _tape == null else _tape.note_soft(NO_LIFT.find(mat), b, axis, place - at)
				for q in 4:
					var p := v[b + q]
					p[axis] += by
					v[b + q] = p
		e["v"] = v

func _flush_mesh() -> void:
	_settle_soft()
	if _tape != null:
		_tape.mesh_done()
	var am := ArrayMesh.new()
	var keys := _meshes.keys()
	var solid: Array = []
	var joined: Array = []
	for k in keys:
		var e: Dictionary = _meshes[k]
		var row := -1 if tracing or e.has("uv") else PaintedSet.row_of(ChunkMats.get_mat(k))
		if row >= 0:
			joined.append([row, e])
			solid.append([ChunkMats.get_mat(k), e["v"], e["i"]])
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = e["v"]
		arr[Mesh.ARRAY_NORMAL] = e["n"]
		arr[Mesh.ARRAY_INDEX] = e["i"]
		if e.has("uv"):
			arr[Mesh.ARRAY_TEX_UV] = e["uv"]
		if e.has("c"):                 # modelled props (dress/prop_kit.gd)
			arr[Mesh.ARRAY_COLOR] = e["c"]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(am.get_surface_count() - 1, ChunkMats.get_mat(k))
		solid.append([ChunkMats.get_mat(k), e["v"], e["i"]])
	if not joined.is_empty():
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, PaintedSet.join(joined))
		am.surface_set_material(am.get_surface_count() - 1, PaintedSet.material)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = am
	if tracing:
		mi.set_meta(&"from", keys.map(func(k: StringName) -> Array: return [k, _meshes[k].get("from", [])]))
	add_child(mi)
	var caster := ShadowMesh.build(mi, solid)
	if caster != null:
		mi.add_child(caster)
	_picture.add(_meshes)
	_meshes.clear()
	_layers = _no_layers()

func _markers() -> void:
	var root := Node3D.new()
	root.name = "Markers"
	add_child(root)
	var i := 0
	for s in _slots:
		var m := Marker3D.new()
		m.name = "Slot%d" % i
		m.position = s["pos"]
		m.set_meta(&"role", s["role"])
		m.add_to_group(&"spawn_slot")
		root.add_child(m)
		i += 1
	i = 0
	for c in _covers:
		var m := Marker3D.new()
		m.name = "Cover%d" % i
		m.position = c
		m.add_to_group(&"cover_point")
		root.add_child(m)
		i += 1
	i = 0
	for a in _anchors:
		var m := Marker3D.new()
		m.name = "Anchor%d" % i
		m.position = a
		m.add_to_group(&"grapple_anchor")
		root.add_child(m)
		i += 1
	i = 0
	for h in _hazards:
		var m := Marker3D.new()
		m.name = "Hazard%d" % i
		m.position = h["pos"]
		m.set_meta(&"kind", h["kind"])
		m.add_to_group(&"hazard_slot")
		root.add_child(m)
		i += 1

## Synchronous build of every interactive node (regenerate / tests). The streamer uses build_dynamic_begin + build_dynamic_step instead.
func build_dynamic() -> void:
	build_dynamic_begin()
	while not build_dynamic_step(1 << 40):
		pass

## Starts a budgeted build: clears the old set and opens an empty holder; build_dynamic_step() then creates the specs a few at a time.
func build_dynamic_begin() -> void:
	clear_dynamic()
	_dyn = Node3D.new()
	_dyn.name = "Dynamic"
	add_child(_dyn)
	_dyn_i = 0
	_dyn_state = 1

## Creates specs until `budget_us` microseconds are spent (at least one per call). Returns true once everything exists.
func build_dynamic_step(budget_us: int) -> bool:
	if _dyn == null or not is_instance_valid(_dyn):
		_dyn_state = 0
		return true
	var t0 := Time.get_ticks_usec()
	while _dyn_i < _dyn_specs.size():
		var t1 := GenProf.t()
		_build_spec(_dyn_specs[_dyn_i])
		if GenProf.on:
			GenProf.mark("props.%s %s" % [_dyn_specs[_dyn_i].kind, _dyn_specs[_dyn_i].get("type", "")], t1, 2.0)
		_dyn_i += 1
		if _dyn_i < _dyn_specs.size() and Time.get_ticks_usec() - t0 >= budget_us:
			return false
	if _dyn_state == 1:
		_dyn_state = 2
		var t2 := GenProf.t()
		_build_extra_dynamic()
		GenProf.mark("props.extra", t2, 2.0)
		if Time.get_ticks_usec() - t0 >= budget_us:
			return true
	return true

## Hook for chunk scripts that add their own interactive/lit nodes to _dyn (after all specs).
func _build_extra_dynamic() -> void:
	pass

func _build_spec(s: Dictionary) -> void:
	match s["kind"]:
		&"exit_sign":
			var way := s.way as ConnectorDef
			if not get_children().any(func(n: Node) -> bool: return n.get("port_at") is Vector3 and (n.get("port_at") as Vector3).distance_to(way.pos) < 1.0):
				_dyn.add_child(load("res://game/world/chunks/exit_sign.gd").mount(self, way, s.get("plan", {})))
		&"glass":
			var g := BreakableGlass.new()
			g.size = s["size"]
			g.position = s["pos"]
			_dyn.add_child(g)
		&"shutter":
			var d := RollerDoor.new()
			d.name = "Shutter"
			d.size = s["size"]
			d.position = s["pos"]
			_dyn.add_child(d)
		&"fixture":
			var f := SwingingFixture.new()
			f.kind = s["type"]
			f.length = s["length"]
			f.position = s["pos"]
			_dyn.add_child(f)
		&"barrel":
			var b := ExplosiveBarrel.new()
			b.position = s["pos"] + Vector3(0, 0.5, 0)
			b.look = s.get("look", &"drum")
			_dyn.add_child(b)
		&"hazard_scene":
			var path: String = HAZARD_SCENES[s["type"]]
			var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
			if scene != null:
				var trap := scene.instantiate() as Node3D
				trap.transform = Transform3D(Basis(Vector3.UP, s["yaw"]), s["pos"])
				_dyn.add_child(trap)
		&"light":
			var l := OmniLight3D.new()
			l.position = s["pos"]
			l.omni_range = s["range"]
			l.light_energy = s["energy"]
			l.light_color = s["color"]
			l.shadow_enabled = false
			_dyn.add_child(l)
		&"loose":
			var loose := load(LOOSE) as GDScript
			if loose.wanted(get_tree() if is_inside_tree() else null):
				loose.put(_dyn, s["item"])
		&"reverb":
			var r := ReverbZone.new()
			r.preset = s["preset"]
			r.size = s["size"]
			r.position = s["pos"]
			_dyn.add_child(r)

func clear_dynamic() -> void:
	if _dyn != null and is_instance_valid(_dyn):
		if _dyn.get_parent() == self:
			remove_child(_dyn)
		_dyn.free()          # immediately: a removed-but-not-yet-freed prop would still get signals while out of the tree
	_dyn = null

func make_def(def_id: StringName, biome: StringName, weight: float, tags: PackedStringArray) -> ChunkDef:
	var d := ChunkDef.new()
	d.id = def_id
	d.scene_path = scene_file_path
	d.biome = biome
	d.weight = weight
	d.tags = tags
	d.bounds = bounds
	d.entries = _ent.duplicate()
	d.exits = _ext.duplicate()
	d.spawn_slots = _slots.duplicate()
	d.cover_points = _covers.duplicate()
	d.anchors = _anchors.duplicate()
	d.hazard_slots = _hazards.duplicate()
	d.wallrun_surfaces = _wallrun_n
	d.alt_routes = _alts
	d.nav_verts = _nav_v
	return d

## Colour-grade profile name (game/fx/data/profile_<name>.tres, falls back to hall): hall, factory, street, roof, tunnel.
func fx_biome() -> StringName:
	return &"hall"

## Subclasses return {biome, weight, tags}.
func meta() -> Dictionary:
	return {"biome": &"warehouse", "weight": 1.0, "tags": PackedStringArray(["combat_room"])}

func _nav_box(xf: Transform3D, size: Vector3) -> void:
	var h := size * 0.5
	var c: Array = []
	for i in 8:
		c.append(xf * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	for t in [[0, 2, 1], [1, 2, 3], [4, 5, 6], [5, 7, 6], [0, 1, 4], [1, 5, 4], [2, 6, 3], [3, 6, 7], [0, 4, 2], [2, 4, 6], [1, 3, 5], [3, 7, 5]]:
		for k in [0, 2, 1]:   # Godot front faces are clockwise
			_nav_v.append(c[t[k]])

# ---- skyline backdrop ----------------------------------------------------------------------------------------------
## Request distant low-poly city blocks on both sides (x beyond +-x_in) plus a hazy city floor at ground_y. Separate mesh, no shadows,
## hidden beyond 420 m. Visual only.
## style: &"city" blocks on both sides, &"hills" wooded ridges all around, &"mesa" table mountains, &"split" city on -x and ridges on +x.
func skyline(ground_y: float, x_in := 30.0, style: StringName = &"city") -> void:
	_sky = {"ground_y": ground_y, "x_in": x_in, "style": style}

## Rooms on a roof: neighbouring roofs stand right beside the deck, `deck_y` minus 3 to 8 m. Looking over the parapet ends on
## them instead of on the bare plane 40 m below. Call after skyline().
## notches [Rect2 x/z]: parts of the room's own rectangle that carry no deck. Drawn only, a fall there still counts as a fall.
func skyline_roofs(deck_y: float, notches := []) -> void:
	_sky["roofs"] = deck_y
	_sky["notches"] = notches

## Houses wall to wall from the room's edge to the first row of the backdrop, and across both ends beside the neighbours.
func _roof_groups(rng: RandomNumberGenerator) -> void:
	var deck: float = _sky["roofs"]
	var gy: float = _sky["ground_y"]
	var deep: float = _sky["x_in"] + 14.0
	for side: float in [-1.0, 1.0]:
		var z := bounds.end.z + 0.0
		while z > bounds.position.z + 0.5:
			var w := minf(rng.randf_range(8.0, 13.0), z - bounds.position.z)
			if z - w - bounds.position.z < 4.0:
				w = z - bounds.position.z
			var near := 1.4 + rng.randf() * 0.8
			var from := bounds.end.x if side > 0.0 else -bounds.position.x
			while from + near < deep:
				var d := rng.randf_range(9.0, 14.0)
				_annex(rng, Vector3(side * (from + near + d * 0.5), 0, z - w * 0.5), Vector2(d, w - 0.5), deck - rng.randf_range(3.0, 7.5), gy)
				near += d + 0.6
			z -= w
	for r: Rect2 in _sky.get("notches", []):
		_annex(rng, Vector3(r.get_center().x, 0, r.get_center().y), r.size, deck - rng.randf_range(4.0, 6.0), gy)
	for end: float in [-1.0, 1.0]:
		var face := bounds.end.z if end > 0.0 else bounds.position.z
		for i in 7:
			for row in 2:
				_annex(rng, Vector3((i - 3) * 11.0, 0, face + end * (7.4 + row * 13.6)), Vector2(10.5, 13.0), deck - rng.randf_range(3.0, 8.0), gy)

## One neighbouring house: raised rim, a stair hut or a plant block on the roof.
func _annex(rng: RandomNumberGenerator, at: Vector3, size: Vector2, top: float, gy: float) -> void:
	var group: Array = [[Vector3(at.x, (top + gy) * 0.5, at.z), Vector3(size.x, top - gy, size.y), &"annex"]]
	for s: float in [-1.0, 1.0]:
		group.append([Vector3(at.x + s * (size.x * 0.5 - 0.2), top + 0.3, at.z), Vector3(0.4, 0.6, size.y), &"annex"])
		group.append([Vector3(at.x, top + 0.3, at.z + s * (size.y * 0.5 - 0.2)), Vector3(size.x - 0.8, 0.6, 0.4), &"annex"])
	var p := Vector3(at.x + rng.randf_range(-0.2, 0.2) * size.x, 0, at.z + rng.randf_range(-0.2, 0.2) * size.y)
	var h := rng.randf_range(1.0, 2.4)
	group.append([Vector3(p.x, top + h * 0.5, p.z), Vector3(rng.randf_range(1.8, 3.4), h, rng.randf_range(1.8, 3.4)), &"annex"])
	for k in 2:
		group.append([Vector3(at.x + rng.randf_range(-0.38, 0.38) * size.x, top + 0.45, at.z + rng.randf_range(-0.38, 0.38) * size.y), Vector3(1.1, 0.9, 1.1), &"annex"])
	_sky_groups.append(group)

func _build_skyline() -> void:
	if _sky.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(chunk_id) + variant) + 11
	var gy: float = _sky["ground_y"]
	var xin: float = _sky["x_in"]
	var zc := bounds.position.z + bounds.size.z * 0.5
	var zh := bounds.size.z * 0.5 + 60.0
	_sky_groups.clear()
	var style: StringName = _sky.get("style", &"city")
	var wild := style in [&"hills", &"mesa"]
	for side in [-1.0, 1.0]:
		if wild or (style == &"split" and side > 0.0):
			_ridge_groups(rng, side)
			continue
		for row in 3:
			var x_edge := xin + row * 36.0 + rng.randf() * 10.0
			var z := zc - zh + rng.randf() * 12.0
			while z < zc + zh:
				var w := rng.randf_range(13.0, 32.0)
				var dep := rng.randf_range(18.0, 34.0)
				var top := rng.randf_range(34.0, 62.0) + row * 16.0
				var grp: Array = [[Vector3(side * (x_edge + dep * 0.5), gy + top * 0.5, z + w * 0.5), Vector3(dep, top, w)]]
				if rng.randf() < 0.55:
					var th := rng.randf_range(3.0, 9.0)
					grp.append([Vector3(side * (x_edge + dep * 0.5 + rng.randf_range(-3.0, 3.0)), gy + top + th * 0.5, z + w * 0.5), Vector3(dep * 0.55, th, w * 0.5)])
				_sky_groups.append(grp)
				z += w + rng.randf_range(4.0, 14.0)
	if not wild:
		# The street axis needs a skyline as well: looking along the route ended in bare haze.
		for end: float in [-1.0, 1.0]:
			for k in range(-4, 5):
				var top := rng.randf_range(9.0, 34.0)
				var w := rng.randf_range(17.0, 25.0)
				var z := zc + end * (bounds.size.z * 0.5 + 62.0 + rng.randf() * 44.0)
				var block: Array = [[Vector3(k * 23.0, (top + gy) * 0.5, z), Vector3(w, top - gy, 20.0)]]
				if k % 2:
					block.append([Vector3(k * 23.0 + 2.0, top + 2.0, z), Vector3(9.0, 4.0, 12.0)])
				_sky_groups.append(block)
	if not wild and not _sky.has("roofs"):
		_street_ways(rng, style)
	for v: Vector3 in _vistas:
		# The street runs on past the fence between two rows of houses. A neighbouring room hides it like any other block.
		var face := bounds.end.z if v.z > 0.0 else bounds.position.z
		_sky_groups.append([[Vector3(v.x, -0.56, face + v.z * 31.0), Vector3(v.y + 9.0, 1.0, 60.0), &"road"]])
		for s in [-1.0, 1.0]:
			for i in 4:
				var tall := rng.randf_range(9.0, 19.0)
				_sky_groups.append([[Vector3(v.x + s * (v.y * 0.5 + 12.5), (tall + gy) * 0.5, face + v.z * (9.5 + i * 14.0)), Vector3(15.0, tall - gy, 13.2)]])
	if _sky.get("grove", false):
		_grove_groups(rng)
	if _sky.has("roofs"):
		_roof_groups(rng)
	if wild:
		# Close the view along the route as well. Each ridge is its own group, so a neighbouring room still hides it.
		for end: float in [-1.0, 1.0]:
			for k in range(-3, 4):
				var size := Vector3(rng.randf_range(40.0, 56.0), rng.randf_range(15.0, 27.0) - gy, rng.randf_range(30.0, 42.0))
				var z := zc + end * (bounds.size.z * 0.5 + (62.0 if _sky.get("grove", false) else 34.0) + rng.randf() * 12.0)
				_sky_groups.append([[Vector3(k * 30.0, gy + size.y * 0.5, z + end * size.z * 0.5), size, &"hill"]])
	if style == &"mesa":
		for group: Array in _sky_groups:
			for box: Array in group:
				if box.size() > 2 and box[2] == &"hill":
					box[2] = &"mesa"
					# One tall block among low, wide ones: a row of equal lumps reads as scenery.
					var tall := [0.52, 1.3, 0.7, 0.42, 0.95][rng.randi() % 5] as float
					var foot: float = (box[0] as Vector3).y - (box[1] as Vector3).y * 0.5
					var size: Vector3 = box[1]
					size = Vector3(size.x * (1.25 if tall < 0.8 else 0.72), (size.y + gy) * tall - gy, size.z)
					box[1] = size
					box[0] = Vector3(box[0].x, foot + size.y * 0.5, box[0].z)
	_sky_hidden.clear()
	_sky_floor = _backdrop_floor([])
	_emit_skyline()

## Behind every open end of a street the street goes on: road, then house by house on both sides, each its own group. A room that is attached
## there hides what it stands on, the houses beside it stay and close the gap between two rooms of different width.
func _street_ways(rng: RandomNumberGenerator, style: StringName) -> void:
	for port: ConnectorDef in _ent + _ext:
		if port.type != ConnectorDef.STREET and port.type != ConnectorDef.ROOFTOP:
			continue
		var out := port.facing
		var across := Vector3(absf(out.z), 0, absf(out.x))
		var along := out.abs()
		var wide := 16.0 if port.type == ConnectorDef.STREET else 8.0
		var face := Vector3(port.pos.x, port.pos.y, port.pos.z)
		var lane := AABB(face + out * 1.0 - across * (wide * 0.5 + 20.0), Vector3.ZERO).expand(face + out * 60.0 + across * (wide * 0.5 + 20.0) + Vector3.UP * 80.0)
		# Towers of the backdrop that would stand in the street.
		_sky_groups = _sky_groups.filter(func(group: Array) -> bool:
			return not group.any(func(box: Array) -> bool: return AABB(box[0] - box[1] * 0.5, box[1]).intersects(lane)))
		var trees := style == &"split" and out.x > 0.5
		for i in 5:
			_sky_groups.append([[face + out * (6.1 + i * 12.0) + Vector3.DOWN * 0.56, across * (wide + 40.0) + along * 12.0 + Vector3.UP, &"meadow" if trees else &"road"]])
			for s: float in [-1.0, 1.0]:
				var side: Vector3 = across * s * (wide * 0.5 + 1.2)
				if trees:
					for k in 5:
						var h := rng.randf_range(8.0, 14.0)
						var at: Vector3 = face + side + across * s * rng.randf_range(1.5, 16.0) + out * (1.5 + i * 12.0 + rng.randf_range(0.0, 11.0))
						_sky_groups.append([[at + Vector3.UP * (h * 0.5 - 0.1), Vector3(h * 0.31, h, h * 0.31), &"tree"]])
				else:
					var tall := rng.randf_range(10.0, 21.0)
					_sky_groups.append([[face + side + across * s * 7.0 + out * (6.2 + i * 12.0) + Vector3.UP * (tall * 0.5 - 1.0), across * 14.0 + along * 11.6 + Vector3.UP * (tall + 2.0)]])

## Woodland that simply carries on past the edge of the room: tiles of ground with trees, each its own group, so a
## neighbouring room replaces exactly the tiles it stands on.
func _grove_groups(rng: RandomNumberGenerator) -> void:
	var b := bounds
	var xs := [b.position.x - 62.0, b.position.x - 40.0, b.position.x - 18.0, b.position.x, b.end.x, b.end.x + 18.0, b.end.x + 40.0, b.end.x + 62.0]
	var zs := [b.position.z - 62.0, b.position.z - 40.0, b.position.z - 18.0, b.position.z, b.end.z, b.end.z + 18.0, b.end.z + 40.0, b.end.z + 62.0]
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			if i == 3 and j == 3:
				continue
			var lo := Vector2(xs[i], zs[j])
			var hi := Vector2(xs[i + 1], zs[j + 1])
			var mid := (lo + hi) * 0.5
			var group: Array = [[Vector3(mid.x, -0.56, mid.y), Vector3(hi.x - lo.x, 1.0, hi.y - lo.y), &"meadow"]]
			for k in int((hi.x - lo.x) * (hi.y - lo.y) / 42.0):
				var h := rng.randf_range(7.5, 14.5)
				var at := Vector2(rng.randf_range(lo.x + 1.6, hi.x - 1.6), rng.randf_range(lo.y + 1.6, hi.y - 1.6))
				group.append([Vector3(at.x, h * 0.5 - 0.1, at.y), Vector3(h * 0.31, h, h * 0.31), &"tree"])
			_sky_groups.append(group)

## Three stacked, slightly turned skirts and a trunk: the far relative of forest_mesh.pine().
static func _append_far_tree(e: Dictionary, tower: AABB) -> void:
	var c := tower.get_center()
	var h := tower.size.y
	var r := tower.size.x * 0.5
	for i in 3:
		var y := tower.position.y + h * (0.32 + i * 0.235)
		var turn := Basis(Vector3.UP, c.x * 1.3 + c.z + i * 0.7)
		append_cyl(e, Transform3D(turn, Vector3(c.x, y + h * 0.04, c.z)), r * (1.0 - i * 0.26), 0.02, h * 0.38, 6, false)
	append_cyl(e, Transform3D(Basis.IDENTITY, Vector3(c.x, tower.position.y + h * 0.11, c.z)), h * 0.016, h * 0.014, h * 0.22, 5, false)

const NEAR_WOOD := 42.0        ## up to here a tree of the backdrop has boughs, behind it the three skirts of _append_far_tree() are enough

## A spruce to be seen from ten metres: whorls of hanging boughs, lit above and dark below, 1 m tall. Half the triangles of
## forest_mesh.pine(), one mesh for all of them (MultiMesh), so that drawing the backdrop anew stays cheap.
static var _spruce: ArrayMesh
static var _spruce_lock := Mutex.new()

static func _near_tree() -> ArrayMesh:
	_spruce_lock.lock()
	if _spruce == null:
		var parts := []
		for i in 3:
			parts.append({"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()})
		var rng := RandomNumberGenerator.new()
		rng.seed = 4711
		append_cyl(parts[2], Transform3D(Basis.IDENTITY, Vector3.UP * 0.49), 0.017, 0.003, 0.98, 6, false)
		for i in 11:
			var t := i / 10.0
			var turn := rng.randf() * TAU
			for k in 5:
				var y := lerpf(0.17, 0.94, t) + rng.randf_range(-0.022, 0.022)
				var reach := lerpf(0.19, 0.022, pow(t, 0.85))
				var a := turn + TAU * k / 5.0 + rng.randf_range(-0.3, 0.3)
				var out := Vector3(cos(a), 0, sin(a)) * reach * rng.randf_range(0.7, 1.15)
				var side := Vector3(-out.z, 0, out.x) * 0.27
				var root := Vector3.UP * (y + 0.02)
				var tip := out + Vector3.UP * (y - reach * rng.randf_range(0.0, 0.3))
				var ridge := out * 0.5 + Vector3.UP * (y + 0.014)
				for s: float in [-1.0, 1.0]:
					var wing := out * rng.randf_range(0.5, 0.75) + side * s + Vector3.UP * (y - reach * 0.17)
					_leaf(parts[0], parts[1], root, wing, ridge)
					_leaf(parts[0], parts[1], ridge, wing, tip)
		var mesh := ArrayMesh.new()
		for i in 3:
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = parts[i]["v"]
			arr[Mesh.ARRAY_NORMAL] = parts[i]["n"]
			arr[Mesh.ARRAY_INDEX] = parts[i]["i"]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			mesh.surface_set_material(i, ChunkMats.get_mat([&"pine", &"pine_dark", &"earth_dark"][i]))
		_spruce = mesh
	_spruce_lock.unlock()
	return _spruce

static func _wood_of(poses: Array[Transform3D]) -> MultiMesh:
	if poses.is_empty():
		return null
	var wood := MultiMesh.new()
	wood.transform_format = MultiMesh.TRANSFORM_3D
	wood.mesh = _near_tree()
	wood.instance_count = poses.size()
	for i in poses.size():
		wood.set_instance_transform(i, poses[i])
	return wood

func _plant_wood(wood: MultiMesh) -> void:
	if _sky_wood == null:
		if wood == null:
			return
		_sky_wood = MultiMeshInstance3D.new()
		_sky_wood.name = "SkylineWood"
		_sky_wood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_sky_wood)
	_sky_wood.multimesh = wood

static func _leaf(green: Dictionary, dark: Dictionary, a: Vector3, b: Vector3, d: Vector3) -> void:
	var n := (d - a).cross(b - a).normalized()
	if n.y < 0.0:
		n = -n
		var swap := b
		b = d
		d = swap
	for e: Array in [[green, [a, b, d], n], [dark, [a, d, b], -n]]:
		var v: PackedVector3Array = e[0]["v"]
		var nn: PackedVector3Array = e[0]["n"]
		var ii: PackedInt32Array = e[0]["i"]
		var base := v.size()
		for p: Vector3 in e[1]:
			v.append(p)
			nn.append(e[2])
		ii.append_array(PackedInt32Array([base, base + 1, base + 2]))
		e[0]["v"] = v
		e[0]["n"] = nn
		e[0]["i"] = ii

## Two overlapping rows of ridges along one side.
func _ridge_groups(rng: RandomNumberGenerator, side: float) -> void:
	var gy: float = _sky["ground_y"]
	var zc := bounds.position.z + bounds.size.z * 0.5
	var zh := bounds.size.z * 0.5 + 60.0
	for row in 2:
		var z := zc - zh
		while z < zc + zh:
			var size := Vector3(rng.randf_range(30.0, 42.0), rng.randf_range(11.0, 20.0) + row * 15.0 - gy, rng.randf_range(38.0, 58.0))
			var x := side * (float(_sky["x_in"]) + (50.0 if _sky.get("grove", false) else 0.0) + row * 34.0 + rng.randf() * 7.0 + size.x * 0.5)
			_sky_groups.append([[Vector3(x, gy + size.y * 0.5, z + size.z * 0.5), size, &"hill"]])
			z += size.z * 0.62

## Faceted mound inside the box `tower`, irregular but fixed per position. Flat normals carry the shading.
static func _append_ridge(e: Dictionary, tower: AABB, ground_y: float) -> void:
	var c := tower.get_center()
	var rings := [[tower.position.y, 1.0], [ground_y + (tower.end.y - ground_y) * 0.42, 0.84], [ground_y + (tower.end.y - ground_y) * 0.8, 0.5], [tower.end.y, 0.015]]
	var seg := 9
	var v: PackedVector3Array = e["v"]
	var nn: PackedVector3Array = e["n"]
	var ii: PackedInt32Array = e["i"]
	var pts: Array[PackedVector3Array] = []
	for r in rings.size():
		var line := PackedVector3Array()
		for k in seg:
			var a := TAU * (k + 0.5 * (r % 2)) / seg
			var wob := 1.0 if r == 0 else 0.78 + 0.22 * absf(sin(c.x * 1.7 + c.z * 0.9 + k * 2.3 + r * 1.1))
			var y: float = rings[r][0] - (0.0 if r == 0 or r == rings.size() - 1 else (tower.end.y - ground_y) * 0.10 * absf(sin(c.z + k * 1.9 + r)))
			line.append(Vector3(c.x + cos(a) * tower.size.x * 0.5 * rings[r][1] * wob, y, c.z + sin(a) * tower.size.z * 0.5 * rings[r][1] * wob))
		pts.append(line)
	for r in rings.size() - 1:
		for k in seg:
			var j := (k + 1) % seg
			for tri: Array in [[pts[r][k], pts[r][j], pts[r + 1][k]], [pts[r][j], pts[r + 1][j], pts[r + 1][k]]]:
				var n: Vector3 = ((tri[2] as Vector3) - (tri[0] as Vector3)).cross((tri[1] as Vector3) - (tri[0] as Vector3)).normalized()
				var out: Vector3 = ((tri[0] as Vector3) + tri[1] + tri[2]) / 3.0 - c
				if n.dot(Vector3(out.x, 0.0, out.z)) < 0.0:
					n = -n
					tri = [tri[0], tri[2], tri[1]]
				var base := v.size()
				for p: Vector3 in tri:
					v.append(p)
					nn.append(n)
				ii.append_array(PackedInt32Array([base, base + 1, base + 2]))
	e["v"] = v
	e["n"] = nn
	e["i"] = ii

## Table mountain: scree, walls and ledges in turn. Buttresses run from the foot to the top, the rim is broken, no two alike.
static func _append_mesa(e: Dictionary, tower: AABB, ground_y: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash((tower.position * 0.1).round())
	var c := tower.get_center()
	var up := tower.end.y - ground_y
	var low := tower.position.y
	var rows := [[-1.0, 1.0], [0.26, 0.86], [0.46, 0.79], [0.5, 0.7], [0.74, 0.66], [0.78, 0.55], [1.0, 0.51]]
	var seg := 15
	var turn := rng.randf() * TAU
	var spur := PackedFloat32Array()
	var rim := PackedFloat32Array()
	for k in seg:
		spur.append(rng.randf_range(0.66, 1.0) if k % 2 else rng.randf_range(0.84, 1.08))
		rim.append(rng.randf_range(-0.16, 0.0) if rng.randf() < 0.4 else rng.randf_range(-0.03, 0.05))
	var pts: Array[PackedVector3Array] = []
	for r in rows.size():
		var line := PackedVector3Array()
		for k in seg:
			var a := turn + TAU * (k + rng.randf_range(-0.12, 0.12)) / seg
			var reach: float = rows[r][1] * (1.0 if r == 0 else spur[k]) * rng.randf_range(0.97, 1.03)
			var y: float = low if r == 0 else ground_y + up * (rows[r][0] + (rim[k] if r >= rows.size() - 2 else rng.randf_range(-0.015, 0.015)))
			line.append(Vector3(c.x + cos(a) * tower.size.x * 0.5 * reach, y, c.z + sin(a) * tower.size.z * 0.5 * reach))
		pts.append(line)
	var v: PackedVector3Array = e["v"]
	var nn: PackedVector3Array = e["n"]
	var ii: PackedInt32Array = e["i"]
	var top := Vector3(c.x, ground_y + up * 1.01, c.z)
	for r in rows.size():
		for k in seg:
			var j := (k + 1) % seg
			for tri: Array in ([[pts[r][k], pts[r][j], top]] if r == rows.size() - 1 else [[pts[r][k], pts[r][j], pts[r + 1][k]], [pts[r][j], pts[r + 1][j], pts[r + 1][k]]]):
				var n: Vector3 = ((tri[2] as Vector3) - (tri[0] as Vector3)).cross((tri[1] as Vector3) - (tri[0] as Vector3)).normalized()
				var mid: Vector3 = ((tri[0] as Vector3) + tri[1] + tri[2]) / 3.0
				if n.dot(Vector3(mid.x - c.x, up * 0.35, mid.z - c.z)) < 0.0:
					n = -n
					tri = [tri[0], tri[2], tri[1]]
				var base := v.size()
				for p: Vector3 in tri:
					v.append(p)
					nn.append(n)
				ii.append_array(PackedInt32Array([base, base + 1, base + 2]))
	e["v"] = v
	e["n"] = nn
	e["i"] = ii

var _vistas: Array[Vector3] = []      ## (x centre, width, +1 near end / -1 far end): gaps in the end wall with a street beyond
var _sky_groups: Array = []           ## [[ [center, size], ... ]] one entry per skyline building (+ rooftop box), chunk space
var _sky_hidden := {}                 ## group index -> true: building removed because another chunk occupies its space
var _sky_mi: MeshInstance3D
var _sky_towers: MeshInstance3D         ## the town of the backdrop on its own: not to be seen from the open country
var _towers_shown := true
var _wood: Array[Transform3D] = []       ## trees the room itself sets on its hills
var _sky_wood: MultiMeshInstance3D       ## its trees close to the room
var _sky_floor := 0.0

## The distant ground spans 780 m, crossing other rooms even when their buildings
## are hidden. Keep it below all occupied bounds, including the owner's basement.
func _backdrop_floor(others: Array) -> float:
	var level := minf(_sky["ground_y"], bounds.position.y - 20.0)
	for other: AABB in others:
		level = minf(level, other.position.y - 2.0)
	return level

## Extend only building bases, preserving roof heights and rooftop equipment.
## Use exactly the same footprint and elevation for avoidance and drawing.
func _tower_box(box: Array) -> AABB:
	var volume := AABB((box[0] as Vector3) - (box[1] as Vector3) * 0.5, box[1])
	if volume.position.y <= float(_sky["ground_y"]) + 0.01:
		volume.size.y += volume.position.y - _sky_floor
		volume.position.y = _sky_floor
	return volume

## Hides skyline buildings that intersect any of `others` (AABBs in this chunk's space: the bounds of the other placed chunks, so a
## turning route never runs through the distant-city backdrop of an earlier chunk). Recomputed on every attach (pooled chunks move). Returns how many buildings are hidden.
func skyline_avoid(others: Array) -> int:
	skyline_think(others)
	skyline_show()
	return _sky_hidden.size()

## The slow half of it, for a worker thread: decides and builds the meshes, shows nothing. Until skyline_show() nobody else may ask
## this room about its backdrop. True when something new is waiting to be shown.
func skyline_think(others: Array) -> bool:
	if _sky_groups.is_empty():
		return false
	var previous := _sky_floor
	_sky_floor = _backdrop_floor(others)
	var hidden := {}
	for gi in _sky_groups.size():
		if _sky_hits(gi, others):
			hidden[gi] = true
	var before := _brows.duplicate()
	_brows.clear()
	for other: AABB in others:
		_raise_brow(other)
	if before != _brows or previous != _sky_floor or hidden.size() != _sky_hidden.size() or hidden.keys() != _sky_hidden.keys():
		_sky_hidden = hidden
		_draw_skyline()
	return not _sky_new.is_empty()

func _sky_hits(gi: int, others: Array) -> bool:
	for box in _sky_groups[gi]:
		var bb := _tower_box(box).grow(-0.05 if box.size() > 2 and box[2] == &"annex" else 2.0)
		for o in others:
			if bb.intersects(o as AABB):
				return true
	return false

## The rock at the end of an open valley is as high as the hills beside it. A hall behind it is higher, and its bare outer walls looked over
## the rock like a box somebody forgot there. So the rock over a gate goes on up until it hides whatever room stands behind it.
var _brows := {}                      ## port -> [height, x from, x to] of the room behind it, chunk space
const BROW_FOOT := 6.0

func _raise_brow(other: AABB) -> void:
	if not open_country():
		return
	for port: ConnectorDef in _ent + _ext:
		if port.type == ConnectorDef.STREET or port.type == ConnectorDef.ROOFTOP or absf(port.facing.z) < 0.5:
			continue
		var face := other.end.z if port.facing.z < 0.0 else other.position.z
		if absf(face - port.pos.z) > 0.6 or other.position.x > port.pos.x or other.end.x < port.pos.x:
			continue
		_brows[port] = [clampf(other.end.y + 1.2, port.pos.y + 12.0, port.pos.y + 34.0), other.position.x, other.end.x]

func _append_brows(rock: Dictionary, green: Dictionary, pale: Dictionary, near: Array[Transform3D]) -> void:
	for port: ConnectorDef in _brows:
		var into := -signf(port.facing.z)
		var high: float = _brows[port][0]
		var from: float = maxf(float(_brows[port][1]) - 5.0, bounds.position.x)
		var to: float = minf(float(_brows[port][2]) + 5.0, bounds.end.x)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([chunk_id, port.pos.round()])
		var n := maxi(6, roundi((to - from) / 2.6))
		var last := PackedVector3Array()
		var foot := port.pos.y + BROW_FOOT
		for i in n + 1:
			var x := lerpf(from, to, float(i) / n)
			var side := minf(i, n - i)
			var top := lerpf(foot + 5.0, high, clampf(side / 2.0, 0.0, 1.0)) + rng.randf_range(-0.2, 1.6)
			var row := PackedVector3Array()
			var push := rng.randf_range(-0.15, 0.35)
			for r: Array in [[0.0, 1.0], [0.3, 0.86], [0.36, 0.72], [0.64, 0.56], [0.7, 0.36], [0.95, 0.16], [1.0, 0.0]]:
				var out: float = maxf(0.03, float(r[1]) + (push if r[1] > 0.0 else 0.0) + rng.randf_range(-0.1, 0.1))
				row.append(Vector3(x + (rng.randf_range(-0.6, 0.6) if i > 0 and i < n else 0.0), lerpf(foot, top, r[0]), port.pos.z + into * (0.05 if r[1] == 0.0 else out)))
			for j in row.size() - 1:
				if i == 0:
					break
				for t: Array in ([[last[j], row[j], row[j + 1]], [last[j], row[j + 1], last[j + 1]]] if (i + j) % 2 else [[last[j], row[j], last[j + 1]], [row[j], row[j + 1], last[j + 1]]]):
					var flat := j in [1, 3] and (i + j) % 3 != 0 or j == row.size() - 2
					_two_sided(green if flat else (pale if (i * 3 + j) % 7 == 0 else rock), t[0], t[1], t[2], Vector3(0, 0.4, into))
			last = row
			if side > 0 and i % 2 == 0 and _sky.get("style") == &"hills":
				var h := rng.randf_range(6.0, 10.0)
				near.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * h), Vector3(x, top - 0.7, port.pos.z + into * 0.5)))

static func _two_sided(e: Dictionary, a: Vector3, b: Vector3, d: Vector3, out: Vector3) -> void:
	var n := (d - a).cross(b - a).normalized()
	if n.dot(out) < 0.0:
		n = -n
		var swap := b
		b = d
		d = swap
	var v: PackedVector3Array = e["v"]
	var nn: PackedVector3Array = e["n"]
	var ii: PackedInt32Array = e["i"]
	for face: Array in [[a, b, d, n], [a, d, b, -n]]:
		var base := v.size()
		for k in 3:
			v.append(face[k])
			nn.append(face[3])
		ii.append_array(PackedInt32Array([base, base + 1, base + 2]))
	e["v"] = v
	e["n"] = nn
	e["i"] = ii

## For tests: backdrop houses still standing in any of `others`.
func skyline_left_in(others: Array) -> int:
	return range(_sky_groups.size()).filter(func(gi: int) -> bool: return not _sky_hidden.has(gi) and _sky_hits(gi, others)).size()

## Wood, desert and canyon have no town behind them.
func open_country() -> bool:
	return _sky.get("style", &"city") in [&"hills", &"mesa"]

## The streamer asks for this as soon as the player stands in another room: a tower is as high as the hill in front of it is not.
func show_towers(on: bool) -> void:
	_towers_shown = on
	if _sky_towers != null:
		_sky_towers.visible = on

var _sky_new := {}                     ## drawn, not shown yet: {land, town, wood}

func _emit_skyline() -> void:
	_draw_skyline()
	skyline_show()

func _draw_skyline() -> void:
	var gy: float = _sky["ground_y"]
	var zc := bounds.position.z + bounds.size.z * 0.5
	var e := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	var bays := PackedVector2Array()
	var meadow := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	var trees := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	var near: Array[Transform3D] = _wood.duplicate()
	var brow := []
	for i in 3:
		brow.append({"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()})
	_append_brows(brow[0], brow[1], brow[2], near)
	var dry: bool = _sky.get("style") == &"mesa"
	var roads := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	var ridges := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	var mesas := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	for gi in _sky_groups.size():
		if _sky_hidden.has(gi):
			continue
		for box in _sky_groups[gi]:
			var tower := _tower_box(box)
			if box.size() > 2 and box[2] == &"road":
				append_box(roads, Transform3D(Basis.IDENTITY, tower.get_center()), tower.size, true)
				continue
			if box.size() > 2 and box[2] == &"meadow":
				append_box(meadow, Transform3D(Basis.IDENTITY, tower.get_center()), tower.size, true)
				continue
			if box.size() > 2 and box[2] == &"tree":
				var gap := maxf(maxf(bounds.position.x - tower.end.x, tower.position.x - bounds.end.x), maxf(bounds.position.z - tower.end.z, tower.position.z - bounds.end.z))
				if gap < NEAR_WOOD:
					var foot := Vector3(tower.get_center().x, tower.position.y, tower.get_center().z)
					near.append(Transform3D(Basis(Vector3.UP, foot.x * 3.7 + foot.z).scaled(Vector3(0.9 + 0.3 * absf(sin(foot.z)), 1.0, 0.9 + 0.3 * absf(sin(foot.z))) * tower.size.y), foot))
				else:
					_append_far_tree(trees, tower)
				continue
			if box.size() > 2 and box[2] == &"mesa":
				_append_mesa(mesas, tower, gy)
				continue
			if box.size() > 2 and box[2] != &"annex":
				_append_ridge(ridges, tower, gy)
				continue
			var size := tower.size
			append_box(e, Transform3D(Basis.IDENTITY, tower.get_center()), size, true)
			# Match append_box's two X faces, roof and two Z faces. Whole bays avoid sliced windows at corners.
			var floors := Vector2(0, maxf(1, roundf(size.y / 3.35)))
			var x := Vector2(maxf(1, roundf(size.x / 2.45)), 0)
			var z := Vector2(maxf(1, roundf(size.z / 2.45)), 0)
			var face_uv := PackedVector2Array([
				floors, Vector2.ZERO, z, z + floors, floors, Vector2.ZERO, z, z + floors,
				Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO,
				floors, x + floors, x, Vector2.ZERO, floors, x + floors, x, Vector2.ZERO])
			if box.size() > 2:                      # a neighbouring house, the shader knows it by the shifted bays
				for i in face_uv.size():
					face_uv[i].x += 1000.0
			bays.append_array(face_uv)
	var town := ArrayMesh.new()
	if not (e["v"] as PackedVector3Array).is_empty():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = e["v"]
		arr[Mesh.ARRAY_NORMAL] = e["n"]
		arr[Mesh.ARRAY_INDEX] = e["i"]
		arr[Mesh.ARRAY_TEX_UV] = bays
		town.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		town.surface_set_material(0, ChunkMats.get_mat(&"skyline"))
	var am := ArrayMesh.new()
	for pair in [[meadow, &"skyline_meadow"], [trees, &"skyline_tree"], [mesas, &"skyline_mesa"],
			[brow[0], &"sandstone_dark" if dry else &"rock_dark"], [brow[1], &"sandstone_light" if dry else &"moss_dark"], [brow[2], &"sandstone" if dry else &"rock"]]:
		if (pair[0]["v"] as PackedVector3Array).is_empty():
			continue
		var part := []
		part.resize(Mesh.ARRAY_MAX)
		part[Mesh.ARRAY_VERTEX] = pair[0]["v"]
		part[Mesh.ARRAY_NORMAL] = pair[0]["n"]
		part[Mesh.ARRAY_INDEX] = pair[0]["i"]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part)
		am.surface_set_material(am.get_surface_count() - 1, ChunkMats.get_mat(pair[1]))
	if not (ridges["v"] as PackedVector3Array).is_empty():
		var land := []
		land.resize(Mesh.ARRAY_MAX)
		land[Mesh.ARRAY_VERTEX] = ridges["v"]
		land[Mesh.ARRAY_NORMAL] = ridges["n"]
		land[Mesh.ARRAY_INDEX] = ridges["i"]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, land)
		am.surface_set_material(am.get_surface_count() - 1, ChunkMats.get_mat(&"skyline_hill"))
	var g := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	append_box(g, Transform3D(Basis.IDENTITY, Vector3(0, _sky_floor - 0.5, zc)), Vector3(780, 1, 780), true)
	var shift: int = g["v"].size()
	g["v"].append_array(roads["v"])
	g["n"].append_array(roads["n"])
	for i: int in roads["i"]:
		g["i"].append(i + shift)
	var arr2 := []
	arr2.resize(Mesh.ARRAY_MAX)
	arr2[Mesh.ARRAY_VERTEX] = g["v"]
	arr2[Mesh.ARRAY_NORMAL] = g["n"]
	arr2[Mesh.ARRAY_INDEX] = g["i"]
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr2)
	am.surface_set_material(am.get_surface_count() - 1, ChunkMats.get_mat(&"skyline_ground"))
	# horizon haze ring (UV.y = 0 at the bottom, 1 at the top)
	var fog := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	append_cyl(fog, Transform3D(Basis.IDENTITY, Vector3(0, (_sky_floor + gy) * 0.5 + 60.0, zc)), 360.0, 360.0, 120.0 + gy - _sky_floor, 28, false)
	var uv := PackedVector2Array()
	for k in fog["v"].size():
		uv.append(Vector2(0, 0 if (k % 2) == 0 else 1))
	var arr3 := []
	arr3.resize(Mesh.ARRAY_MAX)
	arr3[Mesh.ARRAY_VERTEX] = fog["v"]
	arr3[Mesh.ARRAY_NORMAL] = fog["n"]
	arr3[Mesh.ARRAY_TEX_UV] = uv
	arr3[Mesh.ARRAY_INDEX] = fog["i"]
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr3)
	am.surface_set_material(am.get_surface_count() - 1, ChunkMats.get_mat(&"skyline_fog"))
	_sky_new = {"land": am, "town": town, "wood": _wood_of(near)}

func skyline_show() -> void:
	if _sky_new.is_empty():
		return
	var town: ArrayMesh = _sky_new.town
	var gy: float = _sky["ground_y"]
	var zc := bounds.position.z + bounds.size.z * 0.5
	if _sky_mi == null:
		_sky_mi = MeshInstance3D.new()
		_sky_mi.name = "Skyline"
		_sky_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_sky_mi)
	_sky_mi.custom_aabb = AABB(Vector3(-400, _sky_floor - 5, zc - 400), Vector3(800, 300 + gy - _sky_floor, 800))
	_sky_mi.mesh = _sky_new.land
	if _sky_towers == null and town.get_surface_count() > 0:
		_sky_towers = MeshInstance3D.new()
		_sky_towers.name = "SkylineTowers"
		_sky_towers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sky_towers.visible = _towers_shown
		add_child(_sky_towers)
	if _sky_towers != null:
		_sky_towers.custom_aabb = _sky_mi.custom_aabb
		_sky_towers.mesh = town
	_plant_wood(_sky_new.wood)
	_sky_new = {}

func append_collar(pos: Vector3, basis: Basis, r: float) -> void:
	append_cyl(_surf(&"steel"), Transform3D(basis, pos), r, r, 0.07, 10)

# ---- GP-WLD geometry validation (props out of walls, stairs, ground backing) ---------------------------------------------
func _register_kit(model: Node3D, id: StringName) -> void:
	PropMats.style_environment(model)
	if tracing:
		model.set_meta(&"from", _drawn_by())
	_kits.append({"model": model, "id": id})

## Chunk-space AABB of the visible meshes of a dressed model.
static func model_aabb(n: Node3D, xf := Transform3D.IDENTITY) -> AABB:
	var t := xf * n.transform
	var out := AABB()
	var have := false
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out = t * (n as MeshInstance3D).mesh.get_aabb()
		have = true
	for ch in n.get_children():
		if ch is Node3D:
			var b := model_aabb(ch as Node3D, t)
			if b.size != Vector3.ZERO:
				out = b if not have else out.merge(b)
				have = true
	return out

static func _vmax(v: Vector3) -> float:
	return maxf(v.x, maxf(v.y, v.z))

func _col_aabb(i: int) -> AABB:
	var xf := (_cols[i][0] as Transform3D).affine_inverse()
	var h: Vector3 = _cols[i][1]
	return xf * AABB(-h, h * 2.0)

## Smallest penetration depth (m) of `a` into collision box `i` (<= 0 = no overlap). Tilted boxes (stair slabs) use a corner test.
func _pen(a: AABB, i: int) -> float:
	var inv: Transform3D = _cols[i][0]
	var h: Vector3 = _cols[i][1]
	var b := inv.basis
	var axis_aligned := absf(b.x.y) < 0.01 and absf(b.z.y) < 0.01 and absf(b.y.x) < 0.01 and absf(b.y.z) < 0.01
	if axis_aligned:
		var cb := _col_aabb(i)
		var lo := Vector3(maxf(a.position.x, cb.position.x), maxf(a.position.y, cb.position.y), maxf(a.position.z, cb.position.z))
		var hi := Vector3(minf(a.end.x, cb.end.x), minf(a.end.y, cb.end.y), minf(a.end.z, cb.end.z))
		var d := hi - lo
		return minf(d.x, minf(d.y, d.z))
	var inner := a.grow(-0.12)
	if inner.size.x <= 0.0 or inner.size.y <= 0.0 or inner.size.z <= 0.0:
		return 0.0
	for k in 9:
		var p := inner.get_center() if k == 8 else inner.get_endpoint(k)
		var l := inv * p
		if absf(l.x) < h.x - 0.05 and absf(l.y) < h.y - 0.05 and absf(l.z) < h.z - 0.05:
			return 0.2
	return 0.0

## Structure boxes (walls, floors, stairs) that `a` sticks into by > tol on every axis. `ignore` = envelope boxes of the prop itself.
func _blockers(a: AABB, ignore: Array, tol := 0.1) -> Array:
	var out: Array = []
	for i: int in _cols_near(a):
		if _prop_cols.has(i) or ignore.has(i):
			continue
		if _pen(a, i) > tol:
			out.append(i)
	return out

## Collision boxes that are the prop's own envelope (same size, same place): exempt from its wall check.
func _envelope_cols(a: AABB) -> Array:
	var out: Array = []
	for i: int in _cols_near(a.grow(0.5)):
		var cb := _col_aabb(i)
		if _vmax((cb.size - a.size).abs()) < 0.6 and _vmax((cb.get_center() - a.get_center()).abs()) < 0.5:
			out.append(i)
	return out

## Runs after _layout: moves dressed kit props (<= 0.8 m) out of walls or removes them (the invisible envelope box stays).
func _resolve_kits() -> void:
	for k in _kits:
		var m: Node3D = k["model"]
		var bb := model_aabb(m, Transform3D.IDENTITY)
		if bb.size == Vector3.ZERO:
			continue
		var env := _envelope_cols(bb)
		if _blockers(bb, env).is_empty():
			continue
		var fixed := false
		for r in [0.1, 0.2, 0.3, 0.45, 0.6, 0.8]:
			for dir in [Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]:
				var moved := AABB(bb.position + dir, bb.size)
				if _blockers(moved, env).is_empty():
					m.position += dir
					fixed = true
					break
			if fixed:
				break
		if not fixed:
			skipped_kits.append(String(k["id"]))
			if m.get_parent() == self:
				remove_child(m)
			m.free()
	# Add soft contacts at the final position, after removing or moving blocked props.
	for k in _kits:
		if k.has("footprint") and is_instance_valid(k["model"]):
			var placed: Node3D = k["model"]
			ChunkDress.contact(self, placed.position, k["footprint"], placed.rotation.y)
	_kits.clear()

## Problems found in the built chunk (empty = ok): props inside walls / outside bounds, stair volumes inside walls, unreachable
## landings, thin bottom-level ground. Used by tests/test_gp_wld_geometry.gd.
func validate_geometry() -> Array:
	var out: Array = []
	var lim := bounds.grow(0.4)
	for ch in get_children():
		if ch is Node3D and ch.name != &"Mesh" and not ch.name.begins_with("Skyline") and ch.name != &"Markers" and ch.name != &"Solid" and ch.name != &"WallrunSolid":
			var bb := model_aabb(ch as Node3D)
			if bb.size == Vector3.ZERO:
				continue
			var env := _envelope_cols(bb)
			var bl := _blockers(bb, env)
			if not bl.is_empty():
				out.append("prop %s %s inside structure box %s" % [ch.name, bb, _col_aabb(bl[0])])
			if bounds.has_volume() and not lim.encloses(bb):
				out.append("prop %s %s outside chunk bounds %s" % [ch.name, bb, bounds])
	for i in _cols.size():
		if not _prop_cols.has(i):
			continue
		var cb := _col_aabb(i)
		var bl := _blockers(cb, [], 0.12)
		if not bl.is_empty():
			out.append("cover box %s inside structure box %s" % [cb, _col_aabb(bl[0])])
	if bounds.has_volume():
		var bl2 := bounds.grow(0.55)
		for i in _cols.size():
			var cb2 := _col_aabb(i)
			if not bl2.encloses(cb2):
				out.append("collision box %s sticks out of chunk bounds %s (would sit inside the neighbour chunk)" % [cb2, bounds])
	for si in stair_runs.size():
		var r: Dictionary = stair_runs[si]
		out.append_array(_check_stairs(si, r["a"], r["b"], r["width"]))
	out.append_array(_check_backing())
	return out

func _column_free(p: Vector3, y0: float, y1: float) -> bool:
	var y := y0
	while y <= y1:
		if _solid_at(Vector3(p.x, y, p.z)):
			return false
		y += 0.2
	return true

func _check_stairs(si: int, a: Vector3, b: Vector3, width: float) -> Array:
	var out: Array = []
	var run := Vector3(b.x - a.x, 0, b.z - a.z)
	var dir := run.normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var rl := run.length()
	var bad := 0
	var t := 0.0
	while t <= rl:
		var sy := lerpf(a.y, b.y, t / rl)
		var c := a + dir * t
		for lat in [-width * 0.5 + 0.05, 0.0, width * 0.5 - 0.05]:
			var p: Vector3 = c + side * lat
			if not _column_free(p, sy + 0.5, sy + 1.7):
				bad += 1
		t += 0.5
	if bad > 0:
		out.append("stair %d (%s -> %s): %d samples of the flight volume are inside solid geometry" % [si, a, b, bad])
	for end in [[a - dir * 0.6, a.y, "lower"], [b + dir * 0.6, b.y, "upper"]]:
		var p: Vector3 = end[0]
		var ok := false
		for lat in [-width * 0.3, 0.0, width * 0.3]:
			var q: Vector3 = p + side * lat
			var fy := _floor_y(Vector3(q.x, float(end[1]), q.z))
			if not is_nan(fy) and absf(fy - float(end[1])) <= 0.4 and _column_free(q, fy + 0.3, fy + 1.7):
				ok = true
		if not ok:
			out.append("stair %d: %s landing at %s has no reachable floor" % [si, end[2], p])
	return out

func _depth_below(p: Vector3) -> float:
	var y := p.y
	var d := 0.0
	while d < 3.0:
		var q := Vector3(p.x, y - 0.05, p.z)
		var hit := _solid_at(q)
		if not hit:
			for bf in _backfill:
				if (bf as AABB).has_point(q):
					hit = true
					break
		if not hit:
			break
		y -= 0.1
		d += 0.1
	return d

func _check_backing() -> Array:
	var out: Array = []
	if not bounds.has_volume():
		return out
	for i in _cols.size():
		if _prop_cols.has(i):
			continue
		var cb := _col_aabb(i)
		if cb.size.y > 1.0 or cb.size.x < 1.5 or cb.size.z < 1.5 or cb.end.y - bounds.position.y > 1.0:
			continue
		var inv: Transform3D = _cols[i][0]
		if absf(inv.basis.x.y) > 0.01 or absf(inv.basis.z.y) > 0.01:
			continue
		for fx in [0.2, 0.5, 0.8]:
			for fz in [0.2, 0.5, 0.8]:
				var p := Vector3(cb.position.x + cb.size.x * fx, cb.end.y, cb.position.z + cb.size.z * fz)
				if _depth_below(p) < BACKING - 0.15:
					out.append("thin ground %s: only %.1f m of collision below at %s" % [cb, _depth_below(p), p])
					return out
	return out

# ---- resource pinning (GP-WLD) ----------------------------------------------------------------------------------------------
static var _held: Array = []

## Keeps the scenes / textures / shaders of the interactive props referenced for the whole run. Without a holder the barrel model
## (and its textures) is evicted whenever the last barrel is freed, and the next chunk with a barrel re-reads it from disk (~7 ms hitch).
static func shared_paths() -> Array:
	var paths: Array = [ExplosiveBarrel.MODEL, "res://game/world/props/hazard_barrel.gdshader", "res://game/data/default_combat.tres"]
	paths.append(ExplosiveBarrel.TEX % "diff_9f32f2d1")
	for k in PropCatalog.KINDS:
		paths.append(PropCatalog.KINDS[k]["model"])
	return paths.filter(func(p: String) -> bool: return ResourceLoader.exists(p))

static func hold_resources() -> void:
	if not _held.is_empty():
		return
	for p in shared_paths():
		_held.append(load(p))
	Hazard.tile_mesh()
