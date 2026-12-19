extends Control

const GAME_SCENE: String = "res://art_pack/game.tscn"
const INTRO_SCENE: String = "res://intro/intro_cutscene.tscn"
const LEADERBOARD_STORE = preload("res://scripts/leaderboard_store.gd")
const PIXEL_FONT = preload("res://assets/fonts/PressStart2P-Regular.ttf")
const SELECT_AUDIO: AudioStream = preload("res://assets/audio/select.mp3")
const CLICK_AUDIO: AudioStream = preload("res://assets/audio/click.mp3")
const START_MUSIC: AudioStreamOggVorbis = preload("res://assets/music/start.ogg")
const UI_AUDIO_VOLUME_DB: float = -10.0
const START_MUSIC_VOLUME_DB: float = -6.0
const AUDIO_SETTINGS_PATH: String = "user://audio_settings.cfg"
const GUIDE_TEXT_COLOR := Color("#F5F0D8")
const GUIDE_ACCENT_COLOR := Color("#E89F25")
const DEFAULT_PLAYER_NAME: String = "PLAYER"
const POWERUP_ITEMS := [
	{
		"title": "Lola's Blessing:",
		"description": "Grants a one-time use protective shield for 7 seconds."
	},
	{
		"title": "Puto Bumbong (Purple Bamboo Rice Cake):",
		"description": "Triggers a 4-second speed burst and invulnerability dash that rapidly increases score, leaves a purple muscovado & coconut trail, and smashes right through light obstacles."
	},
	{
		"title": "Parol:",
		"description": "Activates a 2x score multiplier for 5 seconds."
	},
	{
		"title": "Bibingka Magnet:",
		"description": "Pulls nearby coins toward the player for 10 seconds."
	},
]
const OBSTACLE_LAYERS := [
	{
		"title": "BOTTOM LAYER (STREET LEVEL):",
		"items": [
			"White mini jeeps (modern PUJs)",
			"Traditional jeepneys",
			"Pedestrians / churchgoers",
			"Askals (stray dogs)",
		]
	},
	{
		"title": "MIDDLE LAYER (MID-AIR / CHEST-TO-HEAD HEIGHT):",
		"items": [
			"Street vendor umbrellas",
			"Hanging clotheslines",
		]
	},
	{
		"title": "TOP LAYER (OVERHEAD / SKY):",
		"items": [
			"Birds",
			"Traffic lights",
		]
	},
]

@onready var best_distance_label: Label = $CanvasLayer/MenuUI/StartLayout/MenuPanel/MenuLayout/DistanceStat/BestDistance
@onready var start_button: Button = $CanvasLayer/MenuUI/StartLayout/MenuPanel/MenuLayout/StartButton
@onready var start_pointer: Node2D = $CanvasLayer/MenuUI/StartPointer
@onready var how_to_play_button: Button = $CanvasLayer/MenuUI/StartLayout/MenuPanel/MenuLayout/HowToPlayButton
@onready var player_name_input: LineEdit = $CanvasLayer/MenuUI/StartLayout/MenuPanel/MenuLayout/PlayerNameInput
@onready var leaderboard_rows: VBoxContainer = $CanvasLayer/MenuUI/StartLayout/LeaderboardPanel/LeaderboardLayout/LeaderboardRows
@onready var guide_overlay: Control = $CanvasLayer/GuideOverlay
@onready var controls_tab: Button = $CanvasLayer/GuideOverlay/GuidePanel/GuideLayout/GuideTabs/ControlsTab
@onready var powerups_tab: Button = $CanvasLayer/GuideOverlay/GuidePanel/GuideLayout/GuideTabs/PowerupsTab
@onready var obstacles_tab: Button = $CanvasLayer/GuideOverlay/GuidePanel/GuideLayout/GuideTabs/ObstaclesTab
@onready var controls_page: VBoxContainer = $CanvasLayer/GuideOverlay/GuidePanel/GuideLayout/GuideScroll/GuideContent/ControlsPage
@onready var powerups_page: VBoxContainer = $CanvasLayer/GuideOverlay/GuidePanel/GuideLayout/GuideScroll/GuideContent/PowerupsPage
@onready var obstacles_page: VBoxContainer = $CanvasLayer/GuideOverlay/GuidePanel/GuideLayout/GuideScroll/GuideContent/ObstaclesPage
@onready var guide_scroll: ScrollContainer = $CanvasLayer/GuideOverlay/GuidePanel/GuideLayout/GuideScroll

