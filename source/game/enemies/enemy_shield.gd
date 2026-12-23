extends Hitbox
## Bullet blocker of the shield bearer (docs/ENEMY_HOOK_TARGETS.md), child of the RipPart the hook tears off. Sits on the
## hitbox layer in front of the man, so it stops exactly the bullets that touch it. The whole part swings aside while he
## shoots or staggers.

const SkinKit := preload("res://game/enemies/enemy_skin.gd")
const GRIP := SkinKit.SHIELD_GRIP       ## in the bearer's frame
const OPEN := Vector3(-0.44, 0.98, -0.30)

var bearer: Rifleman
var part: RipPart
var open := 0.0            ## 0 closed .. 1 swung aside
var forced := 0.0          ## s it stays open after a kick
var blocked := 0

func build(e: Rifleman) -> RipPart:
	bearer = e
	name = "Blocker"
	part = RipPart.new()
	part.name = "Shield"
	part.set_bearer(e)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = part.box
	cs.shape = shape
	cs.position = part.box_centre
	add_child(cs)
	part.add_child(self)
	part.add_child(SkinKit.shield())
	add_to_group(&"aim_target")
	part.position = GRIP
	e.add_child(part)
	return part

## Where the left hand holds it, in the bearer's frame.
func handle() -> Vector3:
	return part.transform.origin

func tick(dt: float, aside: bool) -> void:
	forced = maxf(0.0, forced - dt)
	open = move_toward(open, 1.0 if aside or forced > 0.0 else 0.0, dt * 4.5)
	var k := smoothstep(0.0, 1.0, open)
	part.position = GRIP.lerp(OPEN, k)
	part.rotation.y = lerpf(0.0, 1.05, k)

func apply_hit(amount: float, info: Dictionary = {}) -> bool:
	info["shield"] = true
	info["armor"] = true
	blocked += 1
	bearer.shield_struck(amount, info, info.get("point", global_position))
	return false
