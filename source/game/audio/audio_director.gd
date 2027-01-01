extends Node
## Autoload "AudioDirector": everything audio that is not tied to one object. Listens only (Events, enemy `shot`
## signals, FxDirector.biome), so gameplay code needs no changes:
##   - adaptive music (MusicDirector) driven by CombatIntensity (enemy brain states + activity heat + health)
##   - biome ambience beds and positional details (Ambience)
##   - bullet impact sounds by surface (player shots, enemy misses near the player)
##   - indoor gun tails, shell casings, bullet whiz on suppression
##   - Sfx.weapon_id so the player's weapon plays its own shot/dry/reload files
## User args: --no-music, --no-ambience.

const SCAN_INTERVAL := 0.25
const ENEMY_RANGE := 80.0
const RICOCHET_CHANCE := {&"metal": 0.22, &"concrete": 0.07}
## Own shots into walls, over the level of everybody else's: dry dust and wood need more than glass to be heard under the own gun.
const OWN_IMPACT_DB := {&"concrete": 14.0, &"wood": 14.0, &"metal": 10.0, &"glass": 6.0}
const SHELL := {&"pump": [&"shell_shotgun", 0.55], &"smg": [&"shell_brass", 0.25], &"ar": [&"shell_brass", 0.28],
	&"kiln_scatter": [&"shell_shotgun", 0.57], &"kiln_arc": [&"shell_brass", 0.33],
	&"carbine": [&"shell_brass", 0.25], &"sniper": [&"shell_brass", 0.6],
	&"dmr": [&"shell_brass", 0.36], &"lmg": [&"shell_brass", 0.32], &"pistol": [&"shell_brass", 0.23],
	&"midge": [&"shell_brass", 0.21], &"ridgeback": [&"shell_brass", 0.42]}

var intensity := CombatIntensity.new()
var music: MusicDirector
var ambience: Ambience
var horde: Node                     ## horde_voices.gd, from the first zombie on: it needs the enemy scripts, the menu does not
var impact_plays := 0               ## tests
var whiz_plays := 0
var fly_plays := 0                  ## tests: enemy flight whooshes
var hp_fraction := 1.0
var _scan_t := 0.0
var _shot_pending := false
var _weapon := &"revolver"
var _whiz_cool := 0.0
const Juice := preload("res://game/fx/juice.gd")
var _passed := Vector3.ZERO         ## where the last enemy bullet came closest to the ear
var _passed_ms := -1000
var _fly_t := 0.0
var _flying := {}                   ## enemy instance id -> true while launched (whoosh plays once per launch)
var _enemy_impact_cool := 0.0
var _connected := {}                ## enemy instance id -> true (shot signal hooked)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()

func _exit_tree() -> void:
	Sfx.end_warm()

func quit_game(code := 0) -> void:
	if Sfx.shutting_down:
		return
	Sfx.shutting_down = true
	Sfx.end_warm()
	set_process(false)
	ambience.stop()
	music.enabled = false
	music.stop()
	# Stop pooled effects and scene-owned loops, including unowned runtime nodes.
	var tree := get_tree()
	for type in ["AudioStreamPlayer", "AudioStreamPlayer2D", "AudioStreamPlayer3D"]:
		for voice in tree.root.find_children("*", type, true, false):
			voice.stop()
	tree.paused = true
	# The mixer needs real time even when --fixed-fps advances simulation faster.
	var release_at := Time.get_ticks_msec() + 250
	while Time.get_ticks_msec() < release_at:
		await tree.process_frame
		if DisplayServer.get_name() == "headless":
			OS.delay_msec(4)
	tree.quit(code)