var _select_audio_player: AudioStreamPlayer
var _click_audio_player: AudioStreamPlayer
var _start_music_player: AudioStreamPlayer
var _options_button: Button
var _options_overlay: ColorRect
var _music_value_label: Label
var _sfx_value_label: Label


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("#0c1029"))
	_ensure_audio_buses()
	_setup_ui_audio()
	_setup_options_menu()
	player_name_input.text = LEADERBOARD_STORE.get_last_player_name()
	_refresh_menu_stats()
	_build_guide_pages()

	await get_tree().process_frame
	var button_rect: Rect2 = start_button.get_global_rect()
	var pointer_target := Vector2(button_rect.end.x - 70.0, button_rect.position.y + 10.0)
	var pointer_start := pointer_target + Vector2(50.0, 95.0)
	start_pointer.position = pointer_start
	_animate_start_pointer(pointer_start, pointer_target)


func _on_start_pressed() -> void:
	var player_name := LEADERBOARD_STORE.normalize_name(player_name_input.text)
	if player_name.is_empty():
		player_name = DEFAULT_PLAYER_NAME
	player_name_input.text = player_name
	LEADERBOARD_STORE.save_last_player_name(player_name)
	_refresh_menu_stats()
	player_name_input.release_focus()
	Input.action_release(&"ui_accept")

	# START always plays the (skippable) intro. The game's RETRY button reloads the game scene
	# directly, so retries never replay it.
	var error := get_tree().change_scene_to_file(INTRO_SCENE)
	if error != OK:
		push_error("Could not load the intro: %s" % error_string(error))


func _on_player_name_changed(new_text: String) -> void:
	var normalized_name := LEADERBOARD_STORE.normalize_name(new_text)
	if normalized_name != new_text:
		var caret_column: int = player_name_input.caret_column
		player_name_input.text = normalized_name
		player_name_input.caret_column = mini(caret_column, normalized_name.length())
		_refresh_menu_stats()
		return
	_refresh_menu_stats()


func _on_player_name_text_submitted(_submitted_text: String) -> void:
	player_name_input.accept_event()
	Input.action_release(&"ui_accept")


func _on_how_to_play_pressed() -> void:
	_show_guide_page(controls_page, controls_tab)
	start_pointer.hide()
	guide_overlay.show()
	controls_tab.grab_focus()


func _on_guide_close_pressed() -> void:
	guide_overlay.hide()
	start_pointer.show()
	how_to_play_button.grab_focus()


func _on_controls_tab_pressed() -> void:
	_show_guide_page(controls_page, controls_tab)


func _on_powerups_tab_pressed() -> void:
	_show_guide_page(powerups_page, powerups_tab)


func _on_obstacles_tab_pressed() -> void:
	_show_guide_page(obstacles_page, obstacles_tab)


func _show_guide_page(page: VBoxContainer, tab: Button) -> void:
	controls_page.hide()
	powerups_page.hide()
	obstacles_page.hide()
	page.show()
	tab.button_pressed = true
	guide_scroll.scroll_vertical = 0
	guide_scroll.scroll_horizontal = 0


func _refresh_menu_stats() -> void:
	var player_name := LEADERBOARD_STORE.normalize_name(player_name_input.text)
	var data: Dictionary = LEADERBOARD_STORE.load_data()
	var player_best: int = LEADERBOARD_STORE.personal_best_from_data(data, player_name)
	if player_name.is_empty():
		var top_score: Array[Dictionary] = LEADERBOARD_STORE.top_scores_from_data(data, 1)
		if not top_score.is_empty():
			player_best = int(top_score[0]["score"])
	best_distance_label.text = "%dm" % player_best

	var top_records: Array[Dictionary] = LEADERBOARD_STORE.top_scores_from_data(data, 5)
	for index in range(leaderboard_rows.get_child_count()):
		var row := leaderboard_rows.get_child(index) as Label
		var highlighted: bool = index == 0
		if index < top_records.size():
			var record: Dictionary = top_records[index]
			var record_name: String = str(record["name"])
			row.text = "#%d  %s  %dm" % [index + 1, record_name, int(record["score"])]
			highlighted = highlighted or (not player_name.is_empty() and record_name == player_name)
		else:
			row.text = "#%d  ---  0m" % (index + 1)
		var color: Color = GUIDE_ACCENT_COLOR if highlighted else GUIDE_TEXT_COLOR
		row.add_theme_color_override("font_color", color)


