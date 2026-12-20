extends RefCounted

const MAPS := preload("res://game/world/online_maps.gd")

func run() -> Array:
	var failures: Array = []
	ChunkMats.warm()
	var room := Node3D.new()
	for id: String in ["Floor", "WallN", "WallS", "WallE", "WallW", "PlayerClip", "RunWall"]:
		var body := StaticBody3D.new()
		body.name = id
		room.add_child(body)
	for id in [0, -1, 5]:
		MAPS.build(room, id)
		if room.get_child_count() != 7:
			failures.append("Unknown and default maps must preserve the test room")
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	for id in [1, 2, 3, 4]:
		MAPS.build(room, id)
		var layout := room.get_node("OnlineMap") as ChunkBase
		if room.has_node("RunWall") or not room.has_node("PlayerClip") or not room.has_node("Floor"):
			failures.append("Sandbox and perimeter replacement on map %d" % id)
		if layout.chunk_id != [&"freight_yard", &"turbine_bay", &"skybridge", &"relay_court"][id - 1]:
			failures.append("Map ID %d" % id)
		if not layout.skipped_kits.is_empty():
			failures.append("Map %d removed cover visuals %s" % [id, layout.skipped_kits])
		var walls := layout.get_node("AtriumGarden/WallrunSolid" if id == 3 else "WallrunSolid")
		if not walls.is_in_group(&"wallrun") or walls.get_child_count() < 4:
			failures.append("Map %d wallrun surfaces" % id)
		var shapes := layout.find_children("*", "CollisionShape3D", true, false)
		for side: float in [-1, 1]:
			var start := Vector3(0, 1, 15 * side)
			if not _blocked(shapes, capsule, start, Vector3(0, 0, -10 * side)):
				failures.append("Map %d exposed spawn" % id)
			for lane: float in [-1, 1]:
				var flank := Vector3(18 * lane, 1, 15 * side)
				var elbow := Vector3(3.2 * lane, 1, 8 * side)
				var way := [start, Vector3(elbow.x, 1, start.z), elbow, Vector3(0, 1, elbow.z), Vector3(0, 1, 0)]
				_path(shapes, capsule, way, failures, id)
				_path(shapes, capsule, [start, flank, Vector3(flank.x, 1, 0)], failures, id)
		if id == 3:
			_skybridge(layout, shapes, capsule, failures)
		if id == 4:
			_relay(layout, shapes, capsule, failures)
		var hook := Vector3(0, 5.2, [0, 6, 3, 0][id - 1])
		if not _blocked(shapes, capsule, hook, Vector3.UP * 6):
			failures.append("Map %d grapple beam" % id)
	room.free()
	return failures

func _path(shapes: Array, capsule: CapsuleShape3D, way: Array, failures: Array, id: int) -> void:
	for i in range(1, way.size()):
		if _blocked(shapes, capsule, way[i - 1], way[i] - way[i - 1]):
			failures.append("Map %d blocked %s to %s" % [id, way[i - 1], way[i]])

func _blocked(shapes: Array, capsule: CapsuleShape3D, start: Vector3, motion: Vector3) -> bool:
	# Swept upright bounding box is conservative for the round player capsule.
	var half := Vector3(capsule.radius, capsule.height * 0.5, capsule.radius)
	for shape: CollisionShape3D in shapes:
		var box := shape.shape as BoxShape3D
		var xf := shape.transform
		var node := shape.get_parent() as Node3D
		while node.name != &"OnlineMap":
			xf = node.transform * xf
			node = node.get_parent() as Node3D
		# Reject a stair crest below the feet before checking the sloped face.
		var world := xf * AABB(-box.size * 0.5, box.size)
		if minf(start.y, start.y + motion.y) - half.y > world.end.y:
			continue
		var inv := xf.affine_inverse()
		var local_half := (inv.basis.y.abs() * (half.y - capsule.radius)) + Vector3.ONE * capsule.radius
		var extent := box.size * 0.5 + local_half
		var bounds := AABB(-extent, extent * 2.0)
		if bounds.intersects_segment(inv * start, inv * (start + motion)) != null:
			return true
	return false

func _skybridge(layout: ChunkBase, shapes: Array, capsule: CapsuleShape3D, failures: Array) -> void:
	var garden := layout.get_node("AtriumGarden") as ChunkBase
	if garden.stair_runs.size() != 4:
		failures.append("Skybridge needs four stair approaches")
	for stair: Dictionary in garden.stair_runs:
		var landing: Vector3 = garden.position + stair.b
		var foot: Vector3 = garden.position + stair.a
		if not is_equal_approx(landing.y, 4) or not is_zero_approx(foot.y):
			failures.append("Skybridge stair height")
		var approach := Vector3(foot.x, 1, signf(foot.z) * 15)
		_path(shapes, capsule, [approach, foot + Vector3(0, 1, signf(foot.z) * 0.5)], failures, 3)
		var rise := Vector3.UP * 1.15
		_path(shapes, capsule, [foot + rise, landing + rise], failures, 3)
		var deck := landing + Vector3.UP
		_path(shapes, capsule, [deck, Vector3(deck.x, 5, 0), Vector3(0, 5, 0)], failures, 3)
	var sight := CapsuleShape3D.new()
	sight.radius = 0.005
	sight.height = 0.01
	for side: float in [-1, 1]:
		var spawn := Vector3(0, 1.65, 15 * side)
		for lookout: Vector3 in [Vector3(0, 5.65, 1.4 * side), Vector3(11.5, 5.65, 5.5 * side), Vector3(-11.5, 5.65, 5.5 * side)]:
			if not _blocked(shapes, sight, spawn, lookout - spawn):
				failures.append("Skybridge spawn exposed to %s" % lookout)
	for x: int in range(-12, 13):
		if not _blocked(shapes, capsule, Vector3(x, 5, 0), Vector3.DOWN * 0.2):
			failures.append("Skybridge missing deck at x=%d" % x)

func _relay(layout: ChunkBase, shapes: Array, capsule: CapsuleShape3D, failures: Array) -> void:
	if layout.stair_runs.size() != 4:
		failures.append("Relay Court needs two approaches per building")
	for stair: Dictionary in layout.stair_runs:
		var foot: Vector3 = stair.a
		var landing: Vector3 = stair.b
		var rise := Vector3.UP * 1.15
		var mid := Vector3(9, 0, 4) * signf(landing.x)
		_path(shapes, capsule, [foot + rise, landing + rise, mid + Vector3.UP * 4.55], failures, 4)
		_path(shapes, capsule, [mid + Vector3(-5, 1, 0), mid + Vector3(5, 1, 0)], failures, 4)
		if not _blocked(shapes, capsule, mid + Vector3.UP * 4.4, Vector3.DOWN * 0.3):
			failures.append("Relay Court deck missing")
	var sight := CapsuleShape3D.new()
	sight.height = 0.01
	sight.radius = 0.005
	for s: float in [-1, 1]:
		var start := Vector3(0, 1.65, 15 * s)
		for point in [Vector3(7 * s, 5.05, 8 * s), Vector3(-9 * s, 5.05, -4 * s)]:
			if not _blocked(shapes, sight, start, point - start):
				failures.append("Relay Court spawn exposed to %s" % point)
