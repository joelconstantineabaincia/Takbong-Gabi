extends CharacterBody2D

@export_group("Jetpack Physics")
@export var gravity: float = 1200.0          # Downward pull when not thrusting
@export var thrust_force: float = 2400.0     # Upward acceleration while holding button
@export var max_fall_speed: float = 650.0    # Terminal velocity downward
@export var max_rise_speed: float = -550.0   # Maximum upward speed (negative Y is up)

@export_group("Visual Tilt")
@export var max_tilt_degrees: float = 15.0   # Subtle nose-up / nose-down angle
@export var tilt_speed: float = 10.0

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D

func _physics_process(delta: float) -> void:
	# 1. Check if the player is holding jump/thrust (Spacebar, or Left Click)
	var is_thrusting: bool = Input.is_action_pressed("ui_accept") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

	# 2. Apply vertical forces
	if is_thrusting:
		# Subtract gravity so thrust feels immediately responsive even when falling fast
		velocity.y -= (thrust_force - gravity) * delta
	else:
		velocity.y += gravity * delta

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
