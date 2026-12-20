extends RefCounted

const Budget := preload("res://game/data/chunks/streaming_budget.gd")

func run() -> Array:
	var failures := []
	var config := Budget.new()
	if not config.under_pressure(320, false, 0) or not config.under_pressure(-1, true, 0):
		failures.append("low or unavailable RAM did not preserve pressure")
	var recovered := 0
	for i in config.recovery_samples:
		recovered = config.recovery_count(4096, recovered)
		if config.under_pressure(4096, true, recovered) != (i + 1 < config.recovery_samples):
			failures.append("RAM recovery hysteresis failed")
	if config.recovery_count(800, recovered) != 0:
		failures.append("RAM dip must interrupt recovery")
	if not (config.reserve_limit(false, true) < config.reserve_limit(true, false) and config.reserve_limit(true, false) < config.reserve_limit(false, false)):
		failures.append("detached-room cache is not reduced on constrained profiles")
	if config.port_bonus(8, 0, 0) <= config.port_bonus(38, 0, 0) or config.port_bonus(20, 15, 0) <= config.port_bonus(20, -15, 0):
		failures.append("approaching an exit must prefetch sooner")
	var first := ChunkGenerator.Placed.new()
	var second := ChunkGenerator.Placed.new()
	first.def = ChunkDef.new()
	second.def = ChunkDef.new()
	first.def.tags = PackedStringArray(["start"])
	first.def.exits = [ConnectorDef.make(ConnectorDef.DOOR, false, Vector3.FORWARD * 12, Vector3.FORWARD)]
	first.def.entries = [ConnectorDef.make(ConnectorDef.DOOR, true, Vector3.ZERO, Vector3.BACK)]
	second.def.entries = [ConnectorDef.make(ConnectorDef.ROOFTOP, true, Vector3.ZERO, Vector3.BACK)]
	second.origin = Vector3.RIGHT * 18
	second.id = 1
	if not ChunkStreamer.prefer_room(second, first, Vector3.RIGHT * 17):
		failures.append("equal-depth priority ignored the actual entry")
	var stream := ChunkStreamer.new()
	stream.gen = ChunkGenerator.new(42, [first.def, second.def])
	stream.gen.placed = [first, second]
	first.depth = 2
	second.depth = 3
	second.prevs = [0]
	stream.live[1] = null
	stream._safe_depth = 5
	if stream._return_depth() != 2:
		failures.append("an open roof should keep one more approach")
	second.lane = "B"
	if stream._return_depth() != 3:
		failures.append("a two-room lane should seal at its own entrance")
	first.lane = "B"
	if stream._return_depth() != 2:
		failures.append("the first room of a three-room lane became inaccessible")
	stream._pressure = true
	if stream._return_depth() != 3:
		failures.append("RAM pressure lost the guaranteed two-depth return")
	stream.live.clear()
	stream._pool_limit = 1
	var cached := ChunkBase.new()
	var spare := ChunkBase.new()
	if not stream._retain_static(&"a", cached) or stream._retain_static(&"b", spare):
		failures.append("global cache limit must apply across room types")
	if stream._take_pool(&"a") != cached or stream._pool_size != 0:
		failures.append("dequeue did not return the cache slot")
	stream.pool.clear()
	cached.free()
	spare.free()
	stream.free()
	return failures
