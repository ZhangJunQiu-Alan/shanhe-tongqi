extends Node
## 统一的配色、控件和弹窗。

const INK := Color("120e0b")
const PANEL := Color("231a13")
const PANEL2 := Color("30241a")
const EDGE := Color("6b5232")
const BRONZE := Color("b9935a")
const TEXT := Color("ecdfc8")
const DIM := Color("a99a82")
const RED := Color("8a2c22")
const GREEN := Color("8fa86a")
const QUALITY := {"良": Color("7f94a0"), "优": Color("a578b0"), "绝": Color("d29a45")}
const STATS := ["force", "mind", "guard", "speed"]

func nm(k: String) -> String:
	return G.cfg.labels.get(k, k)

var body_font: Font = preload("res://fonts/body.otf")
var title_font: Font = preload("res://fonts/title.otf")
var theme := Theme.new()
var root: Control
var _modals: Array = []
var _toasts: VBoxContainer
var _tex := {}

func _ready() -> void:
	theme.default_font = body_font
	theme.default_font_size = 32
	theme.set_color("font_color", "Label", TEXT)
	_button_theme("Button", PANEL2, EDGE)
	theme.set_stylebox("normal", "LineEdit", box(INK, EDGE, 2, 6, 18))
	theme.set_stylebox("focus", "LineEdit", box(INK, BRONZE, 3, 6, 18))
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", DIM)
	theme.set_stylebox("background", "ProgressBar", box(INK, EDGE, 1, 4))
	theme.set_stylebox("fill", "ProgressBar", box(Color("8f6a35"), EDGE, 0, 4))
	theme.set_constant("separation", "VBoxContainer", 16)
	theme.set_constant("separation", "HBoxContainer", 16)
	theme.set_constant("h_separation", "GridContainer", 16)
	theme.set_constant("v_separation", "GridContainer", 16)
	G.player_changed.connect(func(): refresh_modal())

func _button_theme(kind: String, bg: Color, edge: Color) -> void:
	theme.set_stylebox("normal", kind, box(bg, edge, 2, 6, 16))
	theme.set_stylebox("hover", kind, box(bg, edge, 2, 6, 16))
	theme.set_stylebox("pressed", kind, box(bg.darkened(0.35), BRONZE, 2, 6, 16))
	theme.set_stylebox("disabled", kind, box(bg.darkened(0.3), edge.darkened(0.4), 2, 6, 16))
	theme.set_stylebox("focus", kind, StyleBoxEmpty.new())
	for s in ["font_color", "font_hover_color", "font_focus_color"]:
		theme.set_color(s, kind, TEXT)
	theme.set_color("font_pressed_color", kind, BRONZE)
	theme.set_color("font_disabled_color", kind, Color("776a58"))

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
	l.add_theme_font_size_override("font_size", size)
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

func button(text: String, action: Callable, primary := false, enabled := true) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 88)
	b.disabled = not enabled
	if primary:
		b.add_theme_stylebox_override("normal", box(RED, BRONZE, 2, 6, 16))
		b.add_theme_stylebox_override("hover", box(RED, BRONZE, 2, 6, 16))
	b.pressed.connect(func():
		if b.has_meta("busy"):
			return
		b.set_meta("busy", true)
		await action.call()
		if is_instance_valid(b):
			b.remove_meta("busy"))
	return b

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
	p.add_theme_stylebox_override("panel", box(PANEL, edge, 2, 8, 22))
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

func scroll(parent: Node) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.scroll_deadzone = 16
	parent.add_child(s)
	return col(s, 18)

func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()

func tex(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]