func _ready() -> void:
	get_tree().auto_accept_quit = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"hanging_fixtures")      ## Explosion.detonate calls blast(pos) on this group
	AudioBuses.ensure()
	Sfx._ensure_pool()  # Prepare voices before the first shot or UI click.
	Sfx.warm()
	music = MusicDirector.new()
	music.name = "Music"
	music.enabled = ResourceLoader.exists(MusicDirector.SCORE)
	add_child(music)
	ambience = Ambience.new()
	ambience.name = "Ambience"
	ambience.enabled = true
	add_child(ambience)
	var ev := get_node_or_null("/root/Events")
	if ev:
		ev.shot_fired.connect(_on_shot)
		ev.hit.connect(_on_hit)
		ev.killed.connect(_on_killed)
		ev.player_damaged.connect(_on_player_damaged)
		ev.health_changed.connect(func(c: float, m: float) -> void: hp_fraction = clampf(c / maxf(m, 1.0), 0.0, 1.0))
		ev.weapon_changed.connect(_on_weapon)
		ev.player_suppressed.connect(_on_suppressed)
		ev.player_died.connect(func() -> void: intensity.reset())

# --- events -----------------------------------------------------------------------------------------------------------

func _on_weapon(def: Resource) -> void:
	var id: Variant = def.get("id") if def else null
	_weapon = StringName(id) if id != null and String(id) != "" else &"revolver"
	Sfx.weapon_id = _weapon

func _on_shot(def: Resource) -> void:
	intensity.add_heat(0.25 if intensity.aware > 0 else 0.06)
	var id: Variant = def.get("id") if def else null
	var wid := StringName(id) if id != null and String(id) != "" else _weapon
	var mix := _mix()
	if mix != null and mix.tuning != null:
		mix.own_shot()
	var auto: bool = def != null and def.get("auto") == true
	_gun_layers(wid, float(def.get("fire_interval")) if auto else 0.0)
	if SHELL.has(wid) and is_inside_tree():
		var spec: Array = SHELL[wid]
		get_tree().create_timer(float(spec[1]) * randf_range(0.9, 1.15)).timeout.connect(func() -> void: Sfx.play(spec[0], 0.12, -15.0))
	if not _shot_pending:
		_shot_pending = true
		_resolve_shot.call_deferred()

## Stacked on the weapon's own shot: bass where the shot has none of its own, the dry steel of the action (the Rivet Arc adds its
## discharge) and the air of the room. Every gun has its own speed and level of each layer in Sfx.PROFILES.
## gap: seconds between the shots of an automatic gun, 0 for the others.
func _gun_layers(wid: StringName, gap := 0.0) -> void:
	for layer: String in ["sub", "action"]:
		var cue := StringName("%s_%s" % [wid, layer])
		if Sfx.exists(cue):
			Sfx.play(cue, 0.05)
	if wid == &"kiln_arc":
		Sfx.play(&"kiln_arc_snap", 0.06)
	# An automatic gun gets the full answer of the room behind its last shot. Under the burst it would be 5 dB below the attacks, fill the gaps
	# that keep the shots apart and drive the limiter.
	var key := StringName("burst_%s" % wid)
	var now := Time.get_ticks_msec()
	var going: bool = gap > 0.0 and now - int(Sfx._last_ms.get(key, -100000)) < gap * 1600.0
	Sfx._last_ms[key] = now
	if not going:
		_gun_tail(wid, 0.0, BURST_TAIL_DB if gap > 0.0 else 0.0)
	if gap > 0.0 and is_inside_tree():
		get_tree().create_timer(gap * 1.3).timeout.connect(func() -> void:
			if Sfx._last_ms.get(key) == now:
				_gun_tail(wid, gap * 1.3))

const BURST_TAIL_DB := -7.0

## from: how long ago the shot was, the tail starts where it would be by now.
func _gun_tail(wid: StringName, from := 0.0, db := 0.0) -> void:
	var mix := _mix()
	var room := mix.reverb_name if mix != null else &"hall"
	if from > 0.0:       # the quiet one at the start of the burst does not hold this one back
		Sfx._last_ms.erase(StringName("%s_tail_%s" % [wid, "outdoor" if room == &"outdoor" else "indoor"]))
	if room == &"outdoor":
		Sfx.play_or(StringName("%s_tail_outdoor" % wid), &"gun_tail_outdoor", 0.06, db, from)
		return
	# Small rooms need a shorter impression. Tunnels already have the wettest reverb.
	var trim := -4.0 if room == &"small" else (-1.5 if room == &"tunnel" else 0.0)
	Sfx.play_or(StringName("%s_tail_indoor" % wid), &"gun_tail_indoor", 0.04, trim + db, from)

