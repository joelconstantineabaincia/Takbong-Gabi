# Dog: walks by default, gallops when it rushes, and some of them sit and wag their tail.
extends "res://art_pack/obstacle.gd"

# Chance that a dog that is not rushing is sitting instead of walking.
@export_range(0.0, 1.0) var sit_chance: float = 0.3
@export_range(0.0, 60.0) var low_jump_distance: float = 24.0
@export_range(0.0, 600.0) var middle_jump_distance: float = 275.0
@export_range(0.0, 600.0) var sky_jump_distance: float = 475.0
@export_range(0.5, 8.0) var min_jump_frequency: float = 2.2
@export_range(0.5, 8.0) var max_jump_frequency: float = 5.0
@export_range(0.0, 600.0) var tracking_jump_max_distance: float = 520.0

const JUMP_AUDIO: AudioStream = preload("res://assets/audio/jump.mp3")
const JUMP_AUDIO_VOLUME_DB: float = -10.0

enum JumpStyle { LOW, MIDDLE, SKY, TRACKING }

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D

var _rushing: bool = false
var _jump_style: int = JumpStyle.LOW
var _jump_elapsed: float = 0.0
var _jump_phase: float = 0.0
var _jump_frequency: float = 1.0
var _jump_base_y: float = 0.0
var _previous_jump_wave: float = 0.0
var _sitting: bool = false
var _jump_audio_player: AudioStreamPlayer


func _ready() -> void:
	super()
	_jump_base_y = position.y
	_jump_phase = randf_range(0.0, TAU)
	_previous_jump_wave = sin(_jump_phase)
	_jump_frequency = minf(min_jump_frequency, max_jump_frequency)
	_jump_audio_player = AudioStreamPlayer.new()
	_jump_audio_player.stream = JUMP_AUDIO
	_jump_audio_player.volume_db = JUMP_AUDIO_VOLUME_DB
	add_child(_jump_audio_player)
	if _rushing:
		_jump_style = randi_range(JumpStyle.LOW, JumpStyle.TRACKING)
		_jump_frequency = randf_range(
			minf(min_jump_frequency, max_jump_frequency),
			maxf(min_jump_frequency, max_jump_frequency)
		)
		_sprite.play(&"run")
	elif randf() < sit_chance:
		_sitting = true
		_sprite.play(&"sit")
	else:
		_sprite.play(&"walk")

func _process(delta: float) -> void:
	super(delta)
	if rush_waiting_for_release or _sitting:
		return

	_jump_elapsed += delta
	var jump_wave: float = sin(_jump_elapsed * _jump_frequency + _jump_phase)
	if jump_wave > 0.0 and _previous_jump_wave <= 0.0:
		_jump_audio_player.stop()
		_jump_audio_player.play()
	_previous_jump_wave = jump_wave
	var jump_distance: float = minf(_jump_distance(), maxf(_jump_base_y - _min_center_y, 0.0))
	position.y = maxf(
		_min_center_y,
		_jump_base_y - maxf(jump_wave, 0.0) * jump_distance
	)

func _jump_distance() -> float:
	match _jump_style:
		JumpStyle.LOW:
			return low_jump_distance
		JumpStyle.MIDDLE:
			return middle_jump_distance
		JumpStyle.SKY:
			return sky_jump_distance
		JumpStyle.TRACKING:
			var player := get_tree().get_first_node_in_group("player") as Node2D
			if player:
				var player_y: float = get_parent().to_local(player.global_position).y
				return clampf(
					_jump_base_y - player_y,
					low_jump_distance,
					tracking_jump_max_distance
				)
	return 0.0


# The spawner calls this before the dog enters the scene tree, so only remember it here.
func start_rush(wavy: bool, speed_bonus: float, wave_amplitude: float, wave_frequency: float) -> void:
	super(wavy, speed_bonus, wave_amplitude, wave_frequency)
	_rushing = speed_bonus > 0.0
