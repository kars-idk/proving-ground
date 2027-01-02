class_name Intro
extends CanvasLayer
# The opening card: the picture of the game and its greeting. Any tap or key goes on.

const COVER := preload("res://art/kiki/cover.jpg")
const WORDS := "zitnice beautiful citi\nkiki beautiful mane"

var _age := 0.0
var _root: Control


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var back := ColorRect.new()
	back.color = Color(0.04, 0.045, 0.055)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(back)
	var picture := TextureRect.new()
	picture.texture = COVER
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(picture)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_END
	column.offset_bottom = -40.0
	_root.add_child(column)
	column.add_child(_line("KIKI'S TRAIL", 96, Color(0.98, 0.82, 0.42)))
	column.add_child(_line(WORDS, 60, Color.WHITE))
	column.add_child(_line("tap to continue", 30, Color(1, 1, 1, 0.65)))
	_root.modulate.a = 0.0


func _line(text: String, size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", int(size * 0.22))
	return label


func _process(delta: float) -> void:
	_age += minf(delta, 0.05)
	_root.modulate.a = smoothstep(0.0, 0.6, _age)


func _input(event: InputEvent) -> void:
	var press: bool = (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey) and event.is_pressed()
	get_viewport().set_input_as_handled()
	if press and _age > 0.6:
		queue_free()
