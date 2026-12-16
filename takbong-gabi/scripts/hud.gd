class_name GameHUD

extends CanvasLayer

signal night_changed(new_night: int)

@export var meters_per_second: float = 15.0
@export var meters_per_night: float = 1000.0 # Advance 1 Night every 1000m (Night 9 at 9000m)

@onready var score_label: Label = $MarginContainer/VBoxContainer/ScoreLabel
@onready var highscore_label: Label = $MarginContainer/VBoxContainer/HighscoreLabel
@onready var coin_label: Label = $MarginContainer/VBoxContainer/CoinLabel
@onready var night_label: Label = get_node_or_null("MarginContainer/VBoxContainer/NightLabel")
@onready var night_transition_label: Label = $NightTransitionLabel
@onready var lola_icon: Label = $MarginContainer/VBoxContainer/PowerupIcons/LolaIcon
@onready var puto_icon: Label = $MarginContainer/VBoxContainer/PowerupIcons/PutoIcon
@onready var parol_icon: Label = $MarginContainer/VBoxContainer/PowerupIcons/ParolIcon
@onready var magnet_icon: Label = $MarginContainer/VBoxContainer/PowerupIcons/MagnetIcon

const SAVE_PATH: String = "user://save_data.cfg"
const SCORE_PER_COIN: int = 10
const MAX_NIGHTS: int = 9
const NIGHT_TRANSITION_CYCLES: int = 2
const NIGHT_TRANSITION_FADE_DURATION: float = 0.25
const NIGHT_TRANSITION_HOLD_DURATION: float = 0.25
const NIGHT_TRANSITION_GAP_DURATION: float = 0.15
const NIGHT_CLEAR_AUDIO: AudioStream = preload("res://assets/audio/night_clear.mp3")
const NIGHT_CLEAR_AUDIO_VOLUME_DB: float = -10.0

var current_distance: float = 0.0
var current_night: int = 1
var high_score: int = 0
var coin_count: int = 0
var is_running: bool = true
var _dash_active: bool = false
var _parol_active: bool = false
var _powerup_time_left: Dictionary = {}
var _night_transition_tween: Tween
var _night_clear_audio_player: AudioStreamPlayer

func _ready() -> void:
	_load_highscore()
	_update_labels()
	_setup_night_transition()
	_night_clear_audio_player = AudioStreamPlayer.new()
	_night_clear_audio_player.stream = NIGHT_CLEAR_AUDIO
	_night_clear_audio_player.volume_db = NIGHT_CLEAR_AUDIO_VOLUME_DB
	add_child(_night_clear_audio_player)
	_show_night_transition(current_night)

func _process(delta: float) -> void:
	if not is_running:
		return

	current_distance += meters_per_second * _score_multiplier() * delta
	_check_night_progression()
	_update_high_score(int(current_distance))
	_update_labels()
	_update_powerup_icons(delta)

func _check_night_progression() -> void:
	var target_night: int = clampi(int(current_distance / meters_per_night) + 1, 1, MAX_NIGHTS)
	if target_night != current_night:
		current_night = target_night
		_night_clear_audio_player.play()
		_show_night_transition(current_night)
		night_changed.emit(current_night)

func stop_and_save() -> void:
	if not is_running:
		return

	is_running = false
	_check_night_progression()
	_update_high_score(int(current_distance))
	_update_labels()
	_save_highscore()

func collect_coin() -> void:
	coin_count += 1
	current_distance += float(SCORE_PER_COIN)
	_check_night_progression()
	_update_high_score(int(current_distance))
	_update_labels()

func add_score_bonus(amount: int) -> void:
	current_distance += float(amount) * _score_multiplier()
	_check_night_progression()
	_update_high_score(int(current_distance))
	_update_labels()

