extends Node
## 统一的配色、控件和弹窗。

const INK := Color("120e0b")
const EDGE := Color("6b5232")
const BRONZE := Color("b9935a")
const TEXT := Color("ecdfc8")
const DIM := Color("c2b294")
const RED := Color("8a2c22")
const GREEN := Color("8fa86a")
const QUALITY := {"凡": Color("8a8373"), "良": Color("7f94a0"), "优": Color("a578b0"), "绝": Color("d29a45"), "天": Color("cf5f43"), "神": Color("e2dac6")}
const STATS := ["force", "mind", "guard", "speed"]

func nm(k: String) -> String:
	return G.cfg.labels.get(k, G.get_cfg("items", k).get("name", k))

## 道具之图；没有画时退回现有图标。
func item_art(id: String) -> String:
	var path := "res://art/items/%s.png" % id
	return path if ResourceLoader.exists(path) else "res://art/icons/%s.png" % G.get_cfg("items", id).get("icon", id)

var body_font: Font = preload("res://fonts/body.otf")
var title_font: Font = preload("res://fonts/title.otf")
## 毛笔字，只含战法名、数字与战果用字
var brush_font: Font = preload("res://fonts/brush.ttf")
var theme := Theme.new()
var root: Control
var _modals: Array = []
var _toasts: VBoxContainer
var _tex := {}

func _ready() -> void:
	title_font.fallbacks = [body_font] # 标题字体只收常用字，生僻字由正文字体补
	theme.default_font = body_font
	theme.default_font_size = 32
	theme.set_color("font_color", "Label", TEXT)
	for k in ["normal", "hover"]:
		theme.set_stylebox(k, "Button", skin("btn"))
	theme.set_stylebox("pressed", "Button", skin("btn_down"))
	theme.set_stylebox("disabled", "Button", skin("btn_off"))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_focus_color"]:
		theme.set_color(k, "Button", TEXT)
	theme.set_color("font_pressed_color", "Button", BRONZE)
	theme.set_color("font_disabled_color", "Button", Color("857a69"))
	theme.set_stylebox("normal", "LineEdit", skin("bar", 18))
	theme.set_stylebox("focus", "LineEdit", skin("bar", 18))
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", DIM)
	theme.set_stylebox("background", "ProgressBar", skin("bar", 3))
	theme.set_stylebox("fill", "ProgressBar", fill("gold"))
	theme.set_constant("separation", "VBoxContainer", 16)
	theme.set_constant("separation", "HBoxContainer", 16)
	theme.set_constant("h_separation", "GridContainer", 16)
	theme.set_constant("v_separation", "GridContainer", 16)
	G.player_changed.connect(func(): refresh_modal())

const MARGIN := {"panel": 104, "slab": 28, "slab_hot": 28, "btn": 28, "btn_down": 28, "btn_off": 28, "red": 28, "red_down": 28, "silk": 38, "slip": 16, "tab": 22, "tab_on": 22, "bar": 9, "card_liang": 34, "card_you": 34, "card_jue": 34, "card_tian": 34, "card_shen": 34}

## 九宫格材质。pad 为内容边距。
func skin(id: String, pad := 20) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = load("res://art/ui/%s.png" % id)
	s.set_texture_margin_all(MARGIN[id])
	s.set_content_margin_all(pad)
	if id != "bar":
		s.set_expand_margin_all(8)
	return s

func fill(id: String) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = load("res://art/ui/fill_%s.png" % id)
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	s.set_expand_margin_all(-3)
	return s

const QKEY := {"凡": "liang", "良": "liang", "优": "you", "绝": "jue", "天": "tian", "神": "shen"}

