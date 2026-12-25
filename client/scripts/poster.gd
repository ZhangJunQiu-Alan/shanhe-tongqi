class_name Poster extends Control
## 结识海报。良才优才：一笔揭开；绝世：剪影撞入、金日当头；天命：璇玑转动、雷裂而出；神话：滴墨成人。
## art/posters 下有专画则用专画，否则以立绘抠像合成。

const KEYS := {
	"良": [Color(0.17, 0.23, 0.26), Color(0.72, 0.78, 0.78)],
	"优": [Color(0.24, 0.14, 0.27), Color(0.86, 0.7, 0.72)],
	"绝": [Color(0.5, 0.1, 0.045), Color(0.97, 0.75, 0.4)],
	"天": [Color(0.12, 0.1, 0.27), Color(1.0, 0.8, 0.5)],
}
const INK := Color("17130f")
var hero := ""
var auto := 0.0 ## 大于零则到时自行收起
var _mat := ShaderMaterial.new()
var _clock := 0.0
var _tapped := false
var _rush := false
var _words: Control
var _q := ""
var _tilt := Vector2.ZERO

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	clip_contents = true
	var c := G.get_cfg("heroes", hero)
	_q = c.quality
	var special := UI.tex("res://art/posters/%s.jpg" % hero)
	var pic := special if special != null else UI.tex("res://art/heroes/%s.jpg" % hero)
	var mask := UI.tex("res://art/masks/%s.png" % hero)
	if special == null and mask == null:
		var blank := Image.create(4, 4, false, Image.FORMAT_L8)
		mask = ImageTexture.create_from_image(blank)
		if pic == null:
			pic = mask
	# 专画铺满整屏上部，抠像略大于屏宽
	var h := maxf(size.x * 1.5, size.y * 0.86) if special != null else size.x * 1.72
	var box := Vector4((size.x - h * 2 / 3) / 2, (0.0 if special != null else size.y * 0.86 - h), h * 2 / 3, h)
	_mat.shader = load("res://shaders/%s.gdshader" % ("ink_poster" if _q == "神" else "poster"))
	for k in {"hero": pic, "mask": mask, "grain": CutIn.grain(), "painted": special != null, "size": size, "box": box}:
		_mat.set_shader_parameter(k, {"hero": pic, "mask": mask, "grain": CutIn.grain(), "painted": special != null, "size": size, "box": box}[k])
	if _q != "神":
		_mat.set_shader_parameter("key", _rgb(KEYS[_q][0]))
		_mat.set_shader_parameter("sun", _rgb(KEYS[_q][1]))
		_mat.set_shader_parameter("tier", ["良", "优", "绝", "天"].find(_q))
	var sheet := ColorRect.new()
	sheet.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	sheet.mouse_filter = MOUSE_FILTER_IGNORE
	sheet.material = _mat
	add_child(sheet)
	if pic == mask:
		# 尚无画像：以一字代之
		var g := _brush(c.name.left(1), 560, KEYS.get(_q, [INK, INK])[1])
		g.position = Vector2((size.x - g.size.x) / 2, size.y * 0.2)
		add_child(g)
	_words = Control.new()
	_words.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_words.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_words)

func _rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

func _process(d: float) -> void:
	_clock += d
	_mat.set_shader_parameter("clock", _clock)
	# 随手机倾侧，人与景错开
	var g := Input.get_gravity()
	var to := Vector2(clampf(g.x / 5.0, -1, 1), clampf((g.y + 6.0) / 6.0, -1, 1)) if g != Vector3.ZERO else Vector2(sin(_clock * 0.6), cos(_clock * 0.45)) * 0.5
	_tilt = _tilt.lerp(to, minf(d * 4, 1))
	_mat.set_shader_parameter("tilt", _tilt)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		_tapped = true
		_rush = true

func _drive(what: String, a: float, b: float, t: float, trans := Tween.TRANS_QUART, ease_ := Tween.EASE_OUT) -> void:
	_mat.set_shader_parameter(what, a)
	if _rush:
		_mat.set_shader_parameter(what, b)
		return
	var w := create_tween()
	w.tween_method(func(v): _mat.set_shader_parameter(what, b if _rush else v), a, b, t).set_trans(trans).set_ease(ease_)

