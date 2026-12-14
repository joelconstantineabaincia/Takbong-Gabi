class_name GameHUD

extends CanvasLayer

@export var meters_per_second: float = 15.0 # Increase as game speeds up

@onready var score_label: Label = $MarginContainer/VBoxContainer/ScoreLabel
@onready var highscore_label: Label = $MarginContainer/VBoxContainer/HighscoreLabel
@onready var coin_label: Label = $MarginContainer/VBoxContainer/CoinLabel
@onready var lola_icon: Label = $MarginContainer/VBoxContainer/PowerupIcons/LolaIcon
@onready var puto_icon: Label = $MarginContainer/VBoxContainer/PowerupIcons/PutoIcon
@onready var parol_icon: Label = $MarginContainer/VBoxContainer/PowerupIcons/ParolIcon
@onready var magnet_icon: Label = $MarginContainer/VBoxContainer/PowerupIcons/MagnetIcon

const SAVE_PATH: String = "user://save_data.cfg"
const SCORE_PER_COIN: int = 10

var current_distance: float = 0.0
var high_score: int = 0
var coin_count: int = 0
var is_running: bool = true
var _dash_active: bool = false
var _parol_active: bool = false
var _powerup_time_left: Dictionary = {}

func _ready() -> void:
	_load_highscore()
	_update_labels()

func _process(delta: float) -> void:
	if not is_running:
		return

	# Increase distance over time
	current_distance += meters_per_second * _score_multiplier() * delta
	var score_int: int = int(current_distance)

	_update_high_score(score_int)

	_update_labels()
	_update_powerup_icons(delta)

func stop_and_save() -> void:
	if not is_running:
		return

	is_running = false
	current_distance += float(coin_count * SCORE_PER_COIN)
	_update_high_score(int(current_distance))
	_update_labels()
	_save_highscore()

func collect_coin() -> void:
	coin_count += 1
	_update_labels()

func add_score_bonus(amount: int) -> void:
	current_distance += float(amount) * _score_multiplier()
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
	score_label.text = "%04dm" % int(current_distance)
	highscore_label.text = "%04dm" % high_score
	coin_label.text = "PISO: %03d" % coin_count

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
