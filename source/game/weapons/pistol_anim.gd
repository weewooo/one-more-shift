extends MagAnim
## The slide cycles independently of the frame. The final round holds it open
## until the release cue of an empty reload, including after a cancelled reload.
const SLIDE_TRAVEL := 0.028
const OVER_TRAVEL := 0.004   ## the hand draws the locked slide a little further, that frees it
const HAMMER_DOWN := 0.62   ## rad the hammer lies back while the slide is over it
var slide_locked := false
var slide: Node3D
var hammer: Node3D
var _slide_rest := Vector3.ZERO

func _init(r: Node3D, interval: float) -> void:
	super(r, interval, &"pistol")
	slide = part("Slide")
	hammer = part("Hammer")
	if slide:
		_slide_rest = slide.position

func update(dt: float, cock: float, reloading: bool, elapsed: float) -> void:
	super.update(dt, cock, reloading, elapsed)
	if slide:
		var amount := _carrier
		if slide_locked:
			amount = smoothstep(0.0, 0.035, _cycle_t)
			if reloading and moves != null and moves.pull.y > 0.0:
				amount *= 1.0 - smoothstep(moves.pull.y, moves.pull.y + 0.05, elapsed)
		slide.position = _slide_rest + Vector3.BACK * (SLIDE_TRAVEL * amount + OVER_TRAVEL * _charge)
		if hammer:
			hammer.rotation.x = HAMMER_DOWN * smoothstep(0.0, 0.3, amount)
