class_name Hud extends Control
## 主界面：上为物资与头像，右为可收起的一列，底为聊天条与六个入口。景在中间，四周尽量留空。

const ENTRIES := [["home", "天下"], ["heroes", "武将"], ["bag", "行囊"], ["mail", "邮件"], ["alliance", "同盟"], ["more", "更多"]]
const TOP := 196.0
const NAV := 156.0
const CHAT := 78.0
const QUEST := 92.0
var main
var top_safe := 0.0
var res_labels := {}
var name_label: Label
var level_label: Label
var net_label: Label
var boons: HBoxContainer
var nav := {}
var rail: VBoxContainer
var rail_items := {}
var fold: Button
var folded := false
var quest_box: PanelContainer
var chat_box: Control
var _shown := {}
var _portrait: TextureRect
var _portrait_frame: TextureRect
var _face := ""

func setup() -> void:
	UI.cover(self)
	mouse_filter = MOUSE_FILTER_IGNORE
	_top()
	_rail()
	_bottom()

## 一层自边缘渐隐的墨色，托住文字而不遮景。
func _shade(from: float, to: float, at_top: bool) -> void:
	var g := UI.image(UI.wash([Color(0.05, 0.035, 0.025, 0.86), Color(0.05, 0.035, 0.025, 0)] if at_top else [Color(0.05, 0.035, 0.025, 0), Color(0.05, 0.035, 0.025, 0.9)], [0.0, 1.0]))
	g.set_anchors_and_offsets_preset(PRESET_TOP_WIDE if at_top else PRESET_BOTTOM_WIDE)
	g.offset_top = from
	g.offset_bottom = to
	g.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(g)

func _top() -> void:
	_shade(0, top_safe + TOP + 40, true)
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	line.offset_left = 176
	line.offset_right = -18
	line.offset_top = top_safe + 12
	line.offset_bottom = top_safe + 60
	line.add_theme_constant_override("separation", 4)
	add_child(line)
	for k in ["food", "wood", "stone", "iron", "coin"]:
		var cell := UI.row(line, 4)
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		cell.add_child(UI.icon(k, 36))
		var l := UI.label("", 27)
		UI.outline(l, 6)
		cell.add_child(l)
		res_labels[k] = l
		cell.mouse_filter = MOUSE_FILTER_STOP
		cell.add_to_group("g_res_" + k)
		cell.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				tip(k))
	# 点券自成一枚小牌，点开即商城
	var purse := Button.new()
	purse.custom_minimum_size = Vector2(158, 48)
	for k in ["normal", "hover", "pressed"]:
		purse.add_theme_stylebox_override(k, UI.skin("tab", 6))
	purse.pressed.connect(func():
		Sfx.play("tap")
		_mall())
	var pr := UI.row(purse, 6)
	pr.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 6)
	pr.alignment = BoxContainer.ALIGNMENT_CENTER
	pr.mouse_filter = MOUSE_FILTER_IGNORE
	pr.add_child(emblem("coupon", 34))
	var pl := UI.label("0", 27, Color("f4e2b8"))
	pr.add_child(pl)
	res_labels["coupon"] = pl
	line.add_child(purse)

	var frame := Button.new()
	frame.position = Vector2(16, top_safe + 12)
	frame.size = Vector2(148, 160)
	frame.clip_contents = true
	for k in ["normal", "hover", "pressed"]:
		frame.add_theme_stylebox_override(k, UI.skin("slab_hot", 0))
	frame.pressed.connect(func():
		Sfx.play("tap")
		main.panels.letters.card.open(G.player.id))
	add_child(frame)
	_portrait = UI.picture("", Vector2.ZERO)
	_portrait.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 9)
	_portrait.offset_top = 28
	_portrait.offset_bottom = -13
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_child(_portrait)
	_portrait_frame = UI.picture("", Vector2.ZERO)
	_portrait_frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 0)
	_portrait_frame.mouse_filter = MOUSE_FILTER_IGNORE
	_portrait_frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(_portrait_frame)
	var seal := PanelContainer.new()
	seal.add_theme_stylebox_override("panel", UI.skin("red", 4))
	seal.position = Vector2(112, top_safe + 126)
	seal.custom_minimum_size = Vector2(62, 54)
	seal.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(seal)
	level_label = UI.title("", 34, Color("f0ddb2"))
	UI.center(level_label)
	seal.add_child(level_label)

	var v := VBoxContainer.new()
	v.position = Vector2(184, top_safe + 70)
	v.size = Vector2(620, 110)
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(v)
	var r := UI.row(v, 12)
	r.mouse_filter = MOUSE_FILTER_IGNORE
	name_label = UI.title("", 36)
	UI.outline(name_label, 8)
	r.add_child(name_label)
	net_label = UI.label("", 26, Color("e08a72"))
	r.add_child(net_label)
	boons = UI.row(r, 4)
	var pw := UI.row(v, 12)
	pw.mouse_filter = MOUSE_FILTER_IGNORE
	pw.add_child(main.power.badge())

