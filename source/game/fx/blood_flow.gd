extends RefCounted
## High-intensity shot marks. The existing FIFO owns the only decal.
## Wall textures use local +Z downhill. A static edge stays at the impact while the runs lengthen.
static var _walls: Array[Texture2D] = []

static func _runnels(variant: int) -> Texture2D:
	if _walls.is_empty():
		_walls.resize(3)
	var index := posmod(variant, 3)
	if _walls[index] == null:
		_walls[index] = _wall(index)
	return _walls[index]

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
	cancel(d)
	var downhill := Vector3.DOWN.slide(normal)
	var wall := downhill.length_squared() > 0.28
	if wall:
		downhill = downhill.normalized()
		d.basis = Basis(normal.cross(downhill), normal, downhill)
		d.texture_albedo = _runnels(variant)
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

## A moving press or retracting spike plate cannot use a world-space stain.
## Keep the projection in the existing FIFO and follow its actual carrier until
## it fades. The mask's origin is one quarter of its height from the top.
const TRACK_SECONDS := 6.0

static func runnel_growth(seconds: float) -> float:
	return 0.72 * smoothstep(0.18, 1.16, seconds) + 0.28 * smoothstep(1.05, 2.45, seconds)

func moving_stain(pool: DecalPool, carrier: Node3D, at: Vector3, face: Vector3, size: float) -> void:
	var normal := (carrier.global_basis * face).normalized()
	if Vector3.DOWN.slide(normal).length_squared() < 0.28:
		return
	var mark := pool.add("blood", carrier.to_global(at), normal, size)
	if mark == null:
		return
	cancel(mark)
	var stamp := _runnels(pool.placed)
	mark.texture_albedo = stamp
	var mount: WeakRef = weakref(carrier)
	_run_down(0.0, mark, stamp, mount, at, face, size)
	var tween := mark.create_tween()
	mark.set_meta(&"blood_flow", tween)
	tween.tween_method(_run_down.bind(mark, stamp, mount, at, face, size), 0.0, TRACK_SECONDS, TRACK_SECONDS)

static func _run_down(seconds: float, mark: Decal, stamp: Texture2D, mount: WeakRef, at: Vector3, face: Vector3, size: float) -> void:
	if not is_instance_valid(mark) or mark.is_queued_for_deletion() or mark.texture_albedo != stamp:
		return
	var carrier := mount.get_ref() as Node3D
	if not carrier or not carrier.is_inside_tree() or not carrier.is_visible_in_tree() or FxQuality.gore() < 0.75:
		mark.modulate.a = 0.0
		return
	var n := (carrier.global_basis * face).normalized()
	var downhill := Vector3.DOWN.slide(n).normalized()
	if downhill.is_zero_approx():
		mark.modulate.a = 0.0
		return
	var growth := runnel_growth(seconds)
	var span := size * (0.50 + 1.25 * growth)
	mark.global_basis = Basis(n.cross(downhill), n, downhill)
	mark.global_position = carrier.to_global(at) + downhill * span * 0.25
	mark.size = Vector3(size * (0.72 + 0.08 * growth), 0.17, span)
	mark.modulate = Color(1.0 - 0.32 * growth, 0.68, 0.62, 1.0 - smoothstep(TRACK_SECONDS - 1.0, TRACK_SECONDS, seconds))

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
