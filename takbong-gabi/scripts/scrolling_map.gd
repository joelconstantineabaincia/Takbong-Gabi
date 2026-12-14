extends Node2D

@export var base_scroll_speed: float = 250.0
var current_speed: float = 450.0

@onready var sky: Parallax2D = $Sky
@onready var city: Parallax2D = $City
@onready var road: Parallax2D = $Road
@onready var foreground: Parallax2D = $Foreground

func _ready() -> void:
	current_speed = base_scroll_speed
	var view_width: float = get_viewport_rect().size.x
	
	for layer: Parallax2D in [sky, city, road, foreground]:
		var sprite := layer.get_node_or_null("Sprite2D") as Sprite2D
		if sprite and sprite.texture:
			layer.repeat_size.x = sprite.texture.get_width() * sprite.scale.x
		else:
			layer.repeat_size.x = view_width

func _process(delta: float) -> void:
	sky.scroll_offset.x -= current_speed * 0.1 * delta
	city.scroll_offset.x -= current_speed * 0.4 * delta
	road.scroll_offset.x -= current_speed * delta
	foreground.scroll_offset.x -= current_speed * 1.15 * delta
