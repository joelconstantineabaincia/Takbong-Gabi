# Extends the original obstacle without editing it: street line and placement.
extends BaseObstacle

enum Lane { AS_SPAWNED, GROUND, FLYING, OVERHEAD }

# The street line in road.png where the runner and ground obstacles stand.
const STREET_Y: float = 592.0

@export var lane: Lane = Lane.AS_SPAWNED
# Vehicles rush straight ahead; they never bob up and down.
@export var can_wave: bool = false

func _ready() -> void:
	var view_height: float = get_viewport_rect().size.y
	match lane:
		Lane.GROUND:
			position.y = STREET_Y - ($ColorRect as ColorRect).size.y * 0.5
		Lane.FLYING:
			position.y = view_height * (0.46 if randf() < 0.5 else 0.15)
		Lane.OVERHEAD:
			position.y = 0.0
	var wanted_y: float = position.y
	super()
	# the original limits things to 540; move that limit down to the street
	_max_center_y += STREET_Y - view_height * 0.833333
	position.y = clampf(wanted_y, _min_center_y, _max_center_y)
	_start_y = position.y

func start_rush(wavy: bool, speed_bonus: float, wave_amplitude: float, wave_frequency: float) -> void:
	super(wavy and can_wave, speed_bonus, wave_amplitude, wave_frequency)
