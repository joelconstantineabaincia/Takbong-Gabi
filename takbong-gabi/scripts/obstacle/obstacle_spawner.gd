extends Node2D

@export_group("Obstacle Pools")
@export var bottom_obstacles: Array[PackedScene] = []
@export var middle_obstacles: Array[PackedScene] = []
@export var top_obstacles: Array[PackedScene] = []

@onready var timer: Timer = $Timer
@onready var bottom_spawn: Marker2D = $BottomSpawn
@onready var middle_spawn: Marker2D = $MiddleSpawn
@onready var top_spawn: Marker2D = $TopSpawn

const RUSH_START_DELAY: float = 12.0
const RUSH_RAMP_DURATION: float = 75.0
const WARNING_LEAD_TIME: float = 2.0
const WARNING_EDGE_PADDING: float = 16.0
const WARNING_BLINK_HALF_PERIOD: float = 0.2
const WARNING_FONT_SIZE: int = 50
const WARNING_LABEL_SIZE: Vector2 = Vector2(64.0, 64.0)

var elapsed_time: float = 0.0

func _process(delta: float) -> void:
	elapsed_time += delta

func _ready() -> void:
	timer.timeout.connect(_on_timer_timeout)
	
	var view_size: Vector2 = get_viewport_rect().size
	var spawn_x: float = view_size.x + 120.0
	
	# Automatically place the 3 markers relative to screen height
	bottom_spawn.position = Vector2(spawn_x, view_size.y * 0.833) # ~540 on a 648 screen
	middle_spawn.position = Vector2(spawn_x, view_size.y * 0.46)  # ~300 on a 648 screen
	top_spawn.position    = Vector2(spawn_x, view_size.y * 0.15)  # ~97 on a 6

func _on_timer_timeout() -> void:
	# Pick one of the 3 vertical layers at random (0 = Bottom, 1 = Middle, 2 = Top)
	var layer: int = randi() % 3
	var pool: Array[PackedScene]
	var marker: Marker2D
	
	match layer:
		0:
			pool = bottom_obstacles
			marker = bottom_spawn
		1:
			pool = middle_obstacles
			marker = middle_spawn
		2:
			pool = top_obstacles
			marker = top_spawn
	
	if pool.is_empty():
		return
	
	var scene: PackedScene = pool.pick_random()
	var obstacle := scene.instantiate() as BaseObstacle
	if obstacle == null:
		push_error("Obstacle scene must inherit BaseObstacle: " + scene.resource_path)
		return
	
	# Spawn just past the right edge of whatever viewport width is active
	var view_width: float = get_viewport_rect().size.x
	var spawn_x: float = view_width + 120.0
	var spawn_y: float = marker.position.y
	
	# Auto-snap Bottom obstacles flush onto the y = 540 road using their height
	if layer == 0:
		var rect := obstacle.get_node_or_null("ColorRect") as ColorRect
		if rect:
			spawn_y -= rect.size.y * 0.5
	
	obstacle.position = Vector2(spawn_x, spawn_y)
	
	# Match the obstacle's base speed to ScrollingMap's current_speed
	if "current_speed" in get_parent():
		obstacle.speed = get_parent().get("current_speed")

	# Warn for every rush-capable spawn once rushes are enabled, not just
	# the ones selected by the random rush roll.
	var should_warn: bool = obstacle.warn_before_spawn or (
		obstacle.rush_eligible and elapsed_time >= RUSH_START_DELAY
	)
	if obstacle.rush_eligible and elapsed_time >= RUSH_START_DELAY:
		var progress: float = clampf((elapsed_time - RUSH_START_DELAY) / RUSH_RAMP_DURATION, 0.0, 1.0)
		var rush_chance: float = lerpf(0.15, 0.6, progress)
		if randf() < rush_chance:
			var is_wavy: bool = randf() < 0.5
			var speed_bonus: float = obstacle.speed * lerpf(0.6, 1.1, progress)
			var wave_amplitude: float = lerpf(34.0, 52.0, progress)
			obstacle.start_rush(is_wavy, speed_bonus, wave_amplitude, 2.4)
	
	add_child(obstacle, true)
	if should_warn:
		var travel_speed: float = obstacle.speed + obstacle.extra_speed
		obstacle.position.x = view_width + obstacle.get_visual_left_extent() + travel_speed * WARNING_LEAD_TIME
		_show_warning(obstacle.position.y)

func _show_warning(lane_y: float) -> void:
	var indicator := Label.new()
	indicator.text = "!"
	indicator.size = WARNING_LABEL_SIZE
	indicator.position = Vector2(
		get_viewport_rect().size.x - WARNING_EDGE_PADDING - indicator.size.x,
		lane_y - indicator.size.y * 0.5
	)
	indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	indicator.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	indicator.z_index = 20

	var label_settings := LabelSettings.new()
	label_settings.font_size = WARNING_FONT_SIZE
	label_settings.font_color = Color("#ffeb3b")
	label_settings.outline_size = 6
	label_settings.outline_color = Color("#7d1600")
	indicator.label_settings = label_settings
	add_child(indicator)

	var blink := create_tween()
	blink.set_loops(int(WARNING_LEAD_TIME / (WARNING_BLINK_HALF_PERIOD * 2.0)))
	blink.tween_property(indicator, "modulate:a", 0.0, WARNING_BLINK_HALF_PERIOD)
	blink.tween_property(indicator, "modulate:a", 1.0, WARNING_BLINK_HALF_PERIOD)
	blink.finished.connect(indicator.queue_free)
