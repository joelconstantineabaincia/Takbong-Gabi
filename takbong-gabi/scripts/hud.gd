extends CanvasLayer

@export var meters_per_second: float = 15.0 # Increase as game speeds up

@onready var score_label: Label = $MarginContainer/VBoxContainer/ScoreLabel
@onready var highscore_label: Label = $MarginContainer/VBoxContainer/HighscoreLabel

const SAVE_PATH: String = "user://save_data.cfg"

var current_distance: float = 0.0
var high_score: int = 0
var is_running: bool = true

func _ready() -> void:
	_load_highscore()
	_update_labels()

func _process(delta: float) -> void:
	if not is_running:
		return

	# Increase distance over time
	current_distance += meters_per_second * delta
	var score_int: int = int(current_distance)

	# Update highscore live if beaten
	if score_int > high_score:
		high_score = score_int

	_update_labels()

func stop_and_save() -> void:
	is_running = false
	_save_highscore()

func _update_labels() -> void:
	score_label.text = "%04dm" % int(current_distance)
	highscore_label.text = "BEST: %04dm" % high_score

func _save_highscore() -> void:
	var config := ConfigFile.new()
	config.set_value("stats", "high_score", high_score)
	config.save(SAVE_PATH)

func _load_highscore() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		high_score = config.get_value("stats", "high_score", 0)
