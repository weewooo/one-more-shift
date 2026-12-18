class_name RagPart
extends RigidBody3D
## One rigid piece of a ragdoll. Reports contacts with the speed it had BEFORE the solver changed it (true speed, i.e.
## divided by the owner's LocalTime scale) so impacts can be turned into damage / launches / hazard kills.

signal touched(part: RagPart, collider: Object, normal: Vector3, speed: float)

var owner_dummy: Node
var lt: LocalTime
var hitbox: Hitbox
var meshes: Array[MeshInstance3D] = []
var _prev_vel := Vector3.ZERO

func _init() -> void:
	contact_monitor = true
	max_contacts_reported = 4
	continuous_cd = true

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var s := maxf(lt.scale, 0.05) if lt != null else 1.0
	for i in state.get_contact_count():
		var n := state.get_contact_local_normal(i)
		touched.emit(self, state.get_contact_collider_object(i), n, absf(_prev_vel.dot(n)) / s)
	_prev_vel = state.linear_velocity
