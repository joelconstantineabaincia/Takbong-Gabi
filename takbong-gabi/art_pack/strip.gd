# Plays a horizontal sprite sheet (frames side by side) on a loop.
extends AnimatedSprite2D

@export var sheet: Texture2D
@export var frame_count: int = 4
@export var fps: float = 8.0

func _ready() -> void:
	var frames := SpriteFrames.new()
	var width: int = floori(float(sheet.get_width()) / float(frame_count))
	for i in frame_count:
		var frame_texture := AtlasTexture.new()
		frame_texture.atlas = sheet
		frame_texture.region = Rect2(i * width, 0, width, sheet.get_height())
		frames.add_frame(&"default", frame_texture)
	frames.set_animation_speed(&"default", fps)
	sprite_frames = frames
	play(&"default")
