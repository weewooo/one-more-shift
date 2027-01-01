extends Node
## Autoload "FxDirector": owns every visual and mix effect that is not part of gameplay logic. It listens (Events,
## the `hanging_fixtures` blast callback that Explosion.detonate already makes, the player's landed signal) instead of
## being called, so gameplay code needs no changes. Budgets and looks come from FxQuality / FxProfile / FxTuning.
## Headless runs skip all rendering side (tests build the pieces directly).

const CombatWarm := preload("res://game/fx/combat_warm.gd")
const PipelineWarm := preload("res://game/fx/pipeline_warm.gd")
const ItemWarm := preload("res://game/fx/item_warm.gd")
const WARM_SLICE_US := 4000            ## main thread time of the warm-up per frame
const WARM_BATCH := 6                  ## surfaces drawn for the first time per frame
const BLEND_DISTANCE := 6.0
const BIOMES := {
	&"hall": preload("res://game/fx/data/profile_hall.tres"),
	&"factory": preload("res://game/fx/data/profile_factory.tres"),
	&"street": preload("res://game/fx/data/profile_street.tres"),
	&"roof": preload("res://game/fx/data/profile_roof.tres"),
	&"tunnel": preload("res://game/fx/data/profile_tunnel.tres"),
	&"city": preload("res://game/fx/data/profile_city.tres"),
	&"industry": preload("res://game/fx/data/profile_industry.tres"),
	&"harbor": preload("res://game/fx/data/profile_harbor.tres"),
	&"forest": preload("res://game/fx/data/profile_forest.tres"),
	&"quarry": preload("res://game/fx/data/profile_quarry.tres"),
	# Air of the Push sectors: goods halls, works and water share one neutral air each; colour comes from lamps and daylight.
	&"push_freight": preload("res://game/fx/data/profile_push_freight.tres"),
	&"push_works": preload("res://game/fx/data/profile_push_works.tres"),
	&"push_water": preload("res://game/fx/data/profile_push_water.tres"),
	&"push_city": preload("res://game/fx/data/profile_push_city.tres"),
	&"push_oldtown": preload("res://game/fx/data/profile_push_oldtown.tres"),
	&"push_heights": preload("res://game/fx/data/profile_push_heights.tres"),
	&"push_rails": preload("res://game/fx/data/profile_push_rails.tres"),
	&"push_dust": preload("res://game/fx/data/profile_push_dust.tres"),
	&"push_dry": preload("res://game/fx/data/profile_push_dry.tres"),
	&"push_tram": preload("res://game/fx/data/profile_push_tram.tres"),
	&"push_army": preload("res://game/fx/data/profile_push_army.tres"),
}
const SKY_STEP := 0.02                 ## colour step of the blended sky gradient
const SCAN_INTERVAL := 0.3

var quality: FxQuality
var profile: FxProfile
var tuning: FxTuning
var pools: FxPools
var decals: DecalPool
var impacts: ImpactFx
var muzzle: MuzzleFx
var explosions: ExplosionFx
var screen: ScreenFx
var mix: AudioMix
var visuals := true
var blast_radius := 9.0
var _scene: Node
var _scan_t := 0.0
var _player_connected: Node
var _shot_pending := false
var _pending_shift := Vector3.ZERO
var biome := &"hall"
var flash_scale := 1.0              ## flash_reduction: scales muzzle and blast light bursts
## Parts of the preparation, in the order the menu works through them. A mode waits only for its own.
const PARTS: Array[StringName] = [&"base", &"rooms", &"zombie"]
const PARTS_ROOMS: Array[StringName] = [&"base", &"rooms"]
const PARTS_ZOMBIE: Array[StringName] = [&"base", &"zombie"]
var _warm_have := {}                ## part -> settings (_pipeline_key) it was prepared for
var warm_mode := ""                 ## what the loading screen is about to open, "" in the menu
var _warming := false
var _veiled := false
const VEIL_FRAMES := 90                ## at most, for the first rooms to take their places
var _warm_share := 0.0
var _part := &""                    ## being prepared now
var _drawn := false                 ## all of it is drawn, only the engine still works on it
var _slice_at := 0
var warm_seconds := 0.0             ## length of the last warm-up (tests, log)
var _settings_pending := false
var _lighting_dirty := false
var _districts := {}                ## chunk id -> district profile key

