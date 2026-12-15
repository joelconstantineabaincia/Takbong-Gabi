extends Control

const SAVE_PATH: String = "user://save_data.cfg"
const GAME_SCENE: String = "res://art_pack/game.tscn"

@onready var best_distance_label: Label = $CanvasLayer/MenuUI/MenuPanel/MenuLayout/BestDistance
@onready var start_button: Button = $CanvasLayer/MenuUI/MenuPanel/MenuLayout/StartButton
@onready var start_pointer: Node2D = $CanvasLayer/MenuUI/StartPointer


func _ready() -> void:
	var config := ConfigFile.new()
	var high_score: int = 0
	if config.load(SAVE_PATH) == OK:
		high_score = int(config.get_value("stats", "high_score", 0))
	best_distance_label.text = "%04dm" % high_score

	await get_tree().process_frame
	best_distance_label.pivot_offset = best_distance_label.size * 0.5
	var button_rect: Rect2 = start_button.get_global_rect()
	var button_center := button_rect.get_center()
	var pointer_start := button_center + Vector2(150.0, 90.0)
	var pointer_target := button_center + Vector2(20.0, 4.0)
	start_pointer.position = pointer_start
	_animate_best_distance()
	_animate_start_pointer(pointer_start, pointer_target)


func _on_start_pressed() -> void:
	var error := get_tree().change_scene_to_file(GAME_SCENE)
	if error != OK:
		push_error("Could not load game scene: %s" % error_string(error))


func _animate_best_distance() -> void:
	var pulse := create_tween().set_loops()
	pulse.tween_property(best_distance_label, "scale", Vector2(1.035, 1.035), 0.8) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.tween_property(best_distance_label, "scale", Vector2.ONE, 0.8) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _animate_start_pointer(pointer_start: Vector2, pointer_target: Vector2) -> void:
	var point_tween := create_tween().set_loops()
	point_tween.tween_property(
		start_pointer, "position", pointer_target, 0.55
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	point_tween.tween_interval(0.2)
	point_tween.tween_property(
		start_pointer, "position", pointer_start, 0.5
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	point_tween.tween_interval(0.3)
