# Intro cutscene: the town at night -> a comic page (the family group chat) -> a zoom-out from his
# bedroom window as he bolts out of the house -> title -> the game.
# The menu's START always plays it; the game's RETRY button reloads the game scene directly, so
# retries never see it. Everything is built in code so the whole timeline reads top to bottom here.
# Skip: ESC / Enter, the SKIP button, or press Space / click twice.
extends Node

const GAME_SCENE: String = "res://art_pack/game.tscn"
const SceneryFX = preload("res://art_pack/scenery_fx.gd")

const PIXEL_FONT: FontFile = preload("res://assets/fonts/PressStart2P-Regular.ttf")
const SELECT_AUDIO: AudioStream = preload("res://assets/audio/select.mp3")
const CLICK_AUDIO: AudioStream = preload("res://assets/audio/click.mp3")
const UI_AUDIO_VOLUME_DB: float = -10.0
const SKY_FRAMES: SpriteFrames = preload("res://art_pack/sky_frames.tres")
const CITY_FRAMES: SpriteFrames = preload("res://art_pack/city_frames.tres")
const ROAD_TEX: Texture2D = preload("res://assets/sprites/background/road.png")
const RUNNER_SHEET: Texture2D = preload("res://assets/sprites/player_run_art.png")
const HOUSE_TEX: Texture2D = preload("res://intro/art/house.png")
const DOOR_TEX: Texture2D = preload("res://intro/art/door.png")
const BEDROOM_TEX: Texture2D = preload("res://intro/art/bedroom.png")
const FACE_TEX: Texture2D = preload("res://intro/art/gabi_face.png")
const SLEEP_TEX: Texture2D = preload("res://intro/art/gabi_sleep.png")
const TOWN_MUSIC: AudioStreamOggVorbis = preload("res://assets/music/town.ogg")

# palette shared with the main menu
const CREAM := Color("#F5F0D8")
const AMBER := Color("#E89F25")
const INK := Color("#141026")
const NAVY := Color("#0A0E30")
const RED := Color("#BA3B2A")
const GOLD := Color("#FFCF5A")

const W: float = 1152.0
const H: float = 648.0
const BAR_HEIGHT: float = 84.0

# World layout (the same street as the game's background; his house sits on the left).
const HOUSE_POS := Vector2(70, 246)
const WINDOW_C := Vector2(290, 366)       # centre of his lit bedroom window
const DOORWAY := Vector2(167, 522)        # feet position at the front door
const CHURCH_WINDOW := Vector2(596, 390)  # the glowing rose window on the church
const WORLD_CENTER := Vector2(576, 324)

const MESSAGES: Array[Dictionary] = [
	{"who": "MAMA", "color": "#FFCF5A", "text": "Gabi? Nasaan ka na??"},
	{"who": "ATE", "color": "#7BE0A0", "text": "Nandito na kami sa simbahan. Saved your seat."},
	{"who": "PAPA", "color": "#7FB8FF", "text": "4:30 ang Misa. Wag kang male-late ngayon."},
	{"who": "LOLA", "color": "#FF8FA3", "text": "Apo, siyam na gabi. Siyam na Misa."},
	{"who": "LOLA", "color": "#FF8FA3", "text": "Kumpletuhin mo, at matutupad ang wish mo!"},
]


# Radiating comic "action lines" behind the shocked face.
class SpeedLines extends Control:
	var spin: float = 0.0
	var tint_a := Color("#BA3B2A")
	var tint_b := Color("#7A1F1A")

	func _process(delta: float) -> void:
		spin += delta * 0.3
		queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var count := 30
		var reach := size.length()
		for i in count:
			var a0 := spin + TAU * float(i) / count
			var a1 := a0 + TAU / count * 0.62
			draw_colored_polygon(PackedVector2Array([
				center,
				center + Vector2(cos(a0), sin(a0)) * reach,
				center + Vector2(cos(a1), sin(a1)) * reach,
			]), tint_a if i % 2 == 0 else tint_b)


var _world: Node2D
var _sky_layer: Node2D
var _cam: Camera2D
var _house: Sprite2D
var _door: Sprite2D
var _window_glow: Sprite2D
var _door_glow: Sprite2D
var _bell_glow: Sprite2D
var _silhouette: Node2D
var _gabi: AnimatedSprite2D
var _dust: CPUParticles2D

var _ui: CanvasLayer
var _bar_top: ColorRect
var _bar_bottom: ColorRect
var _cap_top: Label
var _cap_bottom: Label
var _page_layer: CanvasLayer
var _page_bg: ColorRect
var _page: Control
var _panel_a: Control
var _panel_b: Control
var _panel_c: Control
var _face_sleep: TextureRect
var _face_shock: TextureRect
var _rays: Control
var _chat: VBoxContainer
var _banner: Control
var _bzzt: Label
var _shout: Control
var _zzz: Array[Label] = []
var _buzz_marks: Node2D
var _phone_glow: TextureRect
var _flash_rect: ColorRect
var _fade: ColorRect
var _skip_button: Button
var _skip_hint: Label
var _select_audio_player: AudioStreamPlayer
var _click_audio_player: AudioStreamPlayer
var _music: AudioStreamPlayer
var _sfx_root: Node
var _sfx_cache: Dictionary = {}

var _time: float = 0.0
var _sway: float = 1.0
var _running: bool = false
var _ghost_clock: float = 0.0
var _finished: bool = false
var _skip_armed_until: int = 0


func _ready() -> void:
	_build_world()
	_build_ui()
	_build_page()
	_build_overlays()
	_build_audio()
	_run_timeline()


func _process(delta: float) -> void:
	_time += delta
	# The distant sky and fireworks drift more slowly than the street: cheap parallax that gives
	# every camera move real depth.
	_sky_layer.position = (_cam.position - WORLD_CENTER) * 0.4
	# a touch of handheld roll
	_cam.rotation = sin(_time * 0.7) * 0.004 * _sway
	if _running and _gabi.visible:
		_ghost_clock -= delta
		if _ghost_clock <= 0.0:
			_ghost_clock = 0.045
			_spawn_ghost()


# ======================================================================== TIMELINE
func _run_timeline() -> void:
	if not await _act_town():
		return
	if not await _act_comic():
		return
	if not await _act_zoom_out():
		return
	_finish(false)