func _pause(t: float) -> void:
	var left := t
	while left > 0 and not _rush and is_inside_tree():
		await get_tree().process_frame
		left -= get_process_delta_time()

func _jolt(amount: float) -> void:
	if _rush:
		return
	var t := create_tween()
	for i in 4:
		t.tween_property(self, "position", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * amount * (1 - i * 0.22), 0.028)
	t.tween_property(self, "position", Vector2.ZERO, 0.03)

func run() -> void:
	match _q:
		"神": await _ink()
		"天": await _fate()
		"绝": await _peerless()
		_: await _plain()
	if not is_inside_tree():
		return
	_tapped = false
	_rush = false
	var hint := UI.label("轻触继续", 28, Color(INK, 0.6) if _q == "神" else UI.DIM)
	hint.size = Vector2(size.x, 40)
	hint.position = Vector2(0, size.y - 78)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.add_child(hint)
	hint.create_tween().set_loops().tween_property(hint, "modulate:a", 0.25, 0.9).from(1.0).set_trans(Tween.TRANS_SINE)
	var left := auto
	while is_inside_tree() and not _tapped and (auto <= 0 or left > 0):
		await get_tree().process_frame
		left -= get_process_delta_time()
	if not is_inside_tree():
		return
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.22)
	await t.finished
	queue_free()

