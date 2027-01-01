class_name PlayerAudio
extends Node
## Player-feedback sounds (2D): footsteps by ground distance travelled, jump, land, hit impacts.
## Shot/dry/reload sounds are played by WeaponHolder (they are timed to weapon state).

@export var player: CharacterBody3D
@export var locomotion: Locomotion
var grapple: Grapple
var _slide_loop := SfxLoop.new()
var _scrape_loop := SfxLoop.new()
var _reel_loop := SfxLoop.new()
var _wind_loop := SfxLoop.new()
const WIND_FROM := 11.0            ## m/s in the air where the wind starts to be heard
const WIND_FULL := 26.0
var _tension := 0.0
var _hp := 1.0                     ## health fraction (0..1), from Events.health_changed
var _hp_cur := -1.0
var _beat_t := 0.0
var _hits_due := {}                ## hit sound -> [s until it is heard, weight of the gun 0..1]
const HEARTBEAT_BELOW := 0.35      ## health fraction where the heartbeat starts

func _ready() -> void:
	locomotion.footstep.connect(_on_footstep)
	locomotion.jumped.connect(_on_jumped)
	locomotion.roll_started.connect(_on_dash)
	locomotion.landed.connect(_on_landed)
	locomotion.mantled.connect(func() -> void: Sfx.play_or(&"mantle", &"land", 0.08, -8.0 if not Sfx.exists(&"mantle") else 0.0))
	if not Sfx.exists(&"slide_loop"):
		locomotion.slide_started.connect(func() -> void: Sfx.play(&"footstep_concrete", 0.05, 2.0))
	for pair in [[_slide_loop, &"slide_loop"], [_scrape_loop, &"wall_scrape_loop"], [_reel_loop, &"grapple_reel_loop"], [_wind_loop, &"ambience/amb_wind_detail"]]:
		add_child(pair[0])
		pair[0].setup(pair[1])
	grapple = player.get_node_or_null("Grapple") as Grapple
	if grapple != null:
		grapple.fired.connect(func() -> void: Sfx.play(&"grapple_fire"))
		grapple.attached.connect(func() -> void: Sfx.play(&"grapple_attach"))
		grapple.released.connect(func(_r: StringName) -> void: Sfx.play(&"grapple_release", 0.05, lerpf(-5, 1, _tension)))
	Events.hit.connect(_on_hit)
	Events.health_changed.connect(_on_health)
	Events.player_died.connect(func() -> void:
		_hp = 1.0
		_hp_cur = -1.0)

## Health pickups play a short cue. The grenade visual owns its throw and bounce sounds.
func _on_health(current: float, maximum: float) -> void:
	if _hp_cur > 0.0 and current > _hp_cur + 2.0:
		Sfx.play(&"heal", 0.02)
	_hp_cur = current
	_hp = clampf(current / maxf(maximum, 1.0), 0.0, 1.0)

## Heartbeat interval and level for a health fraction: 1.15 s / -12 dB at the threshold, 0.5 s / 0 dB near death. 0 = off.
static func heartbeat_for(hp: float) -> Vector2:
	if hp <= 0.0 or hp >= HEARTBEAT_BELOW:
		return Vector2.ZERO
	var d := 1.0 - hp / HEARTBEAT_BELOW
	return Vector2(lerpf(1.15, 0.5, d), lerpf(-12.0, 0.0, d))

## Zombie mode: below 30 % health at once 110 beats a minute, 145 near death. There a wound means the crowd is on him.
static func horde_heartbeat_for(hp: float) -> Vector2:
	if hp <= 0.0 or hp >= 0.3:
		return Vector2.ZERO
	var d := 1.0 - hp / 0.3
	return Vector2(60.0 / lerpf(110.0, 145.0, d), lerpf(-6.0, 0.0, d))

## Sideways movement is panned spatially. Pitch distinguishes a forward
## push from a retreat even on mono speakers.
static func dash_pitch(local: Vector3) -> float:
	return 1.0 - 0.11 * clampf(local.z, -1.0, 1.0)

func _on_dash() -> void:
	# roll_started fires before velocity changes. Use the committed direction.
	var direction := locomotion._roll_dir
	var local := direction.rotated(Vector3.UP, -locomotion._yaw)
	var origin := player.global_position + Vector3.UP * locomotion.eye_height
	Sfx.play_at(player, origin + direction * 0.8, &"mantle", &"jump", 0.015, -3.0, dash_pitch(local))

