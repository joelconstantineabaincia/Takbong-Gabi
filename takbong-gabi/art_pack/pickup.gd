# Draws the pickup art in place of the original coloured circle and letter.
extends "res://scripts/pickup.gd"

const Strip := preload("res://art_pack/strip.gd")
const SHEETS: Dictionary = {
	Kind.COIN: preload("res://assets/sprites/pickups/coin_anim.png"),
	Kind.LOLA_BLESSING: preload("res://assets/sprites/pickups/lola_blessing_anim.png"),
	Kind.PUTO_BUMBONG: preload("res://assets/sprites/pickups/puto_bumbong_anim.png"),
	Kind.PAROL: preload("res://assets/sprites/pickups/parol_pickup_anim.png"),
	Kind.BIBINGKA_MAGNET: preload("res://assets/sprites/pickups/bibingka_anim.png"),
}

func _update_appearance() -> void:
	icon.visible = false
	label.visible = false
	var art := Strip.new()
	art.name = "Art"
	art.sheet = SHEETS[kind]
	art.fps = 12.0 if kind == Kind.COIN else 8.0
	if kind == Kind.COIN:
		art.scale = Vector2(2, 2) # the 16 px coin is hard to spot at its own size
	add_child(art)
