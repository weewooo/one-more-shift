class_name EnemyGrenade
extends LashableProp
## Thrown by squad grenadiers at the spot where the player hides. Telegraphed: a blinking red light that speeds up and a
## beep (`enemy_grenade_beep`, falls back to nothing), fuse `fuse` s of its own LocalTime. As a LashableProp it can be
## kicked, lashed or shot away: a launched grenade carries the player's tags into the blast (hurts enemies too).

signal exploded(pos: Vector3)

var fuse := 2.6
var thrower: Node
var _age := 0.0
var _light: OmniLight3D
var _mat: StandardMaterial3D
var _beep := 0.0
var _boom := false

func _ready() -> void:
	set_meta(&"net_local", true)        # NetUnits sends the throw, both sides fly their own copy
	size = Vector3(0.16, 0.2, 0.16)
	color = Color("3c4638")
	super._ready()
	mass = 0.5
	add_to_group(&"enemy_grenade")
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color("c42a1c")
	_mat.emission_enabled = true
	_mat.emission = Color("ff3322")
	_mat.emission_energy_multiplier = 0.0
	var led := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.04
	sph.height = 0.08
	led.mesh = sph
	led.material_override = _mat
	led.position = Vector3(0, 0.12, 0)
	add_child(led)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.2, 0.12)
	_light.omni_range = 4.0
	_light.light_energy = 0.0
	_light.position = Vector3(0, 0.15, 0)
	add_child(_light)

func _physics_process(dt: float) -> void:
	super._physics_process(dt)
	can_sleep = false                   # props at rest go to sleep and stop counting: a grenade on the floor became a dud
	if _boom:
		return
	var s := local_time.scale
	_age += dt * s
	var left := fuse - _age
	# blink faster as the fuse runs down
	var rate := lerpf(2.0, 9.0, clampf(1.0 - left / fuse, 0.0, 1.0))
	var on := fmod(_age * rate, 1.0) < 0.5
	_mat.emission_energy_multiplier = 5.0 if on else 0.2
	_light.light_energy = 2.5 if on else 0.0
	_beep -= dt * s
	if _beep <= 0.0 and on:
		_beep = 1.0 / rate
		Sfx.play_at(self, global_position, &"enemy_grenade_beep", &"", 0.05, -8.0)
	if left <= 0.0:
		detonate()

func detonate() -> void:
	if _boom:
		return
	_boom = true
	var pos := global_position
	Explosion.detonate(self, pos, tags, tuning)
	exploded.emit(pos)
	queue_free()

func hard_impact(speed: float) -> void:
	if speed > 3.0:
		Sfx.play_at(self, global_position, &"hit_body", &"", 0.1, -10.0)

## True when someone other than the thrower has launched it (kicked back).
func thrown_back() -> bool:
	return tags.has("kick") or tags.has("lash")