func _ready() -> void:
	add_to_group(&"hanging_fixtures")      ## Explosion.detonate calls blast(pos) on this group
	process_priority = 100
	visuals = DisplayServer.get_name() != "headless"
	tuning = load("res://game/fx/data/fx_tuning.tres")
	var combat := load("res://game/data/default_combat.tres")
	if combat and combat.get("explosion_radius") != null:
		blast_radius = float(combat.explosion_radius)
	mix = AudioMix.new()
	mix.name = "AudioMix"
	add_child(mix)
	mix.setup(tuning)
	_connect_events()
	if visuals:
		if (BIOMES[&"hall"] as FxProfile).hard_wanted():
			_harden_soldiers(BIOMES[&"hall"])
		_build()
		get_tree().node_added.connect(_on_node_added)

## A/B look variant: the soldiers' shader gets the same one-step light as ChunkMats.harden, without highlights. In memory only.
func _harden_soldiers(look: FxProfile) -> void:
	var kit := preload("res://game/enemies/field_kit.gdshader")
	if not kit.code.contains("void light()"):
		kit.code += "\nvoid light() {\n\tDIFFUSE_LIGHT += smoothstep(-%.3f, %.3f, dot(NORMAL, LIGHT)) * ATTENUATION * LIGHT_COLOR / PI;\n}\n" % [look.hard_edge, look.hard_edge]

## Lights that stream in with chunks get the same grade as the scene's (energy, haze cones, contact shadows).
func _on_node_added(n: Node) -> void:
	if n is ChunkBase and n.get_parent() == _scene and _scene is EnemyArena and not get_tree().get_meta(&"oms_survival", false):
		_arena_air.call_deferred(n)
	if n is MeshInstance3D and (n as MeshInstance3D).skin != null and (n as MeshInstance3D).layers & 1:
		(n as MeshInstance3D).layers |= PostFx.FIGURE_LAYER
	if n is Rifleman and FxQuality.gore() > 0.01:
		n.ready.connect(_prepare_wounds.bind(n), CONNECT_ONE_SHOT)
	if n is Light3D and not (n is DirectionalLight3D) and profile != null and quality != null:
		PostFx.apply_light(n as Light3D, profile, quality)

## An enemy gets its cuttable body on arrival, spread over frames. On the first hit the shot waited 316 ms for it.
func _prepare_wounds(actor: Rifleman) -> void:
	actor.trauma.attach(actor)

func _arena_air(room: ChunkBase) -> void:
	if not is_instance_valid(room) or room.get_parent() != _scene or not is_instance_valid(_world):
		return
	var exterior := room.fx_biome() in [&"street", &"roof"]
	PostFx.daylight(_world, exterior, quality)
	set_biome(look_of(room) if exterior else &"hall")
	biome = room.fx_biome() if exterior else &"hall"

func _build() -> void:
	_settings_pending = false
	var next := FxQuality.resolve()
	var rebuild := pools == null or quality.preset_name != next.preset_name or quality.particle_scale != next.particle_scale
	quality = next
	profile = BIOMES[&"hall"]
	if screen == null:
		screen = ScreenFx.new()
		screen.name = "ScreenFx"
		add_child(screen)
		decals = DecalPool.new()
		decals.name = "Decals"
		add_child(decals)
	if decals.max_count != quality.decal_max or pools == null:
		decals.configure(quality.decal_max, tuning.decal_distance_fade)
	if rebuild:
		_build_pools()
	var cb: Variant = FxQuality.read_setting(&"colorblind")
	screen.colorblind = int(cb) if cb != null else 0
	flash_scale = 0.4 if bool(FxQuality.read_setting(&"flash_reduction")) else 1.0
	screen.intensity = 0.0 if flash_scale < 1.0 else _screen_intensity()
	screen.configure(quality, FxQuality.read_setting(&"post_processing") != false)
	muzzle.flash_scale = flash_scale
	explosions.flash_scale = flash_scale
	if FxQuality.cmdline_preset() != "":
		PostFx.apply_viewport(get_viewport(), quality)
	if (_lighting_dirty or rebuild) and is_instance_valid(_scene) and _scene == get_tree().current_scene:
		_on_scene(_scene)
	_lighting_dirty = false
	if is_instance_valid(_scene):
		warm_up.call_deferred()