func box(bg: Color, edge := EDGE, width := 2, radius := 6, pad := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s

func label(text: String, size := 32, color := TEXT, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	# 正文不小于 28，手机上才读得清
	l.add_theme_font_size_override("font_size", size if size >= 32 or size < 22 else 28 + maxi(size - 24, 0) / 2)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func title(text: String, size := 44, color := TEXT) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", title_font)
	return l

## 按钮文字对应的引导标记，见 guide.gd。
const GUIDE := {"升至": "upgrade", "修复": "repair", "收下物资": "claim", "一键上阵": "auto", "保存编队": "save", "前往编队": "team", "调整": "team", "点将出战": "fight", "出征": "march", "征 100": "train", "研究": "tech", "锻造": "forge", "今日免费": "draw", "招募一次": "draw", "确认收下": "reveal", "升级": "level", "采集": "gather", "攻击": "attack", "侦察": "scout", "返回": "back", "知道了": "ok", "关闭": "close", "一键选择": "fill", "使用": "use", "立即入盟": "enlist"}

func button(text: String, action: Callable, primary := false, enabled := true) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 88)
	b.disabled = not enabled
	if primary:
		b.add_theme_stylebox_override("normal", skin("red"))
		b.add_theme_stylebox_override("hover", skin("red"))
		b.add_theme_stylebox_override("pressed", skin("red_down"))
		b.add_theme_font_override("font", title_font)
	_wire(b, text, action)
	return b

## 图标按钮：只用于一看就懂的去处（关闭、返回、分享、定位、上锁、搜索……），主要操作仍写字。hint 供引导与长按提示。
func glyph(id: String, hint: String, action: Callable, enabled := true, side := 88) -> Button:
	var b := button("", action, false, enabled)
	b.custom_minimum_size = Vector2(side, side)
	b.tooltip_text = hint
	b.icon = tex("res://art/guild/%s.png" % id)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", int(side * 0.52))
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
		b.add_theme_color_override(k, Color(1.35, 1.35, 1.35))
	b.add_theme_color_override("icon_disabled_color", Color(0.6, 0.6, 0.6, 0.7))
	_mark_guide(b, hint)
	return b

## 以下几样是各处控件的通用收拾：文字居中、铺满且不挡点按、描边、贴图、着色器、输入框。
func center(l: Label) -> void:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func mid(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func wide(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

func cover(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE

func outline(l: Control, px: int, color := Color(0.05, 0.03, 0.02)) -> void:
	l.add_theme_color_override("font_outline_color", color)
	l.add_theme_constant_override("outline_size", px)

func image_of(texture: Texture2D, side: float) -> TextureRect:
	var t := image(texture, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	t.custom_minimum_size = Vector2(side, side)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return t

func image(texture: Texture2D, stretch := TextureRect.STRETCH_SCALE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = texture
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = stretch
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

## 多段渐变，自左上至 to。
func wash(colors: Array, offsets: Array, to := Vector2(0, 1)) -> GradientTexture2D:
	var g := Gradient.new()
	g.colors = PackedColorArray(colors)
	g.offsets = PackedFloat32Array(offsets)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_to = to
	return t

var _shaders := {}
func shader(id: String) -> ShaderMaterial:
	if not _shaders.has(id):
		_shaders[id] = load("res://shaders/%s.gdshader" % id)
	var m := ShaderMaterial.new()
	m.shader = _shaders[id]
	return m

func field(hint: String, most: int, height: int, text := "", wide := false) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = hint
	e.max_length = most
	e.custom_minimum_size.y = height
	e.text = text
	if wide:
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return e

## 右上角标：n 大于零写数，为 -1 只点红点，为零撤去。
func badge(host: Control, n: int) -> void:
	var b: Control = host.get_node_or_null("badge")
	if n == 0:
		if b != null:
			b.free()
		return
	if b == null:
		b = Control.new()
		b.name = "badge"
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		b.draw.connect(func():
			var v: int = b.get_meta("n")
			var text := "99+" if v > 99 else str(v)
			var r := 10.0 if v < 0 else 20.0
			var w := 0.0 if v < 0 else maxf(0, body_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x - 20)
			var at := Vector2(-r - 4 - w, r + 2)
			for x in [[3.0, Color("2a0d08")], [0.0, Color("c93a26")]]:
				for side in [0.0, w]:
					b.draw_circle(at + Vector2(side, 0), r + x[0], x[1], true, -1, true)
				b.draw_rect(Rect2(at - Vector2(0, r + x[0]), Vector2(w, (r + x[0]) * 2)), x[1])
			if v > 0:
				b.draw_string(body_font, at + Vector2(-r, 10), text, HORIZONTAL_ALIGNMENT_CENTER, r * 2 + w, 26, Color("fff0d8")))
		host.add_child(b)
	b.set_meta("n", n)
	b.queue_redraw()

## 单行字过长时缩小字号，使其不出 width。
func fit(l: Label, width: float) -> Label:
	var fs := l.get_theme_font_size("font_size")
	var w := l.get_theme_font("font").get_string_size(Lang.say(l.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if w > width:
		l.add_theme_font_size_override("font_size", maxi(int(fs * width / w), 16))
	return l

## 空页：一件器物，一句话，不留一片漆黑。
func empty(parent: Node, path: String, text: String) -> VBoxContainer:
	var v := col(parent, 22)
	var gap := Control.new()
	gap.custom_minimum_size.y = 70
	v.add_child(gap)
	var t := art(path, 220)
	t.modulate = Color(0.78, 0.74, 0.68)
	v.add_child(t)
	var l := title(text, 40, DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return v

## 已领之格：压暗，盖一方朱印。
func stamp(c: Control, text: String) -> void:
	var veil := ColorRect.new()
	veil.color = Color(0.04, 0.03, 0.02, 0.66)
	cover(veil)
	c.add_child(veil)
	var s := picture("res://art/ui/seal.png", Vector2(84, 84))
	s.set_anchors_preset(Control.PRESET_CENTER)
	for k in [["left", -42], ["right", 42], ["top", -52], ["bottom", 32]]:
		s.set("offset_" + k[0], k[1])
	s.rotation = -0.12
	s.pivot_offset = Vector2(42, 42)
	c.add_child(s)
	var l := title(text, 40, Color("ffeccb"))
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center(l)
	s.add_child(l)
	fit(l, 74)

## 引导标记、按压手感与防连点，按钮与图标格共用。
func _mark_guide(b: Button, text: String) -> void:
	for k in GUIDE:
		if text.contains(k):
			b.add_to_group("g_" + GUIDE[k])

func _wire(b: Button, text: String, action: Callable) -> void:
	_mark_guide(b, text)
	juice(b)
	_press_once(b, action)

func _press_once(b: Button, action: Callable) -> void:
	b.pressed.connect(func():
		if b.has_meta("busy"):
			return
		b.set_meta("busy", true)
		await action.call()
		if is_instance_valid(b):
			b.remove_meta("busy"))

func nav_art(id: String) -> Texture2D:
	var t := tex("res://art/nav/%s.png" % id) if G.get_cfg("items", id).is_empty() else tex(item_art(id))
	return t if t != null else tex("res://art/map/%s.png" % NAV_SPARE.get(id, "flag"))

const NAV_SPARE := {"occupy": "flag", "garrison": "post", "farm": "cart", "drill": "b_drum", "sweep": "cavalry", "scout": "rider", "raise": "camp", "move": "cart", "abandon": "broken", "order": "b_banner", "share": "b_beacon", "build": "scaffold"}

## 图标格：上图下字，用于地块行动等一眼可辨的去处。
func act(id: String, text: String, action: Callable, primary := false, enabled := true) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 168)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = not enabled
	b.tooltip_text = text
	for k in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(k, skin("btn_off" if k == "disabled" else "red" if primary else "slab", 8))
	var t := image(nav_art(id), TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.offset_top = 8
	t.offset_bottom = -52
	b.add_child(t)
	var l := label(text, 28 if Lang.say(text).length() < 12 else 22, TEXT)
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -52
	l.offset_bottom = -10
	center(l)
	b.add_child(l)
	if not enabled:
		t.modulate = Color(0.5, 0.47, 0.44)
		l.modulate = Color(0.65, 0.62, 0.58)
	_wire(b, text, action)
	return b

## 一组行动：前四项直接列出，其余收进「更多」。list 每项为 [图, 字, 行动, 主次, 可用]。
func acts(parent: Node, list: Array, s: Dictionary) -> void:
	if list.is_empty():
		return
	var more: bool = list.size() > 4 and not s.get("more", false)
	var g := grid(parent, 4, 10)
	for x in list.slice(0, 3 if more else list.size()):
		g.add_child(act(x[0], x[1], x[2], x.size() > 3 and x[3], x.size() < 5 or x[4]))
	if more:
		g.add_child(act("more", "更多", func():
			s.more = true
			refresh_modal(true)))
	while g.get_child_count() < 4:
		g.add_child(wide(Control.new()))

## 按压缩放、回弹与触感，所有可点控件共用。
func juice(b: BaseButton, sound := "tap") -> void:
	b.resized.connect(func(): b.pivot_offset = b.size / 2)
	b.button_down.connect(func():
		Sfx.play(sound)
		Sfx.buzz(12)
		b.create_tween().tween_property(b, "scale", Vector2.ONE * 0.94, 0.06).set_ease(Tween.EASE_OUT))
	b.button_up.connect(func():
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))

## 列表依次浮现。
func cascade(parent: Node, step := 0.035) -> void:
	var i := 0
	for c in parent.get_children():
		if c is Control:
			c.modulate.a = 0
			var t: Tween = c.create_tween()
			t.tween_interval(mini(i, 12) * step)
			t.tween_property(c, "modulate:a", 1.0, 0.22)
			i += 1

## 数字滚动。
func roll(l: Label, from: int, to: int, prefix := "") -> void:
	if from == to:
		l.text = prefix + num(to)
		return
	l.create_tween().tween_method(func(v: float): l.text = prefix + num(int(v)), float(from), float(to), 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

## 一次性迸溅的火星。
func sparks(at: Vector2, color := Color("e0a552"), amount := 26) -> void:
	var p := CPUParticles2D.new()
	p.texture = load("res://art/ui/glow.png")
	p.position = at
	p.z_index = 60
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 0.9
	p.spread = 180
	p.initial_velocity_min = 140
	p.initial_velocity_max = 520
	p.gravity = Vector2(0, 620)
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.16
	p.color = color
	var fade := Curve.new()
	fade.add_point(Vector2(0, 1))
	fade.add_point(Vector2(1, 0))
	p.scale_amount_curve = fade
	root.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

## 环境浮尘或余烬，放在背景之上。
func motes(parent: Control, color: Color, amount: int, rise: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = load("res://art/ui/glow.png")
	p.amount = amount
	p.lifetime = 9
	p.preprocess = 9
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(620, 1100)
	p.position = Vector2(540, 1100)
	p.direction = Vector2(0.4, -1)
	p.spread = 30
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = rise * 0.4
	p.initial_velocity_max = rise
	p.scale_amount_min = 0.02
	p.scale_amount_max = 0.075
	p.color = color
	parent.add_child(p)
	return p

## 功成时的题字：墨迹横扫，字落定。
func banner(text: String, sub := "", sound := "level") -> void:
	Sfx.play(sound, 0)
	Sfx.buzz(35)
	var c := Control.new()
	cover(c)
	c.z_index = 70
	root.add_child(c)
	var ink := image(load("res://art/ui/ink.png"))
	ink.size = Vector2(root.size.x * 1.15, 300)
	ink.position = Vector2(-ink.size.x, root.size.y * 0.34)
	c.add_child(ink)
	var l := title(text, 92 if Lang.say(text).length() < 16 else 60, Color("f0ddb2"))
	c.add_child(l)
	l.size = Vector2(root.size.x, 130)
	l.position = Vector2(0, root.size.y * 0.34 + (60 if sub != "" else 82))
	l.pivot_offset = l.size / 2
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.modulate.a = 0
	l.scale = Vector2.ONE * 1.5
	var s2 := label(sub, 34, BRONZE)
	c.add_child(s2)
	s2.size = Vector2(root.size.x, 50)
	s2.position = Vector2(0, root.size.y * 0.34 + 188)
	s2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s2.modulate.a = 0
	var t := c.create_tween()
	t.tween_property(ink, "position:x", -root.size.x * 0.03, 0.26).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(l, "modulate:a", 1.0, 0.16).set_delay(0.14)
	t.parallel().tween_property(l, "scale", Vector2.ONE, 0.3).set_delay(0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(s2, "modulate:a", 1.0, 0.25).set_delay(0.36)
	t.tween_callback(func(): sparks(Vector2(root.size.x / 2, root.size.y * 0.34 + 140)))
	t.tween_interval(0.9)
	t.tween_property(c, "modulate:a", 0.0, 0.35)
	t.tween_callback(c.queue_free)

## 资源图标；贴图未就绪时以印章字代替。
func icon(k: String, size := 40) -> Control:
	var path := item_art(k)
	if ResourceLoader.exists(path):
		var t := picture(path, Vector2(size, size))
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		return t
	if not G.get_cfg("troops", k).is_empty():
		return art(Crest.path(k, 1), size)
	var s := image(load("res://art/ui/chip.png"))
	s.custom_minimum_size = Vector2(size, size)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.modulate = {"food": Color("d9b25a"), "wood": Color("8c6a42"), "stone": Color("9a958a"), "iron": Color("6f8590"), "coin": Color("d08a3a")}.get(k, Color("a8442f"))
	var l := title({"coin": "钱"}.get(k, nm(k).left(1)), int(size * 0.62), Color("2a1c12"))
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center(l)
	s.add_child(l)
	return s

## 按人脸位置裁立绘，任何长宽比都不切掉头。wide 为所取宽度占全图之比，lean 为脸心落在画框横向何处。
var _heads := {}
func portrait(id: String, size: Vector2, wide := 1.0, lean := 0.5) -> Texture2D:
	# 卡片与头像用小图，显存只占原图四分之一；整幅展示才取原图
	var small := "res://art/heroes_s/%s.jpg" % id
	var source := tex(small) if size.x <= 360 * wide else null
	if source == null:
		source = tex("res://art/heroes/%s.jpg" % id)
	if source == null:
		return null
	if _heads.is_empty():
		_heads = JSON.parse_string(FileAccess.get_file_as_string("res://heads.json"))
	var head: Array = _heads.get(id, [0.4, 0.11, 0.2, 0.13])
	var full := source.get_size()
	var w := minf(full.x * wide, full.y * size.x / size.y)
	var h := w * size.y / size.x
	var a := AtlasTexture.new()
	a.atlas = source
	# 冠髻约高半张脸，再留一线天
	a.region = Rect2(clampf((head[0] + head[2] / 2) * full.x - w * lean, 0, full.x - w), clampf((head[1] - head[3] * 0.72) * full.y, 0, full.y - h), w, h)
	return a

## 竖幅武将卡：画满卡面，名字竖排压在左侧墨带上。
func hero_card(id: String, size: Vector2, note := "", dim := false) -> Control:
	var c := G.get_cfg("heroes", id)
	var p := Control.new()
	p.custom_minimum_size = size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.clip_contents = false
	# 按定尺取景，不随容器拉宽，免得又把头裁掉
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var back := Panel.new()
	back.add_theme_stylebox_override("panel", skin("card_" + QKEY[c.quality], 0))
	cover(back)
	p.add_child(back)
	var path := "res://art/heroes/%s.jpg" % id
	if ResourceLoader.exists(path):
		var t := image(null, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		t.clip_contents = true
		# 矮卡取景更近，脸不至于太小
		t.texture = portrait(id, size - Vector2(16, 16), clampf(size.y / size.x * 0.72, 0.72, 1.0), 0.5 if Lang.en else 0.57)
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		if c.quality in ["绝", "天", "神"] and not dim:
			t.material = shader("flow")
		p.add_child(t)
	else:
		var g := title(Lang.say(c.name).left(1), int(size.x * 0.5), QUALITY[c.quality].darkened(0.35))
		g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		center(g)
		p.add_child(g)
	var strip := ColorRect.new()
	strip.color = Color(0.05, 0.035, 0.025, 0.72)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(strip)
	var q := title(c.quality, int(size.x * 0.13), QUALITY[c.quality].lightened(0.25))
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if Lang.en:
		# 英文名横排在卡底，过长则分两行
		var tall := size.x * (0.36 if note != "" else 0.26)
		strip.position = Vector2(10, size.y - tall - 10)
		strip.size = Vector2(size.x - 20, tall)
		var said := Lang.say(c.name)
		var n := title(said, 32, Color("f0e2c2"))
		n.add_theme_font_size_override("font_size", int(size.x * 0.12))
		fit(n, strip.size.x - 12)
		n.position = strip.position
		n.size = Vector2(strip.size.x, size.x * 0.22)
		center(n)
		p.add_child(n)
		q.position = Vector2(14, 12)
		outline(q, 10)
	else:
		strip.position = Vector2(10, 10)
		strip.size = Vector2(size.x * 0.2, size.y - 20)
		var fs := int(minf(size.x * 0.135, (size.y - size.x * 0.13 - 56) / c.name.length() * 0.84))
		var v := vertical(c.name, fs, Color("f0e2c2"))
		v.add_theme_font_size_override("font_size", fs)
		v.position = Vector2(10, 18)
		v.size.x = strip.size.x
		p.add_child(v)
		q.position = Vector2(10, size.y - size.x * 0.13 - 34)
		q.size.x = strip.size.x
	p.add_child(q)
	if note != "":
		var n := label(note, int(size.x * 0.098), Color("f0e2c2"))
		outline(n, 8)
		fit(n, size.x * (0.94 if Lang.en else 0.71))
		n.position = Vector2(size.x * 0.26, size.y - size.x * 0.098 - 32)
		if Lang.en:
			n.position = Vector2(10, size.y - size.x * 0.098 - 30)
			n.size.x = size.x - 20
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p.add_child(n)
	if dim:
		p.modulate = Color(0.42, 0.4, 0.38)
	return p

## 滑杆铜钮。
var _knob: Texture2D
func knob() -> Texture2D:
	if _knob == null:
		var im: Image = load("res://art/orn/boss.png").get_image()
		if im.is_compressed():
			im.decompress()
		im.resize(56, 56, Image.INTERPOLATE_LANCZOS)
		_knob = ImageTexture.create_from_image(im)
	return _knob

func slider() -> HSlider:
	var sl := HSlider.new()
	sl.step = 1
	sl.custom_minimum_size.y = 88
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.add_theme_stylebox_override("slider", skin("bar", 8))
	for key in ["grabber_area", "grabber_area_highlight"]:
		sl.add_theme_stylebox_override(key, fill("gold"))
	for key in ["grabber", "grabber_highlight"]:
		sl.add_theme_icon_override(key, knob())
	return sl

## 竖排文字；英文改为横排，按词换行。
func vertical(text: String, size: int, color: Color) -> Label:
	if Lang.en:
		var e := title(Lang.say(text).replace(" ", "\n"), int(size * 0.72), color)
		e.add_theme_constant_override("line_spacing", -int(size * 0.12))
		return e
	var l := title("\n".join(text.split("")), size, color)
	l.add_theme_constant_override("line_spacing", -int(size * 0.32))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func row(parent: Node, sep := 16) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	parent.add_child(h)
	return h

func col(parent: Node, sep := 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(v)
	return v

func card(parent: Node, edge := EDGE) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", skin("slab_hot" if edge != EDGE else "slab", 26))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(p)
	return col(p)

func spacer(parent: Node) -> void:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)

func bar(value: float, total: float, height := 18) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = maxf(total, 1)
	b.value = value
	b.step = 0.001
	b.show_percentage = false
	b.custom_minimum_size.y = height
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

## 数个按钮平分一行。
func share(parent: Node, list: Array, sep := 16) -> HBoxContainer:
	var h := row(parent, sep)
	for c in list:
		h.add_child(wide(c))
	return h

## 开关类按钮：字样由 say 给出，点按后随即更新。
func toggle(say: Callable, act_: Callable) -> Button:
	var b := button("", func(): pass)
	b.text = say.call()
	b.pressed.connect(func():
		act_.call()
		b.text = say.call())
	return b

func scroll(parent: Node) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 滚动条的位置一直留着，内容长短变化时版面不会忽宽忽窄
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	s.scroll_deadzone = 16
	parent.add_child(s)
	return col(s, 18)

func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

func tex(path: String) -> Texture2D:
	if not _tex.has(path):
		if path == _warming:
			_warming = ""
			_keep(path, ResourceLoader.load_threaded_get(path))
		else:
			_keep(path, load(path) if ResourceLoader.exists(path) else null)
	elif _lru.has(_shelf(path)):
		# 用过的挪到末尾，久不用的先腾走
		var used: Array = _lru[_shelf(path)]
		used.erase(path)
		used.append(path)
	return _tex[path]

## 大图只留最近用过的几张，其余随界面释放，免得手机内存越积越多。
const ROOM := {"heroes": 6, "heroes_s": 48, "scenes": 8, "posters": 3, "beauty": 12}
var _lru := {"heroes": [], "heroes_s": [], "scenes": [], "posters": [], "beauty": []}
func _shelf(path: String) -> String:
	return path.get_slice("/", 3)

func _keep(path: String, t: Texture2D) -> void:
	_tex[path] = t
	var used = _lru.get(_shelf(path))
	if used != null and t != null:
		used.append(path)
		while used.size() > ROOM[_shelf(path)]:
			_tex.erase(used.pop_front())

## 在后台线程里逐张备好稍后要用的图，进页时不再卡顿。
var _queue := []
var _warming := ""
func warm(paths: Array) -> void:
	for p in paths:
		if not _tex.has(p) and not p in _queue:
			_queue.append(p)

func _process(_d: float) -> void:
	if _warming != "":
		if ResourceLoader.load_threaded_get_status(_warming) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		var done := _warming
		_warming = ""
		_keep(done, ResourceLoader.load_threaded_get(done))
	while not _queue.is_empty() and _warming == "":
		var p: String = _queue.pop_front()
		if not _tex.has(p) and ResourceLoader.exists(p) and ResourceLoader.load_threaded_request(p) == OK:
			_warming = p

func picture(path: String, size: Vector2) -> TextureRect:
	var t := image(tex(path), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	t.custom_minimum_size = size
	t.clip_contents = true
	return t

func cosmetic(id: String) -> Dictionary:
	if id != "":
		for items in [G.cfg.alliance.cosmetics.titles, G.cfg.alliance.cosmetics.frames]:
			for x in items:
				if x.id == id:
					return x
	return {}

func cosmetic_art(id: String) -> Texture2D:
	var x := cosmetic(id)
	return tex("res://art/cosmetics/%s.png" % x.art) if not x.is_empty() else null

func _hide_at(node: Control, until: float) -> void:
	if until <= 0:
		return
	if until <= G.now():
		node.hide()
		return
	var timer := Timer.new()
	timer.one_shot = true
	timer.autostart = true
	timer.wait_time = maxf(0.01, (until - G.now()) / 1000.0)
	timer.timeout.connect(node.hide)
	node.add_child(timer)

func title_plate(data: Dictionary, width := 230) -> Control:
	var slot_box := Control.new()
	slot_box.custom_minimum_size = Vector2(width, width / 5.0)
	slot_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	slot_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var id := str(data.get("title", ""))
	var x := cosmetic(id)
	if not x.is_empty():
		var plate := image(cosmetic_art(id), TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		slot_box.add_child(plate)
		cover(plate)
		var text := title(x.name, 30, Color("ffebad"))
		text.add_theme_font_size_override("font_size", int(width * 0.12))
		center(text)
		outline(text, 2)
		plate.add_child(text)
		cover(text)
		_hide_at(plate, data.get("titleUntil", 0))
	return slot_box

func avatar(data: Dictionary, side: int) -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(side, side)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hero = data.get("hero")
	var face_pic := image(portrait(hero, Vector2(side, side), 0.58) if hero else nav_art("heroes"), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	box.add_child(face_pic)
	cover(face_pic)
	face_pic.clip_contents = true
	face_pic.offset_left = side * 0.065
	face_pic.offset_right = -side * 0.065
	face_pic.offset_top = side * 0.15
	face_pic.offset_bottom = -side * 0.05
	var art := cosmetic_art(data.get("frame", ""))
	if art != null:
		var border := image(art, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		box.add_child(border)
		cover(border)
		_hide_at(border, data.get("frameUntil", 0))
	return box

## 立绘头像：取画面上部的脸。
func face(id: String, size := Vector2(150, 170)) -> Control:
	var q: String = G.get_cfg("heroes", id).quality
	var p := PanelContainer.new()
	p.custom_minimum_size = size
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", skin("card_" + QKEY[q], 7))
	var shown := portrait(id, size - Vector2(14, 14), 0.52)
	if shown != null:
		var t := image(shown, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		p.add_child(t)
	else:
		p.add_child(mid(title(Lang.say(G.get_cfg("heroes", id).name).left(1), 64, QUALITY[q])))
	return p

func num(n) -> String:
	var v := int(n)
	if Lang.en:
		return "%.1fM" % (v / 1000000.0) if v >= 1000000 else "%.1fK" % (v / 1000.0) if v >= 10000 else str(v)
	if v >= 100000000:
		return "%.1f亿" % (v / 100000000.0)
	if v >= 10000:
		return "%.1f万" % (v / 10000.0)
	return str(v)

func duration(ms: float) -> String:
	var s := int(ceil(maxf(ms, 0) / 1000.0))
	if s >= 86400:
		return ("%dd %dh" if Lang.en else "%d天%d时") % [s / 86400, s % 86400 / 3600]
	if s >= 3600:
		return "%d:%02d:%02d" % [s / 3600, s % 3600 / 60, s % 60]
	return "%02d:%02d" % [s / 60, s % 60]

func amounts(d: Dictionary, check := false) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 24)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in d:
		if int(d[k]) > 0:
			var short: bool = check and G.have(k) < int(d[k])
			var c := HBoxContainer.new()
			c.add_theme_constant_override("separation", 8)
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c.add_child(icon(k, 46))
			c.add_child(label("%s %s" % [nm(k), num(d[k])], 28, Color("d2705c") if short else DIM))
			f.add_child(c)
	return f

## 窄处的奖励：只列图与数，放不下便换行；轻点可看全名。
func gains(d: Dictionary) -> HFlowContainer:
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 20)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	for k in d:
		var c := row(h, 6)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(icon(k, 50))
		# 加速令图样相同，须写明时长
		var span := nm(k).get_slice("·", 1) if nm(k).contains("·") else ""
		c.add_child(label(("%s ×%s" % [Lang.say(span), num(d[k])]).strip_edges(), 28, DIM))
	h.gui_input.connect(func(e):
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			toast("、".join(d.keys().map(func(k): return "%s ×%s" % [nm(k), num(d[k])]))))
	return h

func affordable(d: Dictionary) -> bool:
	for k in d:
		if G.have(k) < int(d[k]):
			return false
	return true

## 倒计时进度条；到点后向服务器对一次账。
func countdown(start: float, end: float, prefix := "", finished := Callable()) -> Control:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	var l := label("", 26, DIM)
	var b := bar(0, 1, 12)
	v.add_child(l)
	v.add_child(b)
	var t := Timer.new()
	t.wait_time = 0.25
	t.autostart = true
	v.add_child(t)
	var tick := func():
		var left := end - G.now()
		l.text = prefix + ("即将完成" if left <= 0 else duration(left))
		b.value = clampf((G.now() - start) / maxf(end - start, 1), 0, 1)
		if left <= -200:
			t.stop()
			if not v.is_inside_tree():
				t.autostart = false
			elif finished.is_valid():
				finished.call()
			else:
				G.sync()
	t.timeout.connect(tick)
	tick.call()
	return v

# ---- 弹窗与提示 ----
func toast(text: String) -> void:
	if root == null:
		return
	if _toasts == null:
		_toasts = VBoxContainer.new()
		_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		_toasts.offset_top = 372
		_toasts.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_toasts.z_index = 100
		root.add_child(_toasts)
	if _toasts.get_child_count() > 2:
		_toasts.get_child(0).queue_free()
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel", skin("slab_hot", 18))
	var l := label(text, 30)
	if Lang.say(text).length() > (48 if Lang.en else 26):
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 860
	p.add_child(l)
	_toasts.add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)

func reward_toast(d) -> void:
	if typeof(d) != TYPE_DICTIONARY or root == null:
		return
	Sfx.play("reward", 0)
	Sfx.buzz(25)
	var i := 0
	for k in d:
		if int(d[k]) <= 0:
			continue
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", skin("slab_hot", 20))
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.z_index = 65
		var pr := HBoxContainer.new()
		pr.add_theme_constant_override("separation", 14)
		pr.add_child(icon(k, 72))
		pr.add_child(label("%s  +%s" % [nm(k), num(d[k])], 32, Color("f0ddb2")))
		p.add_child(pr)
		root.add_child(p)
		var at := Vector2(root.size.x * (0.27 if i % 2 == 0 else 0.73), root.size.y * 0.42 + (i / 2) * 104)
		p.position = at - p.size / 2
		p.pivot_offset = p.size / 2
		p.scale = Vector2.ZERO
		var t := p.create_tween()
		t.tween_interval(i * 0.06)
		t.tween_property(p, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_interval(0.75)
		t.tween_property(p, "position", Vector2(root.size.x * 0.5 - p.size.x / 2, 60), 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(p, "scale", Vector2.ONE * 0.3, 0.42).set_ease(Tween.EASE_IN)
		t.tween_callback(p.queue_free)
		i += 1
	if i:
		sparks(Vector2(root.size.x / 2, root.size.y * 0.46))
		get_tree().create_timer(1.5 + i * 0.06).timeout.connect(func(): Sfx.play("coin"))

## builder(body) 会在数据变化时重新执行。
func modal(text: String, builder: Callable, height := 0.74) -> Control:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.66)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.z_index = 20
	root.add_child(shade)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", skin("panel", 46))
	p.anchor_left = 0.035
	p.anchor_right = 0.965
	p.anchor_top = (1.0 - height) / 2
	p.anchor_bottom = 1.0 - p.anchor_top
	shade.add_child(p)
	var v := col(p, 22)
	var head := row(v)
	var name_l := title(text)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_l)
	var shut := glyph("g_close", "关闭", close_modal)
	shut.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(shut)
	var body := scroll(v)
	shade.set_meta("body", body)
	shade.set_meta("builder", builder)
	shade.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			close_modal())
	_modals.append(shade)
	builder.call(body)
	Sfx.play("open")
	shade.color.a = 0.74
	p.modulate.a = 0
	# 版面不许跳：开窗片刻内按内容定高，此后顶边不动、高度只增不减；带页签的一开始就用满高
	var born := Time.get_ticks_msec()
	var fit := func():
		if is_instance_valid(p) and is_instance_valid(body) and shade.get_meta("fit", true):
			var need: float = body.get_combined_minimum_size().y + maxf(250, head.get_combined_minimum_size().y + 164)
			if shade.has_meta("foot_frame"):
				need += shade.get_meta("foot_frame").get_combined_minimum_size().y + 22
			var full := root.size.y * height
			var h := full if shade.has_meta("tall") else clampf(need, minf(420, full), full)
			var settled := Time.get_ticks_msec() - born > 250
			if shade.has_meta("dock"):
				if not settled:
					p.anchor_top = 1.0 - h / root.size.y
					p.anchor_bottom = 1.0
			elif settled:
				p.anchor_bottom = maxf(p.anchor_bottom, minf(p.anchor_top + h / root.size.y, 0.985))
			else:
				p.anchor_top = 0.5 - h / root.size.y / 2
				p.anchor_bottom = 0.5 + h / root.size.y / 2
	body.minimum_size_changed.connect(func(): fit.call_deferred())
	fit.call()
	var tw := shade.create_tween().set_parallel()
	tw.tween_property(shade, "self_modulate:a", 1.0, 0.2).from(0.0)
	tw.tween_property(p, "modulate:a", 1.0, 0.16)
	p.offset_transform_enabled = true
	tw.tween_property(p, "offset_transform_position:y", 0.0, 0.34).from(90.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	cascade(body)
	return shade

## 自屏幕下缘升起的半页，上方景物不遮。
func sheet(text: String, builder: Callable, height := 0.56) -> Control:
	var m := modal(text, builder, height)
	m.set_meta("dock", true)
	m.color.a = 0.0
	var p: Control = m.get_child(0)
	p.anchor_left = 0.0
	p.anchor_right = 1.0
	var top := (p.get_child(0).get_child(0) as Control)
	top.add_theme_constant_override("separation", 10)
	m.get_meta("body").minimum_size_changed.emit()
	return m

## 整页场景：一景铺满，上方敞亮，往下渐沉，内容浮于其上，不用弹窗框。
const SCENE_SPARE := {"p_letter": "desk", "p_armory": "forge", "p_academy": "academy"}
func page(text: String, scene: String, builder: Callable, top := 0.27) -> Control:
	var m := modal(text, builder, 0.9)
	m.set_meta("fit", false)
	m.set_meta("full", Time.get_ticks_msec())
	m.color = Color(0.05, 0.036, 0.026, 1)
	var file := "res://art/scenes/%s.jpg" % scene
	if not ResourceLoader.exists(file):
		file = "res://art/scenes/%s.jpg" % SCENE_SPARE.get(scene, "council")
	var pic := picture(file, Vector2.ZERO)
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_child(pic)
	m.move_child(pic, 0)
	var veil := TextureRect.new()
	veil.texture = wash([Color(0.06, 0.042, 0.03, 0), Color(0.06, 0.042, 0.03, 0.62), Color(0.06, 0.042, 0.03, 0.74)], [0.0, 0.17, 1.0])
	veil.anchor_top = maxf(top - 0.12, 0)
	veil.anchor_right = 1
	veil.anchor_bottom = 1
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(veil)
	m.move_child(veil, 1)
	var p: Control = m.get_child(2)
	p.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	p.anchor_left = 0.04
	p.anchor_right = 0.96
	p.anchor_top = top
	p.anchor_bottom = 0.985
	var head: Label = p.get_child(0).get_child(0).get_child(0)
	head.add_theme_font_size_override("font_size", 76)
	head.add_theme_color_override("font_color", Color("f3dfae"))
	outline(head, 16, Color(0.05, 0.03, 0.02, 0.9))
	pic.pivot_offset = Vector2(540, 300)
	pic.create_tween().tween_property(pic, "scale", Vector2.ONE, 0.7).from(Vector2.ONE * 1.07).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return m

## 可点选的器物格：图、名、角标；选中描金，未开者压暗上锁。
func cell(art: String, text: String, size: Vector2, on: bool, state: String, action: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = size
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(k, skin("slab_hot" if on else "slab", 8) if k != "focus" else StyleBoxEmpty.new())
	var t := picture(art, Vector2.ZERO)
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	t.offset_left = 12
	t.offset_right = -12
	t.offset_top = 14
	t.offset_bottom = -46
	b.add_child(t)
	var l := label(text, 27, Color("f3dfae") if on else TEXT)
	l.clip_text = true
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -48
	l.offset_bottom = -10
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if Lang.en and size.y > 0 and Lang.say(text).length() > 6:
		# 英文名长，压小一号并折成两行
		l.clip_text = false
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 22)
		l.add_theme_constant_override("line_spacing", -6)
		l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	elif size.x > 0:
		fit(l, size.x - 12)
		l.max_lines_visible = 2
		for w in Lang.say(text).replace("-", " ").split(" "):
			# 单词不拆，长词再缩
			var wide := l.get_theme_font("font").get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			if size.x > 0 and wide > size.x - 18:
				l.add_theme_font_size_override("font_size", int(22 * (size.x - 18) / wide))
		l.offset_left = 8
		l.offset_right = -8
		l.offset_top = -64
		t.offset_bottom = -62
	b.add_child(l)
	if state == "locked":
		t.modulate = Color(0.34, 0.32, 0.3)
		l.modulate = Color(0.6, 0.58, 0.55)
		var k := picture("res://art/orn/lock.png", Vector2(46, 46))
		k.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		k.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		k.position += Vector2(-23, -38)
		b.add_child(k)
	elif state != "":
		var q := title(state, 30, Color("f3dfae"))
		outline(q, 10)
		q.position = Vector2(16, 10)
		b.add_child(q)
	juice(b, "tab")
	b.set_meta("cell", true)
	_press_once(b, action)
	return b

func grid(parent: Node, columns: int, gap := 12) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", gap)
	g.add_theme_constant_override("v_separation", gap)
	parent.add_child(g)
	return g

func icon_of(path: String, size: float) -> TextureRect:
	return art("res://art/%s.png" % path, size)

func art(path: String, size: float) -> TextureRect:
	var t := picture(path, Vector2(size, size))
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return t

func refresh_modal(force := false) -> void:
	if _modals.is_empty():
		return
	var m: Control = _modals.back()
	if m.get_meta("static", false):
		return
	if m.has_meta("refresh"):
		m.get_meta("refresh").call()
		return
	var f := get_viewport().gui_get_focus_owner()
	if not force and f is LineEdit:
		return
	clear(m.get_meta("body"))
	if m.has_meta("foot"):
		clear(m.get_meta("foot"))
	m.get_meta("builder").call(m.get_meta("body"))

## 自带骨架的整页或浮层仍使用同一返回栈。
func mount_modal(m: Control, refresh: Callable) -> void:
	m.set_meta("refresh", refresh)
	m.z_index = 20
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(m)
	_modals.append(m)
	Sfx.play("open")

func top_modal() -> Control:
	return null if _modals.is_empty() else _modals.back()

## 等待回包时原窗可能被释放，不能把它和当前无弹窗都当作 null。
func view_id() -> int:
	var view := top_modal()
	if view == null:
		view = root.get("screen")
	return view.get_instance_id() if is_instance_valid(view) else 0

func close_if(modal, all := false) -> void:
	if is_instance_valid(modal) and top_modal() == modal:
		if all:
			close_all()
		else:
			close_modal()

func close_modal() -> void:
	if not _modals.is_empty():
		var m: Control = _modals.pop_back()
		root.uncover()
		Sfx.play("back")
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := m.create_tween()
		t.tween_property(m, "modulate:a", 0.0, 0.14)
		t.tween_callback(m.queue_free)
		refresh_modal.call_deferred(true)

## 有整页铺满时，底下的城池与顶栏不必再画。
func paged() -> bool:
	return _modals.any(func(m): return Time.get_ticks_msec() - int(m.get_meta("full", 1 << 60)) > 400)

func close_all() -> void:
	if root != null and not _modals.is_empty():
		root.uncover()
	while not _modals.is_empty():
		_modals.pop_back().queue_free()

func has_modal() -> bool:
	return not _modals.is_empty()

## 控件所在的弹窗；不在弹窗里则为空。
func modal_of(n: Node) -> Control:
	while n != null and not n in _modals:
		n = n.get_parent()
	return n

## 弹窗底部的固定区，高度不随内容变，放得下多少写多少，余者在其中滚动。选中项的详情放这里，上方列表便不会被推动。
func foot(body: Node, height: float) -> VBoxContainer:
	var m := modal_of(body)
	if m.has_meta("foot"):
		return m.get_meta("foot")
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", skin("slab_hot", 24))
	frame.custom_minimum_size.y = height
	m.get_meta("body").get_parent().get_parent().add_child(frame)
	var v := scroll(frame)
	m.set_meta("foot", v)
	return v

## 弹窗与整页底部的操作区：主要操作一律放这里，单手够得着，内容滚动也不离位；高度随内容，空着时自行收起。
func dock(b: Node, sep := 12) -> VBoxContainer:
	var m := modal_of(b)
	if m.has_meta("foot"):
		return m.get_meta("foot")
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", skin("slab_hot", 24))
	frame.hide()
	var v := col(frame, sep)
	v.child_order_changed.connect(func(): frame.visible = v.get_child_count() > 0)
	m.get_meta("body").get_parent().get_parent().add_child(frame)
	m.set_meta("foot", v)
	m.set_meta("foot_frame", frame)
	return v

## 定高的一格：内容迟到或增减都不推动四邻。
func slot(parent: Node, height: float, sep := 8) -> VBoxContainer:
	var v := col(parent, sep)
	v.custom_minimum_size.y = height
	return v

## 弹窗内的分页签；点选后重建内容。每项 [标识, 名]，第三位为真则点红点。
func tabs(parent: Node, list: Array, now: String, choose: Callable) -> Container:
	var r: Container = row(parent, 4) if list.size() < 7 else GridContainer.new()
	if r is GridContainer:
		r.columns = ceili(list.size() / 2.0)
		for side in ["h_separation", "v_separation"]:
			r.add_theme_constant_override(side, 4)
		parent.add_child(r)
	var m := modal_of(parent)
	if m != null:
		m.set_meta("tall", true)
	for t in list:
		var b := button(t[1], func():
			choose.call(t[0])
			refresh_modal(true))
		b.custom_minimum_size = Vector2(0, 80)
		b.set_meta("tab", true)
		for g in b.get_groups(): # 页签与同名按钮不可混淆，免得军师指错
			if g.begins_with("g_"):
				b.remove_from_group(g)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if list.size() > 4 or Lang.en:
			b.add_theme_font_size_override("font_size", 27 if not Lang.en else 28 if list.size() < 5 else 24)
		for k in ["normal", "hover"]:
			b.add_theme_stylebox_override(k, skin("tab_on" if t[0] == now else "tab", 8))
		if t.size() > 2 and t[2]:
			badge(b, -1)
		r.add_child(b)
	return r
