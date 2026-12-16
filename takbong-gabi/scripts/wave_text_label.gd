extends Label

const WAVE_AMPLITUDE: float = 3.0
const WAVE_SPEED: float = 5.0
const CHARACTER_PHASE: float = 0.65

@export var wave_vertical_offset: float = 0.0

var _glyph_row: HBoxContainer
var _glyph_labels: Array[Label] = []
var _wave_time: float = 0.0
var _rendered_text: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	self_modulate = Color(1.0, 1.0, 1.0, 0.0)

	_glyph_row = HBoxContainer.new()
	_glyph_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glyph_row.offset_top = wave_vertical_offset
	_glyph_row.offset_bottom = wave_vertical_offset
	match horizontal_alignment:
		HORIZONTAL_ALIGNMENT_CENTER:
			_glyph_row.alignment = BoxContainer.ALIGNMENT_CENTER
		HORIZONTAL_ALIGNMENT_RIGHT:
			_glyph_row.alignment = BoxContainer.ALIGNMENT_END
		_:
			_glyph_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	_glyph_row.add_theme_constant_override("separation", 0)
	_glyph_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glyph_row)

	if label_settings == null or label_settings.font == null:
		push_error("WaveTextLabel requires LabelSettings with a font: %s" % get_path())
		set_process(false)
		return
	_rebuild_glyphs()


func _process(delta: float) -> void:
	if text != _rendered_text:
		_rebuild_glyphs()

	_wave_time += delta
	for index in _glyph_labels.size():
		var phase: float = _wave_time * WAVE_SPEED - float(index) * CHARACTER_PHASE
		var glyph_position: Vector2 = _glyph_labels[index].position
		glyph_position.y = sin(phase) * WAVE_AMPLITUDE
		_glyph_labels[index].position = glyph_position


func _rebuild_glyphs() -> void:
	_rendered_text = text
	for child in _glyph_row.get_children():
		_glyph_row.remove_child(child)
		child.free()
	_glyph_labels.clear()

	var font: Font = label_settings.font
	var font_size: int = label_settings.font_size
	for index in text.length():
		var character: String = text.substr(index, 1)
		var glyph_size: Vector2 = font.get_string_size(
			character, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size
		)
		var cell := Control.new()
		cell.custom_minimum_size = Vector2(glyph_size.x, 0.0)
		cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_glyph_row.add_child(cell)

		var glyph := Label.new()
		glyph.text = character
		glyph.label_settings = label_settings
		glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(glyph)
		_glyph_labels.append(glyph)