func _on_jumped() -> void:
	match locomotion.jump_kind:
		&"air": Sfx.play_or(&"double_jump", &"jump")
		&"wall": Sfx.play_or(&"walljump", &"jump")
		_: Sfx.play(&"jump")

func _on_landed(impact: float) -> void:
	var t := locomotion.tuning
	var strength := pow(clampf((impact - t.landing_min_speed) / (t.landing_full_speed - t.landing_min_speed), 0.0, 1.0), t.landing_curve)
	if strength > t.landing_heavy_strength:
		Sfx.play_or(&"land_heavy", &"land", 0.05, lerpf(-6, 2, strength))
	else:
		Sfx.play(&"land", 0.05, lerpf(-12, 0, strength / t.landing_heavy_strength))
	if strength > t.landing_heavy_strength:
		Sfx.play(&"hit_body", 0.08, lerpf(-14, -5, strength))

func _on_hit(target: Node, info: Dictionary) -> void:
	if not info.get("player_shot", false) or info.get("kiln_secondary", false) or target == player or not NetShare.mine(info):
		return
	var cue: StringName = {&"head": &"hit_skull", &"limb": &"hit_limb"}.get(CombatPunch.part(info), &"hit_flesh")
	var gun := info.get("weapon") as WeaponDef
	var weight := clampf((gun.hit_impulse - 0.9) / 0.9, 0.0, 1.0) if gun != null else 0.0
	if weight <= 0.0:
		Sfx.play(cue, 0.05)
	elif not _hits_due.has(cue):
		_hits_due[cue] = [FxDirector.tuning.hit_delay * weight, weight]

## A hit in the same moment as the shot of a heavy gun drowns in it: it comes a blink later, harder, and the gun gives way.
func _play_hits(dt: float) -> void:
	for cue: StringName in _hits_due.keys():
		var due: Array = _hits_due[cue]
		due[0] -= dt
		if due[0] <= 0.0:
			_hits_due.erase(cue)
			FxDirector.mix.make_room(due[1])
			Sfx.play(cue, 0.05, FxDirector.tuning.hit_heavy_db * float(due[1]))

func _physics_process(dt: float) -> void:
	if not _hits_due.is_empty():
		_play_hits(dt)
	var undead: bool = get_tree().get_meta(&"oms_survival", false)
	var beat := horde_heartbeat_for(_hp) if undead else heartbeat_for(_hp)
	if beat.x > 0.0 and not get_tree().paused:
		_beat_t -= dt
		if _beat_t <= 0.0:
			_beat_t = beat.x
			Sfx.play(&"zombie_heartbeat" if undead else &"heartbeat", 0.01, beat.y)
	else:
		_beat_t = 0.0
	var wall := locomotion.state == Locomotion.State.WALLRUN
	var speed_now := Vector2(player.velocity.x, player.velocity.z).length()
	_slide_loop.set_state(locomotion.state == Locomotion.State.SLIDE, 0.85 + clampf(speed_now / 24.0, 0.0, 0.5))
	_scrape_loop.set_state(wall, 0.9 + clampf(speed_now / 30.0, 0.0, 0.4))
	var rush := smoothstep(WIND_FROM, WIND_FULL, player.velocity.length()) if not player.is_on_floor() else 0.0
	_wind_loop.set_state(rush > 0.02, 0.85 + rush * 0.55, lerpf(-20.0, 2.0, sqrt(rush)))
	var attached := grapple != null and grapple.is_attached()
	if attached:
		var slack := grapple.rope_len - grapple.body_center(player).distance_to(grapple.anchor)
		_tension = 1.0 - smoothstep(0.1, 1.2, slack)
	_reel_loop.set_state(attached, 0.8 + _tension * 0.2 + minf(player.velocity.length() / 48.0, 0.3), lerpf(-12, 0, _tension))

func _on_footstep() -> void:
	var quiet := -7.0 if locomotion.state == Locomotion.State.CROUCH else 0.0
	if locomotion.is_wallrunning():
		Sfx.play_or(&"wallrun_step", &"footstep_concrete", 0.05, quiet)
	elif _on_metal():
		if Sfx.exists(&"footstep_metal"):
			Sfx.play(&"footstep_metal", 0.05, quiet)
		else:
			Sfx.play(&"wallrun_step", 0.08, quiet - 3.0)
			Sfx.play(&"grapple_attach", 0.14, quiet - 14.0)
	else:
		Sfx.play(&"footstep_concrete", 0.05, quiet)

func _on_metal() -> bool:
	var ray := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 0.15, player.global_position + Vector3.DOWN * 0.45, 1)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.collider.is_in_group(&"metal_floor")
