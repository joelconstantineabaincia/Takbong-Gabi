class_name GameHUD

extends CanvasLayer

signal night_changed(new_night: int)

@export var meters_per_second: float = 15.0
@export var meters_per_night: float = 1000.0 # Advance 1 Night every 1000m (Night 9 at 9000m)
const LEADERBOARD_STORE = preload("res://scripts/leaderboard_store.gd")
const PIXEL_FONT: Font = preload("res://assets/fonts/PressStart2P-Regular.ttf")
const LOLA_ICON_TEX: Texture2D = preload("res://assets/sprites/pickups/lola_blessing_anim.png")
const PUTO_ICON_TEX: Texture2D = preload("res://assets/sprites/pickups/puto_bumbong_anim.png")
const PAROL_ICON_TEX: Texture2D = preload("res://assets/sprites/pickups/parol_pickup_anim.png")
const MAGNET_ICON_TEX: Texture2D = preload("res://assets/sprites/pickups/bibingka_anim.png")
const DEFAULT_PLAYER_NAME: String = "PLAYER"

@onready var score_label: Label = $MarginContainer/VBoxContainer/ScoreLabel
@onready var highscore_label: Label = $MarginContainer/VBoxContainer/HighscoreLabel
@onready var coin_label: Label = $MarginContainer/VBoxContainer/CoinLabel
@onready var night_label: Label = get_node_or_null("MarginContainer/VBoxContainer/NightLabel")
@onready var night_transition_label: Label = $NightTransitionLabel
@onready var lola_icon: Label = $MarginContainer/VBoxContainer/PowerupIcons/LolaIcon
@onready var puto_icon: Label = $MarginContainer/VBoxContainer/PowerupIcons/PutoIcon
@onready var parol_icon: Label = $MarginContainer/VBoxContainer/PowerupIcons/ParolIcon
@onready var magnet_icon: Label = $MarginContainer/VBoxContainer/PowerupIcons/MagnetIcon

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
var player_name: String = "PLAYER"
var coin_count: int = 0
var is_running: bool = true
var _run_result: Dictionary = {}
var _dash_active: bool = false
var _parol_active: bool = false
var _powerup_time_left: Dictionary = {}
var _night_transition_tween: Tween
var _night_clear_audio_player: AudioStreamPlayer
var _powerup_slots: Dictionary = {}
var _powerup_duration_labels: Dictionary = {}

func _ready() -> void:
	player_name = LEADERBOARD_STORE.get_last_player_name()
	if player_name.is_empty():
		player_name = DEFAULT_PLAYER_NAME
	high_score = LEADERBOARD_STORE.get_personal_best(player_name)
	_setup_hud_fonts()
	_setup_powerup_slots()
	_update_labels()
	_setup_night_transition()
	_night_clear_audio_player = AudioStreamPlayer.new()
	_night_clear_audio_player.stream = NIGHT_CLEAR_AUDIO
	_night_clear_audio_player.volume_db = NIGHT_CLEAR_AUDIO_VOLUME_DB
	add_child(_night_clear_audio_player)
	_night_clear_audio_player.play()
	_show_night_transition(current_night)

func _process(delta: float) -> void:
	if not is_running:
		return

	current_distance += meters_per_second * _score_multiplier() * delta
	_check_night_progression()
	_update_labels()
	_update_powerup_icons(delta)

func _check_night_progression() -> void:
	var target_night: int = clampi(int(current_distance / meters_per_night) + 1, 1, MAX_NIGHTS)
	if target_night != current_night:
		current_night = target_night
		_night_clear_audio_player.play()
		_show_night_transition(current_night)
		night_changed.emit(current_night)

func stop_and_save() -> Dictionary:
	if not is_running:
		return _run_result

	is_running = false
	_check_night_progression()
	_run_result = LEADERBOARD_STORE.record_run(player_name, int(current_distance))
	high_score = int(_run_result["best_score"])
	_update_labels()
	return _run_result

func collect_coin() -> void:
	coin_count += 1
	current_distance += float(SCORE_PER_COIN)
	_check_night_progression()
	_update_labels()

func add_score_bonus(amount: int) -> void:
	current_distance += float(amount) * _score_multiplier()
	_check_night_progression()
	_update_labels()

func set_powerup_status(kind: int, active: bool, duration: float) -> void:
	match kind:
		Pickup.Kind.PUTO_BUMBONG:
			_dash_active = active
		Pickup.Kind.PAROL:
			_parol_active = active

	var icon: Control = _powerup_slots.get(kind, null)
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
	label_settings.font = PIXEL_FONT
	label_settings.font_size = 64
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
	var duration_label: Label = _powerup_duration_labels.get(kind, null)
	if duration_label == null:
		return
	duration_label.text = "%ds" % int(ceil(remaining))


func _setup_hud_fonts() -> void:
	for label: Label in [score_label, highscore_label, coin_label, night_label]:
		if label == null:
			continue
		label.add_theme_font_override("font", PIXEL_FONT)
		label.add_theme_font_size_override("font_size", 14)


func _setup_powerup_slots() -> void:
	var container: Node = lola_icon.get_parent()
	for old_icon: Label in [lola_icon, puto_icon, parol_icon, magnet_icon]:
		if old_icon:
			old_icon.hide()

	var definitions := [
		[Pickup.Kind.LOLA_BLESSING, LOLA_ICON_TEX],
		[Pickup.Kind.PUTO_BUMBONG, PUTO_ICON_TEX],
		[Pickup.Kind.PAROL, PAROL_ICON_TEX],
		[Pickup.Kind.BIBINGKA_MAGNET, MAGNET_ICON_TEX],
	]
	for entry in definitions:
		var kind: int = int(entry[0])
		var sheet: Texture2D = entry[1] as Texture2D
		var slot := VBoxContainer.new()
		slot.alignment = BoxContainer.ALIGNMENT_CENTER
		slot.add_theme_constant_override("separation", 2)
		slot.hide()

		var tex_rect := TextureRect.new()
		var frame_size: int = sheet.get_height()
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(0, 0, frame_size, frame_size)
		tex_rect.texture = atlas
		tex_rect.custom_minimum_size = Vector2(36, 36)
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		slot.add_child(tex_rect)

		var duration_label := Label.new()
		duration_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		duration_label.add_theme_font_override("font", PIXEL_FONT)
		duration_label.add_theme_font_size_override("font_size", 10)
		duration_label.add_theme_color_override("font_color", Color("#fff4d6"))
		slot.add_child(duration_label)

		container.add_child(slot)
		_powerup_slots[kind] = slot
		_powerup_duration_labels[kind] = duration_label