func _resolve_shot() -> void:
	_shot_pending = false
	var p := get_tree().get_first_node_in_group(&"player") if is_inside_tree() else null
	var holder: Object = p.get("weapon_holder") if p else null
	if holder == null:
		return
	var shot: Variant = holder.get("last_shot")
	if not (shot is Dictionary):
		return
	# Read the post-shot count once. Reload, pickup and equip notifications
	# must never sound a low-magazine warning by themselves.
	if holder.has_method("state"):
		var active := holder.call("state") as WeaponState
		if active and active.def == shot.get("def") and active.mag == clampi(active.mag_cap() / 5, 1, 4):
			Sfx.play(&"gun_low_mag", 0.02)
		if active and active.def == shot.get("def") and active.mag == 0:
			Sfx.play(StringName("%s_last" % active.def.id), 0.02)
	var hit: Dictionary = shot.get("hit", {})
	if hit.is_empty() or not hit.has("collider"):
		return
	var col: Object = hit["collider"]
	if col is Hitbox or (col is Node and col.has_method("apply_hit")):
		return            ## characters/props: their own hit sounds play
	_kiln_contact(p, hit["position"], shot.get("def") as WeaponDef)
	_own_impact(p, hit["position"], FxSurface.of(col))

## The own bullet arrives after the crack of the gun and louder than the ones of others, or the wall stays mute under the own fire.
func _own_impact(source: Node3D, at: Vector3, surface: StringName, db := 0.0) -> void:
	var t := FxDirector.tuning
	var owner_ref: WeakRef = weakref(source)
	get_tree().create_timer(t.own_impact_delay + source.global_position.distance_to(at) / t.speed_of_sound).timeout.connect(func() -> void:
		var emitter := owner_ref.get_ref() as Node3D
		if emitter and emitter.is_inside_tree():
			play_impact(emitter, at, surface, db + float(OWN_IMPACT_DB.get(surface, 0.0))))

## Keep the normal surface or body sound. Sfx groups simultaneous pellet
## contacts by direction, so a volley does not multiply the metallic layer.
func _kiln_contact(source: Node3D, at: Vector3, weapon: WeaponDef) -> void:
	if weapon != null and weapon.id in [&"kiln_arc", &"kiln_scatter"]:
		Sfx.play_at(source, at, StringName("%s_impact" % weapon.id), &"", 0.08)

func _on_hit(target: Node, info: Dictionary) -> void:
	if info.get("player_shot", false):
		intensity.add_heat(0.3)
	## props (barrels, crates, panels): a surface knock where the bullet landed
	if target == null or not info.get("player_shot", false) or not info.has("point"):
		return
	if target is Node3D and info.get("weapon") is WeaponDef and not info.get("kiln_secondary", false):
		_kiln_contact(target, info["point"], info["weapon"])
	if target.is_in_group(&"enemy"):
		_cry(target as Node3D, info)
	if target.is_in_group(&"enemy") or target.is_in_group(&"player") or target.is_in_group(&"launchable"):
		return
	if target is Node3D:
		play_impact(target, info["point"], FxSurface.of(target), -3.0)

func _on_killed(target: Node, info: Dictionary) -> void:
	if target and target.is_in_group(&"enemy"):
		intensity.on_kill()
		_cry(target as Node3D, info)

const CRY_GAP := 1.4                ## s, the same soldier does not answer every bullet of a burst
const CRY_CHANCE := 0.55
const CRY_DELAY := 0.14              ## s after the bullet: in the same moment the shot covers the chest of the voice and only a squeak of it is left
const LAST_BREATH := 0.75           ## how many of those who fall are heard
var _cried := {}                    ## enemy instance id -> ms of his last sound

