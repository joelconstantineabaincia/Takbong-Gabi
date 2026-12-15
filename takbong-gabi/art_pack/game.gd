# Adds the crash -> KO sequence before the game-over screen (the original game.gd is untouched).
extends "res://scripts/game.gd"

# Seconds the world takes to slow to a stop after the hit.
@export var crash_slow_time: float = 0.6
# Seconds the dizzy KO loop shows before the game-over screen.
@export var ko_hold_time: float = 0.8

var _crashing: bool = false
# 1.0 = normal speed, 0.0 = stopped. Obstacles and pickups are scaled by this during the crash.
var _crash_factor: float = 1.0
# Obstacles and pickups that were on screen at the hit: {node, speed, extra}
var _slowing: Array[Dictionary] = []


func _process(delta: float) -> void:
	super(delta)
	if not _crashing:
		return
	# Obstacles and pickups keep the speed they spawned with (their parent is a spawner, not the
	# ScrollingMap), so slow them down here along with the world.
	for item in _slowing:
		# Untyped on purpose: a node freed in the meantime (e.g. a coin the runner touched) can't
		# be assigned to a typed variable, so check it first.
		var node = item["node"]
		if not is_instance_valid(node):
			continue
		node.set("speed", float(item["speed"]) * _crash_factor)
		if node is BaseObstacle:
			node.set("extra_speed", float(item["extra"]) * _crash_factor)


func trigger_game_over(obstacle_name: String) -> void:
	if is_game_over or _crashing:
		return
	_crashing = true

	hud.stop_and_save()  # the score stops at the moment of impact
	if obstacle_timer:
		obstacle_timer.stop()
	_begin_world_slowdown()

	# The runner stays at the same x while the world slows down around him.
	player.call(&"start_crash")
	await player.anim.animation_finished
	player.call(&"start_ko")
	await get_tree().create_timer(ko_hold_time).timeout

	super(obstacle_name)


func _begin_world_slowdown() -> void:
	# no new pickups while the runner is down
	for timer_path in ["PickupSpawner/CoinTimer", "PickupSpawner/PowerupTimer"]:
		var timer := scrolling_map.get_node_or_null(timer_path) as Timer
		if timer:
			timer.stop()

	_slowing.clear()
	var obstacles := scrolling_map.get_node_or_null("ObstacleSpawner")
	if obstacles:
		for child in obstacles.get_children():
			if child is BaseObstacle:
				_slowing.append({"node": child, "speed": child.speed, "extra": child.extra_speed})
	var pickups := scrolling_map.get_node_or_null("PickupSpawner")
	if pickups:
		for child in pickups.get_children():
			if child is Pickup:
				child.magnet_speed = 0.0  # coins stop flying to the runner
				child.set_deferred("monitoring", false)  # the crashed runner can't pick them up
				_slowing.append({"node": child, "speed": child.speed, "extra": 0.0})

	var tween := create_tween().set_parallel()
	tween.tween_property(scrolling_map, "current_speed", 0.0, crash_slow_time)
	tween.tween_property(self, "_crash_factor", 0.0, crash_slow_time)
	tween.chain().tween_callback(_freeze_world)


# Everything is at a standstill: stop movement and animation completely.
func _freeze_world() -> void:
	for item in _slowing:
		var node = item["node"]
		if not is_instance_valid(node):
			continue
		node.set_process(false)
		for sprite in node.find_children("*", "AnimatedSprite2D", true, false):
			(sprite as AnimatedSprite2D).pause()
