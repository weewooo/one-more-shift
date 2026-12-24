extends RefCounted
## Replaces everything a player carries on his own PC (new life, equal weapons of a duel).

static func arm(holder: WeaponHolder, guns: Array) -> void:
	for v in holder.views:
		if is_instance_valid(v):
			v.queue_free()
	holder.views.clear()
	holder.states.clear()
	holder.defs = []
	holder._reward_carry.clear()
	for def: WeaponDef in guns:
		holder.defs.append(def)
		holder.states.append(WeaponState.new(def))
		holder._reward_carry.append(0.0)
		holder.views.append(holder._make_view(def, false))
	holder.current = 0
	holder.view = holder.views[0]
	holder._select(0)

static func refill(holder: WeaponHolder, id := &"") -> void:
	for s in holder.states:
		if id == &"" or s.def.id == id:
			s.reserve = s.def.reserve_max
			if not s.reloading:
				s.mag = maxi(s.mag, s.mag_cap())
	holder._publish_ammo()
