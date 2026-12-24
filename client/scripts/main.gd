extends Control

const TABS := [["city", "城池"], ["heroes", "武将"], ["recruit", "招贤"], ["campaign", "战役"], ["world", "天下"]]
var bg: TextureRect
var dim: ColorRect
var content: Control
var hud: Control
var res_row: HBoxContainer
var name_label: Label
var quest_box: PanelContainer
var side: HBoxContainer
var nav: HBoxContainer
var net_label: Label
var screen: Control
var current := ""
var panels := preload("res://scripts/panels.gd").new()
var seen_chapter := 0
var _mail_time := 0.0

func _ready() -> void:
	theme = UI.theme
	UI.root = self
	panels.main = self
	add_child(panels)
	bg = UI.picture("res://art/scenes/login.jpg", Vector2.ZERO)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dim)
	get_tree().set_quit_on_go_back(false)
	_login()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if UI.has_modal():
			UI.close_modal()
		elif current != "" and current != "city":
			go("city")
		elif current != "":
			UI.toast("进度已保存在服务器，可以直接退出")

func safe_top() -> float:
	var win := DisplayServer.window_get_size()
	if OS.get_name() != "Android" or win.y == 0:
		return 0.0
	return DisplayServer.get_display_safe_area().position.y * size.y / win.y

func _login() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 90)
	add_child(box)
	var top := Control.new()
	top.custom_minimum_size.y = 170
	box.add_child(top)
	var t := UI.title("山河同契", 132)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var sub := UI.label("一城初立，群英来会", 38, UI.DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	UI.spacer(box)
	var p := UI.card(box)
	p.add_child(UI.label("服务器地址", 28, UI.DIM))
	var edit := LineEdit.new()
	edit.placeholder_text = "例如 192.168.1.8:8787"
	var fallback := "127.0.0.1:8787"
	if FileAccess.file_exists("res://server.txt"):
		fallback = FileAccess.get_file_as_string("res://server.txt").strip_edges()
	edit.text = G.saved_host() if G.saved_host() != "" else fallback
	edit.custom_minimum_size.y = 88
	p.add_child(edit)
	var err := UI.label("", 28, Color("d2705c"), true)
	p.add_child(err)
	var start := func():
		err.text = "正在连接……"
		var r := await G.login(edit.text)
		if r != "":
			err.text = r
			return
		box.queue_free()
		_build()
	var b := UI.button("进入游戏", start, true)
	b.custom_minimum_size.y = 108
	p.add_child(b)
	if "--auto" in OS.get_cmdline_user_args():
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--host="):
				edit.text = a.trim_prefix("--host=")
			if a.begins_with("--drive=") and ResourceLoader.exists("res://dev/drive.gd"):
				var d = load("res://dev/drive.gd").new()
				d.main = self
				d.out = a.trim_prefix("--drive=")
				add_child(d)
		start.call_deferred()

func _build() -> void:
	content = Control.new()
	content.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	content.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(content)
	hud = VBoxContainer.new()
	hud.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hud.add_theme_constant_override("separation", 0)
	hud.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(hud)

	var top := PanelContainer.new()
	var st := UI.box(Color("17110d"), UI.EDGE, 0, 0, 16)
	st.border_width_bottom = 2
	st.content_margin_top = 14 + safe_top()
	top.add_theme_stylebox_override("panel", st)
	hud.add_child(top)
	var tv := UI.col(top, 8)
	var line := UI.row(tv)
	name_label = UI.label("", 30)
	line.add_child(name_label)
	UI.spacer(line)
	net_label = UI.label("", 26, Color("d2705c"))
	line.add_child(net_label)
	res_row = UI.row(tv, 6)

	UI.spacer(hud)
	side = UI.row(hud, 8)
	var margin := StyleBoxEmpty.new()
	margin.set_content_margin_all(12)
	quest_box = PanelContainer.new()
	var qs := UI.box(Color(0.09, 0.066, 0.05, 0.96), UI.BRONZE, 0, 0, 16)
	qs.border_width_top = 2
	quest_box.add_theme_stylebox_override("panel", qs)
	hud.add_child(quest_box)
	var np := PanelContainer.new()
	np.add_theme_stylebox_override("panel", UI.box(Color("17110d"), UI.EDGE, 0, 0, 10))
	hud.add_child(np)
	nav = UI.row(np, 8)
	for t in TABS:
		var b := UI.button(t[1], func(): go(t[0]))
		b.custom_minimum_size = Vector2(0, 112)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_override("font", UI.title_font)
		b.add_theme_font_size_override("font_size", 40)
		b.set_meta("tab", t[0])
		nav.add_child(b)
	for s in [["日常", panels.daily], ["同盟", panels.alliance], ["战报", panels.reports], ["邮件", panels.mail], ["聊天", panels.chat], ["榜单", panels.ranks], ["更多", panels.more]]:
		var b := UI.button(s[0], s[1])
		b.custom_minimum_size = Vector2(0, 78)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 29)
		b.set_meta("name", s[0])
		side.add_child(b)
	G.player_changed.connect(_refresh)
	G.connection_changed.connect(func(on): net_label.text = "" if on else "重连中……")
	G.pushed.connect(_on_push)
	var poll := Timer.new()
	poll.wait_time = 10
	poll.autostart = true
	add_child(poll)
	poll.timeout.connect(func():
		if G.online:
			G.sync())
	go("city")
	_refresh()