func _rail() -> void:
	rail = VBoxContainer.new()
	rail.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	rail.offset_left = -136
	rail.offset_right = -14
	rail.offset_top = top_safe + 78
	rail.add_theme_constant_override("separation", 6)
	rail.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(rail)
	for x in [["event", "活动", func(): main.panels.fest.open()], ["welfare", "福利", func(): main.panels.daily()], ["mall", "商城", _mall], ["gift", "在线礼", func(): main.panels.haste.gifts()]]:
		rail_items[x[0]] = medal(x[0], x[1], x[2])
		rail.add_child(rail_items[x[0]])
	fold = Button.new()
	fold.custom_minimum_size = Vector2(122, 46)
	fold.flat = true
	fold.draw.connect(func():
		var c := fold.size / 2
		var s := 1.0 if folded else -1.0
		for d in [[Color(0.05, 0.03, 0.02, 0.8), 11.0], [Color("d8b878"), 5.0]]:
			fold.draw_polyline([c + Vector2(-20, -8 * s), c + Vector2(0, 9 * s), c + Vector2(20, -8 * s)], d[0], d[1], true))
	fold.pressed.connect(func():
		folded = not folded
		Sfx.play("tap")
		fold.queue_redraw()
		refresh())
	rail.add_child(fold)

func _mall() -> void:
	if main.panels.get("mall") != null:
		main.panels.mall.open()

func _bottom() -> void:
	_shade(-NAV - CHAT - 60, 0, false)
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	bar.offset_top = -NAV
	bar.offset_left = 8
	bar.offset_right = -8
	bar.offset_bottom = -6
	bar.add_theme_constant_override("separation", 0)
	add_child(bar)
	for x in ENTRIES:
		var b := entry(x[0], x[1])
		nav[x[0]] = b
		bar.add_child(b)
	nav.home.add_to_group("g_home")
	chat_box = main.panels.letters.ticker() if main.panels.letters.has_method("ticker") else Control.new()
	chat_box.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	chat_box.offset_top = -NAV - CHAT
	chat_box.offset_bottom = -NAV
	add_child(chat_box)
	quest_box = PanelContainer.new()
	quest_box.add_theme_stylebox_override("panel", UI.skin("silk", 14))
	quest_box.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	quest_box.offset_left = 12
	quest_box.offset_right = 672
	quest_box.offset_top = -NAV - CHAT - QUEST - 8
	quest_box.offset_bottom = -NAV - CHAT - 8
	add_child(quest_box)

