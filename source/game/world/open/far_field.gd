extends Node3D
## L2 far field of the open world: closes the horizon beyond the 5 x 5 live sectors, without colliders.
## - one coarse ground mesh (40 m grid) under everything out to the view distance, a little below the real ground,
## - one tile per far sector: the silhouettes its recipes report (SectorRecipe.far) and conifer shapes on forest ground,
##   hidden while the real sector is live, so a building never exists twice and never leaves a gap,
## - the haze ring of the existing outdoor rooms (skyline_fog) at the view distance.
## Tiles and ground are built on worker threads from the plan and only swapped in on the main thread.

const S := WorldPlan.SECTOR
const SHADER := preload("res://game/world/open/far_block.gdshader")
const Registry := preload("res://game/world/open/recipes/registry.gd")
const Mast := preload("res://game/world/open/relay_mast.gd")
const MAX_REACH := 9
const BATCH := 6

var streamer: SectorStreamer
var reach := 5                         ## far sectors beyond the anchor, from the camera's view distance
var tiles := {}                        ## Vector2i -> Node3D
var _near := {}                        ## Vector2i -> true while the real sector is live
var _jobs: Array = []                  ## [{task, keys, nodes}]
var _ground: MeshInstance3D
var _ground_job := {}
var _ground_anchor := Vector2i(1 << 30, 0)
var _haze: MeshInstance3D
var _dirty := false
var _check_t := 0.0
static var _mat: ShaderMaterial
static var _tree: ArrayMesh

