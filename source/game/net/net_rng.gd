class_name NetRng
extends RefCounted
## Seeded randomness for anything the simulation must reproduce on another machine.

## Spread rotation of shot number `shot_seq` of `peer`: reproducible wherever the salt is known.
static func spread_phase(salt: int, peer: int, shot_seq: int) -> float:
	var r := RandomNumberGenerator.new()
	r.seed = hash([salt, peer, shot_seq])
	return r.randf() * TAU
