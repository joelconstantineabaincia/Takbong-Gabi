# Dog: walks by default, gallops when it rushes, and some of them sit and wag their tail.
extends "res://art_pack/obstacle.gd"

# Chance that a dog that is not rushing is sitting instead of walking.
@export_range(0.0, 1.0) var sit_chance: float = 0.3
@export_range(0.0, 1.0) var bounce_chance: float = 0.3
@export_range(0.0, 30.0) var bounce_height: float = 14.0
@export_range(0.0, 8.0) var bounce_frequency: float = 3.5

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D

var _rushing: bool = false
var _bouncing: bool = false
var _bounce_elapsed: float = 0.0
var _bounce_phase: float = 0.0
var _bounce_base_y: float = 0.0


func _ready() -> void:
	super()
	_bouncing = randf() < bounce_chance
	_bounce_base_y = position.y
	_bounce_phase = randf_range(0.0, TAU)
	if _rushing:
		_sprite.play(&"run")
	elif randf() < sit_chance:
		_sprite.play(&"sit")
	else:
		_sprite.play(&"walk")

func _process(delta: float) -> void:
	super(delta)
	if _bouncing:
		_bounce_elapsed += delta
		position.y = _bounce_base_y - absf(sin(_bounce_elapsed * bounce_frequency + _bounce_phase)) * bounce_height


# The spawner calls this before the dog enters the scene tree, so only remember it here.
func start_rush(wavy: bool, speed_bonus: float, wave_amplitude: float, wave_frequency: float) -> void:
	super(wavy, speed_bonus, wave_amplitude, wave_frequency)
	_rushing = speed_bonus > 0.0
