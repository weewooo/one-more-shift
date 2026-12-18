class_name DecalPool
extends Node3D
## Persistent decals (bullet holes, scorch, blood) with a hard FIFO budget: the oldest decal is recycled, never freed.

var max_count := 96
var distance_fade := 40.0
var placed := 0                       ## total placements (tests)
var _decals: Array[Decal] = []
var _next := 0
var _variant := 0

func configure(max_decals: int, fade: float) -> void:
	max_count = max_decals
	distance_fade = fade
	while _decals.size() > max_count:
		_decals.pop_back().queue_free()
	_next = 0

func count() -> int:
	return _decals.size()

func add(kind: String, pos: Vector3, normal: Vector3, size: float, tint := Color.WHITE) -> Decal:
	if max_count <= 0 or "decals" in FxPools.skip:
		return null
	var d: Decal
	if _decals.size() < max_count:
		d = Decal.new()
		d.cull_mask = 1                ## render layer 1 (world geometry)
		d.normal_fade = 0.35
		d.upper_fade = 0.2
		d.lower_fade = 0.2
		add_child(d)
		d.top_level = true
		_decals.append(d)
	else:
		d = _decals[_next]
		_next = (_next + 1) % _decals.size()
	_variant += 1
	d.texture_albedo = FxTextures.decal(kind, _variant % 3)
	d.modulate = tint
	d.size = Vector3(size, 0.28, size)
	d.distance_fade_enabled = true
	d.distance_fade_begin = distance_fade
	d.distance_fade_length = 10.0
	var up := normal.normalized()
	var side := Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.95 else Vector3.FORWARD
	var x := up.cross(side).normalized()
	var z := x.cross(up).normalized()
	var b := Basis(x, up, z).rotated(up, randf() * TAU)
	d.transform = Transform3D(b, pos)
	placed += 1
	return d
