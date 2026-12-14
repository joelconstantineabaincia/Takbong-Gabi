extends Node2D

@onready var game_over_ui: Control = $CanvasLayer/GameOverUI
@onready var reason_label: Label = $CanvasLayer/GameOverUI/VBoxContainer/ReasonLabel
@onready var restart_button: Button = $CanvasLayer/GameOverUI/VBoxContainer/RestartButton

var is_game_over: bool = false
var can_restart: bool = false

func _ready() -> void:
	game_over_ui.hide()
	restart_button.pressed.connect(_on_restart_pressed)

func trigger_game_over(obstacle_name: String) -> void:
	if is_game_over:
		return
	
	is_game_over = true
	can_restart = false
	reason_label.text = "Nasagasaan ng: " + _clean_obstacle_name(obstacle_name)
	game_over_ui.show()
	get_tree().paused = true
	
	# Tiny 0.3s buffer so mashing Jump right as you crash doesn't skip the screen
	await get_tree().create_timer(0.3, true, false, true).timeout
	can_restart = true
	restart_button.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if is_game_over and can_restart and event.is_action_pressed("ui_accept"):
		_on_restart_pressed()

func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

# Strips trailing numbers like "Jeepney2" -> "Jeepney" for cleaner UI text
func _clean_obstacle_name(raw_name: String) -> String:
	return raw_name.rstrip("0123456789")
