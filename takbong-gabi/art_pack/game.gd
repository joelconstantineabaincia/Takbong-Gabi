# Adds the crash -> KO sequence before the game-over screen (the original game.gd is untouched).
extends "res://scripts/game.gd"

# Seconds the world takes to slow to a stop after the hit.
@export var crash_slow_time: float = 0.6
# Seconds the dizzy KO loop shows before the game-over screen.
@export var ko_hold_time: float = 0.8

var _crashing: bool = false


func trigger_game_over(obstacle_name: String) -> void:
	if is_game_over or _crashing:
		return
	_crashing = true

	hud.stop_and_save()  # the score stops at the moment of impact
	if obstacle_timer:
		obstacle_timer.stop()
	create_tween().tween_property(scrolling_map, "current_speed", 0.0, crash_slow_time)

	# The runner stays at the same x while the world slows down around him.
	player.call(&"start_crash")
	await player.anim.animation_finished
	player.call(&"start_ko")
	await get_tree().create_timer(ko_hold_time).timeout

	super(obstacle_name)