func _plain() -> void:
	Sfx.play("poster", 0.03)
	_drive("show", 0.0, 1.0, 0.4)
	_drive("lit", 0.0, 1.0, 0.75, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	await _pause(0.45)
	_caption()
	if _q == "优":
		UI.motes(_words, Color(0.9, 0.75, 0.85, 0.6), 22, 110)
	await _pause(0.5)

func _peerless() -> void:
	Sfx.play("cut_in", 0.02)
	_drive("show", 0.0, 1.0, 0.32)
	_drive("lit", 0.0, 0.0, 0.01)
	await _pause(0.2)
	_jolt(16)
	Sfx.buzz(30)
	await _pause(0.42)
	Sfx.play("legend", 0.0)
	_drive("lit", 0.0, 1.0, 0.5, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	_drive("flash", 0.5, 0.0, 0.5)
	await _pause(0.45)
	_caption()
	UI.motes(_words, Color(1, 0.72, 0.36, 0.85), 46, 150)
	await _pause(0.8)

func _fate() -> void:
	Sfx.play("fate", 0.0)
	Sfx.duck(3.0)
	_drive("lit", 0.0, 0.0, 0.01)
	_drive("show", 0.0, 1.0, 1.25, Tween.TRANS_CUBIC, Tween.EASE_IN_OUT)
	for t in [0.42, 0.34, 0.3]:
		await _pause(t)
		_drive("bolt", 1.0, 0.0, 0.22, Tween.TRANS_QUAD, Tween.EASE_IN)
		_jolt(9)
		Sfx.buzz(18)
	await _pause(0.19)
	_drive("bolt", 1.4, 0.0, 0.6)
	_drive("flash", 1.0, 0.0, 0.8)
	_drive("lit", 0.12, 1.0, 0.95, Tween.TRANS_CUBIC, Tween.EASE_OUT)
	_jolt(26)
	Sfx.buzz(90)
	await _pause(0.45)
	await _scroll(Color("ffe9bd"))
	_caption()
	UI.motes(_words, Color(1, 0.84, 0.5, 0.9), 70, 190)
	await _pause(1.0)

func _ink() -> void:
	Sfx.play("inkfall", 0.0)
	Sfx.duck(4.6)
	_drive("drop", 0.02, 1.0, 1.15, Tween.TRANS_CUBIC)
	await _pause(0.62)
	_drive("bloom", 0.0, 1.0, 2.5, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	await _pause(1.0)
	_drive("splash", 0.0, 1.0, 1.7, Tween.TRANS_CUBIC)
	await _pause(0.75)
	_drive("dark", 0.0, 1.0, 1.0, Tween.TRANS_CUBIC)
	await _pause(0.38)
	_jolt(10)
	Sfx.buzz(80)
	await _pause(0.4)
	await _scroll(INK)
	_drive("tint", 0.0, 1.0, 2.2, Tween.TRANS_SINE)
	_caption()
	await _pause(0.9)

func _brush(text: String, px: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var has := true
	for ch in text:
		has = has and UI.brush_font.has_char(ch.unicode_at(0))
	l.add_theme_font_override("font", UI.brush_font if has else UI.title_font)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.size = Vector2(px * 1.2, px * 1.2)
	l.pivot_offset = l.size / 2
	return l

## 天命、神话：名讳逐字题于画侧。
func _scroll(color: Color) -> void:
	var said: String = G.get_cfg("heroes", hero).name
	var px := int(minf(210, size.y * 0.42 / said.length()))
	for i in said.length():
		var l := _brush(said[i], px, color)
		if _q != "神":
			l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.04, 0.9))
			l.add_theme_constant_override("outline_size", int(px * 0.13))
		else:
			l.add_theme_color_override("font_outline_color", Color(0.93, 0.9, 0.83, 0.95))
			l.add_theme_constant_override("outline_size", int(px * 0.17))
		l.position = Vector2(size.x - l.size.x - 22, size.y * 0.085 + i * px * 0.98)
		_words.add_child(l)
		l.modulate.a = 0
		var t := l.create_tween().set_parallel()
		t.tween_property(l, "scale", Vector2.ONE, 0.16).from(Vector2.ONE * 1.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_property(l, "modulate:a", 1.0, 0.12)
		if not _rush:
			Sfx.play("stamp", 0.06, -6.0)
		await _pause(0.13)

## 画脚题记：品第之印、名讳、所言、专属战法。
func _caption() -> void:
	var c := G.get_cfg("heroes", hero)
	var light := _q == "神"
	var main_ := INK if light else Color("f6e6c0")
	var soft := Color(INK, 0.78) if light else Color("cdbd9e")
	var tone: Color = Color("9c2a1c") if light else KEYS[_q][1]
	var y := size.y * 0.775
	var seal := TextureRect.new()
	seal.texture = load("res://art/ui/seal.png")
	seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	seal.mouse_filter = MOUSE_FILTER_IGNORE
	seal.size = Vector2(132, 132)
	seal.pivot_offset = seal.size / 2
	seal.position = Vector2(56, y - 4)
	var ch := UI.title(_q, 84, Color("f8ead0"))
	ch.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	ch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ch.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	seal.add_child(ch)
	_words.add_child(seal)
	var st := seal.create_tween()
	st.tween_property(seal, "scale", Vector2.ONE, 0.18).from(Vector2.ONE * 2.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	st.tween_callback(func():
		if not _rush:
			Sfx.play("stamp", 0.04, -2.0)
			_jolt(5))
	var rank := UI.label(G.rank(_q), 34, tone)
	rank.position = Vector2(212, y - 2)
	var said := Lang.say(c.name)
	var name_ := UI.title(c.name, int(minf(104, 1360.0 / maxf(said.length(), 1))) if Lang.en else 104, main_)
	name_.position = Vector2(210, y + 38)
	var line := UI.label("“%s”" % c.line, 37, soft, true)
	line.position = Vector2(60, y + 176)
	line.size = Vector2(size.x - 120, 100)
	var tactic := UI.label("专属战法「%s」" % G.get_cfg("tactics", c.tacticId).name, 33, tone)
	tactic.position = Vector2(60, y + 300)
	Voice.say(hero, "meet")
	var i := 0
	for l in [rank, name_, line, tactic]:
		_words.add_child(l)
		l.create_tween().tween_property(l, "modulate:a", 1.0, 0.3).from(0.0).set_delay(0.0 if _rush else 0.1 + i * 0.09)
		l.create_tween().tween_property(l, "position:x", l.position.x, 0.35).from(l.position.x + 46).set_delay(0.0 if _rush else 0.1 + i * 0.09).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		i += 1
