extends RefCounted
## GP-WLD geometry validation (headless logic, no physics server).
## Per chunk scene (ChunkBase.validate_geometry):
##  1) no dressed kit prop / cover box penetrates a wall or floor (the generator already nudges or drops kit props that would),
##  2) every stair flight is free of solids over its whole width (nothing "half in the wall") and both landings are reachable
##     (floor within 0.4 m of the end height just beyond each end, free headroom above it),
##  3) every collision box stays inside its chunk bounds (+0.55 m seam plate) so it cannot sit inside a neighbour's wall,
##  4) walkable bottom-level ground is backed by >= 1.2 m of collision (no tunnelling through thin floors).
## Per seed: after ChunkBase.skyline_avoid no distant-city backdrop building (the dark blue bars) stands inside any other chunk.
## Per seed (SEEDS layouts x CHUNKS chunks): colliders of chunks that are NOT connected by an edge never overlap each other.

const MAX_REPORT := 30
const SEEDS := 60
const CHUNKS := 14

func run() -> Array:
	var f: Array = []
	ChunkMats.warm()
	for id in ChunkLibrary.IDS:
		var n := (load(ChunkLibrary.scene_path(id)) as PackedScene).instantiate() as ChunkBase
		n.build_static()
		for m in n.validate_geometry():
			f.append("%s: %s" % [id, m])
		if not n.skipped_kits.is_empty():
			f.append("%s: kit props dropped because they sat in walls: %s" % [id, n.skipped_kits])
		n.free()
	f.append_array(_seed_overlaps())
	f.append_array(_skyline_overlaps())
	return f.slice(0, MAX_REPORT)

func _seed_overlaps() -> Array:
	var f: Array = []
	var lib := ChunkLibrary.all()
	for s in SEEDS:
		var g := ChunkGenerator.new(500 + s * 31, lib)
		if not g.generate_chunks(CHUNKS):
			continue
		var linked := {}
		for e in g.edges:
			linked["%d_%d" % [mini(e["a"], e["b"]), maxi(e["a"], e["b"])]] = true
		for i in g.placed.size():
			for j in range(i + 1, g.placed.size()):
				if linked.has("%d_%d" % [i, j]):
					continue
				var a := (g.placed[i] as ChunkGenerator.Placed).aabb
				var b := (g.placed[j] as ChunkGenerator.Placed).aabb
				if a.intersects(b):
					f.append("seed %d: unconnected chunks %d (%s) and %d (%s) overlap" % [500 + s * 31, i, (g.placed[i] as ChunkGenerator.Placed).def.id, j, (g.placed[j] as ChunkGenerator.Placed).def.id])
					break
	return f

var skyline_hits_before := 0   ## informational: backdrop buildings that would have stood inside another chunk without skyline_avoid

func _skyline_overlaps() -> Array:
	var f: Array = []
	var lib := ChunkLibrary.all()
	var cache := {}
	for s in SEEDS:
		var g := ChunkGenerator.new(900 + s * 17, lib)
		if not g.generate_chunks(CHUNKS):
			continue
		for i in g.placed.size():
			var pl := g.placed[i] as ChunkGenerator.Placed
			if not cache.has(pl.def.id):
				var n := (load(ChunkLibrary.scene_path(pl.def.id)) as PackedScene).instantiate() as ChunkBase
				n.build_static()
				cache[pl.def.id] = n
			var node: ChunkBase = cache[pl.def.id]
			if node._sky_groups.is_empty():
				continue
			var inv := pl.xform().affine_inverse()
			var others: Array = []
			for j in g.placed.size():
				if j != i:
					others.append(inv * (g.placed[j] as ChunkGenerator.Placed).aabb)
			var hidden := node.skyline_avoid(others)
			skyline_hits_before += hidden
			for gi in node._sky_groups.size():
				if node._sky_hidden.has(gi):
					continue
				for box in node._sky_groups[gi]:
					var bb := AABB((box[0] as Vector3) - (box[1] as Vector3) * 0.5, box[1])
					for o in others:
						if bb.intersects(o as AABB):
							f.append("seed %d chunk %d (%s): skyline building still inside another chunk" % [900 + s * 17, i, pl.def.id])
	for k in cache:
		(cache[k] as Node).free()
	print("GP-WLD skyline: %d backdrop buildings hidden over %d seeds x %d chunks" % [skyline_hits_before, SEEDS, CHUNKS])
	return f
