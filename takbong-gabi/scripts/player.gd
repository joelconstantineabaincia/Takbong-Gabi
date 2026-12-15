class_name GamePlayer

extends CharacterBody2D

signal coin_collected
signal powerup_status_changed(kind: int, active: bool, duration: float)
signal score_bonus(amount: int)

@export_group("Jetpack Physics")
@export var gravity: float = 1200.0          # Downward pull when not thrusting
@export var thrust_force: float = 2400.0     # Upward acceleration while holding button
@export var max_fall_speed: float = 650.0    # Terminal velocity downward
@export var max_rise_speed: float = -550.0   # Maximum upward speed (negative Y is up)

@export_group("Visual Tilt")
@export var max_tilt_degrees: float = 15.0   # Subtle nose-up / nose-down angle
@export var tilt_speed: float = 10.0

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D

const LOLA_SHIELD_DURATION: float = 7.0
const PUTO_DASH_DURATION: float = 4.0
const PAROL_DURATION: float = 5.0
const MAGNET_DURATION: float = 10.0
const DASH_SCORE_BONUS: int = 50
const POST_DASH_INVINCIBILITY_DURATION: float = 1.5
const INVINCIBILITY_BLINK_INTERVAL: float = 0.07

var _powerup_timers: Dictionary = {}
var _trail_timer: float = 0.0
var _dash_y: float = 0.0
var _was_thrusting: bool = false
var _post_dash_invincibility_remaining: float = 0.0
var _invincibility_blink_elapsed: float = 0.0
var _invincibility_visible: bool = true

func _process(delta: float) -> void:
	for kind_value in _powerup_timers.keys():
		var kind: int = int(kind_value)
		var remaining: float = maxf(float(_powerup_timers[kind]) - delta, 0.0)
		if remaining == 0.0:
			_powerup_timers.erase(kind)
			powerup_status_changed.emit(kind, false, 0.0)
			if kind == Pickup.Kind.PUTO_BUMBONG:
				_start_post_dash_invincibility()
		else:
			_powerup_timers[kind] = remaining

	_update_post_dash_invincibility(delta)

	if _effect_is_active(Pickup.Kind.PUTO_BUMBONG):
		_trail_timer -= delta
		if _trail_timer <= 0.0:
			_spawn_dash_trail()
			_trail_timer = 0.05

func collect_pickup(kind: int) -> void:
	match kind:
		Pickup.Kind.COIN:
			coin_collected.emit()
		Pickup.Kind.LOLA_BLESSING:
			_activate_powerup(kind, LOLA_SHIELD_DURATION)
		Pickup.Kind.PUTO_BUMBONG:
			_activate_powerup(kind, PUTO_DASH_DURATION)
		Pickup.Kind.PAROL:
			_activate_powerup(kind, PAROL_DURATION)
		Pickup.Kind.BIBINGKA_MAGNET:
			_activate_powerup(kind, MAGNET_DURATION)

func handle_obstacle_collision(obstacle: BaseObstacle) -> void:
	if _effect_is_active(Pickup.Kind.PUTO_BUMBONG):
		obstacle.queue_free()
		score_bonus.emit(DASH_SCORE_BONUS)
		return

	if _effect_is_active(Pickup.Kind.LOLA_BLESSING):
		_powerup_timers.erase(Pickup.Kind.LOLA_BLESSING)
		powerup_status_changed.emit(Pickup.Kind.LOLA_BLESSING, false, 0.0)
		return

	if _post_dash_invincibility_remaining > 0.0:
		obstacle.queue_free()
		return

	get_tree().call_group("game_manager", "trigger_game_over", obstacle.name)

func is_magnet_active() -> bool:
	return _effect_is_active(Pickup.Kind.BIBINGKA_MAGNET)

