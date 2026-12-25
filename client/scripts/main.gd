extends Control

const TABS := [["city", "城池"], ["heroes", "武将"], ["recruit", "招贤"], ["campaign", "战役"], ["world", "天下"]]
var bg: TextureRect
var dim: ColorRect
var fx: Control
var wipe: ColorRect
var shown := {}
var last_levels := {}
var _sway := Vector2.ZERO
var content: Control
var hud: Control
var res_row: HBoxContainer
var name_label: Label
var level_label: Label
var res_labels := {}
var quest_box: PanelContainer
var side: HBoxContainer
var nav: HBoxContainer
var net_label: Label
var boons: HBoxContainer ## 免战与增益的小标
var screen: Control
var current := ""
var panels := preload("res://scripts/panels.gd").new()
var seen_chapter := 0
var power := Power.new()

func _ready() -> void:
	theme = UI.theme
	UI.root = self
	panels.main = self
	add_child(panels)
	power.main = self
	add_child(power)
	for k in ["armory", "guild", "expedition", "ledger", "letters", "mailbox", "trend", "lab", "fest", "haste", "academy", "corps", "bag"]:
		var n: Node = load("res://scripts/%s.gd" % k).new()
		n.main = self
		panels.set(k, n)
		panels.add_child(n)
	bg = UI.picture("res://art/scenes/login.jpg", Vector2.ZERO)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	fx = Control.new()
	fx.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(fx)
	UI.motes(fx, Color(1, 0.72, 0.4, 0.55), 26, 46)
	dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0)
	UI.cover(dim)
	add_child(dim)
	wipe = ColorRect.new()
	UI.cover(wipe)
	wipe.z_index = 90
	var mat := UI.shader("ink_wipe")
	var noise := NoiseTexture2D.new()
	noise.seamless = true
	noise.noise = FastNoiseLite.new()
	noise.noise.frequency = 0.02
	mat.set_shader_parameter("grain", noise)
	mat.set_shader_parameter("progress", 1.0)
	wipe.material = mat
	add_child(wipe)
	get_tree().set_quit_on_go_back(false)
	Sfx.music("bgm_city", 2.5)
	_wipe(1.0, 2.0, 0.9)
	_login()

func _wipe(from: float, to: float, time: float) -> Signal:
	var t := create_tween()
	wipe.visible = true
	_wipes += 1
	var mine := _wipes
	t.finished.connect(func():
		# 墨已褪尽便撤下，不再每帧铺满一屏
		if to >= 2.0 and mine == _wipes:
			wipe.visible = false)
	t.tween_method(func(v: float): wipe.material.set_shader_parameter("progress", v), from, to, time)
	return t.finished

var _wipes := 0
var _over: Control ## 正铺满全屏的战斗或剧情
var _over_at := 0

func _enter_tree() -> void:
	child_entered_tree.connect(func(c):
		if c is Story or c.get("skipping") != null:
			_over = c
			_over_at = Time.get_ticks_msec()
			c.tree_exiting.connect(uncover))

## 被整页、战斗或剧情盖住时，城池、底图与顶栏都不画。
func _covered() -> bool:
	if UI.paged():
		return true
	return is_instance_valid(_over) and not _over.is_queued_for_deletion() and _over.modulate.a > 0.99 and Time.get_ticks_msec() - _over_at > 400

func uncover() -> void:
	if content != null:
		_show(true)

func _show(on: bool) -> void:
	content.visible = on
	hud.visible = on
	# 大地图自带地表，底图与浮尘都在其下
	bg.visible = on and current != "world"
	fx.visible = bg.visible
	dim.visible = bg.visible and dim.color.a > 0.01

## 背景缓慢推移，并随手机倾斜产生视差。
func _process(delta: float) -> void:
	if bg == null:
		return
	if content != null and hud != null:
		var on := not _covered()
		_show(on)
		if not bg.visible:
			return
	var a := Input.get_accelerometer()
	_sway = _sway.lerp(Vector2(clampf(a.x, -4, 4), 0) * 5.0, delta * 3)
	var t := Time.get_ticks_msec() / 1000.0
	if current == "city" and screen != null and screen.has_method("step"):
		var h := maxf(size.y, size.x * 1.5)
		bg.size = Vector2(h / 1.5, h)
		bg.scale = Vector2.ONE
		screen.step(delta)
		bg.position = Vector2(-screen.pan, 0)
		return
	bg.pivot_offset = size / 2
	bg.scale = Vector2.ONE * (1.05 + sin(t * 0.11) * 0.018)
	bg.position = _sway + Vector2(sin(t * 0.07) * 9, 0)
	fx.position = _sway * -1.8

