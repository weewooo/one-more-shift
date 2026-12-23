class_name RebarHazard
extends TrapHazard
## Broken footing with bare rebar leaning out toward +Z (environment:rebar), 2 x 1 m. The bars catch and hold the body.

func _init() -> void:
	hazard_type = "rebar"
	label = "IMPALE"
	cooldown = 1.1
	kill_zone_size = Vector3(2.1, 1.7, 1.5)
	kill_zone_offset = Vector3(0, 1.05, 0.5)

func _build() -> void:
	super._build()
	add_box_shape(Vector3(2.0, 0.45, 0.95), Vector3(0, 0.225, 0))
	add_box_shape(Vector3(1.8, 0.75, 0.5), Vector3(0, 0.8, 0.1))
	add_box_shape(Vector3(1.9, 0.45, 0.08), Vector3(0, 1.2, -0.42))

func _on_kill(target: Node, info: Dictionary) -> void:
	enter(Phase.COOLDOWN)
	var l := to_local(info.get("point", global_position))
	var tip := Vector3(clampf(l.x, -0.8, 0.8), clampf(l.y, 0.75, 1.3), 0.0)
	tip.z = lerpf(0.72, 0.42, inverse_lerp(0.75, 1.3, tip.y))
	impale(target, info, tip, global_basis.z)

## Shared with the hooks and the fork: gore, sound and one pin joint at a fixed local point.
func impale(target: Node, info: Dictionary, local_tip: Vector3, normal: Vector3) -> void:
	impale_on(self, self, target, info, local_tip, normal)

static func impale_on(trap: TrapHazard, anchor: PhysicsBody3D, target: Node, info: Dictionary, local_tip: Vector3, normal: Vector3) -> void:
	var p := anchor.to_global(local_tip)
	HazardKit.sfx(trap, p, "hazard_impale" if FxQuality.gore() > 0.01 else "hazard_press_slam", -1.0)
	HazardKit.machine_gore(target, info, "spikes", p)
	if target.has_method("pin_to_surface"):
		if not bool(target.call("pin_to_surface", anchor, p, normal.normalized(), 0.05)):
			_pin_late.call_deferred(weakref(target), weakref(anchor), local_tip, normal)
		return
	for b in HazardKit.bodies_of(target):
		b.linear_velocity *= 0.15

## Some victims start their simulation after the damage signal. One retry, no second feedback.
static func _pin_late(victim: WeakRef, anchor_ref: WeakRef, local_tip: Vector3, normal: Vector3) -> void:
	var t := victim.get_ref() as Node
	var a := anchor_ref.get_ref() as PhysicsBody3D
	if t != null and a != null and t.is_inside_tree() and a.is_inside_tree() and not t.is_queued_for_deletion():
		t.call("pin_to_surface", a, a.to_global(local_tip), normal.normalized(), 0.05)