func _build_guide_pages() -> void:
	_add_guide_text(
		controls_page,
		"HOVER UP:",
		"Hold SPACE / Left Click / Tap to rise via caffeine-fueled jitters."
	)
	_add_guide_separator(controls_page)
	_add_guide_text(
		controls_page,
		"DESCEND:",
		"Release input to drop back down."
	)

	for index in POWERUP_ITEMS.size():
		var powerup: Dictionary = POWERUP_ITEMS[index]
		var row := powerups_page.get_child(index) as HBoxContainer
		_set_guide_item_row(
			row,
			str(powerup["title"]),
			str(powerup["description"]),
			GUIDE_ACCENT_COLOR
		)

	var obstacle_child_index := 0
	var system_title := obstacles_page.get_child(obstacle_child_index) as Label
	_set_guide_section(system_title, "3-LAYER OBSTACLE SYSTEM")
	obstacle_child_index += 1
	for layer in OBSTACLE_LAYERS:
		var layer_title := obstacles_page.get_child(obstacle_child_index) as Label
		_set_guide_section(layer_title, str(layer["title"]))
		obstacle_child_index += 1
		for obstacle: String in layer["items"]:
			var row := obstacles_page.get_child(obstacle_child_index) as HBoxContainer
			_set_guide_item_row(row, obstacle, "", GUIDE_TEXT_COLOR)
			obstacle_child_index += 1


func _add_guide_text(page: VBoxContainer, title: String, description: String) -> void:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(row)

	var text_column := VBoxContainer.new()
	text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_column.add_theme_constant_override("separation", 6)
	text_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text_column)

	var title_label := Label.new()
	title_label.text = title
	title_label.add_theme_font_override("font", PIXEL_FONT)
	title_label.add_theme_font_size_override("font_size", 18)
	title_label.add_theme_color_override("font_color", GUIDE_ACCENT_COLOR)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_column.add_child(title_label)

	if description.is_empty():
		return

	var description_label := Label.new()
	description_label.text = description
	description_label.add_theme_font_override("font", PIXEL_FONT)
	description_label.add_theme_font_size_override("font_size", 16)
	description_label.add_theme_color_override("font_color", GUIDE_TEXT_COLOR)
	description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	description_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_column.add_child(description_label)


func _set_guide_item_row(row: HBoxContainer, title: String, description: String, title_color: Color) -> void:
	var title_label := row.get_node("TextColumn/TitleLabel") as Label
	title_label.text = title
	title_label.add_theme_color_override("font_color", title_color)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var description_label := row.get_node("TextColumn/DescriptionLabel") as Label
	description_label.text = description
	description_label.visible = not description.is_empty()
	description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _set_guide_section(section: Label, text: String) -> void:
	section.text = text
	section.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _add_guide_separator(page: VBoxContainer) -> void:
	var separator := ColorRect.new()
	separator.custom_minimum_size = Vector2(0, 2)
	separator.color = Color(0.909804, 0.623529, 0.145098, 0.35)
	separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(separator)


