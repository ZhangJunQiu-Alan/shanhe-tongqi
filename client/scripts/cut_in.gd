class_name CutIn extends Control
## 战法特写。每将每战首次出手为全屏：剪影撞入、刀光揭面、题字落印、画面裂开；再次出手为斜幅短版。

const KEYS := {
	"force": [Color(0.62, 0.085, 0.045), Color(0.96, 0.74, 0.42)],
	"mind": [Color(0.05, 0.2, 0.25), Color(0.93, 0.8, 0.55)],
	"heal": [Color(0.16, 0.22, 0.08), Color(0.95, 0.84, 0.56)],
}
static var _grain: NoiseTexture2D
var hero := ""
var title := ""
var kind := "force"
var troop := "spear"
var foe := false
var full := true
var speed := 1.0
var halt := false
var words := "" ## 出招之言，与语音同出
var _mat := ShaderMaterial.new()
var _clock := 0.0
var _words: Control

static func grain() -> NoiseTexture2D:
	if _grain == null:
		_grain = NoiseTexture2D.new()
		_grain.width = 512
		_grain.height = 512
		_grain.seamless = true
		_grain.generate_mipmaps = true
		_grain.noise = FastNoiseLite.new()
		_grain.noise.frequency = 0.012
		_grain.noise.fractal_octaves = 6
	return _grain

## 两端渐隐的墨底，衬字用。
static func ink() -> TextureRect:
	var g := Gradient.new()
	g.offsets = [0.0, 0.24, 0.76, 1.0]
	var c := Color(0.03, 0.02, 0.015)
	g.colors = [Color(c, 0), Color(c, 0.72), Color(c, 0.72), Color(c, 0)]
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256
	t.height = 4
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = MOUSE_FILTER_IGNORE
	return r

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP if full else MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	size = get_parent().size
	z_index = 4
	var side := -1.0 if foe else 1.0
	var h := size.x * (1.74 if full else 1.2)
	var box := Vector4((size.x - h * 2 / 3) / 2 + side * 82, size.y - h - 40, h * 2 / 3, h)
	if not full:
		box = Vector4((size.x - h * 2 / 3) / 2 - side * 240, size.y * 0.5 - h * 0.17, h * 2 / 3, h)
	_mat.shader = preload("res://shaders/cut_in.gdshader")
	_mat.set_shader_parameter("hero", UI.tex("res://art/heroes/%s.jpg" % hero))
	_mat.set_shader_parameter("mask", UI.tex("res://art/masks/%s.png" % hero))
	_mat.set_shader_parameter("army", UI.tex("res://art/battle/%s_back_act.png" % troop))
	_mat.set_shader_parameter("grain", grain())
	_mat.set_shader_parameter("size", size)
	_mat.set_shader_parameter("box", box)
	_mat.set_shader_parameter("side", side)
	_mat.set_shader_parameter("knife", 0.36 if full else 0.17)
	_mat.set_shader_parameter("pillar", 0.0 if not full else (size.x - 200.0 if foe else 200.0))
	_mat.set_shader_parameter("key", _rgb(KEYS[kind][0]))
	_mat.set_shader_parameter("sun", _rgb(KEYS[kind][1]))
	var sheet := ColorRect.new()
	sheet.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	sheet.mouse_filter = MOUSE_FILTER_IGNORE
	sheet.material = _mat
	add_child(sheet)
	_words = Control.new()
	_words.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_words.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_words)

## 英文界面：书法题字下方另附译名。
func _gloss() -> void:
	var l := UI.title(title, 74 if full else 56, Color("ffdf94"))
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.025, 0.015))
	l.add_theme_constant_override("outline_size", 20)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 620
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if foe == full else HORIZONTAL_ALIGNMENT_LEFT
	_words.add_child(l)
	l.reset_size()
	var px := 236 if title.length() <= 4 else 190
	l.position = Vector2(size.x - 60 - 620 if foe == full else 60.0, size.y * 0.5 + (title.length() * px * 0.5 - 90 if full else 150.0))
	l.z_index = 1 # 不被后落的大字压住
	var back := ink()
	back.position = l.position - Vector2(60, 6)
	back.size = l.size + Vector2(120, 12)
	_words.add_child(back)
	_words.move_child(back, 0)