static func emblem(id: String, side: float) -> TextureRect:
	var t := UI.tex("res://art/ui2/%s.png" % id)
	var p := UI.image(t if t != null else UI.nav_art({"event": "trend", "welfare": "daily", "mall": "ranks", "gift": "hour", "goworld": "world", "gohome": "city", "bag": "more", "coupon": "ranks", "gather": "farm", "attack": "campaign", "info": "reports", "search": "find", "raise": "build"}.get(id, id)), TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	p.custom_minimum_size = Vector2(side, side)
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.mouse_filter = MOUSE_FILTER_IGNORE
	return p

## 点物资图标看存量、上限与时产，片刻自收。浮在上层，不挤动别的控件。
var tipped := {}
var _tip: Control
func tip(k: String) -> void:
	if is_instance_valid(_tip):
		_tip.queue_free()
	Sfx.play("tap")
	tipped[k] = true
	var cap := int(G.player.get("caps", {}).get("store", G.effect("store").capacity))
	var rate := 0
	var from := ""
	for x in G.cfg.rules.station.buildings:
		if x.resource == k:
			rate += int(G.player.get("city", {}).get("rates", {}).get(x.id, 0))
			from = G.get_cfg("buildings", x.id).name
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.skin("silk", 26))
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.z_index = 30
	p.custom_minimum_size = Vector2(430, 0)
	add_child(p)
	var r := UI.row(p, 18)
	r.add_child(UI.icon(k, 84))
	var v := UI.col(r, 2)
	v.add_child(UI.label("%s  %s / %s" % [Lang.say(UI.nm(k)), UI.num(G.have(k)), UI.num(cap)], 32, Color("2e2118")))
	v.add_child(UI.label("%s产量  每小时 %s" % [Lang.say(from), UI.num(rate)], 28, Color("6b5232")))
	var at: Control = res_labels[k].get_parent()
	p.position = Vector2(clampf(at.global_position.x - 30, 16, size.x - 16 - maxf(430, p.get_combined_minimum_size().x)), top_safe + 74)
	p.modulate.a = 0
	var t := p.create_tween()
	t.tween_property(p, "modulate:a", 1.0, 0.15)
	t.tween_interval(3.2)
	t.tween_property(p, "modulate:a", 0.0, 0.3)
	t.tween_callback(p.queue_free)
	_tip = p
	if G.quest().get("metric", "") == "lookStock" and tipped.has("food") and tipped.has("wood"):
		await G.req("quest.look", {"id": "stock"}, true)

## 右侧一枚圆章：图标在上，小字压在下缘。
static func medal(id: String, text: String, action: Callable, art: Texture2D = null, on := false) -> Button:
	var b := _bare(Vector2(122, 128), action)
	b.draw.connect(func():
		var c := Vector2(b.size.x / 2, 54)
		b.draw_circle(c + Vector2(0, 3), 53, Color(0.03, 0.02, 0.01, 0.5), true, -1, true)
		b.draw_circle(c, 51, Color("6e2418") if on else Color("241912"), true, -1, true)
		b.draw_arc(c, 50, 0, TAU, 48, Color("e6c98a") if on else Color("8a6a3c"), 3.0, true)
		b.draw_arc(c, 44, PI * 1.1, PI * 1.8, 20, Color("d8b878", 0.6), 1.6, true))
	var i := emblem(id, 78)
	if art != null:
		i.texture = art
	i.position = Vector2(22, 14)
	i.size = Vector2(78, 78)
	b.add_child(i)
	_caption(b, text, 26, 90, 126)
	return b

func entry(id: String, text: String) -> Button:
	var b := _bare(Vector2(0, NAV - 8), func(): _go(id))
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	var i := emblem("goworld" if id == "home" else id, 104)
	i.name = "art"
	i.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	i.offset_top = 0
	i.offset_bottom = 108
	b.add_child(i)
	_caption(b, text, 30, 102, NAV - 10)
	return b

