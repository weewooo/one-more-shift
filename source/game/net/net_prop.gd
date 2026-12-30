class_name NetProp
extends RefCounted
## Things standing in the world that both PCs build from the same seed: glass, barrels, crates, traps. They share by their
## place. A shot of the guest at one of them goes to the host as net_hit(amount, info, who), which every such script has.

static func bind(node: Node3D, props: Array, on_change := Callable(), moves := false) -> void:
	if NetShare.online():
		_bind.call_deferred(node, props, on_change, moves)     # the owner sets the place after adding it

## `node` has no type: a thing that was freed again in the same frame would be refused before the first line can ask for it.
static func _bind(node: Variant, props: Array, on_change: Callable, moves: bool) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree() or not NetShare.online() or node.has_meta(&"net_local"):
		return
	NetShare.sync(node, NetShare.place_key(node), props, on_change)
	if moves:
		NetShare.track(node)

## Guest: true when the host now knows of this hit and answers with what becomes of it.
static func forward(target: Object, amount: float, info: Dictionary) -> bool:
	if not NetShare.guest() or not target is Node or not target.has_meta(&"net_hash") or not target.has_method(&"net_hit"):
		return false
	NetShare.ask(target, &"net_hit", [amount, NetInfo.pack(info, NetShare.hub.net)])
	return true

## Whoever set a trap off gets the kill, not the host by default.
static func credit(target: Node, who: Variant) -> void:
	if NetShare.online() and is_instance_valid(who) and is_instance_valid(target):
		target.set_meta(&"net_by", who)

static func unpack(packed: Dictionary, who: Node) -> Dictionary:
	var info := NetInfo.unpack(packed, NetShare.hub.net)
	info["attacker"] = who
	return info
