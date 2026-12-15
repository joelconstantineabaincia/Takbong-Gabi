extends Node2D

@onready var game_over_ui: Control = $CanvasLayer/GameOverUI
@onready var distance_label: Label = $CanvasLayer/GameOverUI/ModalPanel/VBoxContainer/DistanceLabel
@onready var personal_best_label: Label = $CanvasLayer/GameOverUI/ModalPanel/VBoxContainer/PersonalBestLabel
@onready var new_best_label: Label = $CanvasLayer/GameOverUI/ModalPanel/VBoxContainer/NewBestLabel
@onready var reason_label: Label = $CanvasLayer/GameOverUI/ModalPanel/VBoxContainer/ReasonLabel
@onready var restart_button: Button = $CanvasLayer/GameOverUI/ModalPanel/VBoxContainer/Actions/RestartButton
@onready var start_screen_button: Button = $CanvasLayer/GameOverUI/ModalPanel/VBoxContainer/Actions/StartScreenButton
@onready var hud: GameHUD = $Hud/HUD
@onready var player: GamePlayer = $Player
@onready var scrolling_map: Node2D = $ScrollingMap
@onready var obstacle_timer: Timer = get_node_or_null("ScrollingMap/ObstacleSpawner/Timer")
@onready var camera: Camera2D = $Camera2D

const SHAKE_START_NIGHT: int = 5
const SPEED_INCREASE_PER_NIGHT: float = 0.20
const SPAWN_INTERVAL_REDUCTION_PER_NIGHT: float = 0.075
const MIN_SPAWN_INTERVAL_SCALE: float = 0.45
const SHAKE_INTENSITIES: Dictionary = {
	5: 3.0,
	6: 5.5,
	7: 8.0,
	8: 11.0,
	9: 14.5,
}

var is_game_over: bool = false

var _base_scroll_speed: float = 250.0
var _base_meters_per_sec: float = 15.0
var _base_spawn_wait: float = 1.8

var _night_speed_multiplier: float = 1.0
var _dash_speed_multiplier: float = 1.0
var _shake_strength: float = 0.0
var _shake_time: float = 0.0

func _ready() -> void:
	_base_scroll_speed = float(scrolling_map.get("current_speed"))
	_base_meters_per_sec = hud.meters_per_second
	if obstacle_timer:
		_base_spawn_wait = obstacle_timer.wait_time

	game_over_ui.hide()
	restart_button.pressed.connect(_on_restart_pressed)
	start_screen_button.pressed.connect(_on_start_screen_pressed)
	player.coin_collected.connect(hud.collect_coin)
	player.powerup_status_changed.connect(hud.set_powerup_status)
	player.powerup_status_changed.connect(_on_powerup_status_changed)
	player.score_bonus.connect(hud.add_score_bonus)
	hud.night_changed.connect(_on_night_changed)

func _process(delta: float) -> void:
	if is_game_over or _shake_strength <= 0.0:
		return

	_shake_time += delta
	# Blend smooth "antok/sleepy" sway with rapid road rumble
	var sway_x: float = sin(_shake_time * 9.0) * (_shake_strength * 0.65)
	var sway_y: float = cos(_shake_time * 13.0) * (_shake_strength * 0.65)
	var jitter := Vector2(
		randf_range(-_shake_strength, _shake_strength),
		randf_range(-_shake_strength, _shake_strength)
	) * 0.45

	camera.offset = Vector2(sway_x, sway_y) + jitter

func _on_night_changed(new_night: int) -> void:
	# Tune scrolling difficulty here; Night 9 reaches 2.6x the base speed.
	_night_speed_multiplier = 1.0 + float(new_night - 1) * SPEED_INCREASE_PER_NIGHT
	_apply_speed_scaling()

	# ObstacleSpawner's Timer wait_time sets the initial spawn interval.
	if obstacle_timer:
		var spawn_scale: float = maxf(
			1.0 - float(new_night - 1) * SPAWN_INTERVAL_REDUCTION_PER_NIGHT,
			MIN_SPAWN_INTERVAL_SCALE
		)
		obstacle_timer.wait_time = _base_spawn_wait * spawn_scale

	# Start escalating camera shake from Night 5 onward
	if new_night >= SHAKE_START_NIGHT:
		_shake_strength = float(SHAKE_INTENSITIES.get(new_night, 14.5))
	else:
		_shake_strength = 0.0
		camera.offset = Vector2.ZERO

func _on_powerup_status_changed(kind: int, active: bool, _duration: float) -> void:
	if kind == Pickup.Kind.PUTO_BUMBONG:
		_dash_speed_multiplier = 3.0 if active else 1.0
		_apply_speed_scaling()

func _apply_speed_scaling() -> void:
	var total_speed: float = _base_scroll_speed * _night_speed_multiplier * _dash_speed_multiplier
	scrolling_map.set("current_speed", total_speed)
	hud.meters_per_second = _base_meters_per_sec * _night_speed_multiplier

func trigger_game_over(obstacle_name: String) -> void:
	if is_game_over:
		return

	is_game_over = true
	camera.offset = Vector2.ZERO
	var run_result: Dictionary = hud.stop_and_save()
	distance_label.text = "DISTANCE: %dm" % int(hud.current_distance)
	personal_best_label.text = "YOUR BEST: %dm" % int(run_result["best_score"])
	new_best_label.visible = bool(run_result["is_new_best"])
	reason_label.text = "Nasagasaan ng: " + _clean_obstacle_name(obstacle_name)
	game_over_ui.show()
	get_tree().paused = true

func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_start_screen_pressed() -> void:
	get_tree().paused = false
	var error := get_tree().change_scene_to_file("res://main_menu.tscn")
	if error != OK:
		push_error("Could not load start screen: %s" % error_string(error))

func _clean_obstacle_name(raw_name: String) -> String:
	return raw_name.rstrip("0123456789")