func _build_pools() -> void:
	for n in [pools, muzzle, explosions]:
		if n:
			n.queue_free()
	pools = FxPools.new()
	pools.name = "Pools"
	add_child(pools)
	pools.setup(quality, tuning)
	# Upright blast plumes can move with their emitters. Debris and impact gravity stay in world space.
	for kind in ["fireball", "smoke_column"]:
		for plume: GPUParticles3D in pools.pools[kind]:
			plume.local_coords = true
	impacts = ImpactFx.new()
	impacts.pools = pools
	impacts.decals = decals
	impacts.tuning = tuning
	muzzle = MuzzleFx.new()
	muzzle.name = "Muzzle"
	add_child(muzzle)
	muzzle.setup(pools, tuning, quality)
	explosions = ExplosionFx.new()
	explosions.name = "Explosions"
	add_child(explosions)
	explosions.setup(pools, decals, screen, tuning, quality)

## The streamer moves the rooms. Only the direct, top-level FX children live outside that hierarchy.
func rebase_world(d: Vector3) -> void:
	if pools == null or d.is_zero_approx():
		return
	if _shot_pending:
		_pending_shift += d
	for group: Node3D in [pools, decals, muzzle, explosions]:
		for child in group.get_children():
			var effect := child as Node3D
			if not effect or not effect.top_level or not effect.visible:
				continue
			var particles := effect as GPUParticles3D
			if particles and not particles.local_coords:
				# Existing world-space particles expire at the old origin. Never replay a hit.
				particles.emitting = false
				particles.visible = false
			effect.global_position -= d
			effect.reset_physics_interpolation()
	if is_instance_valid(_scene):
		var probe := _scene.get_node_or_null(PostFx.PROBE_NAME) as ReflectionProbe
		if probe:
			probe.global_position -= d
			probe.reset_physics_interpolation()

func _screen_intensity() -> float:
	var v: Variant = FxQuality.read_setting(&"gfx_screen_fx")
	return clampf(float(v), 0.0, 1.0) if v != null else 1.0

var _world: WorldEnvironment
var _streamer: ChunkStreamer

## Preview non-streamed rooms without changing the grade.
func set_biome(name: StringName, _fade := true) -> void:
	var look: FxProfile = BIOMES.get(name, profile)
	biome = look.base_biome if look != null and look.base_biome != &"" else name
	if is_instance_valid(_world) and _world.environment:
		_apply_air(look.ambient_tint, look.fog_density, look.vol_density, look.fog_color, look.ambient_gain, look.fog_energy)
		PostFx.tint_sky(_world, look.sky_top, look.sky_horizon, look.sky_ground, look.fog_color)

## District profile of a room when one lists it, otherwise its biome.
func look_of(room: ChunkBase) -> StringName:
	if _districts.is_empty():
		for key: StringName in BIOMES:
			for id in (BIOMES[key] as FxProfile).rooms:
				_districts[id] = key
	return _districts.get(room.chunk_id, room.fx_biome())

func _apply_air(tint: Color, fog: float, volume: float, haze: Color, gain: float, glare: float) -> void:
	var env := _world.environment
	if not is_equal_approx(env.fog_light_energy, glare):
		env.fog_light_energy = glare
	var energy := float(env.get_meta(&"fx_ambient_base")) * profile.ambient_scale * gain
	if not is_equal_approx(env.ambient_light_energy, energy):
		env.ambient_light_energy = energy
	var color := (env.get_meta(&"fx_ambient_color") as Color) * tint
	if not env.ambient_light_color.is_equal_approx(color):
		env.ambient_light_color = color
	if not env.fog_light_color.is_equal_approx(haze):
		env.fog_light_color = haze
	if not is_equal_approx(env.fog_density, fog):
		env.fog_density = fog
	if not is_equal_approx(env.volumetric_fog_density, volume):
		env.volumetric_fog_density = volume

## Open world (SectorStreamer, called by game/world/gen/endless.gd): district weights at the player -> blended air.
## A district without its own entry in BIOMES uses the street profile.
func set_district_air(weights: Dictionary) -> void:
	if not is_instance_valid(_world) or not _world.environment or weights.is_empty():
		return
	if not _world.has_meta(&"daylight"):
		PostFx.daylight(_world, true, quality)
	var tint := Color(0, 0, 0, 0)
	var fog := 0.0
	var volume := 0.0
	var haze := Color(0, 0, 0, 0)
	var gain := 0.0
	var glare := 0.0
	var top := &""
	var best := 0.0
	for district: StringName in weights:
		var look: FxProfile = BIOMES.get(district, BIOMES[&"street"])
		var weight: float = weights[district]
		tint += look.ambient_tint * weight
		fog += look.fog_density * weight
		volume += look.vol_density * weight
		haze += look.fog_color * weight
		gain += look.ambient_gain * weight
		glare += look.fog_energy * weight
		if weight > best:
			best = weight
			top = district
	biome = top if BIOMES.has(top) else &"street"
	_apply_air(tint, fog, volume, haze, gain, glare)