static func warm() -> void:
	if _mat != null:
		return
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	# Conifer silhouette: trunk and three stacked cones, flat pine colours.
	var e := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	ChunkBase.append_cyl(e, Transform3D(Basis.IDENTITY, Vector3(0, 1.2, 0)), 0.22, 0.16, 2.4, 5, false)
	var trunk := e
	e = {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	ChunkBase.append_cyl(e, Transform3D(Basis.IDENTITY, Vector3(0, 4.2, 0)), 2.5, 0.9, 4.4, 6, false)
	ChunkBase.append_cyl(e, Transform3D(Basis.IDENTITY, Vector3(0, 10.2, 0)), 1.2, 0.0, 4.0, 6, false)
	var dark := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	ChunkBase.append_cyl(dark, Transform3D(Basis.IDENTITY, Vector3(0, 7.4, 0)), 1.9, 0.6, 3.6, 6, false)
	_tree = ArrayMesh.new()
	for part: Array in [[trunk, &"earth_dark"], [e, &"pine"], [dark, &"pine_dark"]]:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = part[0]["v"]
		arr[Mesh.ARRAY_NORMAL] = part[0]["n"]
		arr[Mesh.ARRAY_INDEX] = part[0]["i"]
		_tree.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_tree.surface_set_material(_tree.get_surface_count() - 1, ChunkMats.get_mat(part[1]))

func setup(s: SectorStreamer) -> void:
	warm()
	streamer = s
	for t: Node3D in tiles.values():
		t.queue_free()
	tiles.clear()
	_update_reach()
	# The first ring is ready before the first frame; the rest fills in behind the haze.
	var first: Array = []
	for key: Vector2i in SectorStreamer._window(s.anchor, mini(reach, 5)):
		if SectorStreamer.ring(key, s.anchor) > s.radius:
			first.append(key)
	var nodes: Array = []
	nodes.resize(first.size())
	var job := func(i: int) -> void:
		nodes[i] = _make_tile(first[i])
	SectorStreamer.wait_group(WorkerThreadPool.add_group_task(job, first.size(), -1, true, "far field start"))
	for i in first.size():
		_place(first[i], nodes[i])
	_swap_ground(_make_ground(s.anchor), s.anchor)
	if _haze == null:
		_haze = _make_haze()
		add_child(_haze)
	_dirty = true

func moved() -> void:
	_dirty = true

func set_near(key: Vector2i, on: bool) -> void:
	if on:
		_near[key] = true
	else:
		_near.erase(key)
	var t := tiles.get(key) as Node3D
	if t != null:
		t.visible = not on

func rebased(d: Vector3) -> void:
	for t: Node3D in tiles.values():
		t.position -= d
	if _ground != null:
		_ground.position -= d

func _update_reach() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var view := cam.far if cam != null else 400.0
	reach = clampi(ceili(view / S), 3, MAX_REACH)
	if _haze != null:
		var r := minf(view, MAX_REACH * S) * 0.96
		_haze.scale = Vector3(r, 1.0, r)

func _process(dt: float) -> void:
	if streamer == null or streamer.plan == null:
		return
	_check_t -= dt
	if _check_t <= 0.0:
		_check_t = 1.0
		var before := reach
		_update_reach()
		if reach != before:
			_dirty = true
	if _haze != null and streamer.player != null:
		var p := streamer.player.global_position
		_haze.position = Vector3(p.x, 0.0, p.z)
	# finished jobs: at most one batch of tiles and one ground swap per frame
	for i in _jobs.size():
		var j: Dictionary = _jobs[i]
		if WorkerThreadPool.is_task_completed(j.task):
			SectorStreamer.wait_task(j.task)
			_jobs.remove_at(i)
			for k in (j.keys as Array).size():
				_place(j.keys[k], j.nodes[k])
			break
	if not _ground_job.is_empty() and WorkerThreadPool.is_task_completed(_ground_job.task):
		SectorStreamer.wait_task(_ground_job.task)
		_swap_ground(_ground_job.node, _ground_job.anchor)
		_ground_job = {}
	if not _dirty:
		return
	var a := streamer.anchor
	if _ground_job.is_empty() and a != _ground_anchor:
		var rec := {"anchor": a, "node": null}
		rec["task"] = WorkerThreadPool.add_task(_ground_work.bind(rec, a), false, "far ground")
		_ground_job = rec
	for key: Vector2i in tiles.keys():
		if SectorStreamer.ring(key, a) > reach + 1:
			(tiles[key] as Node3D).queue_free()
			tiles.erase(key)
	if _jobs.size() >= 2:
		return
	var busy := {}
	for j: Dictionary in _jobs:
		for key: Vector2i in j.keys:
			busy[key] = true
	var missing: Array = []
	for key: Vector2i in SectorStreamer._window(a, reach):
		if not tiles.has(key) and not busy.has(key):
			missing.append(key)
	if missing.is_empty():
		_dirty = a != _ground_anchor
		return
	missing.sort_custom(func(k1: Vector2i, k2: Vector2i) -> bool:
		var d1 := (k1 - a).length_squared()
		var d2 := (k2 - a).length_squared()
		return d1 < d2 if d1 != d2 else (k1.x < k2.x if k1.x != k2.x else k1.y < k2.y))
	var keys := missing.slice(0, BATCH)
	var nodes: Array = []
	nodes.resize(keys.size())
	var job := {"keys": keys, "nodes": nodes}
	job["task"] = WorkerThreadPool.add_task(_tile_work.bind(keys, nodes), false, "far tiles")
	_jobs.append(job)

func _place(key: Vector2i, node: Node3D) -> void:
	if node == null:
		return
	if tiles.has(key) or SectorStreamer.ring(key, streamer.anchor) > reach + 1:
		node.free()
		return
	node.position = streamer.sector_origin(key)
	node.visible = not _near.has(key)
	add_child(node)
	tiles[key] = node

func _swap_ground(node: MeshInstance3D, a: Vector2i) -> void:
	if _ground != null:
		_ground.queue_free()
	_ground = node
	_ground_anchor = a
	node.position = streamer.sector_origin(a - Vector2i(MAX_REACH, MAX_REACH)) - Vector3(0, 0.0, 0)
	add_child(node)

# ---- worker side ---------------------------------------------------------------------------------------------------------------
func _ground_work(rec: Dictionary, a: Vector2i) -> void:
	rec["node"] = _make_ground(a)

func _tile_work(keys: Array, nodes: Array) -> void:
	for i in keys.size():
		nodes[i] = _make_tile(keys[i])

## Silhouettes and conifers of one sector. Uses the same recipe choice as the sector canvas.
func _make_tile(key: Vector2i) -> Node3D:
	var plan := streamer.plan
	var root := Node3D.new()
	root.name = "Far_%d_%d" % [key.x, key.y]
	var lots := plan.lots(key.x, key.y)
	var boxes: Array = []
	var taken := {}
	for lot: Dictionary in lots:
		if lot.role == &"mast":
			boxes.append_array(Mast.far(lot))
			continue
		var recipe := Registry.pick(plan, key.x, key.y, lot, taken)
		if recipe != null:
			taken[recipe] = true
			boxes.append_array(recipe.far(lot))
	if not boxes.is_empty():
		var e := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
		var uv := PackedVector2Array()
		var col := PackedColorArray()
		for b: Array in boxes:
			var size: Vector3 = b[1]
			ChunkBase.append_box(e, Transform3D(Basis.IDENTITY, b[0]), size, true)
			var plain := size.x < 3.0 or size.z < 3.0 or size.y < 5.0
			var floors := Vector2(0, maxf(1, roundf(size.y / 3.4)))
			var x := Vector2(maxf(1, roundf(size.x / 3.2)), 0)
			var z := Vector2(maxf(1, roundf(size.z / 3.2)), 0)
			if plain:
				for k in 20:
					uv.append(Vector2(-1, -1))
			else:
				uv.append_array(PackedVector2Array([
					floors, Vector2.ZERO, z, z + floors, floors, Vector2.ZERO, z, z + floors,
					Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO,
					floors, x + floors, x, Vector2.ZERO, floors, x + floors, x, Vector2.ZERO]))
			for k in 20:
				col.append(b[2])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = e["v"]
		arr[Mesh.ARRAY_NORMAL] = e["n"]
		arr[Mesh.ARRAY_INDEX] = e["i"]
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_COLOR] = col
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(0, _mat)
		var mi := MeshInstance3D.new()
		mi.name = "Blocks"
		mi.mesh = am
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	# conifers where the forest is, 10 m jittered cells, not on lots or roads
	var xfs: Array = []
	var ox := key.x * S
	var oz := key.y * S
	if not plan.sector_flat(key.x, key.y):
		for iz in 8:
			for ix in 8:
				var x := (ix + plan.hf(key.x * 8 + ix, key.y * 8 + iz, 701)) * 10.0
				var z := (iz + plan.hf(key.x * 8 + ix, key.y * 8 + iz, 702)) * 10.0
				var w := plan.weights(ox + x, oz + z)
				if plan.hf(key.x * 8 + ix, key.y * 8 + iz, 703) > w[WorldPlan.FOREST] * 0.9:
					continue
				var inside := false
				for lot: Dictionary in lots:
					if (lot.rect as Rect2).grow(1.0).has_point(Vector2(x, z)):
						inside = true
				if inside or plan.road_distance(key.x, key.y, x, z) < 2.0:
					continue
				var s := 0.75 + plan.hf(key.x * 8 + ix, key.y * 8 + iz, 704) * 0.6
				xfs.append(Transform3D(Basis(Vector3.UP, s * 9.0).scaled(Vector3(s * 1.5, s, s * 1.5)), Vector3(x, plan.ground_y(ox + x, oz + z) - 0.3, z)))
	if not xfs.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _tree
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Trees"
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
	return root

