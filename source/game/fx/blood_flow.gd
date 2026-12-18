extends RefCounted
## High-intensity shot marks. The existing FIFO owns the only decal.
## Wall textures use local +Z downhill. A static edge stays at the impact while the runs lengthen.
var _walls: Array[Texture2D] = []

func cancel(d: Decal) -> void:
	if d.has_meta(&"blood_flow"):
		var old := d.get_meta(&"blood_flow") as Tween
		if old and old.is_valid():
			old.kill()
		d.remove_meta(&"blood_flow")

## A weak bone reference lets streamed or removed bodies disappear immediately.
## Recycled decals reject stale callbacks, including a bullet hole replacing a wound.
func follow(d: Decal, socket: BoneAttachment3D, size: float) -> void:
	cancel(d)
	var local := socket.global_transform.affine_inverse() * d.global_transform
	d.size = Vector3(size, 0.17, size)
	var tween := d.create_tween()
	d.set_meta(&"blood_flow", tween)
	tween.tween_method(_track.bind(d, d.texture_albedo, weakref(socket), local, size), 0.0, 1.0, 5.0)

static func _track(t: float, d: Decal, stamp: Texture2D, owner_ref: WeakRef, local: Transform3D, size: float) -> void:
	if not is_instance_valid(d) or d.texture_albedo != stamp:
		return
	var socket := owner_ref.get_ref() as BoneAttachment3D
	if not socket or not socket.is_inside_tree() or FxQuality.gore() < 0.75:
		d.modulate.a = 0.0
		return
	var spread := smoothstep(0.0, 0.15, t)
	d.global_transform = socket.global_transform * local
	d.size = Vector3(size * (1.0 + 0.18 * spread), 0.17, size * (1.0 + 0.42 * spread))
	d.modulate.a = 1.0 - smoothstep(0.76, 1.0, t)

func settle(d: Decal, size: float, normal: Vector3, variant: int) -> void:
	var downhill := Vector3.DOWN.slide(normal)
	var wall := downhill.length_squared() > 0.28
	if wall:
		downhill = downhill.normalized()
		d.basis = Basis(normal.cross(downhill), normal, downhill)
		if _walls.is_empty():
			_walls.resize(3)
		var index := variant % 3
		if _walls[index] == null:
			_walls[index] = _wall(index)
		d.texture_albedo = _walls[index]
		d.size = Vector3(size * 0.68, 0.085, size * 0.54)
		d.position += downhill * d.size.z * 0.25
	else:
		d.size = Vector3(size * 0.68, 0.08, size * 0.86)
	# Reusing a high-intensity slot replaces its tween. Other kinds replace its texture.
	var tween := d.create_tween()
	d.set_meta(&"blood_flow", tween)
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_method(_spread.bind(d, d.texture_albedo, size, wall), 0.0, 1.0, 1.08 if wall else 0.54)

static func _spread(t: float, d: Decal, stamp: Texture2D, size: float, wall: bool) -> void:
	if not is_instance_valid(d) or d.is_queued_for_deletion() or d.texture_albedo != stamp:
		return
	if wall:
		var length := size * (0.54 + 1.08 * t)
		# Incremental displacement also survives a streaming origin shift.
		d.position += d.basis.z * (length - d.size.z) * 0.25
		d.size = Vector3(size * (0.68 + 0.045 * t), 0.085, length)
	else:
		d.size = Vector3(size * (0.68 + 0.22 * t), 0.08, size * (0.86 + 0.36 * t))

## Three small cached masks, all irregular drops and tapering rivulets in the same stamp.
static func _wall(index: int) -> Texture2D:
	var img := Image.create(64, 96, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 297 + 19 * index
	for i in 26:
		var angle := i * 2.4
		var r := rng.randf_range(0.35, 1.0)
		var radius := rng.randi_range(1, 3) if i < 13 else rng.randi_range(4, 8)
		_drop(img, 32 + roundi(cos(angle) * r * 25), 24 + roundi(sin(angle) * r * 16), radius)
	_drop(img, 32, 24, 13)
	for i in 4:
		var x := 19 + 8 * i + rng.randi_range(-2, 2)
		var end := 88 if i == 1 + index % 2 else rng.randi_range(39, 72)
		for y in range(24, end):
			var bend := roundi(sin(i * 2.0 + y * 0.1))
			_drop(img, x + bend, y, 2 if y < 35 else 1)
		_drop(img, x + roundi(sin(i * 2.0 + end * 0.1)), end, 2)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _drop(img: Image, x: int, y: int, r: int) -> void:
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy > r * r or x + dx < 1 or x + dx >= 63 or y + dy < 1 or y + dy >= 95:
				continue
			var rim := dx * dx + dy * dy > r * r * 0.63
			img.set_pixel(x + dx, y + dy, Color(0.43, 0.018, 0.021, 0.89) if rim else Color(0.66, 0.028, 0.03, 0.98))
