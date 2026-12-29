extends RefCounted
## page / screen：整页骨架、滚动与重绘；popup / confirm：小窗。
## identity / segments / link / progress / status / secondary / stepper：同盟常用控件。
## card / note / number / progress(key) / sheen：随真实数据滚动、流光；backdrop_of：场景垫底，rim：其上描边。
## heading / table_row / medal / empty / loading / retry / red_dot：列表与状态。

const INK := Color("21160f")
const GOLD := Color("e2b676")
const TEXT := Color("e9d2ac")
const DIM := Color("bfa383")
const GREEN := Color("c0d885")
const AMBER := Color("efbf67")
const RED := Color("e58169")
const MARGINS := {"card": [40, 40], "field": [24, 24], "tab": [28, 28], "tab_on": [28, 28],
	"btn_red": [32, 32], "btn_amber": [32, 32], "btn_off": [32, 32], "btn_gold": [150, 32],
	"chip": [20, 20], "plate": [110, 24], "pick": [28, 28], "pick_on": [28, 28], "panel": [28, 28],
	"btn_dark": [32, 32], "nav_on": [24, 24], "ribbon": [28, 12], "row_on": [28, 28],
	"chip_green": [20, 20], "chip_amber": [20, 20], "chip_blue": [20, 20],
	"chip_gray": [20, 20], "chip_red": [20, 20], "bar_bg": [16, 8], "bar_fill": [16, 8],
	"panel_red": [32, 32], "popup": [48, 48]}
const BACKS := {"field": "160f0b", "tab_on": "71281c", "btn_red": "79271b", "btn_amber": "744719",
	"btn_gold": "b78746", "btn_off": "2d251e", "chip": "584023", "pick_on": "732d20",
	"btn_dark": "342a20", "nav_on": "8d382b", "ribbon": "342a20", "row_on": "4e3826",
	"chip_green": "34432b", "chip_amber": "554022", "chip_blue": "30404a", "chip_gray": "3d3831",
	"chip_red": "64342f", "bar_bg": "17120e", "bar_fill": "b48444", "panel_red": "8d382b", "popup": "342a20"}
# 几张底图原色偏橙，压暗去橙后与底色相融
const TINTS := {"btn_dark": Color(0.66, 0.78, 0.92), "nav_on": Color(0.86, 0.86, 0.86), "ribbon": Color(0.9, 0.9, 0.9),
	"row_on": Color(0.8, 0.8, 0.95), "popup": Color(0.72, 0.8, 0.95), "field": Color(0.72, 0.68, 0.64)}
const SURFACE := Color("342a20")
const GROUND := Color("211b16")
const BRONZE := Color("c4a36a")
const IVORY := Color("f0e0c2")
const MUTED := Color("a99b85")
static var _raw_textures := {}

static func texture(id: String, ext := "png") -> Texture2D:
	var path := "res://art/guild/%s.%s" % [id, ext]
	if ResourceLoader.exists(path):
		return UI.tex(path)
	if _raw_textures.has(path):
		return _raw_textures[path]
	if not FileAccess.file_exists(path):
		return null
	var data := FileAccess.get_file_as_bytes(path)
	var raw := Image.new()
	var error := raw.load_jpg_from_buffer(data) if ext == "jpg" else raw.load_png_from_buffer(data)
	if error != OK:
		return null
	var t := ImageTexture.create_from_image(raw)
	_raw_textures[path] = t
	return t

static func skin(id: String, x := 0, y := 0) -> StyleBox:
	var t := texture(id)
	var s: StyleBox
	if t == null:
		s = UI.box(Color(BACKS.get(id, "2c2017")), Color("a97841") if id.ends_with("_on") or id.begins_with("btn") else Color("785e40"), 2, 8)
	else:
		var art := StyleBoxTexture.new()
		art.texture = t
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			art.set_texture_margin(side, MARGINS.get(id, [24, 24])[side % 2])
		art.modulate_color = TINTS.get(id, Color.WHITE)
		s = art
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		s.set_content_margin(side, x if side % 2 == 0 else y)
	return s

