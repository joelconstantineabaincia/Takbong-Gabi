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
const SELECT_AUDIO: AudioStream = preload("res://assets/audio/select.mp3")
const CLICK_AUDIO: AudioStream = preload("res://assets/audio/click.mp3")
const TOWN_MUSIC: AudioStreamOggVorbis = preload("res://assets/music/town.ogg")
const GAMEOVER_MUSIC: AudioStreamOggVorbis = preload("res://assets/music/gameover.ogg")
const UI_AUDIO_VOLUME_DB: float = -10.0
const TOWN_MUSIC_VOLUME_DB: float = -8.0
const GAMEOVER_MUSIC_VOLUME_DB: float = -4.0
const GAMEOVER_MUSIC_DELAY: float = 2.0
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
var _select_audio_player: AudioStreamPlayer
var _click_audio_player: AudioStreamPlayer
var _town_music_player: AudioStreamPlayer
var _gameover_music_player: AudioStreamPlayer

func _ready() -> void:
	_setup_ui_audio()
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
	if _town_music_player and _town_music_player.playing:
		_town_music_player.stop()
	camera.offset = Vector2.ZERO
	var run_result: Dictionary = hud.stop_and_save()
	distance_label.text = "DISTANCE: %dm" % int(hud.current_distance)
	personal_best_label.text = "YOUR BEST: %dm" % int(run_result["best_score"])
	new_best_label.visible = bool(run_result["is_new_best"])
	reason_label.text = "Nasagasaan ng: " + _clean_obstacle_name(obstacle_name)
	game_over_ui.show()
	_on_game_over_music()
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


func _setup_ui_audio() -> void:
	_select_audio_player = AudioStreamPlayer.new()
	_select_audio_player.stream = SELECT_AUDIO
	_select_audio_player.volume_db = UI_AUDIO_VOLUME_DB
	if AudioServer.get_bus_index(&"SFX") != -1:
		_select_audio_player.bus = &"SFX"
	_select_audio_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_select_audio_player)

	_click_audio_player = AudioStreamPlayer.new()
	_click_audio_player.stream = CLICK_AUDIO
	_click_audio_player.volume_db = UI_AUDIO_VOLUME_DB
	if AudioServer.get_bus_index(&"SFX") != -1:
		_click_audio_player.bus = &"SFX"
	_click_audio_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_click_audio_player)

	var town_music := TOWN_MUSIC.duplicate() as AudioStreamOggVorbis
	town_music.loop = true
	_town_music_player = AudioStreamPlayer.new()
	_town_music_player.stream = town_music
	_town_music_player.volume_db = TOWN_MUSIC_VOLUME_DB
	if AudioServer.get_bus_index(&"Music") != -1:
		_town_music_player.bus = &"Music"
	add_child(_town_music_player)
	_town_music_player.play()

	_gameover_music_player = AudioStreamPlayer.new()
	_gameover_music_player.stream = GAMEOVER_MUSIC
	_gameover_music_player.volume_db = GAMEOVER_MUSIC_VOLUME_DB
	if AudioServer.get_bus_index(&"Music") != -1:
		_gameover_music_player.bus = &"Music"
	_gameover_music_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_gameover_music_player)

	_connect_button_audio(restart_button)
	_connect_button_audio(start_screen_button)


func _connect_button_audio(button: Button) -> void:
	if button == null:
		return
	if not button.mouse_entered.is_connected(_play_select_sound):
		button.mouse_entered.connect(_play_select_sound)
	if not button.button_down.is_connected(_play_click_sound):
		button.button_down.connect(_play_click_sound)


func _play_select_sound() -> void:
	if _select_audio_player == null or not _select_audio_player.is_inside_tree():
		return
	_select_audio_player.stop()
	_select_audio_player.play()


func _play_click_sound() -> void:
	if _click_audio_player == null or not _click_audio_player.is_inside_tree():
		return
	_click_audio_player.stop()
	_click_audio_player.play()


func _on_game_over_music() -> void:
	if _town_music_player and _town_music_player.playing:
		_town_music_player.stop()
	await get_tree().create_timer(GAMEOVER_MUSIC_DELAY, true).timeout
	if is_game_over and _gameover_music_player and _gameover_music_player.is_inside_tree():
		_gameover_music_player.play()