## Overlapping room weights give the same view in both directions, including at a fork.
## Only six environment properties and the sky gradient vary. No LUT, light or probe rebuild on entry.
func _blend_rooms() -> void:
	if not is_instance_valid(_world) or not _world.environment or not is_instance_valid(_streamer.player):
		return
	var pos := _streamer.player.global_position
	var total := 0.0
	var tint := Color(0, 0, 0, 0)
	var fog := 0.0
	var volume := 0.0
	var haze := Color(0, 0, 0, 0)
	var gain := 0.0
	var glare := 0.0
	var top := Color(0, 0, 0, 0)
	var horizon := Color(0, 0, 0, 0)
	var ground := Color(0, 0, 0, 0)
	var outside := 0.0
	for idx in _streamer.live:
		var bounds := _streamer.chunk_world_aabb(idx)
		var dist := pos.distance_to(pos.clamp(bounds.position, bounds.end))
		if dist >= BLEND_DISTANCE:
			continue
		var chunk := _streamer.live[idx] as ChunkBase
		var room := chunk.fx_biome()
		if idx == _streamer.cur:
			if biome != room or not _world.has_meta(&"daylight"):
				PostFx.daylight(_world, room in [&"street", &"roof"], quality)
			biome = room
		var look: FxProfile = BIOMES.get(look_of(chunk), profile)
		var weight := 1.0 - smoothstep(0.0, BLEND_DISTANCE, dist)
		tint += look.ambient_tint * weight
		fog += look.fog_density * weight
		volume += look.vol_density * weight
		haze += look.fog_color * weight
		gain += look.ambient_gain * weight
		glare += look.fog_energy * weight
		total += weight
		if room in [&"street", &"roof"]:
			var part := maxf(weight, 0.001)
			top += look.sky_top * part
			horizon += look.sky_horizon * part
			ground += look.sky_ground * part
			outside += part
	if total > 0.0:
		_apply_air(tint / total, fog / total, volume / total, haze / total, gain / total, glare / total)
	if outside > 0.0:
		PostFx.tint_sky(_world, _step(top / outside), _step(horizon / outside), _step(ground / outside), _step(haze / total))

## Coarse colour steps keep a slow walk between two districts from repainting the sky every frame.
static func _step(c: Color) -> Color:
	return Color(snappedf(c.r, SKY_STEP), snappedf(c.g, SKY_STEP), snappedf(c.b, SKY_STEP))

func _connect_events() -> void:
	Events.shot_fired.connect(_on_shot)
	Events.weapon_changed.connect(_on_weapon_changed)
	Events.hit.connect(_on_hit)
	Events.player_damaged.connect(_on_player_damaged)
	Events.health_changed.connect(_on_health)
	for sig in [&"player_suppressed"]:
		if Events.has_signal(sig):
			Events.connect(sig, _on_suppressed)
	if Events.has_signal(&"player_landed"):
		Events.connect(&"player_landed", _on_player_landed)
	var settings := get_node_or_null("/root/GameSettings")
	if settings:
		settings.changed.connect(_on_setting)

func _on_setting(key: StringName) -> void:
	if not visuals:
		return
	if key == &"gore":
		# Retire old blood immediately when the user turns it off.
		if FxQuality.gore() <= 0.01:
			if pools != null and pools.pools.has("blood"):
				pools.retire("blood")
			get_tree().call_group(&"gore_parts", &"queue_free")
			get_tree().call_group(&"gore_wounds", &"hide")
			decals.configure(0, tuning.decal_distance_fade)
			decals.configure(quality.decal_max, tuning.decal_distance_fade)
		return
	if not String(key).begins_with("gfx_") and key not in [&"post_processing", &"render_scale", &"motion_scale", &"colorblind", &"flash_reduction"]:
		return
	if key in [&"post_processing", &"gfx_shadows", &"gfx_ssr", &"gfx_ssao", &"gfx_ssil", &"gfx_volfog",
			&"gfx_bloom", &"gfx_reflections", &"gfx_contact_shadows", &"gfx_figure_shadows", &"gfx_sdfgi", &"gfx_dof", &"gfx_shadow_distance",
			&"gfx_fog_quality", &"gfx_ssao_quality", &"gfx_ssr_quality", &"gfx_light_shafts", &"gfx_brightness"]:
		_lighting_dirty = true
	# GameSettings emits each changed key separately while applying one preset.
	if not _settings_pending:
		_settings_pending = true
		_build.call_deferred()