func go(tab: String) -> void:
	if tab == "world" and not G.map_open():
		UI.toast("主城升至 6 级并完成第四章指引后，可出城经略天下")
		return
	if tab == "recruit" and G.quest().get("id", "") == "q1-1":
		UI.toast("先跟随指引，收取城中物资")
		return
	UI.close_all()
	if current == tab:
		return
	current = tab
	if screen != null:
		screen.queue_free()
	screen = load("res://scripts/%s.gd" % tab).new()
	screen.main = self
	screen.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	content.add_child(screen)
	var pics := {"city": "city", "heroes": "hall", "recruit": "hall", "campaign": "campaign", "world": "battle"}
	var pic := "res://art/scenes/%s.jpg" % pics[tab]
	bg.texture = UI.tex(pic) if ResourceLoader.exists(pic) else UI.tex("res://art/scenes/campaign.jpg")
	dim.color.a = {"city": 0.0, "heroes": 0.62, "recruit": 0.1, "campaign": 0.2, "world": 1.0}[tab]
	for b in nav.get_children():
		b.add_theme_color_override("font_color", UI.BRONZE if b.get_meta("tab") == tab else UI.TEXT)

## 屏幕内容可用的上下边距。
func insets() -> Vector2:
	return Vector2(150 + safe_top(), 480)

func _refresh() -> void:
	var p := G.player
	name_label.text = "%s   主城 %d 级   功勋 %s   体力 %d" % [p.name, G.keep(), UI.num(p.merit), int(p.stamina)]
	UI.clear(res_row)
	var cap := int(G.effect("store").capacity)
	for k in ["food", "wood", "stone", "iron", "coin"]:
		var l := UI.label("%s %s" % [UI.nm(k), UI.num(p.resources[k])], 27, Color("d8a24e") if int(p.resources[k]) >= cap else UI.TEXT)
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		res_row.add_child(l)
	for b in nav.get_children():
		if b.get_meta("tab") == "world":
			b.modulate.a = 1.0 if G.map_open() else 0.45
	var unread := 0
	for m in p.mail:
		if not m.read or (not m.claimed and m.rewards.size() > 0):
			unread += 1
	for b in side.get_children():
		if b.get_meta("name") == "邮件":
			b.text = "邮件 %d" % unread if unread else "邮件"
		if b.get_meta("name") == "日常":
			b.add_theme_color_override("font_color", UI.BRONZE if panels.daily_ready() else UI.TEXT)
	_quest()

func _quest() -> void:
	UI.clear(quest_box)
	var q := G.quest()
	var h := UI.row(quest_box)
	if q.is_empty():
		h.add_child(UI.label("十章主线已成，且向赛季争锋。", 30))
		return
	var v := UI.col(h, 2)
	v.add_child(UI.label("第%s章 · %s" % [["一", "二", "三", "四", "五", "六", "七", "八", "九", "十"][int(q.chapter) - 1], q.chapterName], 26, UI.BRONZE))
	var n := mini(G.quest_value(q), int(q.target))
	v.add_child(UI.label("%s（%d/%d）" % [q.name, n, int(q.target)], 32))
	var done := n >= int(q.target)
	var b := UI.button("领取" if done else "前往", func():
		if done:
			var d = await G.req("quest.claim", {"questId": q.id})
			if d != null:
				UI.reward_toast(d.rewards)
		else:
			goto_quest(q), true)
	b.custom_minimum_size.x = 190
	h.add_child(b)
	if int(q.chapter) != seen_chapter:
		seen_chapter = int(q.chapter)
		if q.id.ends_with("-1") and not done and not UI.has_modal():
			panels.chapter.call_deferred(q)

func goto_quest(q: Dictionary) -> void:
	var m: String = q.metric
	if G.player.buildings.has(m):
		go("city")
		panels.building(m)
		return
	match m:
		"collect":
			go("city")
			if await G.req("city.collect") != null:
				UI.toast("农官已将今日产出登记入库")
		"draw": go("recruit")
		"team": go("heroes"); screen.show_teams()
		"level", "cultivate", "skill": go("heroes")
		"stage": go("campaign")
		"train": go("city"); panels.barracks()
		"research": go("city"); panels.academy()
		"forgeCount": go("city"); panels.forge()
		"enter", "scout", "occupy", "garrison": go("world")
		"join", "donate", "rally": panels.alliance()

func _on_push(kind: String, data) -> void:
	if kind == "mail.new":
		UI.toast("新邮件：" + data.title)
	elif kind == "report.new" and current != "campaign":
		UI.toast("%s：%s" % [data.title, "见战报"])
	elif kind == "season.update":
		var s = await G.req("season.info", {}, true)
		if s != null:
			G.season = s.season
		UI.toast("赛季进入新的阶段：" + G.season.phase)
