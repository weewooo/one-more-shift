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
	return f