# --- blast hook (Explosion.detonate -> call_group("hanging_fixtures", "blast", pos)) --------------------------------

func blast(pos: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		var d := cam.global_position.distance_to(pos)
		mix.duck(clampf(1.0 - d / 45.0, 0.25, 1.0))
	if not visuals or explosions == null:
		return
	var space := get_viewport().world_3d.direct_space_state if get_viewport().world_3d else null
	explosions.detonate(pos, blast_radius, space, cam)

# --- Events -----------------------------------------------------------------------------------------------------------

func _on_weapon_changed(weapon: Resource) -> void:
	if muzzle:
		muzzle.retire(weapon)

func _on_shot(weapon: Resource) -> void:
	if not visuals or muzzle == null:
		return
	var cam := get_viewport().get_camera_3d()
	var holder := _holder()
	muzzle.set_barrel(cam, holder.view if holder else null, float(FxQuality.read_setting(&"viewmodel_fov")))
	muzzle.fire(cam, weapon.get("id") if weapon and weapon.get("id") != null else &"",
			holder != null and holder.rig.ads, holder.burst if holder else 0)
	_pending_shift = Vector3.ZERO
	if not _shot_pending:
		_shot_pending = true
		_resolve_shot.call_deferred()

func _resolve_shot() -> void:
	_shot_pending = false
	var holder := _holder()
	if holder == null or impacts == null:
		return
	var hit: Dictionary = holder.last_shot.get("hit", {})
	var cam := get_viewport().get_camera_3d()
	for end: Vector3 in holder.last_shot.get("ends", PackedVector3Array()):
		muzzle.trace(cam, end - _pending_shift, holder.rig.ads)
	if hit.is_empty():
		return
	var col: Object = hit["collider"]
	if col is Hitbox or (col is Node and col.has_method("apply_hit")):
		return
	var point: Vector3 = hit["position"]
	var gun := holder.last_shot.get("def") as WeaponDef
	impacts.bullet(col, point - _pending_shift, hit["normal"], true, gun)
	muzzle.strike(point - _pending_shift + (hit["normal"] as Vector3) * 0.12, clampf(gun.hit_impulse, 0.5, 1.6) if gun else 1.0)

func _holder() -> WeaponHolder:
	var p := get_tree().get_first_node_in_group(&"player")
	return p.get("weapon_holder") as WeaponHolder if p else null

func _on_hit(target: Node, info: Dictionary) -> void:
	if not visuals or impacts == null or not info.has("point"):
		return
	if target and target.is_in_group(&"player"):
		return
	## Props (barrels, crates) are not characters: metal sparks / dust, never blood.
	var character := target != null and (target.is_in_group(&"enemy") or target.is_in_group(&"launchable")) and not target.is_in_group(&"lashable")
	if not character and target != null:
		impacts.bullet(target, info["point"], info.get("normal", Vector3.UP), false, info.get("weapon") as WeaponDef)
		return
	impacts.character_hit(target, info, FxQuality.gore())

func _on_player_damaged(amount: float, _info: Dictionary) -> void:
	if screen:
		screen.hit_pulse(clampf(amount / 25.0, 0.35, 1.0))
	if amount >= 30.0:
		mix.suppress(0.3)

func _on_health(current: float, maximum: float) -> void:
	if screen:
		screen.set_health(current, maximum)
	mix.set_health(current, maximum)

func _on_suppressed(_strength := 1.0) -> void:
	mix.suppress()
	if screen:
		screen.hit_pulse(0.25)

func _on_player_landed(impact_speed: float, _surface: StringName = &"") -> void:
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	if p and impacts:
		impacts.landing(p.global_position, impact_speed)

# --- scene tracking ---------------------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if not visuals:
		return
	# Grade a new world on its first rendered frame. Only player discovery needs polling.
	var scene := get_tree().current_scene
	if scene != _scene and scene != null:
		for kind in pools.pools:
			pools.retire(kind)
		muzzle.retire()
		_scene = scene
		_on_scene(scene)
	elif is_instance_valid(_streamer) and _streamer.is_inside_tree() and is_instance_valid(_streamer.player) and _streamer.player.is_inside_tree():
		_blend_rooms()
	_scan_t -= dt
	if _scan_t <= 0.0:
		_scan_t = SCAN_INTERVAL
		_connect_player()

func _on_scene(scene: Node) -> void:
	biome = scene.get_meta(&"fx_biome", &"hall")
	var settings := get_node_or_null("/root/GameSettings")
	var post := bool(settings.get_value(&"post_processing")) if settings else true
	var applied := PostFx.apply(scene, profile, quality, post)
	_world = applied.world
	if is_instance_valid(_world):
		_world.remove_meta(&"daylight")
	var streamers := scene.find_children("*", "ChunkStreamer", true, false)
	_streamer = null if streamers.is_empty() else streamers[0] as ChunkStreamer
	if _streamer:
		_blend_rooms()
	else:
		set_biome(biome)
		if scene is EnemyArena and not get_tree().get_meta(&"oms_survival", false):
			for child in scene.get_children():
				if child is ChunkBase:
					_arena_air(child)
	var box: AABB = applied.bounds
	pools.set_floor(clampf(box.position.y, -2.0, 2.0) if box.size != Vector3.ZERO else 0.0)
	explosions.scan_scene(scene)
	warm_up.call_deferred()

func _connect_player() -> void:
	var p := get_tree().get_first_node_in_group(&"player")
	if p == null or p == _player_connected:
		return
	_player_connected = p
	var loco: Object = p.get("locomotion")
	if loco and loco.has_signal(&"landed") and not Events.has_signal(&"player_landed"):  ## fallback only
		loco.connect(&"landed", _on_player_landed)

func stats() -> Dictionary:
	return {
		"preset": quality.preset_name if quality else "", "slots": pools.slot_total() if pools else 0,
		"particles": pools.particle_total() if pools else 0, "decals": decals.count() if decals else 0,
		"blasts": explosions.blasts if explosions else 0,
	}

## Pipeline warm-up in a hidden SubViewport with its own World3D: the shared materials of all rooms (PipelineWarm), one copy of
## every pooled effect, wounds, blood and enemy fire. Nothing enters the player's world, so no residue is possible.
## It starts by itself, on the title screen or behind the loading picture, and works while the tree is paused. The loading
## screen stays up until warm_done(); warm_progress() only ever grows within one run.
func warm_done() -> bool:
	if not visuals or pools == null or _warm_off():
		return true
	if _settings_pending or _veiled:
		return false
	if _next_part(_pipeline_key()) == &"":
		return true
	if not _warming:
		warm_up.call_deferred()
	return false

## Time to build a map on the side: the main thread has nothing to draw for the first time any more until warm_done().
func warm_drawn() -> bool:
	return warm_done() or (_drawn and _part == _parts().back() and not _veiled)

func warm_progress() -> float:
	return 1.0 if warm_done() else _warm_share

func _warm_off() -> bool:
	return false

## The bar: every part of the mode gets the same length, `share` says how far the current one is.
func _advance(share: float) -> void:
	var parts := _parts()
	_warm_share = maxf(_warm_share, (maxi(parts.find(_part), 0) + share) / parts.size())

## Ends the frame when this slice has used up its time, so that the menu keeps moving and the network is answered.
func _slice(share: float) -> void:
	_advance(share)
	if Time.get_ticks_usec() - _slice_at < WARM_SLICE_US:
		return
	await get_tree().process_frame
	_slice_at = Time.get_ticks_usec()

## The engine builds pipelines as ordinary tasks of low priority, first come first served, once it has drawn a frame with the new
## surfaces in it. Whoever draws them before that is finished stands still until it is. So: one frame, then queue behind them.
func compiled(from := 0.0, to := 0.0) -> void:
	var tree := get_tree()
	var began := Time.get_ticks_msec()
	for round_ in 2:
		await tree.process_frame
		await RenderingServer.frame_post_draw
		var last := WorkerThreadPool.add_task(func() -> void: pass, false, "behind the pipelines")
		while not WorkerThreadPool.is_task_completed(last):
			if to > 0.0:
				_advance(lerpf(from, to, 1.0 - exp((began - Time.get_ticks_msec()) / 5000.0)))
			await tree.process_frame
		WorkerThreadPool.wait_for_task_completion(last)

## A new world behind the loading picture: its cameras see nothing until the engine has built what the world needs. Without this the
## first look at it stops the picture for seconds on a PC that has never drawn it. warm_done() waits for it, alone and for two.
## The title gives itself: its menu works while the hall behind it is still dark.
func veil(scene: Node = null) -> void:
	if not visuals or pools == null or _warm_off() or _veiled:
		return
	_veiled = true
	var tree := get_tree()
	if scene == null:
		await tree.scene_changed
		scene = tree.current_scene
	var masks := {}
	for i in VEIL_FRAMES:
		for cam: Camera3D in tree.root.find_children("*", "Camera3D", true, false) if i % 10 == 0 else []:
			if not masks.has(cam) and not is_ancestor_of(cam):
				masks[cam] = cam.cull_mask
				cam.cull_mask = 0
		await tree.process_frame
		var chain: Node = scene.get("streamer") if is_instance_valid(scene) else null
		if i > 4 and (chain == null or chain.settled()):
			break
	await compiled()
	await _lift(masks)
	_veiled = false

## Behind the picture the camera saw nothing but the sky, and the automatic exposure got used to that brightness. The room
## then began almost black for about a second. Measure anew with the first picture of the room.
func _lift(masks: Dictionary) -> void:
	for cam: Variant in masks:
		if is_instance_valid(cam):
			cam.cull_mask = masks[cam]
	if is_instance_valid(_world):
		PostFx.adapt_now(_world.camera_attributes)
	for i in 2:
		await RenderingServer.frame_post_draw

func veiled() -> bool:
	return _veiled and _next_part(_pipeline_key()) == &""

func warm_up() -> void:
	if pools == null or _warming or _warm_off():
		return
	var key := _pipeline_key()
	if _next_part(key) == &"":
		return
	_warming = true
	_warm_share = 0.0
	while _veiled or _settings_pending:
		await get_tree().process_frame
	key = _pipeline_key()
	if _next_part(key) == &"":
		_warming = false
		return
	_slice_at = Time.get_ticks_usec()
	var began := Time.get_ticks_msec()
	var vp := SubViewport.new()
	vp.size = Vector2i(96, 96)
	vp.own_world_3d = true
	vp.process_mode = Node.PROCESS_MODE_ALWAYS
	# Nothing is drawn until everything is on stage: the engine compiles on its worker threads meanwhile, the menu goes on.
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	# Pipelines depend on these. A different anti-aliasing would warm the wrong ones.
	var main := get_viewport()
	vp.use_taa = main.use_taa
	vp.msaa_3d = main.msaa_3d
	vp.screen_space_aa = main.screen_space_aa
	vp.scaling_3d_mode = main.scaling_3d_mode
	vp.scaling_3d_scale = main.scaling_3d_scale
	add_child(vp)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.position = Vector3(0, 1, 3)
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	PostFx.apply_environment(env, profile, quality, true)
	env_node.environment = env
	vp.add_child(env_node)
	# Every kind of light first: a kind that appears later would make the engine compile all materials once more.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.shadow_enabled = quality.sun_shadows()
	PostFx.shape_sun_shadow(sun, quality)
	vp.add_child(sun)
	PipelineWarm.lights(vp, quality)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE      # tells the engine early which picture effects the materials need
	var known := {}
	var drawn := 0
	while _pipeline_key() == key:
		_part = _next_part(key)
		if _part == &"":
			break
		var part := _part
		await _stage(part, vp)
		# The player may have changed preset or selected a different mode
		# while the models loaded. Never mark an unfinished part as ready.
		if key != _pipeline_key() or part not in _parts():
			await compiled()   # drain work submitted while staging before freeing the viewport
			break
		var count := await _draw(vp, known, key)
		if count < 0:
			break
		drawn += count
		_warm_have[part] = key
	var used := PipelineWarm.shaders(vp, {}, true)
	if has_meta(&"warm_anyway"):
		set_meta(&"warm_shaders", used)
	vp.queue_free()
	_warming = false
	warm_seconds = (Time.get_ticks_msec() - began) / 1000.0
	print("FX warm-up %.1f s, %d combinations" % [warm_seconds, drawn])
	if _next_part(_pipeline_key()) != &"":
		warm_up.call_deferred()         # a setting changed meanwhile

## Puts everything of one part into the hidden viewport, not drawn yet.
func _stage(part: StringName, vp: SubViewport) -> void:
	if part != &"base" and "warm_rooms" not in FxPools.skip:
		for n: GeometryInstance3D in PipelineWarm.nodes() if part == &"rooms" else PipelineWarm.zombie_map_nodes():
			n.set_meta(&"warm_layers", n.layers)
			n.layers = 0
			vp.add_child(n)
			await _slice(0.4)
	if part == &"rooms":
		return
	var stage := Node3D.new()
	vp.add_child(stage)
	if part == &"zombie":
		await PipelineWarm.zombie(stage)
		if "warm_items" not in FxPools.skip:
			await ItemWarm.fill_zombie(stage, _slice.bind(0.4))
		return
	# Warm both kit materials even when the first scene is the title screen.
	for skin in EnemySkin.MESH:
		var kit := MeshInstance3D.new()
		kit.mesh = EnemySkin.MESH[skin]
		kit.material_override = EnemySkin.material(skin, &"rifleman")
		kit.position = Vector3(-0.4 if skin == "mercenary.glb" else 0.4, 0, 0)
		vp.add_child(kit)
	GenProf.note("warm.fx")
	await _slice(0.05)
	# Read and build every stamp now. The first shot of a fight must not wait for the disk.
	for i in 3:
		for shape: String in ["splat", "cast", "wall"]:
			FxTextures.blood(shape, i)
		for kind: String in ["hole", "scorch"]:
			FxTextures.decal(kind, i)
		await _slice(0.05 + i * 0.03)
	FxTextures.star()
	for kind in pools.pools:
		var src: GPUParticles3D = pools.pools[kind][0]
		var p := GPUParticles3D.new()
		p.local_coords = src.local_coords
		p.amount = src.amount
		p.lifetime = src.lifetime
		p.one_shot = true
		p.explosiveness = 1.0
		p.process_material = src.process_material
		p.draw_pass_1 = src.draw_pass_1
		p.visibility_aabb = src.visibility_aabb
		vp.add_child(p)
		p.emitting = true
	var d := Decal.new()
	d.texture_albedo = FxTextures.decal("hole", 0)
	d.size = Vector3(2, 2, 2)
	vp.add_child(d)
	await _slice(0.15)
	ChunkMats.warm()
	await _slice(0.2)
	if "warm_combat" not in FxPools.skip:
		await CombatWarm.fill(stage)
	if "warm_items" not in FxPools.skip:
		await ItemWarm.fill(stage, _slice.bind(0.4))
	await CombatWarm.heard(get_tree())

## Draws what was staged, a few surfaces per frame, once the engine has built what they need. Twins of something drawn already stay out.
func _draw(vp: SubViewport, known: Dictionary, key: String) -> int:
	var states := {}
	var all: Array = []
	for n: GeometryInstance3D in vp.find_children("*", "GeometryInstance3D", true, false):
		if n.has_meta(&"warm_seen"):
			continue
		n.set_meta(&"warm_seen", true)
		if n.material_overlay != null or PipelineWarm.is_new(n, known, states):
			if not n.has_meta(&"warm_layers"):
				n.set_meta(&"warm_layers", n.layers)
			all.append(n)
		n.layers = 0
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.process_mode = Node.PROCESS_MODE_DISABLED      # short effects would be over before they are drawn
	await compiled(0.4, 0.8)
	vp.process_mode = Node.PROCESS_MODE_ALWAYS
	for i in all.size():
		if i % WARM_BATCH == 0 and (key != _pipeline_key() or _part not in _parts()):
			# Retire already submitted draws before freeing the stage.
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			if i > 0:
				await compiled()
			return -1
		if is_instance_valid(all[i]):
			(all[i] as GeometryInstance3D).layers = int(all[i].get_meta(&"warm_layers"))
		if i % WARM_BATCH == WARM_BATCH - 1:
			await get_tree().process_frame
			_advance(lerpf(0.8, 0.9, float(i) / all.size()))
	# The faster versions of everything just drawn are still being built. A new world, or freeing this one, would wait for them.
	_drawn = true
	await compiled(0.9, 1.0)
	_drawn = false
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	return all.size()

## Everything that selects other shader pipelines. Particle counts and distances do not.
## Zombie does without the materials of the halls and the city: its map shows everything it has behind the loading picture.
func _next_part(key: String) -> StringName:
	for part in _parts():
		if _warm_have.get(part, "") != key:
			return part
	return &""

func _parts() -> Array[StringName]:
	if get_tree().has_meta(&"oms_survival"):
		return PARTS_ZOMBIE
	return PARTS if warm_mode.is_empty() else PARTS_ROOMS

func _pipeline_key() -> String:
	var vp := get_viewport()
	return str([vp.use_taa, vp.msaa_3d, vp.screen_space_aa, vp.scaling_3d_mode, quality.shadow_filter, quality.figure_shadows, quality.ssr, quality.ssao, quality.ssil,
		quality.volfog, quality.glow, quality.floor_collision, quality.contact_shadows, FxQuality.gore() > 0.01])
