class_name DecalPool
extends Node3D
## Persistent decals (bullet holes, scorch, blood on bodies) with a hard FIFO budget: the oldest decal is recycled, never freed.
## Blood on floors and walls is liquid and lives in `liquid`, with its own slots.

const Palette := preload("res://game/fx/gore/blood_palette.gd")
const Liquid := preload("res://game/fx/gore/blood_liquid.gd")
var liquid: Liquid
var max_count := 96
var distance_fade := 40.0
var placed := 0                       ## total placements (tests)
var _decals: Array[Decal] = []
var _next := 0
var _variant := 0

const DRY_START := 4.0     ## s a stain stays fresh
const DRY_TIME := 14.0     ## s until it is a little darker and dull
const DRY_TONE := 0.8      ## stays red
const STEP := 0.2
var _clock := 0.0
var _step_left := 0.0
var _scene := 0            ## id of the scene the stains belong to

func _process(dt: float) -> void:
	# This pool outlives every scene. Without this the stains of the last match lie on the floor of the next world.
	var scene := get_tree().current_scene
	var id := scene.get_instance_id() if scene != null else 0
	if id != _scene:
		if _scene != 0:
			clear()
		_scene = id
	_clock += dt
	_step_left -= dt
	if _step_left > 0.0:
		return
	_step_left = STEP
	for d in _decals:
		var last := float(d.get_meta(&"wet", -1.0))
		if last <= DRY_TONE:
			continue
		# Relative steps keep the tint and the fade that other systems put on the same stain.
		var tone := lerpf(1.0, DRY_TONE, smoothstep(DRY_START, DRY_START + DRY_TIME, _clock - float(d.get_meta(&"born", 0.0))))
		if is_equal_approx(tone, last):
			continue
		var f := tone / last
		d.modulate = Color(d.modulate.r * f, d.modulate.g * f, d.modulate.b * f, d.modulate.a)
		d.set_meta(&"wet", tone)
		if tone < 0.88:
			d.texture_orm = FxTextures.sheen(false)

func configure(max_decals: int, fade: float) -> void:
	max_count = max_decals
	if liquid == null:
		liquid = Liquid.new()
		add_child(liquid)
		liquid.top_level = true
	liquid.configure(max_decals if not "decals" in FxPools.skip else 0)
	distance_fade = fade
	while _decals.size() > max_count:
		_decals.pop_back().queue_free()
	_next = 0

func clear() -> void:
	for d in _decals:
		d.queue_free()
	_decals.clear()
	_next = 0
	if liquid != null:
		liquid.clear()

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
	var blood := kind == "blood"
	# Blood is opaque. A translucent stain lets a blue floor shine through and turns purple. How much there is shows in the size.
	d.modulate = Color(tint * Palette.shade(self, pos, normal.normalized()), 1.0) if blood else tint
	d.texture_orm = FxTextures.sheen(true) if blood else null
	d.set_meta(&"wet", 1.0 if blood else -1.0)
	d.set_meta(&"born", _clock)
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
