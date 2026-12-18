extends Node2D

enum CoinPattern {
	TOP,
	MIDDLE,
	BOTTOM,
	WAVY,
	ZIGZAG,
	GRID_TOP,
	GRID_MIDDLE,
	GRID_BOTTOM,
	LONG_ZIGZAG
}

@export var pickup_scene: PackedScene

@onready var coin_timer: Timer = $CoinTimer
@onready var powerup_timer: Timer = $PowerupTimer

const COIN_SPACING: float = 56.0
const GRID_ROWS: int = 3
const GRID_COLS: int = 10
const GRID_ROW_SPACING: float = 44.0
const LONG_ZIGZAG_COUNT: int = 16

var elapsed_time: float = 0.0
var _last_coin_wave_time: float = -100.0
var _last_powerup_spawn_time: float = -100.0

func _ready() -> void:
	coin_timer.timeout.connect(_on_coin_timer_timeout)
	powerup_timer.timeout.connect(_on_powerup_timer_timeout)
	coin_timer.start(randf_range(3.0, 6.0))
	powerup_timer.start(randf_range(14.0, 20.0))

func _process(delta: float) -> void:
	elapsed_time += delta

func _on_coin_timer_timeout() -> void:
	var since_powerup: float = elapsed_time - _last_powerup_spawn_time
	if since_powerup < 4.0:
		coin_timer.start(4.0 - since_powerup)
		return

	_spawn_coin_wave()
	_last_coin_wave_time = elapsed_time
	coin_timer.start(randf_range(9.0, 13.0))

func _on_powerup_timer_timeout() -> void:
	var since_coin_wave: float = elapsed_time - _last_coin_wave_time
	if since_coin_wave < 4.0:
		powerup_timer.start(4.0 - since_coin_wave)
		return

	var kinds: Array[int] = [
		Pickup.Kind.LOLA_BLESSING,
		Pickup.Kind.PUTO_BUMBONG,
		Pickup.Kind.PAROL,
		Pickup.Kind.BIBINGKA_MAGNET
	]
	var kind: int = kinds.pick_random()
	var view_size: Vector2 = get_viewport_rect().size
	var y: float = randf_range(view_size.y * 0.2, view_size.y * 0.72)
	_spawn_pickup(kind, Vector2(view_size.x + 120.0, y))
	_last_powerup_spawn_time = elapsed_time
	powerup_timer.start(randf_range(16.0, 23.0))

func _spawn_coin_wave() -> void:
	var view_size: Vector2 = get_viewport_rect().size
	var ground_y: float = view_size.y * 0.833333
	var pattern: int = randi_range(CoinPattern.TOP, CoinPattern.LONG_ZIGZAG)

	if pattern in [CoinPattern.GRID_TOP, CoinPattern.GRID_MIDDLE, CoinPattern.GRID_BOTTOM]:
		var base_y: float = view_size.y * 0.46
		if pattern == CoinPattern.GRID_TOP:
			base_y = view_size.y * 0.20
		elif pattern == CoinPattern.GRID_BOTTOM:
			base_y = view_size.y * 0.70
		for row in range(GRID_ROWS):
			var row_y: float = clampf(
				base_y + (float(row) - float(GRID_ROWS - 1) * 0.5) * GRID_ROW_SPACING,
				40.0,
				ground_y - 20.0
			)
			for col in range(GRID_COLS):
				var coin_position := Vector2(view_size.x + 120.0 + col * COIN_SPACING, row_y)
				_spawn_pickup(Pickup.Kind.COIN, coin_position)
		return

	var count: int = LONG_ZIGZAG_COUNT if pattern == CoinPattern.LONG_ZIGZAG else randi_range(7, 9)
	var middle_y: float = randf_range(view_size.y * 0.34, view_size.y * 0.62)
	var middle_slope: float = randf_range(-0.2, 0.2)
	var wave_center: float = randf_range(view_size.y * 0.4, view_size.y * 0.56)
	var wave_amplitude: float = randf_range(30.0, 48.0)
	var wave_phase: float = randf_range(0.0, TAU)
	var zigzag_amplitude: float = randf_range(64.0, 84.0) if pattern == CoinPattern.LONG_ZIGZAG else randf_range(30.0, 48.0)

	for index in range(count):
		var y: float
		match pattern:
			CoinPattern.TOP:
				y = view_size.y * 0.15
			CoinPattern.MIDDLE:
				y = middle_y + (float(index) - float(count - 1) * 0.5) * COIN_SPACING * middle_slope
			CoinPattern.BOTTOM:
				y = view_size.y * 0.76
			CoinPattern.WAVY:
				y = wave_center + sin(float(index) * 0.75 + wave_phase) * wave_amplitude
			CoinPattern.ZIGZAG, CoinPattern.LONG_ZIGZAG:
				y = wave_center + (zigzag_amplitude if index % 2 == 0 else -zigzag_amplitude)

		y = clampf(y, 40.0, ground_y - 20.0)
		var coin_position: Vector2 = Vector2(view_size.x + 120.0 + index * COIN_SPACING, y)
		_spawn_pickup(Pickup.Kind.COIN, coin_position)

func _spawn_pickup(kind: int, spawn_position: Vector2) -> void:
	if pickup_scene == null:
		push_error("PickupSpawner requires a pickup scene")
		return

	var pickup := pickup_scene.instantiate() as Pickup
	if pickup == null:
		push_error("Pickup scene must use the Pickup script: " + pickup_scene.resource_path)
		return

	pickup.kind = kind
	pickup.position = spawn_position
	if "current_speed" in get_parent():
		pickup.speed = get_parent().get("current_speed")
	add_child(pickup, true)