## A soldier who is hit: short breath or grunt at once, on his own voice pitch. A shot through the head is silent, so is a second cry while the
## first still hangs in the air. The dead have horde_voices.gd. (Untyped on purpose: the menu does not load the enemy scripts.)
func _cry(who: Node3D, info: Dictionary) -> void:
	var config := who.get(&"config") as EnemyConfig if who != null else null
	if config == null or config.weapon == &"claws" or not who.is_inside_tree() or not who.has_method(&"eye"):
		return
	var key := who.get_instance_id()
	var now := Time.get_ticks_msec()
	var dying: bool = bool(who.call(&"is_dead")) or info.get("lethal", false) == true
	if dying:
		if _cried.get(key, 0) < 0:
			return                                                    # hit and killed arrive one after the other for the same bullet
		_cried[key] = -1
		if info.get("zone", WeaponDef.Zone.BODY) == WeaponDef.Zone.HEAD or randf() > LAST_BREATH:
			return
	else:
		if info.get("source") == "bleed" or now - int(_cried.get(key, -100000)) < CRY_GAP * 1000.0 or randf() > CRY_CHANCE:
			return
		_cried[key] = now
	var actor_ref: WeakRef = weakref(who)
	get_tree().create_timer(CRY_DELAY).timeout.connect(func() -> void:
		var actor := actor_ref.get_ref() as Node3D
		if actor and actor.is_inside_tree() and (dying or not bool(actor.call(&"is_dead"))):
			Sfx.play_at(actor, actor.call(&"eye"), &"enemy_dying" if dying else &"enemy_hurt", &"", 0.02, 0.0, Sfx.zombie_pitch(actor)))

func _on_player_damaged(amount: float, _info: Dictionary) -> void:
	intensity.add_heat(clampf(amount / 20.0, 0.3, 1.5))

func _on_suppressed(amount: float) -> void:
	intensity.add_heat(0.15)
	if _whiz_cool > 0.0:
		return
	_whiz_cool = 0.09
	whiz_plays += 1
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	if Juice.on(&"near") and p != null and Time.get_ticks_msec() - _passed_ms < 60:
		Juice.passed(p, _passed, amount)       # heard on the side where it flew by
		return
	Sfx.play(&"enemy_whiz", 0.12, lerpf(-12.0, -2.0, clampf(amount, 0.0, 1.0)))

func blast(_pos: Vector3) -> void:
	intensity.add_heat(1.0)

