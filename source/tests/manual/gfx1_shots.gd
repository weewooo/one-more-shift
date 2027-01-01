extends Node
## GFX-1 look capture (GUI, via tools\bg.ps1): res://tests/manual/gfx1_shots.tscn --resolution 2560x1440 -- <tag> <seed>
## Same cameras every run (before/after): room views along the route, two biome transitions walked in 2 m steps,
## combat (muzzle + impacts + blast), sky view. PNGs to docs/reports/GFX-1/<tag>/s<seed>_<name>.png.
var world: Node3D
var st: ChunkStreamer
var rig: Node
var out := ""
var seed_v := 42
var failed := false
var varied := false
var first_density := -1.0

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := "%s/s%d_%s.png" % [out, seed_v, name]
	var frame := get_viewport().get_texture().get_image()
	var fx := get_node("/root/FxDirector")
	var env := PostFx._find_world(world).environment
	if frame.save_png(path) != OK or frame.get_size() != Vector2i(2560, 1440):
		failed = true
	if not is_equal_approx(env.tonemap_exposure, fx.profile.exposure) or env.volumetric_fog_density > 0.01:
		failed = true
	if first_density < 0:
		first_density = env.volumetric_fog_density
	if not is_equal_approx(env.volumetric_fog_density, first_density):
		varied = true
	print("GFX1 AIR ", name, " ", env.volumetric_fog_density, " exposure ", env.tonemap_exposure)
	print("GFX1 SHOT ", path, " biome ", get_node("/root/FxDirector").biome)

func _place(pos: Vector3, fwd: Vector3, pitch := 0.0) -> void:
	var pl := world.player as CharacterBody3D
	pl.global_position = pos
	pl.velocity = Vector3.ZERO
	pl.reset_physics_interpolation()
	rig.yaw = atan2(-fwd.x, -fwd.z)
	rig.pitch = pitch

func _fwd(p: ChunkGenerator.Placed) -> Vector3:
	return GenMath.rot(Vector3(0, 0, -1), p.q)

func _entry(p: ChunkGenerator.Placed) -> Vector3:
	if p.def.entries.is_empty():   # start room: spawn point
		return st.chunk_world_pos(0, ChunkStreamer.START_LOCAL) - _fwd(p) * 3.0
	return (p.entry_world(0)["pos"] as Vector3) - st.offset

## Main route: one placed chunk per depth whose entry touches an exit of the previous one.
func _route(n: int) -> Array:
	var r: Array = [st.gen.placed[0]]
	while r.size() < n:
		var last := r.back() as ChunkGenerator.Placed
		var nxt: ChunkGenerator.Placed = null
		for p in st.gen.placed:
			var pp := p as ChunkGenerator.Placed
			if pp.depth == last.depth + 1:
				for i in last.def.exits.size():
					if (last.exit_world(i)["pos"] as Vector3).distance_to(pp.entry_world(0)["pos"]) < 1.0:
						nxt = pp
			if nxt:
				break
		if nxt == null:
			break
		r.append(nxt)
	return r

func _biome(p: ChunkGenerator.Placed) -> StringName:
	var idx := st.gen.placed.find(p)
	var c: Node = st.live.get(idx)
	return c.fx_biome() if c and c.has_method("fx_biome") else &"?"

## Walks the player toward p.entry in steps until the chunk is live.
func _stream_to(p: ChunkGenerator.Placed) -> void:
	var idx := st.gen.placed.find(p)
	for k in 40:
		if st.live.has(idx):
			return
		_place(_entry(p) + Vector3(0, 0.3, 0) - _fwd(p) * 2.0, _fwd(p))
		await _frames(20)

func _ready() -> void:
	# PowerShell swallows a bare "--", so bg.ps1 runs pass tag and seed as env vars GFX1_TAG / GFX1_SEED
	var args := OS.get_cmdline_user_args()
	var tag := OS.get_environment("GFX1_TAG") if OS.has_environment("GFX1_TAG") else (args[0] if args.size() > 0 else "x")
	seed_v = int(OS.get_environment("GFX1_SEED")) if OS.has_environment("GFX1_SEED") else (int(args[1]) if args.size() > 1 else 42)
	out = ProjectSettings.globalize_path("res://docs/reports/GFX-1/" + tag)
	DirAccess.make_dir_recursive_absolute(out)
	world = (load("res://game/world/gen/endless_rooms.tscn") as PackedScene).instantiate() as Node3D
	world.enemies = false
	world.seed_override = seed_v
	add_child(world)
	st = world.streamer
	world.player.health.auto_restart = false
	rig = world.player.get_node("CameraRig")
	st.gen.ensure_depth(14)
	await _frames(60)
	var route := _route(9)
	print("GFX1 route ", route.map(func(p: ChunkGenerator.Placed) -> String: return "%s" % p.def.id))
	# room views (entry, looking in) for the first 8 chunks; the first two biome changes are walked right away
	# (both chunks still live) in 2 m steps, 0.35 s per step (roughly a jog). Combat in room 2.
	var tn := 0
	for i in mini(route.size(), 8):
		var p := route[i] as ChunkGenerator.Placed
		await _stream_to(p)
		if i > 0 and tn < 2 and _biome(p) != _biome(route[i - 1]):
			var door := _entry(p) + Vector3(0, 0.3, 0)
			var f := _fwd(p)
			_place(door - f * 8.0, f)
			await _secs(2.5)
			var step := 0
			for d in range(-8, 12, 2):
				_place(door + f * float(d), f)
				await _secs(0.35)
				await _shot("walk%d_%02d" % [tn, step])
				step += 1
			tn += 1
		_place(_entry(p) + Vector3(0, 0.3, 0) + _fwd(p) * 3.0, _fwd(p), -0.05)
		await _secs(2.5)
		await _shot("room%d_%s_%s" % [i, p.def.id, _biome(p)])
		if i == 2:
			_place(_entry(p) + Vector3(0, 0.3, 0) + _fwd(p) * 3.0, _fwd(p), 0.45)
			await _secs(1.5)
			await _shot("room%d_up" % i)
			_place(_entry(p) + Vector3(0, 0.3, 0) + _fwd(p) * 3.0, _fwd(p), -0.08)
			await _secs(1.5)
			var holder: WeaponHolder = world.player.weapon_holder
			for k in 4:
				Events.shot_fired.emit(holder.defs[0])
				await _frames(2)
			await _shot("combat_muzzle")
			get_tree().call_group(&"hanging_fixtures", &"blast", _entry(p) + _fwd(p) * 11.0 + Vector3(0, 0.2, 0))
			await _frames(8)
			await _shot("combat_blast")
			await _secs(0.8)
			await _shot("combat_smoke")
	print("GFX1 checks failed=", failed, " varied=", varied, " transitions=", tn)
	world.queue_free()
	await _frames(4)
	get_tree().quit(1 if failed or not varied or tn < 2 else 0)
