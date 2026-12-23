class_name LivePuddleHazard
extends TrapHazard
## Puddle under a frayed cable (environment:live_puddle), 3 x 3 m. Shot or kicked loose the cable swings down, `warn_time`
## later the whole puddle is live for `live_time` s and kills every enemy who stands in it. A thrown body tears the cable
## down itself. The player gets a grace period, then small shocks that never take the last health point.

const WARN := 0.5
@export var live_time := 5.0
@export var player_damage := 8.0
var water: StandardMaterial3D
var _cable: Node3D
var _drop := 0.0
var _extra: Array = []
var _player_t := {}                ## instance id -> s in the live water
var _arc := 0.0
var _light: OmniLight3D
var _hum: AudioStreamPlayer3D
var _triggers: Array[HazardTrigger] = []

func _init() -> void:
	hazard_type = "live_puddle"
	label = "SHOCK"
	omni = true
	cooldown = 6.0
	kill_zone_size = Vector3(2.7, 0.9, 2.5)
	kill_zone_offset = Vector3(0, 0.45, 0.08)

func throw_point(_origin: Vector3) -> Vector3:
	return to_global(Vector3(0, 0.45, 0.1))

func _build() -> void:
	super._build()
	_cable = piece("Cable")
	var list: Array = emissive.get(&"water", [])
	water = list[0] if not list.is_empty() else null
	var pool := piece("Water") as GeometryInstance3D
	if pool:
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_box_shape(Vector3(0.3, 2.4, 0.3), Vector3(0, 1.2, -1.27))
	_triggers.append(add_trigger(Vector3(0.62, 0.84, 0.34), Vector3(0, 1.38, -1.18), _on_trigger))
	_triggers.append(add_trigger(Vector3(0.3, 1.5, 0.45), Vector3(0.6, 1.4, -0.6), _on_trigger))
	_light = add_light(Vector3(0, 0.5, 0), Color("b9d5ff"), 0.0, 4.5)
	_hum = HazardKit.loop_player(self, "hazard_electric_hum", -18.0)

func _on_trigger(info: Dictionary) -> void:
	_extra = ["cable_drop"]
	for t in info.get("tags", []):
		if str(t) in ["kick", "lash", "slide_kick"]:
			_extra.append("cable_" + str(t))
	enter(Phase.WARN)

func _entered(p: int) -> void:
	for t in _triggers:
		t.armed = p == Phase.READY and active
	if _hum:
		_hum.volume_db = -2.0 if p == Phase.ACTIVE else -18.0
		_hum.stream_paused = not active or p == Phase.COOLDOWN
	_player_t.clear()
	if p == Phase.WARN:
		var top := to_global(Vector3(0.6, 2.0, -0.7))
		HazardKit.sfx(self, top, "hazard_door_rip", -5.0)
		spark(top, Vector3.UP, 0.8)
	elif p == Phase.ACTIVE:
		_arc = 0.0
		HazardKit.sfx(self, global_position, "hazard_zap", 2.0)
		HazardKit.noise(get_tree(), global_position, 14.0)

func _on_kill(target: Node, info: Dictionary) -> void:
	if phase != Phase.ACTIVE:
		_extra = []
		_drop = 1.0
		enter(Phase.ACTIVE)
	var p: Vector3 = info.get("point", global_position)
	var source := to_global(Vector3(0.6, 0.06, -0.45))
	ArcBolt.strike(self, source, p, 0.35, 0.05)
	HazardKit.sfx(self, p, "hazard_zap", 0.0, 0.08)
	HazardKit.pose(target, "electric")
	HazardKit.twitch(target, 1.0, 2.2, self, source, p)

func _tick(dt: float) -> void:
	var down := phase == Phase.WARN or phase == Phase.ACTIVE
	_drop = move_toward(_drop, float(down), dt / (0.35 if down else 1.2))
	if phase == Phase.WARN and phase_t >= WARN:
		enter(Phase.ACTIVE)
	elif phase == Phase.ACTIVE:
		if not _is_guest():
			for e in zone_targets():
				var at := to_local(e[1])
				var feet := to_local((e[0] as Node3D).global_position)
				var wet := at.y < 0.75 if Launch.is_launched(e[0]) else feet.y < 0.3
				if wet and in_water(at):
					force_kill(e[0], e[1], _extra)
		_shock_player(dt)
		if phase_t >= live_time:
			enter(Phase.COOLDOWN)

static func in_water(p: Vector3) -> bool:
	return Vector2(p.x / 1.36, (p.z - 0.06) / 1.28).length_squared() <= 1.0

func _shock_player(dt: float) -> void:
	for n in Launch.players(get_tree()):
		var body := n as Node3D
		var health: Variant = body.get("health") if body else null
		if health == null:
			continue
		var p := to_local(body.global_position)
		if p.y > 0.25 or p.y < -0.5 or not in_water(p):
			_player_t.erase(n.get_instance_id())
			continue
		var wet: float = _player_t.get(n.get_instance_id(), 0.0) + dt
		_player_t[n.get_instance_id()] = wet
		if wet < 0.45:
			continue
		_player_t[n.get_instance_id()] = 0.0
		var d: Damageable = health.damageable
		var amount := minf(player_damage, d.health - 1.0)
		if amount > 0.0:
			d.take_damage(amount, {"source": "hazard", "environment": hazard_type, "point": body.global_position,
					"dir": Vector3.UP, "impulse": 0.0, "tags": ["environment:" + hazard_type]})
			ArcBolt.strike(self, to_global(Vector3(0.6, 0.06, -0.45)), body.global_position + Vector3.UP * 0.3, 0.3)

func _animate(dt: float) -> void:
	if _cable:
		var fall := _drop * _drop
		_cable.scale.y = 1.0 + 0.56 * fall
		_cable.rotation = Vector3(-0.1 * fall + 0.05 * sin(_pulse * 1.9) * (1.0 - fall), 0.0, 0.06 * sin(_pulse * 1.4) * (1.0 - fall))
	var live := phase == Phase.ACTIVE and active
	var calm := reduced_flash()
	var flick := 0.8 if calm else 0.7 + 0.3 * sin(_pulse * 31.0) * sin(_pulse * 17.0)
	if water:
		water.emission_energy_multiplier = move_toward(water.emission_energy_multiplier, 0.1 * flick if live else 0.0, dt * 6.0)
	_light.light_energy = 0.7 * flick if live else 0.0
	set_glow(&"emit_blue", 0.8 * flick if active and phase != Phase.COOLDOWN else 0.05)
	_arc -= dt
	if _arc > 0.0 or calm:
		return
	if live:
		_arc = 0.07
		var a := randf() * TAU
		var r := randf_range(0.4, 1.15)
		var from := Vector3(0.6, 0.05, -0.45) if randf() < 0.4 else Vector3(cos(a + 1.2) * r * 0.6, 0.05, sin(a + 1.2) * r * 0.6)
		ArcBolt.strike(self, to_global(from), to_global(Vector3(cos(a) * r, 0.05, sin(a) * r)), 0.16, 0.026)
	elif active and phase == Phase.READY:
		_arc = randf_range(0.7, 1.8)
		var tip := to_global(Vector3(0.65, 0.7, -0.47))
		spark(tip, Vector3.DOWN, 0.4)
		HazardKit.sfx(self, tip, "hazard_zap", -16.0, 0.15)