func picture(path: String, size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.custom_minimum_size = size
	t.clip_contents = true
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

## 立绘头像：取画面上部的脸。
func face(id: String, size := Vector2(150, 170)) -> Control:
	var q: String = G.get_cfg("heroes", id).quality
	var p := PanelContainer.new()
	p.custom_minimum_size = size
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", box(INK, QUALITY[q], 3, 4, 3))
	var source := tex("res://art/heroes/%s.jpg" % id)
	if source != null:
		var a := AtlasTexture.new()
		a.atlas = source
		var w := source.get_width() * 0.62
		a.region = Rect2((source.get_width() - w) / 2, source.get_height() * 0.02, w, minf(w * size.y / size.x, source.get_height() * 0.6))
		var t := TextureRect.new()
		t.texture = a
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(t)
	else:
		var l := title(G.get_cfg("heroes", id).name.left(1), 64, QUALITY[q])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p.add_child(l)
	return p

func num(n) -> String:
	var v := int(n)
	if v >= 100000000:
		return "%.1f亿" % (v / 100000000.0)
	if v >= 10000:
		return "%.1f万" % (v / 10000.0)
	return str(v)

func duration(ms: float) -> String:
	var s := int(ceil(maxf(ms, 0) / 1000.0))
	if s >= 86400:
		return "%d天%d时" % [s / 86400, s % 86400 / 3600]
	if s >= 3600:
		return "%d:%02d:%02d" % [s / 3600, s % 3600 / 60, s % 60]
	return "%02d:%02d" % [s / 60, s % 60]

func amounts(d: Dictionary, check := false) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 24)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in d:
		if int(d[k]) > 0:
			var short: bool = check and G.have(k) < int(d[k])
			f.add_child(label("%s %s" % [nm(k), num(d[k])], 28, Color("d2705c") if short else DIM))
	return f

func affordable(d: Dictionary) -> bool:
	for k in d:
		if G.have(k) < int(d[k]):
			return false
	return true

## 倒计时进度条；到点后向服务器对一次账。
func countdown(start: float, end: float, prefix := "") -> Control:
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
		if left <= -200 and not v.has_meta("done"):
			v.set_meta("done", true)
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
		_toasts.offset_top = 330
		_toasts.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_toasts.z_index = 100
		root.add_child(_toasts)
	if _toasts.get_child_count() > 2:
		_toasts.get_child(0).queue_free()
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel", box(Color(0.07, 0.05, 0.04, 0.95), BRONZE, 2, 6, 22))
	var l := label(text, 32)
	if text.length() > 26:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 860
	p.add_child(l)
	_toasts.add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)

func reward_toast(d) -> void:
	if typeof(d) != TYPE_DICTIONARY:
		return
	var parts := PackedStringArray()
	for k in d:
		if int(d[k]) > 0:
			parts.append("%s+%s" % [nm(k), num(d[k])])
	if parts.size():
		toast("获得 " + "  ".join(parts))

## builder(body) 会在数据变化时重新执行。
func modal(text: String, builder: Callable, height := 0.74) -> Control:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.66)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.z_index = 20
	root.add_child(shade)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(Color("1b140f"), BRONZE, 3, 10, 30))
	p.anchor_left = 0.035
	p.anchor_right = 0.965
	p.anchor_top = (1.0 - height) / 2
	p.anchor_bottom = 1.0 - p.anchor_top
	shade.add_child(p)
	var v := col(p, 22)
	var head := row(v)
	head.add_child(title(text))
	spacer(head)
	head.add_child(button("关闭", close_modal))
	var body := scroll(v)
	shade.set_meta("body", body)
	shade.set_meta("builder", builder)
	shade.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			close_modal())
	_modals.append(shade)
	builder.call(body)
	return shade

func refresh_modal(force := false) -> void:
	if _modals.is_empty():
		return
	var m: Control = _modals.back()
	var f := get_viewport().gui_get_focus_owner()
	if not force and f is LineEdit:
		return
	clear(m.get_meta("body"))
	m.get_meta("builder").call(m.get_meta("body"))

func close_modal() -> void:
	if not _modals.is_empty():
		_modals.pop_back().queue_free()
		refresh_modal.call_deferred(true)

func close_all() -> void:
	while not _modals.is_empty():
		_modals.pop_back().queue_free()

func has_modal() -> bool:
	return not _modals.is_empty()
