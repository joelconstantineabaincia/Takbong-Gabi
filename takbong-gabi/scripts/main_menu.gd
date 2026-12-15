extends Control

const SAVE_PATH: String = "user://save_data.cfg"
const GAME_SCENE: String = "res://art_pack/game.tscn"

@onready var best_distance_label: Label = $CanvasLayer/MenuUI/MenuPanel/MenuLayout/BestDistance


func _ready() -> void:
	var config := ConfigFile.new()
	var high_score: int = 0
	if config.load(SAVE_PATH) == OK:
		high_score = int(config.get_value("stats", "high_score", 0))
	best_distance_label.text = "%04dm" % high_score


func _on_start_pressed() -> void:
	var error := get_tree().change_scene_to_file(GAME_SCENE)
	if error != OK:
		push_error("Could not load game scene: %s" % error_string(error))
