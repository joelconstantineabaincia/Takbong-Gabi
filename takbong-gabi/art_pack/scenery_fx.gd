# Scenery only (no colliders): random fireworks in the night sky and slow drifting clouds.
# Sits between the Sky and City layers in ScrollingMap.
extends Node2D

const DIR := "res://assets/sprites/background/anim/"
const FIREWORKS: Array[String] = ["firework_gold", "firework_red", "firework_green", "firework_blue"]
const CLOUDS: Array[String] = ["cloud_1", "cloud_2", "cloud_3"]
const FIREWORK_FRAME_SIZE := Vector2i(80, 112)
const FIREWORK_FRAMES := 12
const FIREWORK_FPS := 12.0
const SCREEN_WIDTH := 1152.0
const FIREWORK_AUDIO: AudioStream = preload("res://assets/audio/fireworks.mp3")
const FIREWORK_AUDIO_VOLUME_DB: float = -22.0
const FIREWORK_AUDIO_CHANCE: float = 0.35

@export var firework_interval := Vector2(2.0, 5.0)  # seconds between fireworks (min, max)
@export var cloud_interval := Vector2(6.0, 14.0)    # seconds between new clouds (min, max)
@export var cloud_speed := Vector2(6.0, 12.0)       # px/s drifting left (min, max)

var _firework_frames: Array[SpriteFrames] = []
var _cloud_textures: Array[Texture2D] = []
var _clouds: Array[Sprite2D] = []
var _firework_audio_player: AudioStreamPlayer


func _ready() -> void:
	for firework_name in FIREWORKS:
		_firework_frames.append(_build_firework_frames(load(DIR + firework_name + ".png")))
	for cloud_name in CLOUDS:
		_cloud_textures.append(load(DIR + cloud_name + ".png"))
	# A couple of clouds already in the sky at the start.
	for i in 2:
		_spawn_cloud(randf_range(100.0, SCREEN_WIDTH - 200.0))
	_schedule(firework_interval, _spawn_firework)
	_schedule(cloud_interval, _spawn_cloud)
	_firework_audio_player = AudioStreamPlayer.new()
	_firework_audio_player.stream = FIREWORK_AUDIO
	_firework_audio_player.volume_db = FIREWORK_AUDIO_VOLUME_DB
	add_child(_firework_audio_player)


func _process(delta: float) -> void:
	for cloud in _clouds.duplicate():
		cloud.position.x -= float(cloud.get_meta(&"speed")) * delta
		if cloud.position.x < -cloud.texture.get_width():
			_clouds.erase(cloud)
			cloud.queue_free()


func _schedule(interval: Vector2, spawn: Callable) -> void:
	var timer := Timer.new()
	timer.one_shot = true
	add_child(timer)
	timer.timeout.connect(func() -> void:
		spawn.call()
		timer.start(randf_range(interval.x, interval.y)))
	timer.start(randf_range(interval.x, interval.y))


func _spawn_firework() -> void:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = _firework_frames.pick_random()
	sprite.centered = false
	# Stay in the sky, above the rooftops (city layer starts at y = 300).
	sprite.position = Vector2(randf_range(40.0, SCREEN_WIDTH - 120.0), randf_range(20.0, 160.0))
	add_child(sprite)
	sprite.animation_finished.connect(sprite.queue_free)  # plays once, then frees itself
	sprite.play(&"default")
	if _firework_audio_player and not _firework_audio_player.playing and randf() < FIREWORK_AUDIO_CHANCE:
		_firework_audio_player.play()


func _spawn_cloud(x: float = SCREEN_WIDTH + 20.0) -> void:
	var cloud := Sprite2D.new()
	cloud.texture = _cloud_textures.pick_random()
	cloud.centered = false
	cloud.position = Vector2(x, randf_range(20.0, 140.0))
	cloud.set_meta(&"speed", randf_range(cloud_speed.x, cloud_speed.y))
	add_child(cloud)
	_clouds.append(cloud)


func _build_firework_frames(sheet: Texture2D) -> SpriteFrames:
	var frames := SpriteFrames.new()
	for i in FIREWORK_FRAMES:
		var frame := AtlasTexture.new()
		frame.atlas = sheet
		frame.region = Rect2(i * FIREWORK_FRAME_SIZE.x, 0, FIREWORK_FRAME_SIZE.x, FIREWORK_FRAME_SIZE.y)
		frames.add_frame(&"default", frame)
	frames.set_animation_speed(&"default", FIREWORK_FPS)
	frames.set_animation_loop(&"default", false)
	return frames
