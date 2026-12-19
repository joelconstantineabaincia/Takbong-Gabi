extends Node2D

const CHURCH_BELL_AUDIO: AudioStream = preload("res://assets/audio/church_bell.mp3")
const CHOIR_AUDIO: AudioStream = preload("res://assets/audio/choir.mp3")
const CHURCH_PASS_SOUND_CHANCE: float = 0.45
const DISTANT_VOLUME_DB: float = -22.0
const FADED_OUT_VOLUME_DB: float = -45.0
const CHOIR_FADE_IN_DURATION: float = 1.5
const CHOIR_HOLD_DURATION: float = 7.0
const CHOIR_FADE_OUT_DURATION: float = 1.5

@export var base_scroll_speed: float = 250.0
var current_speed: float = 450.0

@onready var sky: Parallax2D = $Sky
@onready var city: Parallax2D = $City
@onready var road: Parallax2D = $Road
@onready var foreground: Parallax2D = $Foreground

var _last_city_pass: int = 0
var _church_audio_player: AudioStreamPlayer
var _choir_tween: Tween

func _ready() -> void:
	current_speed = base_scroll_speed
	RenderingServer.set_default_clear_color(Color("#0c1029"))
	for layer: Parallax2D in [sky, city, road]:
		var layer_width: float = _get_layer_width(layer)
		if layer_width > 0.0:
			layer.repeat_size.x = layer_width
	foreground.repeat_size.x = maxf(1152.0, get_viewport_rect().size.x)
	foreground.repeat_times = 1
	_update_repeat_times()
	get_viewport().size_changed.connect(_update_repeat_times)

	_church_audio_player = AudioStreamPlayer.new()
	_church_audio_player.volume_db = DISTANT_VOLUME_DB
	add_child(_church_audio_player)

func _process(delta: float) -> void:
	sky.scroll_offset.x -= current_speed * 0.1 * delta
	city.scroll_offset.x -= current_speed * 0.4 * delta
	road.scroll_offset.x -= current_speed * delta
	foreground.scroll_offset.x -= current_speed * 1.15 * delta

	if city.repeat_size.x > 0.0:
		var city_pass: int = int(absf(city.scroll_offset.x) / city.repeat_size.x)
		if city_pass != _last_city_pass:
			_last_city_pass = city_pass
			_maybe_play_church_audio()

func _maybe_play_church_audio() -> void:
	if _church_audio_player == null or _church_audio_player.playing:
		return
	if randf() >= CHURCH_PASS_SOUND_CHANCE:
		return
	if randf() < 0.5:
		_play_church_bell()
	else:
		_play_choir()

func _play_church_bell() -> void:
	_stop_choir_tween()
	_church_audio_player.stream = CHURCH_BELL_AUDIO
	_church_audio_player.volume_db = DISTANT_VOLUME_DB
	_church_audio_player.play()

func _play_choir() -> void:
	_stop_choir_tween()
	_church_audio_player.stream = CHOIR_AUDIO
	_church_audio_player.volume_db = FADED_OUT_VOLUME_DB
	_church_audio_player.play()
	_choir_tween = create_tween()
	_choir_tween.tween_property(_church_audio_player, "volume_db", DISTANT_VOLUME_DB, CHOIR_FADE_IN_DURATION)
	_choir_tween.tween_interval(CHOIR_HOLD_DURATION)
	_choir_tween.tween_property(_church_audio_player, "volume_db", FADED_OUT_VOLUME_DB, CHOIR_FADE_OUT_DURATION)
	_choir_tween.tween_callback(_church_audio_player.stop)

func _stop_choir_tween() -> void:
	if _choir_tween and _choir_tween.is_valid():
		_choir_tween.kill()
	_choir_tween = null


func _get_layer_width(layer: Parallax2D) -> float:
	for child in layer.get_children():
		if child is Sprite2D and (child as Sprite2D).texture:
			var sprite := child as Sprite2D
			return sprite.texture.get_width() * sprite.scale.x
		if child is AnimatedSprite2D:
			var anim := child as AnimatedSprite2D
			if anim.sprite_frames and anim.sprite_frames.has_animation(&"default") and anim.sprite_frames.get_frame_count(&"default") > 0:
				var tex: Texture2D = anim.sprite_frames.get_frame_texture(&"default", 0)
				if tex:
					return tex.get_width() * anim.scale.x
	if layer.repeat_size.x > 0.0:
		return layer.repeat_size.x
	return get_viewport_rect().size.x


func _update_repeat_times() -> void:
	var view_width: float = get_viewport_rect().size.x
	for layer: Parallax2D in [sky, city, road]:
		if layer.repeat_size.x > 0.0:
			layer.repeat_times = maxi(3, int(ceil(view_width / layer.repeat_size.x)) + 2)
	foreground.repeat_size.x = maxf(1152.0, view_width)
