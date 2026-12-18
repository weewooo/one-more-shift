extends RefCounted
## Headless unit tests: enemy locomotion blend (motion matching lite), death clip choice, squad fire tokens (fairness).

const VEL := {&"walk": Vector3(0, 0, -1.16), &"run": Vector3(0, 0, -3.0), &"walk_back": Vector3(0, 0, 0.96),
		&"strafe_l": Vector3(-2.6, 0, 0), &"strafe_r": Vector3(3.1, 0, 0)}

func run() -> Array:
	var f: Array = []
	# authored speed: walking at the walk clip's speed lands on the walk point at rate 1
	var w: Array = EnemyAnim.blend_for(Vector3(0, 0, -1.16), VEL, 3.0)
	if (w[0] as Vector2).distance_to(Vector2(0, 1.16 / 3.0)) > 0.01 or absf(w[1] - 1.0) > 0.01:
		f.append("walk speed should sit on the walk point at rate 1: %s" % [w])
	# faster than the run clip: stays on the hull, plays faster (capped)
	var r: Array = EnemyAnim.blend_for(Vector3(0, 0, -4.6), VEL, 3.0)
	if (r[0] as Vector2).length() > 1.01 or r[1] < 1.4 or r[1] > EnemyAnim.MAX_RATE + 0.001:
		f.append("run faster than authored: pos %s rate %.2f" % [r[0], r[1]])
	# backing off at strafe speed: back point, sped up but capped
	var b: Array = EnemyAnim.blend_for(Vector3(0, 0, 2.4), VEL, 3.0)
	if (b[0] as Vector2).y >= 0.0 or b[1] > EnemyAnim.MAX_RATE + 0.001:
		f.append("backing off must use the back clip within the rate cap: %s" % [b])
	# turning on the spot steps sideways toward the turn, standing still does not
	var tl: Array = EnemyAnim.blend_for(Vector3.ZERO, VEL, 3.0, 3.0)
	if (tl[0] as Vector2).x >= 0.0 or EnemyAnim.blend_for(Vector3.ZERO, VEL, 3.0, 0.0)[0] != Vector2.ZERO:
		f.append("turn in place should step (left turn -> left step): %s" % [tl])
	# death clips
	if EnemyAnim.death_clip(Vector3(0, 0, 1), true, 0.5) != &"death_headshot":
		f.append("headshot death clip")
	if EnemyAnim.death_clip(Vector3(0, 0, -1), false, 0.5) != &"death_forward":
		f.append("shot from behind must fall forward")
	# fairness: two shooters at most, a holder can renew, expired tokens free a slot
	SquadBoard.reset_all()
	var a := RefCounted.new()
	var c := RefCounted.new()
	var d := RefCounted.new()
	if not (SquadBoard.request_fire(a, 1.0, 1000) and SquadBoard.request_fire(c, 1.0, 1000)):
		f.append("first two shooters must get a token")
	if SquadBoard.request_fire(d, 1.0, 1100):
		f.append("third shooter must wait")
	if not SquadBoard.request_fire(a, 1.0, 1200):
		f.append("holder must be able to renew")
	SquadBoard.release_fire(c)
	if not SquadBoard.request_fire(d, 1.0, 1300):
		f.append("released token must be reusable")
	if not SquadBoard.request_fire(c, 1.0, 5000) or SquadBoard.shooters() != 1:
		f.append("expired tokens must be dropped (%d)" % SquadBoard.shooters())
	SquadBoard.reset_all()
	return f