static func _bare(least: Vector2, action: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = least
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	UI._wire(b, "", action)
	return b

static func _caption(b: Button, text: String, px: int, from: float, to: float) -> void:
	var l := UI.title(text, px if not Lang.en else int(px * 0.8), Color("f0ddb2"))
	l.name = "text"
	l.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	l.offset_top = from
	l.offset_bottom = to
	UI.center(l)
	UI.outline(l, 9)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(l)

func _go(id: String) -> void:
	match id:
		"home": main.go("world" if main.current == "city" else "city")
		"heroes": main.go("heroes")
		"bag": main.panels.bag.open()
		"mail": main.panels.mail()
		"alliance": main.panels.alliance()
		"more": _more()

func _more() -> void:
	UI.sheet("更多", func(b):
		var g := UI.grid(b, 4, 14)
		for x in [["recruit", "招募", func(): main.go("recruit"), true], ["campaign", "战役", func(): main.go("campaign"), true], ["reports", "战报", main.panels.reports, true], ["ranks", "榜单", main.panels.ranks, G.keep() >= 3],
			["atlas", "世界地图", func():
				await main.go("world")
				main.screen._atlas(), G.map_open()], ["trend", "天下大势", main.panels.trend.open, G.map_open()], ["chat", "聊天", main.panels.chat, G.keep() >= 2], ["more", "设置", main.panels.more, true]]:
			g.add_child(UI.act(x[0], x[1], func():
				UI.close_all()
				await x[2].call(), false, x[3])), 0.36)

## 切页后，首个入口在「天下」与「回城」之间换。
func turned(tab: String) -> void:
	var away := tab != "city"
	nav.home.get_node("text").text = "回城" if away else "天下"
	nav.home.get_node("art").texture = emblem("gohome" if away else "goworld", 104).texture
	nav.heroes.modulate = Color(1.25, 1.18, 1.0) if tab == "heroes" else Color.WHITE
	refresh()

func refresh() -> void:
	var p := G.player
	if p.is_empty():
		return
	name_label.text = p.name
	level_label.text = str(G.keep())
	main.panels.bag.badges(boons)
	var best: Array = G.sorted_heroes()
	if not best.is_empty() and best[0] != _face:
		_face = best[0]
		_portrait.texture = UI.portrait(_face, Vector2(130, 142), 0.62)
	var frame_id := str(p.get("frame", ""))
	_portrait_frame.texture = UI.cosmetic_art(frame_id)
	stock()
	nav.home.modulate.a = 1.0 if main.current != "city" or G.map_open() else 0.5
	nav.alliance.modulate.a = 1.0 if G.keep() >= int(G.cfg.rules.gate.alliance) else 0.5
	UI.badge(nav.mail, int(p.get("mailBadge", 0)))
	var here: bool = main.current in ["city", "world"]
	rail.visible = here
	rail_items.event.visible = not folded and G.keep() >= 5
	rail_items.welfare.visible = not folded and p.quests.size() >= 9
	rail_items.mall.visible = not folded and main.panels.get("mall") != null and p.quests.size() >= 7
	UI.badge(rail_items.welfare, -1 if main.panels.daily_ready() else 0)
	UI.badge(rail_items.event, -1 if main.panels.fest.ready() else 0)
	UI.badge(rail_items.mall, -1 if p.has("mallDaily") and not p.mallDaily else 0)
	chat_box.visible = p.quests.size() >= 8
	quest_box.visible = here
	_gift()
	quest()

func _process(_d: float) -> void:
	if visible and Engine.get_process_frames() % 30 == 0 and not G.player.is_empty() and rail != null:
		_gift()

func _gift() -> void:
	var x: Dictionary = main.panels.haste.gift()
	var b: Button = rail_items.gift
	b.visible = not folded and not x.is_empty() and G.player.quests.size() > 8
	if x.is_empty():
		return
	var wait: float = main.panels.haste.gift_left()
	b.get_node("text").text = "可领取" if wait <= 0 else UI.duration(wait)
	UI.badge(b, -1 if wait <= 0 else 0)

func stock() -> void:
	var cap := int(G.player.get("caps", {}).get("store", G.effect("store").capacity))
	for k in res_labels:
		var v := int(G.player.get("coupon", 0)) if k == "coupon" else int(G.player.resources[k])
		if res_labels[k].text == "" or _shown.get(k, v) != v:
			UI.roll(res_labels[k], _shown.get(k, v), v)
		_shown[k] = v
		if k != "coupon":
			res_labels[k].add_theme_color_override("font_color", Color("f0b65e") if v >= cap else UI.TEXT)

func quest() -> void:
	UI.clear(quest_box)
	var q := G.quest()
	if q.is_empty():
		quest_box.hide()
		return
	var h := UI.row(quest_box, 14)
	var n := mini(G.quest_value(q), int(q.target))
	var done := n >= int(q.target)
	var l := UI.label(("%s (%d/%d)" if Lang.en else "%s（%d/%d）") % [Lang.say(q.name), n, int(q.target)], 31, Color("2e2118"))
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(l)
	var b := UI.button("领取" if done else "前往", func():
		if done:
			var d = await G.req("quest.claim", {"questId": q.id})
			if d != null:
				UI.reward_toast(d.rewards)
		else:
			main.goto_quest(q), true)
	b.custom_minimum_size = Vector2(136, 62)
	b.add_theme_font_size_override("font_size", 29)
	b.add_to_group("g_quest")
	h.add_child(b)
