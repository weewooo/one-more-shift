extends MagAnim
## The slide cycles independently of the frame. The final round holds it open
## until the release cue of an empty reload, including after a cancelled reload.
const SLIDE_TRAVEL := 0.028
const HAMMER_DOWN := 0.62   ## rad the hammer lies back while the slide is over it
var slide_locked := false
var slide: Node3D
var hammer: Node3D
var _slide_rest := Vector3.ZERO
var _seated := Transform3D.IDENTITY

func _init(r: Node3D, interval: float) -> void:
	super(r, interval, &"pistol")
	slide = part("Slide")
	hammer = part("Hammer")
	if slide:
		_slide_rest = slide.position
	if mag:
		_seated = mag.transform

func grip_point() -> Vector3:
	return _seated.origin

func update(dt: float, cock: float, reloading: bool, elapsed: float) -> void:
	super.update(dt, cock, reloading, elapsed)
	if not reloading and mag:
		mag.transform = _seated
	if slide:
		var amount := _carrier
		if slide_locked:
			amount = smoothstep(0.0, 0.035, _cycle_t)
			if reloading and _plan.size() >= 3:
				amount *= 1.0 - smoothstep(_plan[2], _plan[2] + 0.065, elapsed)
		slide.position = _slide_rest + Vector3.BACK * (SLIDE_TRAVEL * amount)
		if hammer:
			hammer.rotation.x = HAMMER_DOWN * smoothstep(0.0, 0.3, amount)

func carry(hand: Transform3D, occupied := false) -> void:
	super.carry(hand, occupied)
	if mag and _t >= 0.0 and _plan.size() >= 2:
		# MagAnim computes the displacement relative to the frame. This model
		# has a local origin at the magazine base instead of the frame origin.
		mag.transform = mag.transform * _seated