var _back_at := 0

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if Time.get_ticks_msec() - _back_at < 250:
			return
		_back_at = Time.get_ticks_msec()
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
	box.add_child(UI.mid(UI.title("山河同契", 132)))
	box.add_child(UI.mid(UI.label("一城初立，群英来会", 38, UI.DIM)))
	UI.spacer(box)
	var p := UI.card(box)
	p.add_child(UI.label("服务器地址", 28, UI.DIM))
	var edit := LineEdit.new()
	edit.placeholder_text = "例如 192.168.1.8:8787"
	edit.text = G.saved_host() if G.saved_host() != "" else G.default_host()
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
	var foot := UI.row(p)
	for x in [["凭迁移码登录", func(): _redeem(edit.text, box)], ["中文 / English", func():
		Lang.use("zh" if Lang.en else "en")]]:
		foot.add_child(UI.wide(UI.button(x[0], x[1])))
	if "--auto" in OS.get_cmdline_user_args():
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--host="):
				edit.text = a.trim_prefix("--host=")
			if a.begins_with("--drive=") and ResourceLoader.exists("res://dev/drive.gd"):
				var act := "drive"
				for x in ["fight", "follow", "stage", "contest", "rally", "cut", "account", "draw", "war", "map", "fest", "sig", "city", "day", "audit", "play", "academy", "watch", "perf", "pave", "fill", "pinch", "host", "crest", "power", "corps", "aura", "bag"]:
					if "--" + x in OS.get_cmdline_user_args():
						act = x
				var d = load("res://dev/%s.gd" % act).new()
				d.main = self
				d.out = a.trim_prefix("--drive=")
				add_child(d)
		start.call_deferred()

func _redeem(address: String, box: Control) -> void:
	UI.modal("凭迁移码登录", func(b):
		b.add_child(UI.label("在旧设备的「更多」里取得迁移码，填在这里。登录后旧设备会自动退出。", 28, UI.DIM, true))
		var e := UI.field("XXXX-XXXX-XXXX", 14, 88)
		b.add_child(e)
		b.add_child(UI.button("登录", func():
			var r := await G.login(address, e.text.strip_edges())
			if r != "":
				UI.toast(r)
				return
			UI.close_all()
			box.queue_free()
			_build(), true)), 0.5)

func _build() -> void:
	content = Control.new()
	UI.cover(content)
	add_child(content)
	hud = VBoxContainer.new()
	UI.cover(hud)
	hud.add_theme_constant_override("separation", 0)
	add_child(hud)

	var top := PanelContainer.new()
	var st := UI.skin("slab", 20)
	st.set_expand_margin_all(14)
	st.expand_margin_top = 40
	st.content_margin_top = 12 + safe_top()
	top.add_theme_stylebox_override("panel", st)
	hud.add_child(top)
	var line := UI.row(top, 20)
	var crest := PanelContainer.new()
	crest.add_theme_stylebox_override("panel", UI.skin("red", 14))
	crest.custom_minimum_size = Vector2(118, 118)
	line.add_child(crest)
	level_label = UI.title("", 56, Color("f0ddb2"))
	UI.center(level_label)
	crest.add_child(level_label)
	var tv := UI.col(line, 8)
	var nr := UI.row(tv)
	name_label = UI.title("", 34)
	nr.add_child(name_label)
	net_label = UI.label("", 26, Color("d2705c"))
	nr.add_child(net_label)
	nr.add_child(power.badge())
	boons = UI.row(nr, 4)
	res_row = UI.row(tv, 4)
	for k in ["food", "wood", "stone", "iron", "coin"]:
		var cell := UI.row(res_row, 6)
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		cell.add_child(UI.icon(k, 36))
		var l := UI.label("", 28)
		cell.add_child(l)
		res_labels[k] = l

	UI.spacer(hud)
	side = UI.row(hud, 8)
	var margin := StyleBoxEmpty.new()
	margin.set_content_margin_all(12)
	quest_box = PanelContainer.new()
	var qs := UI.skin("silk", 26)
	quest_box.add_theme_stylebox_override("panel", qs)
	hud.add_child(quest_box)
	var np := PanelContainer.new()
	var ns := UI.skin("slab", 10)
	ns.set_expand_margin_all(14)
	ns.expand_margin_bottom = 40
	np.add_theme_stylebox_override("panel", ns)
	hud.add_child(np)
	nav = UI.row(np, 8)
	for t in TABS:
		var b := UI.button(t[1], func(): go(t[0]))
		b.custom_minimum_size = Vector2(0, 142)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_override("font", UI.title_font)
		b.add_theme_font_size_override("font_size", 26 if Lang.en else 32)
		b.set_meta("tab", t[0])
		_emblem(b, t[0], 88)
		for k in ["normal", "hover"]:
			b.add_theme_stylebox_override(k, UI.skin("tab"))
		nav.add_child(b)
	for s in [["日常", panels.daily, "daily"], ["同盟", panels.alliance, "alliance"], ["战报", panels.reports, "reports"], ["邮件", panels.mail, "mail"], ["聊天", panels.chat, "chat"], ["榜单", panels.ranks, "ranks"], ["更多", panels.more, "more"]]:
		var b := UI.button(s[0], s[1])
		b.custom_minimum_size = Vector2(0, 104)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 22 if Lang.en else 29)
		for k in ["normal", "hover"]:
			b.add_theme_stylebox_override(k, UI.skin("btn", 8))
		b.set_meta("name", s[0])
		_emblem(b, s[2], 58)
		side.add_child(b)
	G.player_changed.connect(_refresh)
	G.connection_changed.connect(_on_net)
	G.pushed.connect(_on_push)
	var poll := Timer.new()
	poll.wait_time = 10
	poll.autostart = true
	add_child(poll)
	poll.timeout.connect(func():
		if G.online:
			G.sync())
	go("city")
	get_tree().create_timer(2.0).timeout.connect(_warm)
	var guide = preload("res://scripts/guide.gd").new()
	guide.main = self
	add_child(guide)
	_refresh()

