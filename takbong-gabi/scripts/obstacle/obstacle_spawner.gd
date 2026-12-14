extends Node2D

@export_group("Obstacle Pools")
@export var bottom_obstacles: Array[PackedScene] = []
@export var middle_obstacles: Array[PackedScene] = []
@export var top_obstacles: Array[PackedScene] = []

@onready var timer: Timer = $Timer
@onready var bottom_spawn: Marker2D = $BottomSpawn
@onready var middle_spawn: Marker2D = $MiddleSpawn
@onready var top_spawn: Marker2D = $TopSpawn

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
	var obstacle: Area2D = scene.instantiate()
	
	# Spawn just past the right edge of whatever viewport width is active
	var spawn_x: float = get_viewport_rect().size.x + 120.0
	var spawn_y: float = marker.position.y
	
	# Auto-snap Bottom obstacles flush onto the y = 540 road using their height
	if layer == 0:
		var rect := obstacle.get_node_or_null("ColorRect") as ColorRect
		if rect:
			spawn_y -= rect.size.y * 0.5
	
	obstacle.position = Vector2(spawn_x, spawn_y)
	
	# Match the obstacle's base speed to ScrollingMap's current_speed
	if "current_speed" in get_parent() and "speed" in obstacle:
		obstacle.speed = get_parent().current_speed
	
	add_child(obstacle, true)