## Coarse ground under the whole far field: the terrain without road and lot cuts, lowered so it never pokes through
## the real ground of a live sector.
func _make_ground(a: Vector2i) -> MeshInstance3D:
	var plan := streamer.plan
	var n := (MAX_REACH * 2 + 1) * 2
	var step := S * 0.5
	var ox := (a.x - MAX_REACH) * S
	var oz := (a.y - MAX_REACH) * S
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var col := PackedColorArray()
	var ii := PackedInt32Array()
	var uv2 := PackedVector2Array()
	for iz in n + 1:
		for ix in n + 1:
			var wx := ox + ix * step
			var wz := oz + iz * step
			var w := plan.weights(wx, wz)
			var hill := w[WorldPlan.FOREST] + w[WorldPlan.QUARRY]
			var y := -0.5
			if hill > 0.0:
				y = plan.raw_y(wx, wz) - 0.5 - 3.0 * minf(hill * 4.0, 1.0)
			v.append(Vector3(ix * step, y, iz * step))
			nn.append(Vector3.UP)
			var c := Color(0, 0, 0)
			for k in 5:
				c += SectorCanvas.TINT[k] * w[k]
			c.a = 1.0
			col.append(c)
			uv2.append(Vector2(w[WorldPlan.FOREST], w[WorldPlan.QUARRY]))
	for iz in n:
		for ix in n:
			var i0 := iz * (n + 1) + ix
			ii.append_array(PackedInt32Array([i0, i0 + n + 2, i0 + n + 1, i0, i0 + 1, i0 + n + 2]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv2
	arr[Mesh.ARRAY_INDEX] = ii
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, SectorCanvas.ground_material(Vector2(ox, oz)))
	var mi := MeshInstance3D.new()
	mi.name = "FarGround"
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## Horizon haze card of the outdoor rooms (skyline_fog): unit cylinder, scaled to the view distance.
func _make_haze() -> MeshInstance3D:
	var fog := {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	ChunkBase.append_cyl(fog, Transform3D(Basis.IDENTITY, Vector3(0, 30.0, 0)), 1.0, 1.0, 180.0, 40, false)
	var uv := PackedVector2Array()
	for k in (fog["v"] as PackedVector3Array).size():
		uv.append(Vector2(0, 0 if (k % 2) == 0 else 1))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = fog["v"]
	arr[Mesh.ARRAY_NORMAL] = fog["n"]
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = fog["i"]
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, ChunkMats.get_mat(&"skyline_fog"))
	var mi := MeshInstance3D.new()
	mi.name = "HorizonHaze"
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-1, -60, -1), Vector3(2, 240, 2))
	return mi

func _exit_tree() -> void:
	for j: Dictionary in _jobs:
		SectorStreamer.wait_task(j.task)
		for n in j.nodes:
			if n != null:
				(n as Node).free()
	_jobs.clear()
	if not _ground_job.is_empty():
		SectorStreamer.wait_task(_ground_job.task)
		if _ground_job.node != null:
			(_ground_job.node as Node).free()
		_ground_job = {}