func _physics_process(delta: float) -> void:
	if _effect_is_active(Pickup.Kind.PUTO_BUMBONG):
		velocity = Vector2.ZERO
		global_position.y = _dash_y
		anim.rotation_degrees = 0.0
		return

	# 1. Check if the player is holding jump/thrust (Spacebar, or Left Click)
	var is_thrusting: bool = Input.is_action_pressed("ui_accept") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

	# 2. Apply vertical forces
	if is_thrusting:
		if not _was_thrusting:
			velocity.y = minf(velocity.y, 0.0)
		# Subtract gravity so thrust feels immediately responsive even when falling fast
		velocity.y -= (thrust_force - gravity) * delta
	else:
		velocity.y += gravity * delta
	_was_thrusting = is_thrusting

	# 3. Clamp speeds so the player never moves uncontrollably fast
	velocity.y = clamp(velocity.y, max_rise_speed, max_fall_speed)

	# 4. Move the CharacterBody2D (handles floor/ceiling collisions automatically)
	move_and_slide()

	# 5. Update animations and subtle tilt
	#_update_visuals(delta, is_thrusting)

#func _update_visuals(delta: float, is_thrusting: bool) -> void:
	## Switch animations based on ground vs. air state
	#if is_on_floor():
		#if anim.animation != "run":
			#anim.play("run")
	#else:
		#if is_thrusting:
			#if anim.animation != "fly": # Fallback to "jump" if you named it that
				#anim.play("fly")
		#else:
			#if anim.animation != "fall":
				#anim.play("fall")

	# Smoothly tilt sprite based on vertical velocity
	var target_angle: float = clamp((velocity.y / max_fall_speed) * max_tilt_degrees, -max_tilt_degrees, max_tilt_degrees)
	anim.rotation_degrees = lerp(anim.rotation_degrees, target_angle, tilt_speed * delta)

func _activate_powerup(kind: int, duration: float) -> void:
	var remaining: float = maxf(float(_powerup_timers.get(kind, 0.0)), duration)
	_powerup_timers[kind] = remaining
	if kind == Pickup.Kind.PUTO_BUMBONG:
		_dash_y = global_position.y
		_post_dash_invincibility_remaining = 0.0
		_invincibility_blink_elapsed = 0.0
		_invincibility_visible = true
		anim.modulate.a = 1.0
	powerup_status_changed.emit(kind, true, remaining)

func _effect_is_active(kind: int) -> bool:
	return float(_powerup_timers.get(kind, 0.0)) > 0.0

func _start_post_dash_invincibility() -> void:
	_post_dash_invincibility_remaining = POST_DASH_INVINCIBILITY_DURATION
	_invincibility_blink_elapsed = 0.0
	_invincibility_visible = true

func _update_post_dash_invincibility(delta: float) -> void:
	if _post_dash_invincibility_remaining <= 0.0:
		return

	_post_dash_invincibility_remaining = maxf(_post_dash_invincibility_remaining - delta, 0.0)
	_invincibility_blink_elapsed += delta
	if _invincibility_blink_elapsed >= INVINCIBILITY_BLINK_INTERVAL:
		_invincibility_blink_elapsed = fmod(_invincibility_blink_elapsed, INVINCIBILITY_BLINK_INTERVAL)
		_invincibility_visible = not _invincibility_visible
		anim.modulate.a = 1.0 if _invincibility_visible else 0.15

	if _post_dash_invincibility_remaining == 0.0:
		anim.modulate.a = 1.0

func _spawn_dash_trail() -> void:
	var particle := Polygon2D.new()
	var points := PackedVector2Array()
	var radius: float = randf_range(2.5, 4.5)
	for index in range(8):
		var angle: float = TAU * float(index) / 8.0
		points.append(Vector2(cos(angle), sin(angle)) * radius)

	particle.polygon = points
	var trail_colors: Array[Color] = [
		Color(0.35, 0.12, 0.48),
		Color(0.92, 0.86, 0.73)
	]
	particle.color = trail_colors.pick_random()
	particle.position = Vector2(-18.0, randf_range(-32.0, -14.0))
	add_child(particle)

	var tween := create_tween()
	tween.tween_property(particle, "position", particle.position + Vector2(-28.0, 0.0), 0.35)
	tween.parallel().tween_property(particle, "modulate:a", 0.0, 0.35)
	tween.tween_callback(particle.queue_free)