## 进城坐定后，趁空闲把常去各页的图备好。
func _warm() -> void:
	var list := G.sorted_heroes().slice(0, 12).map(func(id): return "res://art/heroes_s/%s.jpg" % id)
	list.append_array(["res://art/scenes/hall.jpg", "res://art/scenes/campaign.jpg"])
	if G.map_open():
		for k in ["meadow", "steppe", "wood", "rock", "sand", "water", "field"]:
			list.append("res://art/terrain/%s.jpg" % k)
		list.append_array(["res://art/map/host.png", "res://art/terrain/splat.png", "res://art/terrain/relief.png", "res://art/terrain/trace.png", "res://art/terrain/land.png", "res://art/terrain/cloud.png"])
		for k in ["home", "town"]:
			for i in range(1, 5):
				list.append("res://art/map/%s%d.png" % [k, i])
	UI.warm(list)

## 底栏图标：图在上，字压在下缘。
func _emblem(b: Button, id: String, size_: float) -> void:
	var art := UI.tex("res://art/nav/%s.png" % id)
	if art == null:
		return
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.icon = art
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.add_theme_constant_override("icon_max_width", int(size_))

## 换语言后重排顶栏与当前界面。
func rebuild() -> void:
	var at := current
	current = "city" if at != "city" else "heroes"
	await go(at)
	for b in nav.get_children():
		b.add_theme_font_size_override("font_size", 26 if Lang.en else 32)
	for b in side.get_children():
		b.add_theme_font_size_override("font_size", 22 if Lang.en else 29)
	_refresh()

func go(tab: String) -> void:
	if tab == "world" and not G.map_open():
		UI.toast("主城升至 2 级并完成首章指引后，可出城经略天下")
		return
	if tab == "recruit" and G.quest().get("id", "") == "q1-1":
		UI.toast("先跟随指引，收取城中物资")
		return
	UI.close_all()
	if current == tab:
		return
	var first := current == ""
	current = tab
	if not first:
		Sfx.play("page")
		await _wipe(0.0, 1.0, 0.2)
	_wipe(1.0, 2.0, 0.34)
	Sfx.music("bgm_world" if tab in ["world", "campaign"] else "bgm_city")
	if screen != null:
		screen.queue_free()
	bg.material = null
	screen = load("res://scripts/%s.gd" % tab).new()
	screen.main = self
	screen.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	content.add_child(screen)
	var pics := {"city": "city", "heroes": "hall", "recruit": "hall", "campaign": "campaign", "world": "battle"}
	var pic := "res://art/scenes/%s.jpg" % pics[tab]
	bg.set_anchors_and_offsets_preset(PRESET_TOP_LEFT if tab == "city" else PRESET_FULL_RECT)
	bg.texture = UI.tex(pic) if ResourceLoader.exists(pic) else UI.tex("res://art/scenes/campaign.jpg")
	dim.color.a = {"city": 0.0, "heroes": 0.62, "recruit": 0.1, "campaign": 0.2, "world": 1.0}[tab]
	for b in nav.get_children():
		var on: bool = b.get_meta("tab") == tab
		for k in ["font_color", "font_hover_color", "font_focus_color"]:
			b.add_theme_color_override(k, Color("f4e2b8") if on else UI.DIM)
		for k in ["normal", "hover"]:
			b.add_theme_stylebox_override(k, UI.skin("tab_on" if on else "tab"))

