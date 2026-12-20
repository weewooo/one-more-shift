extends RefCounted

const Duel := preload("res://game/net/duel.gd")

func run() -> Array:
	var f := []
	var d := Duel.new()

	var cmd := InputCmd.new()
	cmd.edges = InputCmd.B.FIRE
	if d._trigger(0, cmd, 10000) != -1 or d.hp != [100, 100]: f.append("host fired before challenger joined")
	if Duel._rewind_ticks(2.5/30, 0.0) != 13 or Duel._rewind_ticks(2.5/30, 5.0) != 24:
		f.append("rewind must include the input buffer and cap late shots")
	d._round(0)
	if d._trigger(0, cmd, 1) != -1: f.append("fired during spawn protection")
	var now := Duel.READY
	for i in 6:
		if d._trigger(0, cmd, now) != Duel.Event.FIRE: f.append("eligible shot refused")
		if d._trigger(0, cmd, now) != -1 and i < 5: f.append("fire rate exceeded")
		now += roundi(Duel.GUN.fire_interval * Wire.TICK_RATE)
	if d.ammo[0] != 0 or d.reload_at[0] <= now or d._trigger(0, cmd, now) != -1:
		f.append("empty magazine or reload circumvented")
	for i in 5:
		if d._hit(1, now) != Duel.Event.HIT or d.hp[0] != 45: f.append("wrong revolver damage")
		if d._hit(1, now) != Duel.Event.POINT or d.score[1] != i + 1: f.append("point missing")
		now += Duel.READY
	if d.winner != 1 or d._trigger(0, cmd, now) != -1: f.append("match failed to end")
	d.mine = 1
	d.receive(PackedByteArray([0]))
	d.receive(PackedByteArray([255, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]))
	if d.winner != 1: f.append("malformed state accepted")
	d.free()
	var duel := Duel.new()
	duel._round(0)
	var edge := Vector3(19, 0, 0)
	if duel.boundary_event(0, edge, 100) >= 0:
		f.append("no penalty before READY")
	var start := Duel.READY
	if duel.boundary_event(0, edge, start) != Duel.Event.OUTSIDE or duel.boundary_at[0] != start + 600:
		f.append("host missed five-second deadline")
	if duel.boundary_event(0, edge, start + 599) >= 0 or duel.boundary_event(0, Vector3.ZERO, start + 600) != Duel.Event.RETURNED:
		f.append("re-entry on the last tick must win")
	if duel.boundary_event(1, -edge, start + 700) != Duel.Event.OUTSIDE:
		f.append("challenger did not receive own boundary")
	if duel.boundary_event(1, -edge, start + 1300) != Duel.Event.FORFEIT or duel.score != [1, 0] or duel.boundary_at != [0, 0]:
		f.append("timeout must credit rival and reset both players")
	duel.score = [1, 4]
	duel.boundary_event(0, edge, start + 1600)
	duel.boundary_event(0, edge, start + 2200)
	if duel.winner != 1 or duel.score != [1, 5] or duel.boundary_event(0, edge, start + 2300) >= 0:
		f.append("forfeit must end a match exactly once")
	duel.free()
	return f