## Remembers where an enemy bullet comes closest to the ear, for the whiz that follows.
func flies_by(from: Vector3, to: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		_passed = Juice.passing(from, to, cam.global_position)
		_passed_ms = Time.get_ticks_msec()

## Enemy bullet that missed: a crack on the wall near the player makes the fire readable.
func _on_enemy_shot(_enemy: Node, from: Vector3, to: Vector3) -> void:
	intensity.add_heat(0.1)
	flies_by(from, to)
	if _enemy_impact_cool > 0.0:
		return
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	if p == null or p.global_position.distance_to(to) > 14.0 or p.global_position.distance_to(to) < 0.9:
		return
	_enemy_impact_cool = 0.06
	# The shot signal carries the end point even when the ray reaches open air.
	var dir := (to - from).normalized()
	var query := PhysicsRayQueryParameters3D.create(to - dir * 0.25, to + dir * 0.08, 1)
	var hit := p.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		play_impact(p, hit.position, FxSurface.of(hit.collider), -6.0)

func play_impact(source: Node3D, at: Vector3, surface: StringName, db := 0.0) -> void:
	var base := StringName("impact_%s" % surface)
	if not Sfx.exists(base):
		base = &"impact_concrete"
	if not Sfx.exists(base) or source == null or not source.is_inside_tree():
		return
	if not Sfx.play_at(source, at, base, &"", 0.08, db):
		return  # A suppressed pellet must not trigger its own ricochet.
	impact_plays += 1
	var rico := RICOCHET_CHANCE.get(surface, 0.0) as float
	if rico > 0.0 and randf() < rico and Sfx.exists(&"impact_ricochet"):
		Sfx.play_at(source, at, &"impact_ricochet", &"", 0.1, db)

# --- per frame --------------------------------------------------------------------------------------------------------

func _mix() -> AudioMix:
	var fx := get_node_or_null("/root/FxDirector")
	return fx.get("mix") as AudioMix if fx else null

## Enemy knocked/lashed into flight: one air whoosh at the moment of launch (polled, no gameplay hook needed).
func _scan_flight() -> void:
	var seen := {}
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not (e is Node3D) or not e.is_inside_tree() or not e.has_method("is_launched"):
			continue
		var key := e.get_instance_id()
		if not bool(e.call("is_launched")):
			continue
		seen[key] = true
		if not _flying.has(key):
			fly_plays += 1
			Sfx.play_at(e as Node3D, (e as Node3D).global_position, &"enemy_fly_whoosh", &"", 0.1)
	_flying = seen

func _process(dt: float) -> void:
	_whiz_cool = maxf(_whiz_cool - dt, 0.0)
	_fly_t -= dt
	if _fly_t <= 0.0:
		_fly_t = 0.06
		_scan_flight()
	_enemy_impact_cool = maxf(_enemy_impact_cool - dt, 0.0)
	_scan_t -= dt
	if _scan_t <= 0.0:
		_scan_t = SCAN_INTERVAL
		_scan()
	var paused := get_tree().paused
	if not paused:
		var lvl := intensity.step(dt)
		var net := get_node_or_null("/root/Net")
		music.level = maxi(lvl, CombatIntensity.COMBAT) if net != null and net.active else lvl

## Voices of the dead, made once in the first match or meeting that has them.
func _wake_horde() -> void:
	horde = (load("res://game/audio/horde_voices.gd") as GDScript).new()
	horde.name = "Horde"
	add_child(horde)

func _scan() -> void:
	var tree := get_tree()
	if horde == null and tree.get_meta(&"oms_survival", false):
		_wake_horde()
	var player := tree.get_first_node_in_group(&"player") as Node3D
	music.menu = player == null or tree.paused
	var fx := get_node_or_null("/root/FxDirector")
	var biome: StringName = StringName(fx.get("biome")) if fx and fx.get("biome") != null else &"hall"
	if player == null:
		if ambience.biome != &"":
			ambience.stop()
		intensity.reset()
		return
	ambience.set_biome(biome)
	var aware := 0
	var engaged := 0
	for e in tree.get_nodes_in_group(&"enemy"):
		if not (e is Node3D) or not e.is_inside_tree():
			continue
		if horde == null and e.get(&"config") is EnemyConfig and e.config.weapon == &"claws":
			_wake_horde()
		var key := e.get_instance_id()
		if not _connected.has(key) and e.has_signal(&"shot"):
			if not e.is_connected(&"shot", _on_enemy_shot):   # still wired when it only left the tree for a moment
				e.connect(&"shot", _on_enemy_shot)
			_connected[key] = true
			e.tree_exited.connect(func() -> void:
				_connected.erase(key)
				_cried.erase(key), CONNECT_ONE_SHOT)
		if e.has_method("is_dead") and e.is_dead():
			continue
		if (e as Node3D).global_position.distance_to(player.global_position) > ENEMY_RANGE:
			continue
		var brain: Object = e.get("brain")
		if brain == null:
			continue
		match int(brain.get("state")):
			EnemyBrain.State.ENGAGE, EnemyBrain.State.COVER, EnemyBrain.State.FLANK:
				engaged += 1
				aware += 1
			EnemyBrain.State.ALERT, EnemyBrain.State.SEARCH:
				aware += 1
	intensity.observe(aware, engaged, hp_fraction)