func _say() -> void:
	var l := UI.label("“%s”" % words, 42 if full else 36, Color("fff1cf"), true)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.025, 0.015))
	l.add_theme_constant_override("outline_size", 16)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(size.x - 160, 120)
	l.position = Vector2(80, size.y * (0.8 if full else 0.5) + (0.0 if full else 320.0 if Lang.en else 240.0))
	var back := ink()
	back.position = l.position - Vector2(80, 12)
	back.size = Vector2(size.x, 144)
	for x in [back, l]:
		_words.add_child(x)
		x.create_tween().tween_property(x, "modulate:a", 1.0, 0.2 / speed).from(0.0)

func _rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

func _process(d: float) -> void:
	_clock += d * speed
	_mat.set_shader_parameter("clock", _clock)

func _drive(what: String, a: float, b: float, t: float, trans := Tween.TRANS_QUART, ease_ := Tween.EASE_OUT) -> void:
	create_tween().tween_method(func(v): _mat.set_shader_parameter(what, v), a, b, t / speed).set_trans(trans).set_ease(ease_)

func _pause(t: float) -> void:
	var left := t / speed
	while left > 0 and not halt and is_inside_tree():
		await get_tree().process_frame
		left -= get_process_delta_time()

## 点一下即略过
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		halt = true

## 逐字落下。竖排于人物身侧；短版横排。
func _stamp(i: int) -> void:
	var px := (236 if title.length() <= 4 else 190) if full else 140
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = title[i]
	l.add_theme_font_override("font", UI.brush_font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", Color("fff1cf"))
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.025, 0.015))
	l.add_theme_constant_override("outline_size", 34 if full else 26)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(px * 1.2, px * 1.2)
	l.pivot_offset = l.size / 2
	if full:
		l.position = Vector2(size.x - 60 - l.size.x if foe else 60.0, size.y * 0.5 - title.length() * px * 0.5 - 120 + i * px * 0.98)
	else:
		var step := px * 0.95
		var x0 := 60.0 if foe else size.x - 60 - title.length() * step
		l.position = Vector2(x0 + i * step, size.y * 0.5 - 90 + (i - 1.5) * step * 0.42 * (1 if foe else -1))
	_words.add_child(l)
	l.scale = Vector2(2.6, 2.6)
	l.modulate.a = 0
	var t := l.create_tween().set_parallel()
	t.tween_property(l, "scale", Vector2.ONE, 0.1 / speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(l, "modulate:a", 1.0, 0.06 / speed)
	t.chain().tween_callback(func(): _jolt(7))

func _jolt(amount: float) -> void:
	var t := create_tween()
	for i in 3:
		t.tween_property(self, "position", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * amount * (1 - i * 0.3), 0.025)
	t.tween_property(self, "position", Vector2.ZERO, 0.03)

func _over() -> bool:
	if halt:
		queue_free()
	return halt or not is_inside_tree()

func run() -> void:
	if full:
		Sfx.play("cut_in", 0.02)
		Sfx.duck(1.6 / speed)
		_drive("slam", 0.0, 1.0, 0.2)
		_drive("push", 0.0, 1.0, 1.7, Tween.TRANS_LINEAR)
		await _pause(0.14)
		Sfx.buzz(25)
		_jolt(16)
		await _pause(0.3)
	else:
		_drive("band", 0.0, 330.0, 0.14)
		await _pause(0.08)
	if _over():
		return
	Sfx.play("cut_slash", 0.04, 0.0 if full else -4.0)
	_drive("wipe", 0.0, 1.0, 0.2 if full else 0.14, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	await _pause(0.16 if full else 0.06)
	if Lang.en:
		_gloss()
	if words != "":
		_say()
	for i in title.length():
		if _over():
			return
		_stamp(i)
		if full or i == 0:
			Sfx.play("stamp", 0.06, -5.0)
		await _pause(0.085 if full else 0.035)
	await _pause(0.42 if full else 0.34)
	if _over():
		return
	var out := 0.24 if full else 0.12
	if full:
		_drive("split", 0.001, 1.0, out, Tween.TRANS_QUAD, Tween.EASE_IN)
	else:
		_drive("band", 330.0, -60.0, out, Tween.TRANS_QUAD, Tween.EASE_IN)
	_words.create_tween().tween_property(_words, "modulate:a", 0.0, out * 0.6 / speed)
	await _pause(out)
	queue_free()