func _animate_start_pointer(pointer_start: Vector2, pointer_target: Vector2) -> void:
	var point_tween := create_tween().set_loops()
	point_tween.tween_property(
		start_pointer, "position", pointer_target, 0.55
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	point_tween.tween_interval(0.2)
	point_tween.tween_property(
		start_pointer, "position", pointer_start, 0.5
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	point_tween.tween_interval(0.3)


func _setup_ui_audio() -> void:
	_select_audio_player = AudioStreamPlayer.new()
	_select_audio_player.stream = SELECT_AUDIO
	_select_audio_player.volume_db = UI_AUDIO_VOLUME_DB
	_select_audio_player.bus = &"SFX"
	add_child(_select_audio_player)

	_click_audio_player = AudioStreamPlayer.new()
	_click_audio_player.stream = CLICK_AUDIO
	_click_audio_player.volume_db = UI_AUDIO_VOLUME_DB
	_click_audio_player.bus = &"SFX"
	add_child(_click_audio_player)

	var start_music := START_MUSIC.duplicate() as AudioStreamOggVorbis
	start_music.loop = true
	_start_music_player = AudioStreamPlayer.new()
	_start_music_player.stream = start_music
	_start_music_player.volume_db = START_MUSIC_VOLUME_DB
	_start_music_player.bus = &"Music"
	add_child(_start_music_player)
	_start_music_player.play()

	_connect_button_audio(start_button)
	_connect_button_audio(how_to_play_button)
	_connect_button_audio_recursive(guide_overlay)


func _connect_button_audio_recursive(node: Node) -> void:
	if node is Button:
		_connect_button_audio(node as Button)
	for child in node.get_children():
		_connect_button_audio_recursive(child)


func _connect_button_audio(button: Button) -> void:
	if button == null:
		return
	if not button.mouse_entered.is_connected(_play_select_sound):
		button.mouse_entered.connect(_play_select_sound)
	if not button.pressed.is_connected(_play_click_sound):
		button.pressed.connect(_play_click_sound)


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


func _ensure_audio_buses() -> void:
	for bus_name: StringName in [&"Music", &"SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx: int = AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, &"Master")

	var config := ConfigFile.new()
	var music_vol: float = 1.0
	var sfx_vol: float = 1.0
	if config.load(AUDIO_SETTINGS_PATH) == OK:
		music_vol = clampf(float(config.get_value("audio", "music", 1.0)), 0.0, 1.0)
		sfx_vol = clampf(float(config.get_value("audio", "sfx", 1.0)), 0.0, 1.0)
	_apply_bus_volume(&"Music", music_vol)
	_apply_bus_volume(&"SFX", sfx_vol)


func _apply_bus_volume(bus_name: StringName, linear_val: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, linear_val <= 0.001)
	if linear_val > 0.001:
		AudioServer.set_bus_volume_db(idx, linear_to_db(linear_val))


func _save_audio_setting(key: String, linear_val: float) -> void:
	var config := ConfigFile.new()
	config.load(AUDIO_SETTINGS_PATH)
	config.set_value("audio", key, linear_val)
	config.save(AUDIO_SETTINGS_PATH)


func _setup_options_menu() -> void:
	var menu_layout: Node = how_to_play_button.get_parent()
	_options_button = Button.new()
	_options_button.text = "OPTIONS"
	_options_button.custom_minimum_size = how_to_play_button.custom_minimum_size
	_options_button.size_flags_horizontal = how_to_play_button.size_flags_horizontal
	_options_button.add_theme_font_override("font", PIXEL_FONT)
	_options_button.add_theme_font_size_override("font_size", 14)
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
		var sb: StyleBox = how_to_play_button.get_theme_stylebox(state)
		if sb:
			_options_button.add_theme_stylebox_override(state, sb)
	for color_name: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		if how_to_play_button.has_theme_color(color_name):
			_options_button.add_theme_color_override(color_name, how_to_play_button.get_theme_color(color_name))
	menu_layout.add_child(_options_button)
	menu_layout.move_child(_options_button, how_to_play_button.get_index() + 1)
	_connect_button_audio(_options_button)
	_options_button.pressed.connect(_on_options_pressed)

	_options_overlay = ColorRect.new()
	_options_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_options_overlay.color = Color(0.05, 0.03, 0.1, 0.78)
	_options_overlay.hide()
	$CanvasLayer.add_child(_options_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_options_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 260)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#1b102d")
	style.border_color = GUIDE_ACCENT_COLOR
	style.set_border_width_all(3)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "OPTIONS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", PIXEL_FONT)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", GUIDE_ACCENT_COLOR)
	vbox.add_child(title)

	var music_idx: int = AudioServer.get_bus_index(&"Music")
	var music_init: float = 0.0 if (music_idx == -1 or AudioServer.is_bus_mute(music_idx)) else db_to_linear(AudioServer.get_bus_volume_db(music_idx))
	_music_value_label = _add_volume_row(vbox, "MUSIC VOLUME", music_init, _on_music_volume_changed)

	var sfx_idx: int = AudioServer.get_bus_index(&"SFX")
	var sfx_init: float = 0.0 if (sfx_idx == -1 or AudioServer.is_bus_mute(sfx_idx)) else db_to_linear(AudioServer.get_bus_volume_db(sfx_idx))
	_sfx_value_label = _add_volume_row(vbox, "SFX VOLUME", sfx_init, _on_sfx_volume_changed)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(140, 40)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.add_theme_font_override("font", PIXEL_FONT)
	close_btn.add_theme_font_size_override("font_size", 14)
	_connect_button_audio(close_btn)
	close_btn.pressed.connect(func() -> void: _options_overlay.hide())
	vbox.add_child(close_btn)


func _add_volume_row(parent: VBoxContainer, label_text: String, initial_val: float, on_changed: Callable) -> Label:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)

	var header := HBoxContainer.new()
	row.add_child(header)

	var name_lbl := Label.new()
	name_lbl.text = label_text
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_font_override("font", PIXEL_FONT)
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", GUIDE_TEXT_COLOR)
	header.add_child(name_lbl)

	var val_lbl := Label.new()
	val_lbl.text = "%d%%" % int(round(initial_val * 100.0))
	val_lbl.add_theme_font_override("font", PIXEL_FONT)
	val_lbl.add_theme_font_size_override("font_size", 12)
	val_lbl.add_theme_color_override("font_color", GUIDE_ACCENT_COLOR)
	header.add_child(val_lbl)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = clampf(initial_val, 0.0, 1.0)
	slider.value_changed.connect(on_changed)
	row.add_child(slider)

	return val_lbl


func _on_options_pressed() -> void:
	if _options_overlay:
		_options_overlay.show()


func _on_music_volume_changed(value: float) -> void:
	_apply_bus_volume(&"Music", value)
	_save_audio_setting("music", value)
	if _music_value_label:
		_music_value_label.text = "%d%%" % int(round(value * 100.0))


func _on_sfx_volume_changed(value: float) -> void:
	_apply_bus_volume(&"SFX", value)
	_save_audio_setting("sfx", value)
	if _sfx_value_label:
		_sfx_value_label.text = "%d%%" % int(round(value * 100.0))