## 屏幕内容可用的上下边距。
func insets() -> Vector2:
	return Vector2(150 + safe_top(), 536)

func _refresh() -> void:
	var p := G.player
	# 小标在侧时地方不够，功勋让位，字也收小
	var tight: bool = panels.bag._active().size() > 0
	name_label.add_theme_font_size_override("font_size", 27 if tight else 34)
	name_label.text = "%s   体力 %d" % [p.name, int(p.stamina)] if tight else "%s   体力 %d   功勋 %s" % [p.name, int(p.stamina), UI.num(p.merit)]
	name_label.clip_text = true
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	level_label.text = str(G.keep())
	panels.bag.badges(boons)
	var cap := int(G.effect("store").capacity)
	for k in res_labels:
		var v := int(p.resources[k])
		UI.roll(res_labels[k], shown.get(k, v), v)
		shown[k] = v
		res_labels[k].add_theme_color_override("font_color", Color("e0a552") if v >= cap else UI.TEXT)
	for id in p.buildings:
		var lv := int(p.buildings[id])
		if last_levels.has(id) and lv > last_levels[id]:
			_celebrate(id, lv)
		last_levels[id] = lv
	for b in nav.get_children():
		if b.get_meta("tab") == "world":
			b.modulate.a = 1.0 if G.map_open() else 0.45
		elif b.get_meta("tab") == "recruit":
			b.modulate.a = 0.45 if G.quest().get("id", "") == "q1-1" else 1.0
	var unread := int(p.get("mailBadge", 0))
	for b in side.get_children():
		# 入口随进度一样样添出来，初来只见眼下用得着的
		var from: Array = {"日常": [3, 1], "同盟": [0, int(G.cfg.rules.gate.alliance)], "战报": [4, 1], "聊天": [0, 2], "榜单": [0, 3]}.get(b.get_meta("name"), [0, 1])
		b.visible = p.quests.size() >= from[0] and G.keep() >= from[1]
		if b.get_meta("name") == "邮件":
			UI.badge(b, unread)
		if b.get_meta("name") == "聊天":
			UI.badge(b, panels.letters.unread())
		if b.get_meta("name") == "日常":
			UI.badge(b, -1 if panels.daily_ready() else 0)
	_quest()

## 建筑落成：题字、火星，并写明具体提升。
func _celebrate(id: String, lv: int) -> void:
	var c := G.get_cfg("buildings", id)
	var parts := PackedStringArray()
	for k in c.levels[lv - 1].effect:
		parts.append("%s %s → %s" % [panels.EFFECTS.get(k, "%s时产" % UI.nm(k)), UI.num(c.levels[lv - 2].effect[k]), UI.num(c.levels[lv - 1].effect[k])])
	if UI.has_modal() or id != "keep" and lv < 10 and lv % 5 != 0:
		# 正看着别的界面，或只是寻常升级，便只轻声一报
		Sfx.play("build")
		UI.toast("%s已至 %d 级" % [c.name, lv])
		return
	UI.banner("%s · %d级" % [c.name, lv], "    ".join(parts), "build" if id != "keep" else "level")

## 短暂掉线只在顶栏提示；超过三秒才盖上“音信不通”，恢复后自动撤去。
var _lost: Control

func _on_net(on: bool) -> void:
	net_label.text = "" if on else "重连中……"
	if on:
		if _lost != null:
			_lost.queue_free()
			_lost = null
			UI.toast("音信已复")
		return
	await get_tree().create_timer(3.0).timeout
	if net_label.text == "" or _lost != null:
		return
	_lost = ColorRect.new()
	_lost.color = Color(0.03, 0.022, 0.016, 0.82)
	_lost.z_index = 80
	_lost.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_lost)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 24)
	_lost.add_child(v)
	for t in [UI.title("驿路不通", 72, Color("f0ddb2")), UI.label("正在重新遣使。城中事务照常进行，不会丢失。", 32, UI.DIM)]:
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)

