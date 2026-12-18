class_name Spring3
extends RefCounted
## Damped spring on a Vector3 (each axis independent), the building block of every procedural animation layer.
## Defined by frequency (Hz) and damping ratio (1 = critical, < 1 overshoots) so tuning reads like animation curves.
## Semi-implicit Euler, sub-stepped to <= 8 ms: stable at any frame time.

var value := Vector3.ZERO
var velocity := Vector3.ZERO
var target := Vector3.ZERO
var freq := 6.0
var damping := 0.7

func _init(f := 6.0, z := 0.7) -> void:
	freq = f
	damping = z

func impulse(v: Vector3) -> void:
	velocity += v

func step(dt: float) -> Vector3:
	if dt <= 0.0:
		return value
	var w := TAU * freq
	var k := w * w
	var c := 2.0 * damping * w
	var n := maxi(1, ceili(dt / 0.008))
	var h := dt / n
	for i in n:
		velocity += (k * (target - value) - c * velocity) * h
		value += velocity * h
	return value

func snap(v: Vector3) -> void:
	value = v
	target = v
	velocity = Vector3.ZERO

func settled(eps := 0.0005) -> bool:
	return value.distance_to(target) < eps and velocity.length() < eps * 10.0
