extends Area2D

@export var speed: float = 300.0
@export var extra_speed: float = 0.0 # Use this later for fast birds or speeding mini jeeps

func _process(delta: float) -> void:
	position.x -= (speed + extra_speed) * delta
	if position.x < -300.0:
		queue_free()

func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D or body.is_in_group("player"):
		get_tree().call_group("game_manager", "trigger_game_over", name)
		# Later we'll trigger the Game Over screen here