func _quest() -> void:
	UI.clear(quest_box)
	var q := G.quest()
	var h := UI.row(quest_box)
	if q.is_empty():
		h.add_child(UI.label("主线已成，且向赛季争锋。", 32, Color("2e2118")))
		return
	var v := UI.col(h, 2)
	v.add_child(UI.label("第%s章 · %s" % [panels.NUMERALS[int(q.chapter) - 1], q.chapterName], 27, Color("8a3a26")))
	var n := mini(G.quest_value(q), int(q.target))
	v.add_child(UI.label(("%s (%d/%d)" if Lang.en else "%s（%d/%d）") % [Lang.say(q.name), n, int(q.target)], 34, Color("2e2118")))
	var done := n >= int(q.target)
	var b := UI.button("领取" if done else "前往", func():
		if done:
			var d = await G.req("quest.claim", {"questId": q.id})
			if d != null:
				UI.reward_toast(d.rewards)
		else:
			goto_quest(q), true)
	b.custom_minimum_size.x = 190
	b.add_to_group("g_quest")
	h.add_child(b)
	if int(q.chapter) != seen_chapter:
		seen_chapter = int(q.chapter)
		if q.id.ends_with("-1") and not done and not UI.has_modal():
			get_tree().create_timer(0.1 if seen_chapter == 1 else 1.7).timeout.connect(func():
				if G.quest().get("id", "") == q.id and not UI.has_modal():
					panels.chapter(q))

## 收起各页，到大地图上某一格。
func visit(at: Dictionary, orders := true) -> void:
	UI.close_all()
	await go("world")
	var h := Vector2i(int(at.q), int(at.r))
	if at.has("tier"):
		await screen.focus_report(h, orders)
	else:
		screen.focus(h)

func goto_quest(q: Dictionary) -> void:
	var m: String = q.metric
	if G.player.buildings.has(m):
		await go("city")
		screen.focus(m)
		panels.building(m)
		return
	match m:
		"collect":
			go("city")
			if await G.req("city.collect") != null:
				UI.toast("农官已将今日产出登记入库")
		"draw": go("recruit")
		"team":
			await go("heroes")
			screen.show_teams()
		"level", "cultivate", "skill": go("heroes")
		"stage", "fight": go("campaign")
		"train", "trainCount": await go("city"); panels.barracks()
		"build": go("city")
		"corps": await go("city"); panels.corps.open(true)
		"research": await go("city"); panels.academy.open()
		"forgeCount": await go("city"); panels.forge()
		"enter", "scout", "occupy", "garrison", "farm", "drill": go("world")
		"join", "donate", "rally", "heed": panels.alliance()
		"camp": go("world")
		"talent": go("heroes")
		"enhance", "reforge":
			await go("city")
			panels.armory.open("store")
		"legend", "tower", "arena":
			await go("campaign")
			screen.show_tab(m)

func _on_push(kind: String, data) -> void:
	if current == "world" and kind in ["report.new", "chronicle"] and screen.get("over") != null:
		var wait: float = screen.over.left(kind == "chronicle")
		if wait > 0:
			await get_tree().create_timer(wait).timeout
	if kind == "mail.new":
		if G.player.size():
			G.player.mailBadge = data.badge
			for b in side.get_children():
				if b.get_meta("name") == "邮件":
					UI.badge(b, int(data.badge))
		if data.title != "侦察警报":
			UI.toast(data.get("text", "新邮件：%s" % data.title))
	elif kind == "scout.alert":
		Sfx.buzz(60)
		UI.toast("%s侦察了%s（%d，%d）" % [data.name, data.target, int(data.q), int(data.r)])
	elif kind == "report.new" and current != "campaign" and not (current == "world" and screen.paving()):
		UI.toast("%s：见战报" % data.title)
	elif kind == "alliance.update" and data is Dictionary and data.get("rally") != null:
		if data.rally.leader != G.player.id and data.rally.marchIds.size() == 1:
			UI.toast("盟中发起集结，请到同盟界面加入")
	elif kind == "beacon":
		Sfx.buzz(60)
		UI.toast("烽燧示警：%s的军队正逼近（%d，%d）" % [Lang.say(data.name) if data.alliance == null else "%s·%s" % [data.alliance, data.name], int(data.march.to.q), int(data.march.to.r)])
	elif kind == "order":
		panels.guild._load()
		UI.toast("新军令：%s（%d，%d）" % [G.find(G.cfg.war.orders, data.order.type).name, int(data.order.q), int(data.order.r)])
	elif kind == "chronicle":
		UI.toast(data.text)
	elif kind == "season.update":
		var s = await G.req("season.info", {}, true)
		if s != null:
			G.season = s.season
		UI.toast("赛季进入新的阶段：%s" % G.season.phase)
