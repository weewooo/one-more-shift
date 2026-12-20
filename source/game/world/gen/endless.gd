extends Node3D
## Endless mode: streamer + player + minimal environment. Seed: `--seed=N` user arg, `seed_override`, or random.
## Dying reloads this scene (PlayerHealth.auto_restart) = new random seed. Call `streamer.regenerate(seed)` for an in-place restart.

@export var seed_override := -1
@export var dummies := false
@export var enemies := true
var streamer: ChunkStreamer
var encounters: ChunkEncounters
var player: Node3D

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
	add_child(push)
	player = (load("res://game/player/player.tscn") as PackedScene).instantiate() as Node3D
	player.name = "Player"
	add_child(player)
	streamer = ChunkStreamer.new()
	streamer.name = "Streamer"
	streamer.player = player
	streamer.placeholder_dummies = dummies
	add_child(streamer)
	encounters = ChunkEncounters.new()
	encounters.name = "Encounters"
	encounters.streamer = streamer
	encounters.enabled = enemies
	add_child(encounters)
	var s := seed_override
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			s = int(a.substr(7))
	var daily := DailySeed.active(get_tree())
	if not daily.is_empty():
		s = int(daily["seed"])   # a ranked Daily always takes precedence over debug seed overrides
	var net := get_node_or_null("/root/Net")   # by path: autoload identifiers do not exist in `-s` test runs
	if net != null and net.active and net.session != null and net.session.seed >= 0:
		s = net.session.seed   # a joined client builds the host world from the host seed
	if s < 0:
		s = randi()
	var rooms: Array = []
	if get_tree().has_meta(&"custom_route"):
		var route: Variant = get_tree().get_meta(&"custom_route")
		get_tree().remove_meta(&"custom_route")
		if daily.is_empty() and (net == null or not net.active) and ChunkGenerator.valid_route(route):
			s = int(route.seed)
			rooms = route.rooms
	var ms := streamer.regenerate(s, rooms)
	print("ENDLESS seed %d regenerate %.1f ms" % [s, ms])
	player.get_node("CameraRig").yaw = 0.0   # face -Z
	if net != null and net.active:
		net.world_ready.call_deferred(self, player, "endless", s)