static func panel(id: String, x := 0, y := 0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", skin(id, x, y))
	return p

static func caption(message: String, size_: int, color := TEXT, title := false) -> Label:
	var l := UI.title(message, size_, color) if title else UI.label(message, size_, color)
	l.add_theme_font_size_override("font_size", size_)
	return l

## 会换行的说明文字。
static func note(message: String, size_ := 27, color := MUTED) -> Label:
	var l := UI.label(message, size_, color, true)
	l.add_theme_font_size_override("font_size", size_)
	return l

## 卡片及其内的竖排：往返回值里加东西即可。PanelContainer 直接放多件会叠在一处，别那样用。
static func card(parent: Node, x := 28, y := 22, id := "card", sep := 10) -> VBoxContainer:
	var p := panel(id, x, y)
	parent.add_child(p)
	return UI.col(p, sep)

static func trim(l: Label) -> Label:
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

static func button_style(b: Button, id: String) -> void:
	var style := StyleBoxEmpty.new() if id == "" else skin(id, 16)
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, style)
	b.add_theme_stylebox_override("disabled", skin("btn_off", 16))

static func button(message: String, action: Callable, id: String, size_: Vector2, font_size := 38) -> Button:
	var b := Button.new()
	b.text = message
	b.custom_minimum_size = size_
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", UI.title_font)
	b.add_theme_font_size_override("font_size", font_size)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, Color("302014") if id == "btn_gold" else TEXT)
	b.add_theme_color_override("font_disabled_color", Color("ab9b84"))
	b.add_theme_constant_override("icon_max_width", 38)
	b.add_theme_constant_override("h_separation", 12)
	button_style(b, id)
	UI._wire(b, message, action)
	return b