# ---- ACT 1: the town at night, pushing in toward his window ----
func _act_town() -> bool:
	_cam.position = WORLD_CENTER
	_cam.zoom = Vector2.ONE
	_fade.color.a = 1.0
	create_tween().tween_property(_fade, "color:a", 0.0, 1.8)
	_music.volume_db = -42.0
	_music.play()
	create_tween().tween_property(_music, "volume_db", -13.0, 4.0)

	var bars := create_tween().set_parallel()
	bars.tween_property(_bar_top, "offset_bottom", BAR_HEIGHT, 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	bars.tween_property(_bar_bottom, "offset_top", -BAR_HEIGHT, 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	create_tween().tween_method(_set_push, 0.0, 1.0, 7.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	if not await _wait(0.5):
		return false
	_sfx("res://assets/audio/church_bell.mp3", -9.0)
	# the church's rose window glows with each strike of the bell
	var bell := create_tween()
	for i in 3:
		bell.tween_property(_bell_glow, "modulate:a", 0.55, 0.12)
		bell.tween_property(_bell_glow, "modulate:a", 0.12, 0.9)
	if not await _wait(0.3):
		return false
	_cap_top.text = "DECEMBER 16   -   4:21 AM"
	_type(_cap_top, 22.0)
	if not await _wait(1.4):
		return false
	_cap_bottom.text = "SIMBANG GABI.  NINE DAWN MASSES.  NINE NIGHTS."
	_cap_bottom.modulate.a = 1.0
	_type(_cap_bottom, 26.0)
	if not await _wait(2.5):
		return false
	create_tween().tween_property(_cap_bottom, "modulate:a", 0.0, 0.25)
	if not await _wait(0.3):
		return false
	_cap_bottom.text = "FINISH ALL NINE... AND YOUR WISH COMES TRUE."
	_cap_bottom.modulate.a = 1.0
	_type(_cap_bottom, 26.0)
	if not await _wait(1.9):
		return false
	# his window flickers as the phone starts to buzz
	_sfx("phone_buzz", -4.0)
	var flick := create_tween().set_loops(5)
	flick.tween_property(_window_glow, "modulate:a", 0.08, 0.05)
	flick.tween_property(_window_glow, "modulate:a", 0.4, 0.05)
	if not await _wait(0.7):
		return false
	create_tween().tween_property(_cap_bottom, "modulate:a", 0.0, 0.2)
	create_tween().tween_property(_cap_top, "modulate:a", 0.0, 0.2)
	return true


# ---- ACT 2: the comic page ----
func _act_comic() -> bool:
	_flash(0.0, 0.08)
	var bars := create_tween().set_parallel()
	bars.tween_property(_bar_top, "offset_bottom", 0.0, 0.2)
	bars.tween_property(_bar_bottom, "offset_top", 0.0, 0.2)
	_page_layer.visible = true
	_page_bg.modulate.a = 1.0
	if not await _wait(0.15):
		return false

	# panel A: asleep, the phone buzzing on the table
	_slam(_panel_a)
	_start_zzz()
	_drift(_panel_a.get_node("Inner/Content"), 1.07, 16.0)
	if not await _wait(0.4):
		return false
	_sfx("phone_buzz", -3.0)
	_buzz()
	if not await _wait(0.15):
		return false
	_pop_letters(_bzzt, 0.4)
	_shake(_page, 5.0, 0.35)
	if not await _wait(0.6):
		return false

	# panel C (calm before the storm): a close-up of him sleeping through it
	_slam(_panel_c, 1.2, 0.3)
	_drift(_face_sleep, 1.06, 16.0)
	if not await _wait(0.6):
		return false

	# panel B: the family group chat
	_slam(_panel_b)
	if not await _wait(0.5):
		return false
	for i in MESSAGES.size():
		var m: Dictionary = MESSAGES[i]
		if not await _typing_indicator(Color(str(m["color"])), 0.55):
			return false
		_add_bubble(str(m["who"]), str(m["text"]), Color(str(m["color"])))
		_sfx("msg_pop", -6.0)
		_shake(_panel_b, 3.0, 0.18)
		if i == 2:
			_pop_letters(_bzzt, 0.3)
			_buzz()
			_sfx("phone_buzz", -8.0)
			_shake(_panel_c, 4.0, 0.3)   # he stirs
		if not await _wait(0.55 + 0.03 * str(m["text"]).length()):
			return false
	var delivered := _lbl("DELIVERED", 8, Color("#8A86B0"))
	_chat.add_child(delivered)

	# the reminder banner drops in: 4:30 AM, Night 1 of 9
	_sfx("phone_buzz", -5.0)
	_buzz()
	var drop := create_tween()
	drop.tween_property(_banner, "position:y", 34.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shake(_page, 4.0, 0.3)
	_shake(_panel_c, 6.0, 0.4)
	if not await _wait(1.4):
		return false

	# the face snaps awake: LATE NA AKO!!
	_stop_zzz()
	_flash(0.05, 0.3)
	_sfx("gasp", -3.0)
	_face_sleep.visible = false
	_face_shock.visible = true
	_rays.visible = true
	_panel_c.pivot_offset = _panel_c.size * 0.5
	_panel_c.scale = Vector2.ONE * 1.18
	create_tween().tween_property(_panel_c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shake(_page, 14.0, 0.55)
	if not await _wait(0.4):
		return false
	_slam(_shout, 2.4, 0.3)
	_sfx("title_hit", -10.0, 1.6)
	_shake(_page, 10.0, 0.4)
	var punch := create_tween().set_loops(8)
	punch.tween_property(_shout, "rotation", 0.035, 0.05)
	punch.tween_property(_shout, "rotation", -0.035, 0.05)
	if not await _wait(1.7):
		return false
	# push into the face, then white-out into the window
	var zoom_in := create_tween().set_parallel()
	zoom_in.tween_property(_panel_c, "scale", Vector2.ONE * 1.35, 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	zoom_in.tween_property(_page, "modulate:a", 0.0, 0.25).set_delay(0.28)
	_flash(0.4, 0.35)
	if not await _wait(0.45):
		return false
	return true


# ---- ACT 3: out of the window and into the street ----
func _act_zoom_out() -> bool:
	_page_layer.visible = false
	_page.modulate.a = 1.0
	_cap_top.text = ""
	_cap_bottom.text = ""
	_cam.position = WINDOW_C
	_cam.zoom = Vector2.ONE * 8.0
	_window_glow.modulate.a = 0.12
	_silhouette.visible = true
	_silhouette.scale = Vector2(1.0, 0.45)
	_silhouette.position = WINDOW_C + Vector2(8, 22)
	_music.volume_db = -13.0

	# he sits bolt upright in the lit window... and is gone
	var sit := create_tween()
	sit.tween_property(_silhouette, "scale:y", 1.0, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not await _wait(0.4):
		return false
	var dash := create_tween().set_parallel()
	dash.tween_property(_silhouette, "position:x", WINDOW_C.x - 26.0, 0.1)
	dash.tween_property(_silhouette, "modulate:a", 0.0, 0.1)
	_sfx("whoosh", -9.0, 1.9)
	if not await _wait(0.35):
		return false

	# the zoom-out: one long, eased pull-back that reveals the house, the street and the church
	_sfx("whoosh", -5.0)
	_sfx("res://assets/audio/church_bell.mp3", -11.0)
	_sfx("res://assets/audio/choir.mp3", -18.0)
	create_tween().tween_property(_window_glow, "modulate:a", 0.35, 2.0).set_delay(0.8)
	create_tween().tween_method(_set_pull, 0.0, 1.0, 3.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if not await _wait(2.7):
		return false
	_cap_top.text = "4:21 AM.   9 MINUTES TO MASS."
	_cap_top.modulate.a = 1.0
	create_tween().tween_property(_bar_top, "offset_bottom", 58.0, 0.5)
	_type(_cap_top, 28.0)
	if not await _wait(0.8):
		return false

	# the front door bursts open and the camera chases him down the street
	_sfx("door_slam", -2.0)
	var swing := create_tween().set_parallel()
	swing.tween_property(_door, "scale:x", 0.1, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	swing.tween_property(_door_glow, "modulate:a", 0.35, 0.2)
	_shake_camera(5.0, 0.3)
	if not await _wait(0.2):
		return false
	_run_out()
	_sfx("res://assets/audio/running.wav", -10.0)
	create_tween().tween_method(_set_follow, 0.0, 1.0, 3.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if not await _wait(1.7):
		return false

	# title card
	_cap_top.text = ""
	create_tween().tween_property(_bar_top, "offset_bottom", 0.0, 0.3)
	_show_title()
	if not await _wait(3.2):
		return false
	return true


# progress p = 0..1 along the slow push-in toward his window (log-zoom keeps the speed even)
func _set_push(p: float) -> void:
	_cam.zoom = Vector2.ONE * exp(lerpf(0.0, log(2.7), p))
	_cam.position = WORLD_CENTER.lerp(WINDOW_C + Vector2(46, 8), p)


# progress p = 0..1 along the pull-back from the window to the full street
func _set_pull(p: float) -> void:
	_cam.zoom = Vector2.ONE * exp(lerpf(log(8.0), 0.0, p))
	_cam.position = WINDOW_C.lerp(WORLD_CENTER, p)


# progress p = 0..1: the camera leans into the chase, drifting right with him
func _set_follow(p: float) -> void:
	_cam.zoom = Vector2.ONE * exp(lerpf(0.0, log(1.16), p))
	_cam.position = WORLD_CENTER.lerp(Vector2(700, 346), p)


func _run_out() -> void:
	_gabi.position = DOORWAY
	_gabi.visible = true
	_gabi.play(&"run")
	_dust.emitting = true
	_running = true
	var path := create_tween()
	path.tween_property(_gabi, "position", Vector2(178, 548), 0.3).set_trans(Tween.TRANS_SINE)
	path.tween_property(_gabi, "position", Vector2(300, 592), 0.45).set_trans(Tween.TRANS_SINE)
	path.tween_property(_gabi, "position", Vector2(W + 240, 592), 2.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	path.tween_callback(_stop_running)
	# a shout bubble follows him out of the door
	var shout := _lbl("LATE NA AKO!!", 18, CREAM, 8, INK)
	shout.position = Vector2(250, 420)
	shout.rotation = -0.08
	shout.pivot_offset = Vector2(0, 14)
	_world.add_child(shout)
	shout.scale = Vector2.ONE * 0.2
	var pop := create_tween()
	pop.tween_property(shout, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_interval(1.0)
	pop.tween_property(shout, "modulate:a", 0.0, 0.3)
	pop.tween_callback(shout.queue_free)


func _stop_running() -> void:
	_running = false
	_dust.emitting = false


func _spawn_ghost() -> void:
	var ghost := Sprite2D.new()
	ghost.texture = _gabi.sprite_frames.get_frame_texture(&"run", _gabi.frame)
	ghost.centered = false
	ghost.offset = _gabi.offset
	ghost.position = _gabi.position
	ghost.modulate = Color(1.0, 0.55, 0.45, 0.5)
	_world.add_child(ghost)
	var tw := ghost.create_tween().set_parallel()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.25)
	tw.tween_property(ghost, "position:x", ghost.position.x - 18.0, 0.25)
	tw.chain().tween_callback(ghost.queue_free)


func _show_title() -> void:
	var cx: float = get_viewport().get_visible_rect().size.x * 0.5
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.01, 0.07, 0.0)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(dim)
	_ui.move_child(dim, 1)
	create_tween().tween_property(dim, "color:a", 0.5, 0.5)

	# the Simbang Gabi star rises above the title with a ring of sparkles
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var star_pos := Vector2(cx, 124)
	var halo := Sprite2D.new()
	halo.texture = _radial()
	halo.position = star_pos
	halo.scale = Vector2.ONE * 1.3
	halo.modulate = Color(1.0, 0.8, 0.3, 0.0)
	halo.material = additive
	_ui.add_child(halo)
	var star := Polygon2D.new()
	star.polygon = _star_points(Vector2.ZERO, 34.0)
	star.color = GOLD
	var star_core := Polygon2D.new()
	star_core.polygon = _star_points(Vector2.ZERO, 20.0)
	star_core.color = Color("#FFF2B0")
	star.add_child(star_core)
	star.position = star_pos
	star.scale = Vector2.ZERO
	_ui.add_child(star)
	var star_tw := create_tween().set_parallel()
	star_tw.tween_property(star, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.1)
	star_tw.tween_property(star, "rotation", TAU * 0.2, 0.45).from(-TAU * 0.2).set_delay(0.1)
	star_tw.tween_property(halo, "modulate:a", 0.55, 0.5).set_delay(0.1)
	var pulse := create_tween().set_loops()
	pulse.tween_property(halo, "scale", Vector2.ONE * 1.55, 0.9).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(halo, "scale", Vector2.ONE * 1.3, 0.9).set_trans(Tween.TRANS_SINE)
	var sparks := CPUParticles2D.new()
	sparks.position = star_pos
	sparks.emitting = false
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 28
	sparks.lifetime = 1.0
	sparks.spread = 180.0
	sparks.direction = Vector2.UP
	sparks.initial_velocity_min = 90.0
	sparks.initial_velocity_max = 260.0
	sparks.gravity = Vector2(0, 160)
	sparks.scale_amount_min = 3.0
	sparks.scale_amount_max = 6.0
	sparks.color = Color("#FFD77A")
	_ui.add_child(sparks)
	get_tree().create_timer(0.35).timeout.connect(func() -> void:
		if is_instance_valid(sparks):
			sparks.emitting = true)

	# the title drops in letter by letter
	var title_text := "TAKBONG GABI"
	var letter_size := 64
	var first_x: float = cx - letter_size * title_text.length() * 0.5
	var title_settings := LabelSettings.new()
	title_settings.font = PIXEL_FONT
	title_settings.font_size = letter_size
	title_settings.font_color = CREAM
	title_settings.outline_size = 14
	title_settings.outline_color = INK
	title_settings.shadow_size = 8
	title_settings.shadow_color = Color(0.839216, 0.286275, 0.0431373, 1)
	title_settings.shadow_offset = Vector2(8, 8)
	for i in title_text.length():
		var ch := title_text.substr(i, 1)
		if ch == " ":
			continue
		var letter := Label.new()
		letter.text = ch
		letter.label_settings = title_settings
		letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		letter.size = Vector2(letter_size, letter_size)
		letter.position = Vector2(first_x + i * letter_size, 188.0)
		letter.pivot_offset = Vector2(letter_size * 0.5, letter_size * 0.5)
		letter.modulate.a = 0.0
		_ui.add_child(letter)
		var home_y: float = letter.position.y
		letter.position.y -= 90.0
		letter.scale = Vector2.ONE * 1.7
		var tw := create_tween().set_parallel()
		tw.tween_property(letter, "position:y", home_y, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.35 + 0.05 * i)
		tw.tween_property(letter, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.35 + 0.05 * i)
		tw.tween_property(letter, "modulate:a", 1.0, 0.1).set_delay(0.35 + 0.05 * i)
		get_tree().create_timer(0.35 + 0.05 * i + 0.28).timeout.connect(func() -> void:
			if not _finished:
				_sfx("type_tick", -16.0, 0.6 + 0.05 * i))

	var sub := _lbl("9 NIGHTS.   9 MASSES.   DON'T BE LATE.", 16, AMBER, 12, INK)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.position = Vector2(cx - W * 0.5, 276)
	sub.size = Vector2(W, 24)
	sub.modulate.a = 0.0
	_ui.add_child(sub)
	create_tween().tween_property(sub, "modulate:a", 1.0, 0.5).set_delay(1.2)
	_sfx("title_hit", -3.0)
	_shake_camera(12.0, 0.5)
	_flash(0.02, 0.25)


# ======================================================================== PAGE ACTIONS
func _slam(node: Control, from_scale: float = 1.35, dur: float = 0.32) -> void:
	node.visible = true
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2.ONE * from_scale
	node.modulate.a = 0.0
	node.rotation = randf_range(-0.05, 0.05)
	var tw := create_tween().set_parallel()
	tw.tween_property(node, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "modulate:a", 1.0, dur * 0.4)
	tw.tween_property(node, "rotation", 0.0, dur)
	_sfx("whoosh", -17.0, randf_range(1.7, 2.0))


# a slow push-in inside a panel so a still drawing never feels frozen
func _drift(node: Control, to_scale: float, dur: float) -> void:
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2.ONE
	create_tween().tween_property(node, "scale", Vector2.ONE * to_scale, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _pop_letters(label: Label, hide_after: float) -> void:
	label.visible = true
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2.ONE * 2.2
	label.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_property(label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if hide_after > 0.0:
		tw.tween_interval(hide_after + 0.5)
		tw.tween_property(label, "modulate:a", 0.0, 0.25)


func _buzz() -> void:
	_buzz_marks.visible = true
	var tw := create_tween().set_loops(10)
	tw.tween_property(_buzz_marks, "position:x", 3.0, 0.03)
	tw.tween_property(_buzz_marks, "position:x", -3.0, 0.03)
	var pulse := create_tween().set_loops(6)
	pulse.tween_property(_phone_glow, "modulate:a", 1.0, 0.06)
	pulse.tween_property(_phone_glow, "modulate:a", 0.35, 0.06)
	get_tree().create_timer(0.75).timeout.connect(func() -> void:
		if is_instance_valid(_buzz_marks):
			_buzz_marks.visible = false)


func _start_zzz() -> void:
	for i in _zzz.size():
		var z: Label = _zzz[i]
		var home := Vector2(122 + i * 20, 100 - i * 8)
		z.visible = true
		z.position = home
		z.modulate.a = 0.0
		var tw := create_tween().set_loops()
		tw.tween_interval(0.45 * i)
		tw.tween_callback(z.set_position.bind(home))
		tw.tween_property(z, "modulate:a", 1.0, 0.3)
		tw.parallel().tween_property(z, "position:y", home.y - 48.0, 1.4)
		tw.tween_property(z, "modulate:a", 0.0, 0.4)


func _stop_zzz() -> void:
	for z in _zzz:
		z.visible = false


func _typing_indicator(tint: Color, dur: float) -> bool:
	var row := _bubble_shell(tint)
	var dots := _lbl("...", 18, CREAM)
	row.get_child(0).add_child(dots)
	_chat.add_child(row)
	var tw := create_tween().set_loops()
	tw.tween_property(dots, "visible_characters", 3, 0.5).from(0)
	var ok := await _wait(dur)
	tw.kill()
	row.queue_free()
	return ok


func _add_bubble(who: String, text: String, tint: Color) -> void:
	var row := _bubble_shell(tint)
	var column: VBoxContainer = row.get_child(0)
	column.add_child(_lbl(who, 10, tint))
	var body := _lbl(text, 14, CREAM)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(262, 0)
	column.add_child(body)
	_chat.add_child(row)
	row.modulate.a = 0.0
	row.scale = Vector2.ONE * 0.6
	await get_tree().process_frame
	if not is_instance_valid(row):
		return
	row.pivot_offset = Vector2(0, row.size.y * 0.5)
	var tw := create_tween().set_parallel()
	tw.tween_property(row, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(row, "modulate:a", 1.0, 0.12)


func _bubble_shell(tint: Color) -> PanelContainer:
	var row := PanelContainer.new()
	row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	row.add_theme_stylebox_override("panel", _box(Color("#22264F"), tint, 3, 9))
	row.add_child(VBoxContainer.new())
	return row


# ======================================================================== BUILDERS
func _build_world() -> void:
	_world = Node2D.new()
	add_child(_world)

	# far layer: backdrop, twinkling sky and fireworks (moves slower than the camera)
	_sky_layer = Node2D.new()
	_world.add_child(_sky_layer)
	var back := ColorRect.new()
	back.color = NAVY
	back.position = Vector2(-3600, -2400)
	back.size = Vector2(8400, 4800)
	_sky_layer.add_child(back)
	for i in [-1, 0, 1]:
		var sky := AnimatedSprite2D.new()
		sky.sprite_frames = SKY_FRAMES
		sky.centered = false
		sky.position = Vector2(i * W, 0)
		_sky_layer.add_child(sky)
		sky.play(&"default")
	var fx := Node2D.new()
	fx.set_script(SceneryFX)
	_sky_layer.add_child(fx)

	for i in [-1, 0, 1]:
		var city := AnimatedSprite2D.new()
		city.sprite_frames = CITY_FRAMES
		city.centered = false
		city.position = Vector2(i * W, 300)
		_world.add_child(city)
		city.play(&"default")

	_house = Sprite2D.new()
	_house.texture = HOUSE_TEX
	_house.centered = false
	_house.position = HOUSE_POS
	_world.add_child(_house)
	_door = Sprite2D.new()
	_door.texture = DOOR_TEX
	_door.centered = false
	_door.position = HOUSE_POS + Vector2(76, 196)
	_world.add_child(_door)

	for i in [-1, 0, 1]:
		var road := Sprite2D.new()
		road.texture = ROAD_TEX
		road.centered = false
		road.position = Vector2(i * W, 540)
		_world.add_child(road)

	# warm light spilling from his window, the open doorway and the church's rose window
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_window_glow = _glow_sprite(WINDOW_C, 3.0, GOLD, additive)
	_window_glow.modulate.a = 0.35
	_door_glow = _glow_sprite(DOORWAY + Vector2(0, -36), 2.4, GOLD, additive)
	_door_glow.modulate.a = 0.0
	_bell_glow = _glow_sprite(CHURCH_WINDOW, 1.3, Color("#FFB347"), additive)
	_bell_glow.modulate.a = 0.12

	# a silhouette that fits inside the window pane (used only in the extreme close-up)
	_silhouette = Node2D.new()
	_silhouette.visible = false
	_silhouette.z_index = 10
	var head := Polygon2D.new()
	head.polygon = _circle_points(Vector2(0, -22), 6.0, 14)
	head.color = Color("#1B0D18")
	var hair := Polygon2D.new()
	hair.polygon = PackedVector2Array([Vector2(-7, -22), Vector2(-6, -27), Vector2(-2, -29), Vector2(1, -28), Vector2(5, -29), Vector2(7, -24), Vector2(7, -21), Vector2(0, -24)])
	hair.color = Color("#1B0D18")
	var shoulders := Polygon2D.new()
	shoulders.polygon = PackedVector2Array([Vector2(-12, 0), Vector2(-10, -12), Vector2(-4, -16), Vector2(4, -16), Vector2(10, -12), Vector2(12, 0)])
	shoulders.color = Color("#1B0D18")
	_silhouette.add_child(head)
	_silhouette.add_child(hair)
	_silhouette.add_child(shoulders)
	_world.add_child(_silhouette)

	# the runner (same sprite sheet as the game), feet at the node origin
	var frames := SpriteFrames.new()
	frames.add_animation(&"run")
	frames.set_animation_speed(&"run", 15.0)
	frames.set_animation_loop(&"run", true)
	for i in 4:
		var f := AtlasTexture.new()
		f.atlas = RUNNER_SHEET
		f.region = Rect2(i * 48, 0, 48, 48)
		frames.add_frame(&"run", f)
	_gabi = AnimatedSprite2D.new()
	_gabi.sprite_frames = frames
	_gabi.centered = false
	_gabi.offset = Vector2(-24, -48)
	_gabi.visible = false
	_gabi.z_index = 1
	_world.add_child(_gabi)
	_dust = CPUParticles2D.new()
	_dust.emitting = false
	_dust.amount = 18
	_dust.lifetime = 0.45
	_dust.direction = Vector2(-1, -0.35)
	_dust.spread = 25.0
	_dust.initial_velocity_min = 40.0
	_dust.initial_velocity_max = 90.0
	_dust.gravity = Vector2(0, 40)
	_dust.scale_amount_min = 3.0
	_dust.scale_amount_max = 5.0
	_dust.color = Color("#9A9AAE")
	_dust.position = Vector2(-8, -2)
	_gabi.add_child(_dust)

	_cam = Camera2D.new()
	_cam.position = WORLD_CENTER
	_cam.ignore_rotation = false
	add_child(_cam)
	_cam.make_current()


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 10
	add_child(_ui)
	var vignette := ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vshader := Shader.new()
	vshader.code = "shader_type canvas_item;\nvoid fragment(){ float d = length(UV - 0.5); COLOR = vec4(0.02, 0.01, 0.06, smoothstep(0.38, 0.95, d) * 0.62); }"
	var vmat := ShaderMaterial.new()
	vmat.shader = vshader
	vignette.material = vmat
	_ui.add_child(vignette)
	# animated film grain over everything
	var grain := ColorRect.new()
	grain.set_anchors_preset(Control.PRESET_FULL_RECT)
	grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gshader := Shader.new()
	gshader.code = "shader_type canvas_item;\nfloat rnd(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }\nvoid fragment(){ float n = rnd(floor(FRAGCOORD.xy / 2.0) + floor(TIME * 24.0)); COLOR = vec4(vec3(n), 0.055); }"
	var gmat := ShaderMaterial.new()
	gmat.shader = gshader
	grain.material = gmat
	_ui.add_child(grain)

	_bar_top = ColorRect.new()
	_bar_top.color = Color.BLACK
	_bar_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_bar_top.offset_bottom = 0.0
	_bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_bar_top)
	_bar_bottom = ColorRect.new()
	_bar_bottom.color = Color.BLACK
	_bar_bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bar_bottom.offset_top = 0.0
	_bar_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_bar_bottom)

	_cap_top = _lbl("", 16, AMBER)
	_cap_top.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_cap_top.position = Vector2(44, 28)
	_ui.add_child(_cap_top)
	_cap_bottom = _lbl("", 16, CREAM)
	_cap_bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_cap_bottom.offset_top = -BAR_HEIGHT
	_cap_bottom.offset_bottom = 0.0
	_cap_bottom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cap_bottom.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ui.add_child(_cap_bottom)


func _build_page() -> void:
	_page_layer = CanvasLayer.new()
	_page_layer.layer = 5
	_page_layer.visible = false
	add_child(_page_layer)

	_page_bg = ColorRect.new()
	_page_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page_bg.color = Color("#0B0F2E")
	_page_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hshader := Shader.new()
	hshader.code = "shader_type canvas_item;\nvoid fragment(){ vec2 g = fract(FRAGCOORD.xy / 16.0) - 0.5; float r = mix(0.10, 0.40, UV.y); COLOR = mix(COLOR, vec4(0.17, 0.14, 0.34, 1.0), step(length(g), r)); }"
	var hmat := ShaderMaterial.new()
	hmat.shader = hshader
	_page_bg.material = hmat
	_page_layer.add_child(_page_bg)

	_page = Control.new()
	_page.size = Vector2(W, H)
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page_layer.add_child(_page)
	var vp := get_viewport().get_visible_rect().size
	_page.position = ((vp - Vector2(W, H)) * 0.5).floor()

	_build_panel_a()
	_build_panel_b()
	_build_panel_c()

	# comic lettering that overlaps the panel borders
	_bzzt = _lbl("BZZT!", 44, GOLD, 14, INK)
	_bzzt.position = Vector2(452, 60)
	_bzzt.rotation = -0.16
	_bzzt.size = Vector2(190, 52)
	_bzzt.visible = false
	_page.add_child(_bzzt)
	_shout = _make_shout_bubble()
	_shout.visible = false
	_page.add_child(_shout)


func _build_panel_a() -> void:
	_panel_a = _make_panel(Rect2(24, 24, 640, 300), Color("#141026"))
	var inner: Control = _panel_a.get_node("Inner")
	# everything that should drift together lives in "Content"
	var content := Control.new()
	content.name = "Content"
	content.size = Vector2(640, 300)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(content)
	content.add_child(_tex(BEDROOM_TEX, Vector2(640, 300)))

	_phone_glow = TextureRect.new()
	_phone_glow.texture = _radial()
	_phone_glow.size = Vector2(200, 200)
	_phone_glow.position = Vector2(424, 188) - _phone_glow.size * 0.5
	_phone_glow.modulate = Color(0.62, 0.85, 1.0, 0.5)
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_phone_glow.material = additive
	_phone_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_phone_glow)

	# dust floating through the moonlight
	var motes := CPUParticles2D.new()
	motes.position = Vector2(400, 150)
	motes.amount = 26
	motes.lifetime = 6.0
	motes.preprocess = 6.0
	motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	motes.emission_rect_extents = Vector2(150, 90)
	motes.direction = Vector2(0.3, -1.0)
	motes.spread = 180.0
	motes.initial_velocity_min = 3.0
	motes.initial_velocity_max = 9.0
	motes.gravity = Vector2.ZERO
	motes.scale_amount_min = 1.5
	motes.scale_amount_max = 2.5
	motes.color = Color(0.85, 0.9, 1.0, 0.45)
	content.add_child(motes)

	_buzz_marks = Node2D.new()
	_buzz_marks.visible = false
	for side in [-1, 1]:
		for k in 2:
			var arc := Line2D.new()
			arc.width = 4.0
			arc.default_color = CREAM
			var x: float = 424.0 + side * (34.0 + k * 14.0)
			arc.points = PackedVector2Array([Vector2(x, 160), Vector2(x + side * 6.0, 188), Vector2(x, 216)])
			_buzz_marks.add_child(arc)
	content.add_child(_buzz_marks)

	for i in 3:
		var z := _lbl("Z" if i == 0 else "z", 28 - i * 6, CREAM, 8, INK)
		z.visible = false
		content.add_child(z)
		_zzz.append(z)

	var note := PanelContainer.new()
	note.add_theme_stylebox_override("panel", _box(AMBER, INK, 3, 8))
	var note_text := _lbl("4:21 AM.\nMASS STARTS AT 4:30.", 11, INK)
	note_text.add_theme_constant_override("line_spacing", 6)
	note.add_child(note_text)
	note.position = Vector2(14, 14)
	inner.add_child(note)
	_panel_a.visible = false


func _build_panel_b() -> void:
	_panel_b = _make_panel(Rect2(676, 24, 452, 600), Color("#0F1330"))
	var inner: Control = _panel_b.get_node("Inner")
	var body := Panel.new()
	body.position = Vector2(46, 18)
	body.size = Vector2(360, 564)
	body.add_theme_stylebox_override("panel", _box(Color("#050818"), Color("#59609E"), 5, 0))
	inner.add_child(body)
	var screen := Panel.new()
	screen.position = Vector2(60, 34)
	screen.size = Vector2(332, 532)
	screen.add_theme_stylebox_override("panel", _box(INK, Color("#000000"), 2, 0))
	inner.add_child(screen)

	var clock := _lbl("4:21", 10, CREAM)
	clock.position = Vector2(72, 44)
	inner.add_child(clock)
	var battery := ColorRect.new()
	battery.color = Color("#7BE0A0")
	battery.position = Vector2(346, 44)
	battery.size = Vector2(30, 11)
	inner.add_child(battery)

	var header := ColorRect.new()
	header.color = RED
	header.position = Vector2(60, 66)
	header.size = Vector2(332, 50)
	inner.add_child(header)
	var title := _lbl("PAMILYA", 14, CREAM, 0)
	title.position = Vector2(76, 74)
	inner.add_child(title)
	var members := _lbl("MAMA, PAPA, ATE, LOLA", 9, Color("#FFD9A0"))
	members.position = Vector2(76, 96)
	inner.add_child(members)
	var star := Polygon2D.new()
	star.polygon = _star_points(Vector2(364, 91), 13.0)
	star.color = GOLD
	inner.add_child(star)

	_chat = VBoxContainer.new()
	_chat.position = Vector2(72, 130)
	_chat.size = Vector2(310, 420)
	_chat.add_theme_constant_override("separation", 8)
	inner.add_child(_chat)

	# reminder banner that slides in over the top of the phone
	_banner = PanelContainer.new()
	_banner.add_theme_stylebox_override("panel", _box(RED, CREAM, 3, 10))
	var banner_text := _lbl("! SIMBANG GABI  1/9\nSTARTS 4:30 AM", 13, CREAM)
	banner_text.add_theme_constant_override("line_spacing", 6)
	_banner.add_child(banner_text)
	_banner.position = Vector2(70, -110)
	_banner.custom_minimum_size = Vector2(312, 0)
	inner.add_child(_banner)
	_panel_b.visible = false


func _build_panel_c() -> void:
	_panel_c = _make_panel(Rect2(24, 336, 640, 288), Color("#14102E"))
	var inner: Control = _panel_c.get_node("Inner")
	_rays = SpeedLines.new()
	_rays.size = Vector2(640, 288)
	_rays.visible = false
	inner.add_child(_rays)
	_face_sleep = _tex(SLEEP_TEX, Vector2(640, 288))
	_face_sleep.modulate = Color(0.78, 0.84, 1.0)   # moonlit
	inner.add_child(_face_sleep)
	_face_shock = _tex(FACE_TEX, Vector2(640, 288))
	_face_shock.visible = false
	inner.add_child(_face_shock)
	_panel_c.visible = false


func _make_shout_bubble() -> Control:
	var holder := Control.new()
	holder.position = Vector2(404, 352)
	holder.size = Vector2(356, 100)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tail_outline := Polygon2D.new()
	tail_outline.polygon = PackedVector2Array([Vector2(34, 90), Vector2(124, 90), Vector2(-52, 166)])
	tail_outline.color = INK
	holder.add_child(tail_outline)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = holder.size
	panel.size = holder.size
	panel.add_theme_stylebox_override("panel", _box(CREAM, INK, 5, 0))
	var text := _lbl("LATE NA AKO!!", 26, RED, 0)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(text)
	holder.add_child(panel)
	var tail := Polygon2D.new()
	tail.polygon = PackedVector2Array([Vector2(44, 94), Vector2(112, 94), Vector2(-36, 154)])
	tail.color = CREAM
	holder.add_child(tail)
	return holder


func _build_overlays() -> void:
	var fx := CanvasLayer.new()
	fx.layer = 30
	add_child(fx)
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1, 1, 1, 0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.add_child(_flash_rect)
	_fade = ColorRect.new()
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.color = Color(0, 0, 0, 1)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.add_child(_fade)

	var skip_layer := CanvasLayer.new()
	skip_layer.layer = 40
	add_child(skip_layer)
	_skip_button = Button.new()
	_skip_button.text = "SKIP >>"
	_skip_button.focus_mode = Control.FOCUS_NONE
	_skip_button.custom_minimum_size = Vector2(170, 40)
	_skip_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_button.offset_left = -194.0
	_skip_button.offset_top = -62.0
	_skip_button.offset_right = -24.0
	_skip_button.offset_bottom = -22.0
	_skip_button.add_theme_font_override("font", PIXEL_FONT)
	_skip_button.add_theme_font_size_override("font_size", 14)
	_skip_button.add_theme_color_override("font_color", CREAM)
	_skip_button.add_theme_color_override("font_hover_color", Color("#FFF2C2"))
	_skip_button.add_theme_stylebox_override("normal", _box(Color(0.08, 0.06, 0.15, 0.78), AMBER, 2, 8))
	_skip_button.add_theme_stylebox_override("hover", _box(Color(0.17, 0.13, 0.3, 0.95), AMBER, 2, 8))
	_skip_button.add_theme_stylebox_override("pressed", _box(Color(0.3, 0.2, 0.1, 1.0), AMBER, 2, 8))
	_skip_button.pressed.connect(func() -> void: _finish(true))
	_setup_skip_audio()
	_skip_button.mouse_entered.connect(_play_select_sound)
	_skip_button.button_down.connect(_play_click_sound)
	skip_layer.add_child(_skip_button)
	_skip_hint = _lbl("ESC / ENTER = SKIP.   OR PRESS AGAIN TO SKIP", 9, CREAM, 6, INK)
	_skip_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_hint.offset_left = -520.0
	_skip_hint.offset_right = -24.0
	_skip_hint.offset_top = -92.0
	_skip_hint.offset_bottom = -70.0
	_skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_skip_hint.modulate.a = 0.0
	skip_layer.add_child(_skip_hint)


func _build_audio() -> void:
	_sfx_root = Node.new()
	add_child(_sfx_root)
	var town := TOWN_MUSIC.duplicate() as AudioStreamOggVorbis
	town.loop = true
	_music = AudioStreamPlayer.new()
	_music.stream = town
	_music.bus = _bus(&"Music")
	add_child(_music)


# ======================================================================== INPUT / SKIP
func _input(event: InputEvent) -> void:
	if _finished:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if key == KEY_ESCAPE or key == KEY_ENTER or key == KEY_KP_ENTER:
			_finish(true)
		else:
			_arm_skip()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not _skip_button.get_global_rect().has_point((event as InputEventMouseButton).position):
			_arm_skip()


# Space / click are the game's own controls, so they need a second press to skip.
func _arm_skip() -> void:
	if Time.get_ticks_msec() < _skip_armed_until:
		_finish(true)
		return
	_skip_armed_until = Time.get_ticks_msec() + 2400
	_skip_hint.modulate.a = 1.0
	create_tween().tween_property(_skip_hint, "modulate:a", 0.0, 0.5).set_delay(1.9)


func _finish(skipped: bool) -> void:
	if _finished:
		return
	_finished = true
	for sound: Node in _sfx_root.get_children():
		(sound as AudioStreamPlayer).stop()
	var out := create_tween().set_parallel()
	var dur: float = 0.35 if skipped else 0.7
	out.tween_property(_fade, "color:a", 1.0, dur)
	out.tween_property(_music, "volume_db", -60.0, dur)
	await out.finished
	await get_tree().create_timer(0.15).timeout
	var error := get_tree().change_scene_to_file(GAME_SCENE)
	if error != OK:
		push_error("Could not start the game: %s" % error_string(error))


# ======================================================================== HELPERS
func _wait(seconds: float) -> bool:
	await get_tree().create_timer(seconds).timeout
	return not _finished


func _lbl(text: String, font_size: int, color: Color = CREAM, outline: int = 0, outline_color: Color = INK) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", PIXEL_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if outline > 0:
		label.add_theme_constant_override("outline_size", outline)
		label.add_theme_color_override("font_outline_color", outline_color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _type(label: Label, chars_per_second: float) -> void:
	var count := label.text.length()
	label.visible_characters = 0
	label.set_meta(&"typed", 0)
	create_tween().tween_method(_type_step.bind(label), 0.0, float(count), float(count) / chars_per_second)


func _type_step(value: float, label: Label) -> void:
	if not is_instance_valid(label):
		return
	var shown := int(value)
	label.visible_characters = shown
	if shown != int(label.get_meta(&"typed", 0)):
		label.set_meta(&"typed", shown)
		if shown % 2 == 0:
			_sfx("type_tick", -24.0)


func _box(fill: Color, border: Color, border_width: int, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_content_margin_all(margin)
	return style


func _tex(texture: Texture2D, size: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.size = size
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


# One comic panel: a drop shadow, clipped "Inner" content, and a cream frame drawn on top.
func _make_panel(rect: Rect2, background: Color) -> Control:
	var holder := Control.new()
	holder.position = rect.position
	holder.size = rect.size
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shadow := ColorRect.new()
	shadow.color = Color(0, 0, 0, 0.5)
	shadow.position = Vector2(9, 9)
	shadow.size = rect.size
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(shadow)
	var inner := Control.new()
	inner.name = "Inner"
	inner.size = rect.size
	inner.clip_contents = true
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := ColorRect.new()
	fill.color = background
	fill.size = rect.size
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(fill)
	holder.add_child(inner)
	var frame := Panel.new()
	frame.size = rect.size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.border_color = CREAM
	style.set_border_width_all(6)
	frame.add_theme_stylebox_override("panel", style)
	holder.add_child(frame)
	_page.add_child(holder)
	return holder


func _radial(texture_size: int = 256) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = texture_size
	texture.height = texture_size
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture


func _glow_sprite(at: Vector2, size_scale: float, color: Color, material: Material) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = _radial()
	sprite.position = at
	sprite.scale = Vector2.ONE * size_scale * 0.35
	sprite.modulate = Color(color.r, color.g, color.b, 0.8)
	sprite.material = material
	_world.add_child(sprite)
	return sprite


func _circle_points(center: Vector2, radius: float, count: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in count:
		var a := TAU * float(i) / count
		points.append(center + Vector2(cos(a), sin(a)) * radius)
	return points


func _star_points(center: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + float(i) * PI / 5.0
		var r: float = radius if i % 2 == 0 else radius * 0.45
		points.append(center + Vector2(cos(a), sin(a)) * r)
	return points


func _flash(delay: float, fade_out: float) -> void:
	var tw := create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_property(_flash_rect, "color:a", 0.95, 0.03)
	tw.tween_property(_flash_rect, "color:a", 0.0, fade_out)


func _shake(node: Control, amount: float, dur: float) -> void:
	var base: Vector2 = node.position
	var steps := maxi(2, int(dur / 0.03))
	var tw := create_tween()
	for i in steps:
		var falloff := 1.0 - float(i) / steps
		tw.tween_property(node, "position", base + Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * amount * falloff, 0.03)
	tw.tween_property(node, "position", base, 0.03)


func _shake_camera(amount: float, dur: float) -> void:
	var steps := maxi(2, int(dur / 0.03))
	var tw := create_tween()
	for i in steps:
		var falloff := 1.0 - float(i) / steps
		tw.tween_property(_cam, "offset", Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * amount * falloff, 0.03)
	tw.tween_property(_cam, "offset", Vector2.ZERO, 0.03)


func _bus(bus_name: StringName) -> StringName:
	return bus_name if AudioServer.get_bus_index(bus_name) != -1 else &"Master"


func _sfx(sound: String, volume_db: float = -6.0, pitch: float = 1.0) -> void:
	var path: String = sound if sound.begins_with("res://") else "res://intro/audio/%s.wav" % sound
	if not _sfx_cache.has(path):
		_sfx_cache[path] = load(path)
	var player := AudioStreamPlayer.new()
	player.stream = _sfx_cache[path]
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.bus = _bus(&"SFX")
	_sfx_root.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func _setup_skip_audio() -> void:
	_select_audio_player = AudioStreamPlayer.new()
	_select_audio_player.stream = SELECT_AUDIO
	_select_audio_player.volume_db = UI_AUDIO_VOLUME_DB
	_select_audio_player.bus = _bus(&"SFX")
	add_child(_select_audio_player)

	_click_audio_player = AudioStreamPlayer.new()
	_click_audio_player.stream = CLICK_AUDIO
	_click_audio_player.volume_db = UI_AUDIO_VOLUME_DB
	_click_audio_player.bus = _bus(&"SFX")
	add_child(_click_audio_player)


func _play_select_sound() -> void:
	if _select_audio_player == null or not _select_audio_player.is_inside_tree():
		return
	_select_audio_player.stop()
	_select_audio_player.play()


func _play_click_sound() -> void:
	if _click_audio_player == null or not _click_audio_player.is_inside_tree():
		return
	_click_audio_player.stop()
	_click_audio_player.play()
