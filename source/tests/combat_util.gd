extends RefCounted
## Shared helpers for the combat smokes (not auto-run: name does not start with test_ / smoke_).

static func settle(node: Node, main: Node) -> Player:
	var player := main.get_node("Player") as Player
	for i in 400:
		await node.get_tree().physics_frame
		if i > 40 and player.is_on_floor():
			break
	return player

static func wait(node: Node, ticks: int) -> void:
	for i in ticks:
		await node.get_tree().physics_frame

static func seconds(node: Node, s: float) -> void:
	await wait(node, int(s * 120.0))

static func place(player: Player, pos: Vector3) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()

## Look at `target`, with all camera punch / recoil cleared so the aim is exact.
static func aim(player: Player, target: Vector3) -> void:
	var rig := player.camera_rig
	for k in ["_kick_pitch", "_kick_yaw", "_recoil_pitch", "_recoil_yaw", "_trauma"]:
		rig.set(k, 0.0)
	rig._process(1.0 / 60.0)
	var d := (target - rig.camera.global_position).normalized()
	rig.yaw = atan2(-d.x, -d.z)
	rig.pitch = asin(d.y)
	rig._process(1.0 / 60.0)
	rig._process(1.0 / 60.0)

static func weapon_ready(node: Node, h: WeaponHolder) -> void:
	for i in 600:
		if not h.state().reloading and h.state().cooldown <= 0.0 and h.state().mag > 0:
			return
		await node.get_tree().physics_frame

## Collects hit / killed events (info copied with tags) for assertions.
class Rec extends RefCounted:
	var hits: Array = []
	var kills: Array = []
	func _init() -> void:
		Events.hit.connect(func(t, i): hits.append([t, i.duplicate(true)]))
		Events.killed.connect(func(t, i): kills.append([t, i.duplicate(true)]))
	func has_tag(list: Array, target: Node, tag: String) -> bool:
		for e in list:
			if e[0] == target and (e[1].get("tags", []) as Array).has(tag):
				return true
		return false