extends Node2D

@export_group("Obstacle Pools")
@export var bottom_obstacles: Array[PackedScene] = []
@export var featured_bottom_obstacle: PackedScene
@export_range(0.0, 1.0) var featured_bottom_obstacle_chance: float = 0.35
@export var middle_obstacles: Array[PackedScene] = []
@export var top_obstacles: Array[PackedScene] = []

const PEOPLE_SCENE_PATH: String = "res://art_pack/obstacles/people.tscn"
const TAHO_AUDIO: AudioStream = preload("res://assets/audio/taho.wav")
const WARNING_AUDIO: AudioStream = preload("res://assets/audio/warning.mp3")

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
const MIN_OBSTACLE_GAP: float = 100.0
const TAHO_MIN_INTERVAL: float = 3.0
const TAHO_VOLUME_DB: float = -12.0
const WARNING_VOLUME_DB: float = -12.0

var elapsed_time: float = 0.0
var _last_taho_play_time: float = -TAHO_MIN_INTERVAL
var _taho_audio_player: AudioStreamPlayer
var _warning_audio_player: AudioStreamPlayer

func _process(delta: float) -> void:
	elapsed_time += delta

func _ready() -> void:
	timer.timeout.connect(_on_timer_timeout)
	_taho_audio_player = _create_audio_player(TAHO_AUDIO, TAHO_VOLUME_DB)
	_warning_audio_player = _create_audio_player(WARNING_AUDIO, WARNING_VOLUME_DB)
	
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
	
	var scene: PackedScene = _pick_obstacle_scene(pool, layer)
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

	var will_rush: bool = false
	if obstacle.rush_eligible and elapsed_time >= RUSH_START_DELAY:
		var progress: float = clampf((elapsed_time - RUSH_START_DELAY) / RUSH_RAMP_DURATION, 0.0, 1.0)
		var rush_chance: float = lerpf(0.15, 0.6, progress)
		if randf() < rush_chance:
			var is_wavy: bool = randf() < 0.5
			var speed_bonus: float = obstacle.speed * lerpf(0.6, 1.1, progress)
			var wave_amplitude: float = lerpf(34.0, 52.0, progress)
			obstacle.start_rush(is_wavy, speed_bonus, wave_amplitude, 2.4)
			will_rush = true

	if not _has_spawn_clearance(obstacle, spawn_x):
		obstacle.free()
		return
	
	add_child(obstacle, true)
	if scene.resource_path == PEOPLE_SCENE_PATH:
		_play_taho_sound()
	if will_rush:
		obstacle.visible = false
		_show_warning(obstacle.position.y, obstacle)

func _create_audio_player(stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	var audio_player := AudioStreamPlayer.new()
	audio_player.stream = stream
	audio_player.volume_db = volume_db
	add_child(audio_player)
	return audio_player

func _play_taho_sound() -> void:
	if _taho_audio_player.playing or elapsed_time - _last_taho_play_time < TAHO_MIN_INTERVAL:
		return
	_last_taho_play_time = elapsed_time
	_taho_audio_player.play()

func _pick_obstacle_scene(pool: Array[PackedScene], layer: int) -> PackedScene:
	if layer != 0 or featured_bottom_obstacle == null or not pool.has(featured_bottom_obstacle):
		return pool.pick_random()

	var other: Array[PackedScene] = []
	for scene in pool:
		if scene != featured_bottom_obstacle:
			other.append(scene)

	if other.is_empty() or randf() < featured_bottom_obstacle_chance:
		return featured_bottom_obstacle
	return other.pick_random()

func _has_spawn_clearance(candidate: BaseObstacle, spawn_x: float) -> bool:
	var candidate_bounds: Vector2 = candidate.get_horizontal_bounds()
	var candidate_left: float = spawn_x + candidate_bounds.x
	var candidate_right: float = spawn_x + candidate_bounds.y
	var candidate_vertical_bounds: Vector2 = candidate.get_vertical_bounds()
	var candidate_top: float = candidate.position.y + candidate_vertical_bounds.x
	var candidate_bottom: float = candidate.position.y + candidate_vertical_bounds.y
	for child in get_children():
		if not child is BaseObstacle:
			continue
		var existing := child as BaseObstacle
		var existing_vertical_bounds: Vector2 = existing.get_vertical_bounds()
		var existing_top: float = existing.position.y + existing_vertical_bounds.x
		var existing_bottom: float = existing.position.y + existing_vertical_bounds.y
		if candidate_top >= existing_bottom or candidate_bottom <= existing_top:
			continue
		var existing_bounds: Vector2 = existing.get_horizontal_bounds()
		var existing_left: float = existing.position.x + existing_bounds.x
		var existing_right: float = existing.position.x + existing_bounds.y
		if candidate_left < existing_right + MIN_OBSTACLE_GAP \
				and candidate_right > existing_left - MIN_OBSTACLE_GAP:
			return false
	return true

func get_safe_obstacle_speed(obstacle: BaseObstacle, desired_speed: float, delta: float) -> float:
	var safe_speed: float = desired_speed
	var obstacle_bounds: Vector2 = obstacle.get_horizontal_bounds()
	var obstacle_left: float = obstacle.position.x + obstacle_bounds.x
	var obstacle_vertical_bounds: Vector2 = obstacle.get_vertical_bounds()
	var obstacle_top: float = obstacle.position.y + obstacle_vertical_bounds.x
	var obstacle_bottom: float = obstacle.position.y + obstacle_vertical_bounds.y
	for child in get_children():
		if not child is BaseObstacle or child == obstacle:
			continue
		var leading := child as BaseObstacle
		if leading.position.x >= obstacle.position.x:
			continue
		var leading_vertical_bounds: Vector2 = leading.get_vertical_bounds()
		var leading_top: float = leading.position.y + leading_vertical_bounds.x
		var leading_bottom: float = leading.position.y + leading_vertical_bounds.y
		if obstacle_top >= leading_bottom or obstacle_bottom <= leading_top:
			continue
		var leading_bounds: Vector2 = leading.get_horizontal_bounds()
		var gap: float = obstacle_left - (leading.position.x + leading_bounds.y)
		if gap <= MIN_OBSTACLE_GAP:
			var follow_speed: float = leading.get_movement_speed()
			var allowed_speed: float = follow_speed + maxf(gap - MIN_OBSTACLE_GAP, 0.0) / maxf(delta, 0.001)
			safe_speed = minf(safe_speed, allowed_speed)
	return maxf(safe_speed, 0.0)

func _show_warning(lane_y: float, obstacle: BaseObstacle) -> void:
	if not _warning_audio_player.playing:
		_warning_audio_player.play()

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
	blink.finished.connect(_release_rushing_obstacle.bind(obstacle))

func _release_rushing_obstacle(obstacle: BaseObstacle) -> void:
	if is_instance_valid(obstacle) and not obstacle.is_queued_for_deletion():
		obstacle.release_rush(get_viewport_rect().size.x)
