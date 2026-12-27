extends Control

const Look := preload("look.gd")
const HEMS := [
	[Vector2(86, 78), Vector2(50, 96), Vector2(14, 78)],
	[Vector2(86, 94), Vector2(50, 72), Vector2(14, 94)],
	[Vector2(86, 86), Vector2(14, 86)],
	[Vector2(86, 70), Vector2(72, 90), Vector2(28, 90), Vector2(14, 70)],
	[Vector2(86, 68), Vector2(14, 96)],
	[Vector2(86, 92), Vector2(68, 76), Vector2(50, 96), Vector2(32, 76), Vector2(14, 92)]]
var form: int
var dye: Color
var tag: String
var _cloth: TextureRect

func _init(data: Dictionary, text: String, side: int) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(side, side)
	size_flags_vertical = SIZE_SHRINK_CENTER
	size_flags_horizontal = SIZE_SHRINK_CENTER
	_cloth = UI.image(null)
	_cloth.material = UI.shader("guild_flag")
	_cloth.material.set_shader_parameter("wind", 1.0 if side >= 180 else 0.0)
	_cloth.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_cloth)
	UI.cover(_cloth)
	style(data, text)

func style(data: Dictionary, text: String) -> void:
	var colors: Array = G.cfg.alliance.badge.colors
	var color = data.get("color", 0)
	dye = Color(colors[clampi(int(color), 0, colors.size() - 1)])
	form = clampi(int(data.get("form", 0)), 0, HEMS.size() - 1)
	tag = text.left(4)
	_cloth.texture = Look.texture("flag_%d" % form)
	_cloth.material.set_shader_parameter("dye", dye)
	queue_redraw()
	var letters := get_node_or_null("Lettering")
	if letters != null:
		letters.queue_redraw()

func _draw() -> void:
	if _cloth.texture == null:
		_draw_spare()

func _ready() -> void:
	var letters := Control.new()
	letters.name = "Lettering"
	add_child(letters)
	UI.cover(letters)
	letters.draw.connect(_lettering.bind(letters))
	resized.connect(letters.queue_redraw)

func _lettering(letters: Control) -> void:
	# 按实际像素取字号，大旗上才不发虚
	var k := size.x / 100.0
	var double := tag.length() > 2
	var fs := int((23 if double else 36 if tag.length() == 1 else 29) * k)
	var font := UI.title_font
	for i in (2 if double else 1):
		var center_y := ((38 + i * 23) if double else 46) * k
		var at := Vector2(19 * k, center_y + (font.get_ascent(fs) - font.get_descent(fs)) / 2.0)
		var word := tag.substr(i * 2, 2)
		letters.draw_string_outline(font, at + Vector2(0, k), word, HORIZONTAL_ALIGNMENT_CENTER, 62 * k, fs, maxi(2, int(3 * k)), Color("2c1a0c", 0.75))
		letters.draw_string(font, at, word, HORIZONTAL_ALIGNMENT_CENTER, 62 * k, fs, Color("f2d79c"))

func _draw_spare() -> void:
	draw_set_transform(Vector2.ZERO, 0, size / 100.0)
	var points := PackedVector2Array([Vector2(14, 10), Vector2(86, 10)] + HEMS[form])
	draw_colored_polygon(points, dye)
	points.append(points[0])
	draw_polyline(points, UI.INK, 4.0, true)
	draw_polyline(points, UI.BRONZE.lightened(0.24), 2.0, true)
	for x in [19, 79]:
		draw_rect(Rect2(x, 11, 2, 58), Color("5b30155a"))
	draw_line(Vector2(6, 9), Vector2(94, 9), UI.EDGE, 6, true)
	draw_line(Vector2(6, 8), Vector2(94, 8), UI.BRONZE, 2, true)
	for x in [6, 94]:
		draw_circle(Vector2(x, 9), 4, UI.BRONZE, true, -1, true)
