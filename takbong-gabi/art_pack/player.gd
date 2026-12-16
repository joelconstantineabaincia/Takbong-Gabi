# Adds run / fly / fall animations on top of the original player script.
extends "res://scripts/player.gd"

const Strip := preload("res://art_pack/strip.gd")
const SHIELD_SHEET: Texture2D = preload("res://assets/sprites/pickups/shield_bubble_anim.png")
const TRAIL_SHEET: Texture2D = preload("res://assets/sprites/pickups/puto_trail_anim.png")
const RUNNING_AUDIO: AudioStreamWAV = preload("res://assets/audio/running.wav")
const RUNNING_AUDIO_VOLUME_DB: float = -14.0

var _shield: Strip
var _running_audio_player: AudioStreamPlayer
var _crashed: bool = false

func _ready() -> void:
	_shield = Strip.new()
	_shield.name = "ShieldBubble"
	_shield.sheet = SHIELD_SHEET
	_shield.fps = 10.0
	_shield.position = Vector2(0, -24)
	_shield.visible = false
	add_child(_shield)
	var running_audio: AudioStreamWAV = RUNNING_AUDIO.duplicate() as AudioStreamWAV
	running_audio.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_running_audio_player = AudioStreamPlayer.new()
	_running_audio_player.stream = running_audio
	_running_audio_player.volume_db = RUNNING_AUDIO_VOLUME_DB
	add_child(_running_audio_player)
	powerup_status_changed.connect(_on_art_powerup_changed)

func _on_art_powerup_changed(kind: int, active: bool, _duration: float) -> void:
	if kind == Pickup.Kind.LOLA_BLESSING:
		_shield.visible = active

# replaces the original dot particles with the trail art
func _spawn_dash_trail() -> void:
	var trail := Strip.new()
	trail.sheet = TRAIL_SHEET
	trail.fps = 12.0
	trail.position = Vector2(-28.0, randf_range(-28.0, -20.0))
	trail.show_behind_parent = true
	add_child(trail)
	var tween := trail.create_tween()
	tween.tween_property(trail, "position:x", trail.position.x - 28.0, 0.35)
	tween.parallel().tween_property(trail, "modulate:a", 0.0, 0.35)
	tween.tween_callback(trail.queue_free)

# Called by game.gd on a fatal hit: play the crash once, no more steering.
func start_crash() -> void:
	_crashed = true
	_sync_running_audio(false)
	_shield.visible = false
	anim.rotation_degrees = 0.0
	anim.play(&"crash")

# Dizzy loop until the game-over screen.
func start_ko() -> void:
	anim.process_mode = Node.PROCESS_MODE_ALWAYS  # keeps playing when the game-over screen pauses the tree
	anim.play(&"ko")

func collect_pickup(kind: int) -> void:
	if _crashed:
		return
	super(kind)

func _physics_process(delta: float) -> void:
	if _crashed:
		_sync_running_audio(false)
		# stay at the same x, just fall to the ground
		velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)
		move_and_slide()
		return
	super(delta)
	if _effect_is_active(Pickup.Kind.PUTO_BUMBONG):
		_sync_running_audio(false)
		return
	var next_anim: StringName = &"run"
	if not is_on_floor():
		var is_thrusting: bool = Input.is_action_pressed("ui_accept") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		next_anim = &"fly" if is_thrusting else &"fall"
	if anim.animation != next_anim:
		anim.play(next_anim)
	_sync_running_audio(next_anim == &"run")

func _sync_running_audio(is_running: bool) -> void:
	if is_running and not _running_audio_player.playing:
		_running_audio_player.play()
	elif not is_running and _running_audio_player.playing:
		_running_audio_player.stop()
