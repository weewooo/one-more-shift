class_name ViewAnim
extends RefCounted
## Procedural animation of one imported weapon model's named parts. Pure presentation; RevolverView feeds it timing.
## `cock`: 0 right after a shot -> 1 when the next shot is ready.

var root: Node3D          ## the model root (parent of the named parts)
var fire_interval := 0.55
var moves: ReloadMoves    ## hands, gun and carried part of the running reload, set by the view
var unit := 1.0           ## size of the model in the view
var hand_free := true     ## false while hook or ledge own the support hand: nothing hangs in it
var action_rate := 1.0    ## snapshot of the fire-rate modifier for this mechanical cycle only

func part(node_name: String) -> Node3D:
	return root.find_child(node_name, true, false) as Node3D

func on_fire() -> void:
	pass

## `n`: rounds being loaded, `mag_before`: rounds still in the weapon, `total`: reload duration, `times`: sound plan (open, inserts..., close).
func begin_reload(_n: int, _mag_before: int, _total: float, _times: Array[float]) -> void:
	pass

func update(_dt: float, _cock: float, _reloading: bool, _elapsed: float) -> void:
	pass

static func smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / maxf(b - a, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
