extends Node3D
## Drawn motion only, for things that keep moving after everybody left: fans, a shoal, a body swaying on its carrier.
var axis := Vector3.UP
var speed := 0.0          ## radians per second
var sway := 0.0           ## radians to each side, instead of turning
var beat := 0.35          ## swings per second
var _rest := Basis.IDENTITY
var _t := 0.0

func _ready() -> void:
	_rest = basis

func _process(dt: float) -> void:
	_t += dt
	basis = _rest * Basis(axis, sin(_t * beat * TAU) * sway if sway != 0.0 else fmod(_t * speed, TAU))
