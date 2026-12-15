# Dog: walks by default, gallops when it rushes, and some of them sit and wag their tail.
extends "res://art_pack/obstacle.gd"

# Chance that a dog that is not rushing is sitting instead of walking.
@export_range(0.0, 1.0) var sit_chance: float = 0.3

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D

var _rushing: bool = false


func _ready() -> void:
	super()
	if _rushing:
		_sprite.play(&"run")
	elif randf() < sit_chance:
		_sprite.play(&"sit")
	else:
		_sprite.play(&"walk")


# The spawner calls this before the dog enters the scene tree, so only remember it here.
func start_rush(wavy: bool, speed_bonus: float, wave_amplitude: float, wave_frequency: float) -> void:
	super(wavy, speed_bonus, wave_amplitude, wave_frequency)
	_rushing = speed_bonus > 0.0
