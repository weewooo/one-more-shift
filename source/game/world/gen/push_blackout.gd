extends Node
## The hall without light (Push, from sector 4): when the player walks in, the lamps die one after the other and the shade
## closes in. The player's lamp comes on by itself. Everything is restored at the exit, pooled rooms never keep the dark.

const DIM := 0.04
const SHADE := 0.34
const FADE := 0.9
const PushRoute := preload("res://game/world/gen/push_route.gd")

var streamer: ChunkStreamer
var amount := 0.0
var _room := -1
var _lamps: Array = []         ## [light, energy]
var _torch: SpotLight3D
var _env: Environment
var _base := 0.0
var _shown := -1.0

func _process(dt: float) -> void:
	var route := streamer.gen as PushRoute
	if route == null or streamer.player == null:
		return
	var idx := streamer.cur
	var dark: bool = idx < route.info.size() and route.info[idx].blackout
	if dark and _room != idx:
		_restore()
		var node := streamer.live.get(idx) as ChunkBase
		if node == null or node._dyn_state != 2:
			return
		_room = idx
		for lamp: Light3D in node.find_children("*", "Light3D", true, false):
			_lamps.append([lamp, lamp.light_energy])
		Sfx.play_or(&"hazard_zap", &"door_open", 0.03, -4.0)
	var want := 1.0 if dark else 0.0
	amount = move_toward(amount, want, dt / FADE)
	if is_equal_approx(amount, _shown):
		return
	_shown = amount
	for pair: Array in _lamps:
		if is_instance_valid(pair[0]):
			(pair[0] as Light3D).light_energy = float(pair[1]) * lerpf(1.0, DIM, amount)
	_shade(lerpf(1.0, SHADE, amount))
	_light_torch(amount)
	if amount == 0.0:
		_restore()

func _light_torch(k: float) -> void:
	if k <= 0.0:
		if is_instance_valid(_torch):
			_torch.hide()
		return
	if not is_instance_valid(_torch):
		var cam := streamer.player.get_node_or_null("CameraRig/Camera3D") as Camera3D
		if cam == null:
			return
		_torch = SpotLight3D.new()
		_torch.name = "HallTorch"
		_torch.light_color = Color("ffe9c4")
		_torch.spot_range = 34.0
		_torch.spot_angle = 27.0
		_torch.spot_attenuation = 0.7
		_torch.shadow_enabled = true
		_torch.position = Vector3(0.22, -0.18, 0.0)
		cam.add_child(_torch)
	_torch.show()
	_torch.light_energy = 6.5 * k

## FxDirector blends the room air every frame from these base values, so the dark scales the base.
func _shade(k: float) -> void:
	if _env == null:
		var world := get_viewport().find_world_3d()
		_env = world.environment if world != null else null
		if _env == null or not _env.has_meta(&"fx_ambient_base"):
			_env = null
			return
		_base = float(_env.get_meta(&"fx_ambient_base"))
	_env.set_meta(&"fx_ambient_base", _base * k)

func _restore() -> void:
	for pair: Array in _lamps:
		if is_instance_valid(pair[0]):
			(pair[0] as Light3D).light_energy = pair[1]
	_lamps.clear()
	_room = -1

func _exit_tree() -> void:
	_restore()
	if _env != null:
		_env.set_meta(&"fx_ambient_base", _base)
