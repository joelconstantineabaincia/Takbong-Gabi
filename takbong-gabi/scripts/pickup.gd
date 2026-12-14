class_name Pickup

extends Area2D

enum Kind {
	COIN,
	LOLA_BLESSING,
	PUTO_BUMBONG,
	PAROL,
	BIBINGKA_MAGNET
}

@export var kind: int = Kind.COIN
@export var speed: float = 250.0
@export var magnet_radius: float = 480.0
@export var magnet_speed: float = 700.0

@onready var icon: Polygon2D = $Icon
@onready var label: Label = $Label

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_update_appearance()

func _process(delta: float) -> void:
	if kind == Kind.COIN:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player and player.has_method("is_magnet_active") and player.call("is_magnet_active"):
			var offset: Vector2 = player.global_position - global_position
			var distance: float = offset.length()
			if distance <= magnet_radius and distance > 0.0:
				global_position += offset / distance * minf(magnet_speed * delta, distance)
				_remove_if_offscreen()
				return

	if "current_speed" in get_parent():
		position.x -= float(get_parent().get("current_speed")) * delta
	else:
		position.x -= speed * delta
	_remove_if_offscreen()

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	if not body.has_method("collect_pickup"):
		push_error("Player is missing collect_pickup(kind)")
		return

	body.call("collect_pickup", kind)
	queue_free()

func _update_appearance() -> void:
	match kind:
		Kind.COIN:
			icon.color = Color(1.0, 0.76, 0.12)
			label.text = "P"
		Kind.LOLA_BLESSING:
			icon.color = Color(0.25, 0.78, 1.0)
			label.text = "L"
		Kind.PUTO_BUMBONG:
			icon.color = Color(0.62, 0.24, 0.88)
			label.text = "P"
		Kind.PAROL:
			icon.color = Color(1.0, 0.5, 0.12)
			label.text = "2x"
		Kind.BIBINGKA_MAGNET:
			icon.color = Color(1.0, 0.3, 0.62)
			label.text = "M"

func _remove_if_offscreen() -> void:
	if global_position.x < -300.0:
		queue_free()
