# Keeps the low coin row reachable now that the runner stands on the street.
extends "res://scripts/pickup_spawner.gd"

const Obstacle := preload("res://art_pack/obstacle.gd")

func _spawn_pickup(kind: int, spawn_position: Vector2) -> void:
	var low_row_y: float = get_viewport_rect().size.y * 0.76
	if kind == Pickup.Kind.COIN and is_equal_approx(spawn_position.y, low_row_y):
		spawn_position.y = Obstacle.STREET_Y - 48.0
	super(kind, spawn_position)