static func gap(parent: Node, height: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = height
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c

static func inset(parent: Node, left: int, right: int, top := 0, bottom := 0) -> MarginContainer:
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for pair in [["left", left], ["right", right], ["top", top], ["bottom", bottom]]:
		m.add_theme_constant_override("margin_" + pair[0], pair[1])
	parent.add_child(m)
	return m

static func rule(tone := Color("725232"), thick := 1) -> ColorRect:
	var l := ColorRect.new()
	l.color = tone
	l.custom_minimum_size.y = thick
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func icon(id: String, side: int, spare: String) -> Control:
	var t := texture(id)
	if t == null:
		t = texture("i_" + id)
	if t != null:
		var pic := UI.image_of(t, side)
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if id.begins_with("g_") or id.begins_with("nav_"):
			pic.self_modulate = Color(1.35, 1.35, 1.35)
		return pic
	var l := caption(spare, roundi(side * 0.8), GOLD)
	l.custom_minimum_size = Vector2(side, side)
	UI.center(l)
	return l

static func section(parent: Node, message: String) -> void:
	var row := UI.row(parent, 14)
	row.add_child(icon("dot", 23, "◇"))
	row.add_child(caption(message, 35, TEXT, true))
	row.add_child(UI.wide(rule()))

static func edit_style(e: Control, icon_pad := 0) -> void:
	var style := skin("field", 22, 9)
	style.set_content_margin(SIDE_LEFT, 22 + icon_pad)
	e.add_theme_stylebox_override("normal", style)
	e.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	e.add_theme_font_size_override("font_size", 31)
	e.add_theme_color_override("font_color", TEXT)
	e.add_theme_color_override("font_placeholder_color", DIM)

static func field(hint: String, limit: int, value := "", icon_pad := 0) -> LineEdit:
	var e := UI.field(hint, limit, 64, value, true)
	edit_style(e, icon_pad)
	return e

static func chip(level: int) -> Control:
	var p := panel("chip", 10, 0)
	p.custom_minimum_size = Vector2(76, 36)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(UI.mid(caption("%d级" % level, 27, AMBER, true)))
	return p

static func scene(parent: Node, id: String, height: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = height
	c.clip_contents = true
	parent.add_child(c)
	var t := texture(id, "jpg")
	var native := t != null
	if t == null:
		t = UI.tex("res://art/scenes/p_guild.jpg")
	var pic := UI.image(t, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	c.add_child(pic)
	if native:
		pic.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		var fit := func(): pic.offset_bottom = maxf(c.size.y, c.size.x * t.get_height() / t.get_width())
		c.resized.connect(fit)
		fit.call()
	else:
		UI.cover(pic)
	return c

static func tabs(parent: Node, options: Dictionary, choose: Callable) -> Dictionary:
	var row := UI.row(parent, 8)
	var buttons := {}
	for k in options:
		var b := button(options[k], choose.bind(k), "tab", Vector2(0, 78))
		b.set_meta("tab", true)
		row.add_child(UI.wide(b))
		var tip := icon("tab_tip", 24, "◆")
		b.add_child(tip)
		tip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		tip.offset_left = -24
		tip.offset_right = 24
		tip.offset_top = -8
		tip.offset_bottom = 16
		tip.visible = false
		tip.name = "Tip"
		buttons[k] = b
	return buttons

static func select_tab(buttons: Dictionary, key: String) -> void:
	for k in buttons:
		button_style(buttons[k], "tab_on" if k == key else "tab")
		buttons[k].get_node("Tip").visible = k == key

static func page(message: String, refresh: Callable, back_text := "") -> Dictionary:
	var m := ColorRect.new()
	m.color = INK
	m.set_meta("full", Time.get_ticks_msec())
	m.set_meta("alliance", true)
	UI.mount_modal(m, refresh)
	var ground := UI.image(texture("ground", "jpg"), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	m.add_child(ground)
	UI.cover(ground)
	var v := UI.col(m, 0)
	UI.cover(v)
	var safe := gap(v, 0)
	var apply_safe := func(): safe.custom_minimum_size.y = UI.root.safe_top()
	m.resized.connect(apply_safe)
	apply_safe.call()
	var head := Control.new()
	head.custom_minimum_size.y = 74
	v.add_child(head)
	var title_ := caption(message, 52, TEXT, true)
	head.add_child(title_)
	UI.cover(title_)
	UI.center(title_)
	if back_text != "":
		for x in [-166, 166]:
			var ornament := icon("knot", 27, "◇")
			head.add_child(ornament)
			ornament.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
			ornament.offset_left = x - 41
			ornament.offset_right = x + 41
			ornament.offset_top = -13.5
			ornament.offset_bottom = 13.5
	var t := texture("back")
	var b := button(("‹  " if t == null else "") + back_text, UI.close_modal, "", Vector2(146, 74), 34)
	b.name = "GuildBack"
	b.icon = t
	if back_text == "":
		b.custom_minimum_size.x = 106
	b.add_to_group("g_back")
	head.add_child(b)
	b.position.x = 24
	var divider := ColorRect.new()
	divider.color = Color("765637")
	divider.position = Vector2(205 if back_text != "" else 158, 10)
	divider.size = Vector2(2, 52)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(divider)
	v.add_child(rule(Color("a47a48"), 2))
	var body := UI.col(v, 0)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.set_meta("body", body)
	return {"modal": m, "body": body, "head": head, "title": title_}

static func screen(message: String, builder: Callable = Callable()) -> Dictionary:
	var p := page(message, Callable())
	p.modal.color = GROUND
	# 页底淡淡一段城墙，长屏留白处不空
	var wall := texture("f_wall", "jpg")
	if wall != null:
		var far := UI.image(wall, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		far.modulate = Color(1, 1, 1, 0.5)
		far.material = UI.shader("guild_fade")
		p.modal.add_child(far)
		p.modal.move_child(far, 1)
		far.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		far.offset_top = -660
	var safe := gap(p.body.get_parent(), 0)
	var fit_safe := func():
		var win := DisplayServer.window_get_size()
		if OS.get_name() == "Android" and win.y > 0:
			safe.custom_minimum_size.y = maxf(0, win.y - DisplayServer.get_display_safe_area().end.y) * UI.root.size.y / win.y
	p.modal.resized.connect(fit_safe)
	fit_safe.call()
	var frame := inset(p.body, 16, 16, 12, 12)
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var col := UI.col(frame, 0)
	var body := UI.scroll(col)
	body.add_theme_constant_override("separation", 16)
	var scroll := body.get_parent() as ScrollContainer
	p["content"] = body
	p["scroll"] = scroll
	p.modal.set_meta("body", body)
	p.modal.set_meta("scroll", scroll)
	if builder.is_valid():
		p.modal.set_meta("refresh", func():
			if not editing(p.modal):
				redraw(body, builder))
		builder.call(body)
	return p

static func redraw(body: Control, builder: Callable, at := -1) -> void:
	var scroll := body.get_parent() as ScrollContainer
	var offset := scroll.scroll_vertical if at < 0 else at
	UI.clear(body)
	var m := UI.modal_of(body)
	if m != null and m.has_meta("foot"):
		UI.clear(m.get_meta("foot"))
	builder.call(body)
	restore(scroll, offset)

static func dock(b: Node, sep := 12) -> VBoxContainer:
	return UI.dock(b, sep)

## 翻页条，放在页底。
static func pager(b: Node, at: int, pages: int, go: Callable) -> void:
	if pages <= 1:
		return
	var nav := UI.row(dock(b), 12)
	for step in [-1, 1]:
		var button := glyph("back" if step < 0 else "g_next", "上一页" if step < 0 else "下一页", go.bind(at + step))
		button.disabled = at + step < 0 or at + step >= pages
		button.custom_minimum_size.x = 160
		nav.add_child(button)
		if step < 0:
			nav.add_child(UI.wide(UI.mid(caption("%d / %d" % [at + 1, pages], 28, MUTED))))

static func restore(scroll: ScrollContainer, offset: int) -> void:
	await scroll.get_tree().process_frame
	if is_instance_valid(scroll) and scroll.is_inside_tree():
		scroll.set_deferred("scroll_vertical", offset)

static func popup(message: String, builder: Callable, height := 0.65) -> Control:
	var m := UI.modal(message, builder, height)
	m.get_child(0).add_theme_stylebox_override("panel", skin("popup", 46, 46))
	m.set_meta("alliance", true)
	return m

static func confirm(message: String, explanation: String, action: Callable) -> void:
	popup(message, func(b):
		b.add_child(caption(explanation, 32, IVORY))
		b.get_child(0).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UI.share(b, [secondary("取消", UI.close_modal), button("确认", func():
			UI.close_modal()
			await action.call(), "btn_red", Vector2(0, 76), 34)]), 0.45)

static func identity(parent: Node, data: Dictionary, lines: Array, height := 284, action := Callable(), backdrop := "s_hall") -> VBoxContainer:
	var base := panel("card", 2, 2)
	parent.add_child(base)
	var art := Control.new()
	art.custom_minimum_size.y = height
	art.clip_contents = true
	base.add_child(art)
	var bg := ColorRect.new()
	bg.color = SURFACE
	art.add_child(bg)
	UI.cover(bg)
	backdrop_of(art, backdrop)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	art.add_child(h)
	UI.cover(h)
	h.offset_left = 16
	h.offset_right = -300
	var flag: Control = load("res://scripts/alliance/badge.gd").new(data.get("badge", {}), data.get("tag", ""), roundi(height * 0.88))
	h.add_child(flag)
	flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v := UI.col(h, 8)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(trim(caption("【%s】%s" % [data.get("tag", ""), data.get("name", "")], 42, IVORY, true)))
	for entry in lines:
		v.add_child(trim(caption(entry, 30, IVORY)))
	rim(art)
	if action.is_valid():
		var hit := button("", action, "", Vector2.ZERO)
		hit.tooltip_text = "同盟资料"
		art.add_child(hit)
		UI.cover(hit)
	return v

## 场景图垫底：左侧压暗以托文字，右侧露出画面，几点余烬浮动。
static func backdrop_of(host: Control, id: String, dark := 0.94, embers := 8) -> void:
	var t := texture(id, "jpg")
	if t == null:
		return
	var image := UI.image(t, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	host.add_child(image)
	UI.cover(image)
	var tone := Color("150f0b")
	var veil := UI.image(UI.wash([Color(tone, dark), Color(tone, dark * 0.86), Color(tone, 0.12)], [0.0, 0.52, 0.92], Vector2(1, 0)))
	host.add_child(veil)
	UI.cover(veil)
	if embers > 0:
		var p := UI.motes(host, Color(1.0, 0.66, 0.3, 0.55), embers, 26)
		var fit := func():
			p.position = Vector2(host.size.x * 0.72, host.size.y)
			p.emission_rect_extents = Vector2(host.size.x * 0.26, 12)
		p.lifetime = 7
		host.resized.connect(fit)
		fit.call()

## 画面之上再压一圈卡片描边。
## 行内右侧小景：左缘渐隐，四边让出框线。
static func side_art(host: Control, id: String, from := 0.45) -> void:
	var t := texture(id, "jpg")
	if t == null:
		return
	var pic := UI.image(t, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	pic.material = UI.shader("guild_side")
	host.add_child(pic)
	UI.cover(pic)
	pic.anchor_left = from
	pic.offset_right = -5
	pic.offset_top = 5
	pic.offset_bottom = -5

static func rim(host: Control) -> void:
	var p := Panel.new()
	var s := UI.box(Color.TRANSPARENT, Color("8f7148"), 2, 6)
	s.draw_center = false
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(p)
	UI.cover(p)

static func segments(parent: Node, entries: Array, selected: String, choose: Callable) -> HBoxContainer:
	var row := UI.row(parent, 8)
	for entry in entries:
		var b := button(entry[1], choose.bind(entry[0]), "nav_on" if entry[0] == selected else "btn_dark", Vector2(0, 76), 33)
		b.set_meta("tab", true)
		row.add_child(UI.wide(b))
	return row

static func link(parent: Node, message: String, art: String, action: Callable, detail := "", count := 0) -> Button:
	var b := button("", action, "panel", Vector2(0, 92))
	b.tooltip_text = message
	parent.add_child(b)
	var inner := inset(b, 18, 20)
	UI.cover(inner)
	var h := UI.row(inner, 18)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if art != "":
		h.add_child(icon(art, 53, "◇"))
	h.add_child(caption(message, 32, GOLD, true))
	var tail := trim(caption(detail, 28, IVORY))
	h.add_child(UI.wide(tail))
	if count > 0:
		var badge := status(str(count), "red")
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(badge)
	h.add_child(icon("g_next", 32, "›"))
	return b

## 给了 key 的进度条从上次所见之值滚到新值，初见时自零而起；重画不会重播。
static var _seen := {}

static func progress(value: float, goal: float, height := 22, key := "") -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = maxf(1, goal)
	bar.step = 0
	bar.show_percentage = false
	bar.custom_minimum_size.y = height
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", skin("bar_bg"))
	bar.add_theme_stylebox_override("fill", skin("bar_fill"))
	bar.value = value
	if key != "" and _seen.get(key) != value:
		bar.value = _seen.get(key, 0.0)
		_seen[key] = value
		bar.tree_entered.connect(func():
			bar.create_tween().tween_property(bar, "value", value, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT), CONNECT_ONE_SHOT)
	return bar

## 正在走动的进度（研究、集结、行军、施工）加一道缓缓扫过的流光。
static func sheen(bar: ProgressBar) -> ProgressBar:
	var light := ColorRect.new()
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	light.material = UI.shader("guild_sheen")
	bar.add_child(light)
	var fit := func(_v = 0): light.size = Vector2(bar.size.x * bar.ratio, bar.size.y)
	bar.resized.connect(fit)
	bar.value_changed.connect(fit)
	return bar

## 同上，用于数字。
static func number(l: Label, value: int, key: String, prefix := "") -> Label:
	var from: int = _seen.get(key, value)
	_seen[key] = value
	l.text = prefix + UI.num(value)
	if from != value:
		l.tree_entered.connect(func(): UI.roll(l, from, value, prefix), CONNECT_ONE_SHOT)
	return l

static func status(message: String, tone := "gray") -> PanelContainer:
	var p := panel("chip_" + tone.trim_prefix("chip_"), 15, 4)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(UI.mid(caption(message, 26, IVORY)))
	return p

static func secondary(message: String, action: Callable, enabled := true) -> Button:
	var b := button(message, action, "btn_dark", Vector2(0, 76), 34)
	b.disabled = not enabled
	return b

static func glyph(art: String, label: String, action: Callable, side := 88) -> Button:
	var b := UI.glyph(art, label, action, true, side)
	button_style(b, "btn_dark")
	return b

static func stepper(parent: Node, value: int, minimum: int, maximum: int, change: Callable) -> HBoxContainer:
	var h := UI.row(parent, 8)
	var amount := UI.mid(caption(str(clampi(value, minimum, maximum)), 32, IVORY))
	amount.custom_minimum_size.x = 126
	var adjust := func(delta: int):
		var n := clampi(int(amount.text) + delta, minimum, maximum)
		amount.text = str(n)
		h.get_child(0).disabled = n <= minimum
		h.get_child(2).disabled = n >= maximum
		change.call(n)
	var down := secondary("−", adjust.bind(-1), value > minimum)
	down.custom_minimum_size.x = 76
	down.tooltip_text = "减少"
	h.add_child(down)
	h.add_child(amount)
	var up := secondary("+", adjust.bind(1), value < maximum)
	up.custom_minimum_size.x = 76
	up.tooltip_text = "增加"
	h.add_child(up)
	return h

static func heading(parent: Node, message: String) -> void:
	var h := UI.row(parent, 16)
	h.add_child(UI.wide(rule(Color("8f7148"), 2)))
	h.add_child(_knot())
	h.add_child(caption(message, 38, IVORY, true))
	h.add_child(_knot())
	h.add_child(UI.wide(rule(Color("8f7148"), 2)))

static func _knot() -> Control:
	var k := icon("knot", 36, "◇")
	k.custom_minimum_size.x = 104
	return k

static func table_row(parent: Node, cells: Array, active := false) -> HBoxContainer:
	var p := panel("row_on" if active else "panel", 14, 6)
	parent.add_child(p)
	var h := UI.row(p, 10)
	for cell in cells:
		h.add_child(UI.wide(trim(caption(str(cell), 28, IVORY))) if cell is String else cell)
	return h

static func medal(place: int) -> Control:
	var c := CenterContainer.new()
	c.custom_minimum_size = Vector2(64, 64)
	if place in [1, 2, 3]:
		c.add_child(icon("medal_%d" % place, 64, ""))
	c.add_child(caption(str(place), 28, IVORY if place in [1, 2, 3] else MUTED, true))
	return c

static func empty(parent: Node, message: String, art := "i_empty", note := "") -> void:
	gap(parent, 64)
	parent.add_child(centered(icon(art, 136, "◇")))
	heading(parent, message)
	if note != "":
		parent.add_child(UI.mid(caption(note, 29, MUTED)))

static func loading(parent: Node) -> void:
	parent.add_child(UI.mid(caption("读取中…", 30, MUTED)))

static func retry(parent: Node, action: Callable) -> void:
	parent.add_child(centered(secondary("读取失败，重试", action)))

static func red_dot(target: Control, count := 0) -> void:
	UI.badge(target, count)

static func editing(m: Control) -> bool:
	var focus := m.get_viewport().gui_get_focus_owner()
	return (focus is LineEdit or focus is TextEdit or focus is SpinBox) and m.is_ancestor_of(focus)

static func centered(child: Control) -> CenterContainer:
	var c := CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(child)
	return c

static func clock(end: float, prefix: String, done: Callable) -> Label:
	var label := caption("", 27, MUTED)
	var timer := Timer.new()
	timer.wait_time = 1
	timer.autostart = true
	label.add_child(timer)
	var update := func(): label.text = prefix + UI.duration(maxf(0, end - G.now()))
	update.call()
	timer.timeout.connect(func():
		update.call()
		if G.now() >= end:
			timer.stop()
			done.call())
	return label
