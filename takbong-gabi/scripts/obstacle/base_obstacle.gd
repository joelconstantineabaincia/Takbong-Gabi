class_name BaseObstacle

extends Area2D

@export var speed: float = 300.0
@export var extra_speed: float = 0.0
@export var rush_eligible: bool = false
@export var is_light_obstacle: bool = false

var _wavy_rush: bool = false
var _wave_amplitude: float = 0.0
var _wave_frequency: float = 0.0
var _wave_phase: float = 0.0
var _start_y: float = 0.0
var _elapsed: float = 0.0
var _min_center_y: float = 20.0
var _max_center_y: float = 540.0

func _ready() -> void:
	var view_size: Vector2 = get_viewport_rect().size
	_max_center_y = view_size.y * 0.833333
	var top_offset: float = 0.0
	var bottom_offset: float = 0.0
	var has_bounds: bool = false
	var collision_shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collision_shape and collision_shape.shape:
		var shape_bounds: Rect2 = collision_shape.shape.get_rect()
		top_offset = collision_shape.position.y + shape_bounds.position.y
		bottom_offset = collision_shape.position.y + shape_bounds.end.y
		has_bounds = true

	var visual := get_node_or_null("ColorRect") as ColorRect
	if visual:
		var visual_bounds: Rect2 = visual.get_rect()
		if has_bounds:
			top_offset = minf(top_offset, visual_bounds.position.y)
			bottom_offset = maxf(bottom_offset, visual_bounds.end.y)
		else:
			top_offset = visual_bounds.position.y
			bottom_offset = visual_bounds.end.y
		has_bounds = true

	if has_bounds:
		_min_center_y = 20.0 - top_offset
		_max_center_y -= bottom_offset

	position.y = clampf(position.y, _min_center_y, _max_center_y)
	_start_y = position.y
	_wave_phase = randf_range(0.0, TAU)

func start_rush(wavy: bool, speed_bonus: float, wave_amplitude: float, wave_frequency: float) -> void:
	extra_speed = speed_bonus
	_wavy_rush = wavy
	_wave_amplitude = wave_amplitude
	_wave_frequency = wave_frequency

func _process(delta: float) -> void:
	_elapsed += delta
	if "current_speed" in get_parent():
		speed = get_parent().get("current_speed")
	position.x -= (speed + extra_speed) * delta
	if _wavy_rush:
		var wave_y: float = _start_y + sin(_elapsed * _wave_frequency + _wave_phase) * _wave_amplitude
		position.y = clampf(wave_y, _min_center_y, _max_center_y)

	if position.x < -300.0:
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D or body.is_in_group("player"):
		if body.has_method("handle_obstacle_collision"):
			body.call("handle_obstacle_collision", self)
		else:
			get_tree().call_group("game_manager", "trigger_game_over", name)
