extends RefCounted
## Installed during the shop's chunk bake. The actor starts behind the wall
## and plants its palms 1.25 m later, directly on the concrete sill.
static func install(shop: ChunkBase, center: Vector3, inward: Vector3, side: int) -> Dictionary:
	var frame := Basis.looking_at(-inward, Vector3.UP)
	shop.boxx(Transform3D(frame, center + Vector3.UP * 0.45), Vector3(2.4, 0.9, 0.50), &"concrete")
	shop.vboxc(center + frame * Vector3(0, 0.85, 0), Vector3(2.44, 0.09, 0.57), &"trim_light", frame)
	# Recess the service passage beyond the approach so the opening never
	# looks out onto the sky or into an adjacent wing.
	shop.vboxc(center + frame * Vector3(0, 1.60, -2.80), Vector3(2.80, 3.40, 0.12), &"corrugated", frame)
	for y: float in [-0.06, 3.10]:
		shop.vboxc(center + frame * Vector3(0, y, -1.42), Vector3(2.80, 0.12, 2.85), &"steel", frame)
	for sign_x: float in [-1, 1]:
		shop.vboxc(center + frame * Vector3(1.34 * sign_x, 1.55, -1.42), Vector3(0.12, 3.14, 2.85), &"brick_dark", frame)
		shop.vboxc(center + frame * Vector3(1.21 * sign_x, 1.95, 0.23), Vector3(0.13, 2.18, 0.14), &"rust", frame)
		shop.vboxc(center + frame * Vector3(1.21 * sign_x, 1.22, 0.31), Vector3(0.13, 0.51, 0.025), &"hazard", frame)
	shop.vboxc(center + frame * Vector3(0, 2.40, -2.72), Vector3(1.32, 0.07, 0.05), &"lamp_warm", frame)
	# Keep the vault and shots unobstructed. Only the player capsule needs
	# containment when jumping out past the broken boards.
	var clip := StaticBody3D.new()
	clip.collision_layer = FallGuard.CLIP_LAYER
	clip.collision_mask = 0
	var hull := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4, 2.1, 0.12)
	hull.shape = shape
	clip.add_child(hull)
	clip.transform = Transform3D(frame, center + Vector3.UP * 1.95)
	shop.add_child(clip)
	return {"annex": side, "outside": center - inward * 1.25, "inside": center + inward * 1.35, "sill": 0.9}
