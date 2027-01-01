extends Node3D
## Endless mode: world + player + minimal environment. Seed: `--seed=N` user arg, `seed_override`, or random.
## Three scenes share it (docs/MODES.md):
## - push.tscn: Push and Daily, the straight chain of halls (`straight`)
## - endless.tscn: Roaming, the open world (game/world/open, docs/OPEN_WORLD.md), or an own route (tree meta `custom_route`)
## - endless_rooms.tscn: the older chain with forks (`rooms_mode`), used by own routes and by room tests
## Guns are the ammunition in all of them (game/combat/scarce_ammo.gd).
## Dying reloads this scene (PlayerHealth.auto_restart) = new random seed.

@export var seed_override := -1
@export var dummies := false
@export var enemies := true
@export var rooms_mode := false
@export var straight := false
const ScarceAmmo := preload("res://game/combat/scarce_ammo.gd")
var streamer: ChunkStreamer            ## room chain (null in the open world)
var encounters: Node                   ## ChunkEncounters or OpenEncounters, always named "Encounters"
var world: SectorStreamer              ## open world (null in rooms mode)
var player: Node3D
var _air_t := 0.0

func _enter_tree() -> void:
	# A direct launch skips ShiftLoading. Keep the same warm-up scope as a
	# normal Push launch so zombie-only effects do not build during play.
	if straight:
		var fx := get_node_or_null("/root/FxDirector")
		if fx != null and "warm_mode" in fx and fx.warm_mode.is_empty():
			fx.warm_mode = "push"
	ScarceAmmo.begin(get_tree(), not straight)      # Push has two guns and nothing else
	NetShare.maker(&"gun", preload("res://game/combat/weapon_drop.gd").make)

func _exit_tree() -> void:
	ScarceAmmo.end(get_tree())

func _ready() -> void:
	set_meta(&"fx_biome", &"industrial")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.36, 0.45, 0.58)
	sm.sky_horizon_color = Color(0.66, 0.68, 0.7)
	sm.ground_horizon_color = Color(0.5, 0.5, 0.5)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.64, 0.6)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)
	var ui := Node.new()
	ui.name = "UI"
	ui.set_script(load("res://game/ui/ui_root.gd"))
	add_child(ui)
	var push := PushRun.new()   # Endless Push loop: multiplier score, halls, boards, meter (game/modes/push_run.gd)
	push.name = "Push"
	push.mode = &"push" if straight else (&"route" if rooms_mode or get_tree().has_meta(&"custom_route") else &"roaming")
	add_child(push)
	player = (load("res://game/player/player.tscn") as PackedScene).instantiate() as Node3D
	player.name = "Player"
	add_child(player)
	var s := seed_override
	var daily := DailySeed.active(get_tree())
	if not daily.is_empty():
		s = int(daily["seed"])   # a ranked Daily always takes precedence over debug seed overrides
	var net := get_node_or_null("/root/Net")   # by path: autoload identifiers do not exist in `-s` test runs
	if net != null and net.active:
		s = net.seed_value   # both PCs build the same world
	if s < 0:
		s = preload("res://game/world/gen/room_prep.gd").take_seed() if straight else randi()
	var rooms: Array = []
	if get_tree().has_meta(&"custom_route"):
		var route: Variant = get_tree().get_meta(&"custom_route")
		get_tree().remove_meta(&"custom_route")
		if daily.is_empty() and ChunkGenerator.valid_route(route):
			s = int(route.seed)
			rooms = route.rooms
	var ms := -1.0
	if rooms_mode or not rooms.is_empty():
		ms = _start_rooms(s, rooms)
	else:
		ms = _start_open(s)
	if OS.is_debug_build():
		print("ENDLESS seed %d %s start %.1f ms" % [s, "rooms" if world == null else "open world", ms])
	if net != null and net.active:
		net.world_ready.call_deferred(self, player, "endless", s)

func _start_rooms(s: int, rooms: Array) -> float:
	streamer = ChunkStreamer.new()
	streamer.name = "Streamer"
	streamer.player = player
	streamer.placeholder_dummies = dummies
	streamer.straight = straight
	add_child(streamer)
	var enc: ChunkEncounters = PushEncounters.new() if straight else ChunkEncounters.new()
	enc.name = "Encounters"
	enc.streamer = streamer
	enc.enabled = enemies
	add_child(enc)
	encounters = enc
	var ms := streamer.regenerate(s, rooms)
	if straight:
		var push := get_node("Push") as PushRun
		push.watch(enc as PushEncounters)
	player.get_node("CameraRig").yaw = 0.0   # face -Z
	return ms

func _start_open(s: int) -> float:
	set_meta(&"fx_biome", &"street")           # outdoor air until the district profiles take over
	world = SectorStreamer.new()
	world.name = "World"
	world.player = player
	add_child(world)
	var enc := OpenEncounters.new()
	enc.name = "Encounters"
	enc.world = world
	enc.enabled = enemies
	add_child(enc)
	encounters = enc
	return world.start(s)

## Open world: hand the district mix at the player to FxDirector (it owns sky, fog and grading).
func _process(dt: float) -> void:
	if world == null or world.plan == null:
		return
	_air_t -= dt
	if _air_t > 0.0:
		return
	_air_t = 0.1
	var fx := get_node_or_null("/root/FxDirector")
	if fx != null and fx.has_method(&"set_district_air"):
		var p := world.player_gen()
		fx.set_district_air(world.plan.blend(p.x, p.z))