func set_powerup_status(kind: int, active: bool, duration: float) -> void:
	match kind:
		Pickup.Kind.PUTO_BUMBONG:
			_dash_active = active
		Pickup.Kind.PAROL:
			_parol_active = active

	var icon: Label = _get_powerup_icon(kind)
	if icon == null:
		return

	if active:
		_powerup_time_left[kind] = duration
		icon.show()
		_update_powerup_icon(kind, duration)
	else:
		_powerup_time_left.erase(kind)
		icon.hide()

func _update_labels() -> void:
	if night_label:
		night_label.text = "GABI %d / %d" % [current_night, MAX_NIGHTS]
	score_label.text = "%04dm" % int(current_distance)
	highscore_label.text = "%04dm" % high_score
	coin_label.text = "PISO: %03d" % coin_count

func _setup_night_transition() -> void:
	var label_settings := LabelSettings.new()
	label_settings.font_size = 76
	label_settings.font_color = Color("#fff4d6")
	label_settings.outline_size = 8
	label_settings.outline_color = Color("#261344")
	night_transition_label.label_settings = label_settings

func _show_night_transition(night: int) -> void:
	if _night_transition_tween and _night_transition_tween.is_running():
		_night_transition_tween.kill()

	night_transition_label.text = "GABI %d" % night
	night_transition_label.modulate.a = 0.0
	night_transition_label.show()

	_night_transition_tween = create_tween()
	_night_transition_tween.set_loops(NIGHT_TRANSITION_CYCLES)
	_night_transition_tween.tween_property(
		night_transition_label, "modulate:a", 1.0, NIGHT_TRANSITION_FADE_DURATION
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_night_transition_tween.tween_interval(NIGHT_TRANSITION_HOLD_DURATION)
	_night_transition_tween.tween_property(
		night_transition_label, "modulate:a", 0.0, NIGHT_TRANSITION_FADE_DURATION
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_night_transition_tween.tween_interval(NIGHT_TRANSITION_GAP_DURATION)
	_night_transition_tween.finished.connect(_hide_night_transition)

func _hide_night_transition() -> void:
	night_transition_label.hide()

func _score_multiplier() -> float:
	var multiplier: float = 1.0
	if _dash_active:
		multiplier *= 3.0
	if _parol_active:
		multiplier *= 2.0
	return multiplier

func _update_high_score(score_int: int) -> void:
	if score_int > high_score:
		high_score = score_int

func _update_powerup_icons(delta: float) -> void:
	for kind_value in _powerup_time_left.keys():
		var kind: int = int(kind_value)
		var remaining: float = maxf(float(_powerup_time_left[kind]) - delta, 0.0)
		if remaining == 0.0:
			set_powerup_status(kind, false, 0.0)
		else:
			_powerup_time_left[kind] = remaining
			_update_powerup_icon(kind, remaining)

func _get_powerup_icon(kind: int) -> Label:
	match kind:
		Pickup.Kind.LOLA_BLESSING:
			return lola_icon
		Pickup.Kind.PUTO_BUMBONG:
			return puto_icon
		Pickup.Kind.PAROL:
			return parol_icon
		Pickup.Kind.BIBINGKA_MAGNET:
			return magnet_icon
	return null

func _update_powerup_icon(kind: int, remaining: float) -> void:
	var icon: Label = _get_powerup_icon(kind)
	var prefix: String
	match kind:
		Pickup.Kind.LOLA_BLESSING:
			prefix = "L"
		Pickup.Kind.PUTO_BUMBONG:
			prefix = "P"
		Pickup.Kind.PAROL:
			prefix = "2x"
		Pickup.Kind.BIBINGKA_MAGNET:
			prefix = "M"
		_:
			return
	icon.text = "%s %d" % [prefix, int(ceil(remaining))]

func _save_highscore() -> void:
	var config := ConfigFile.new()
	config.set_value("stats", "high_score", high_score)
	config.save(SAVE_PATH)

func _load_highscore() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		high_score = config.get_value("stats", "high_score", 0)
