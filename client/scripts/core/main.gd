extends Control
## 总装：登录后搭起各页。各分区的面板在 PARTS 登记，整屏页在 PAGES 登记。
const PARTS := {
	"build": "city/building", "haste": "city/haste", "academy": "city/academy", "corps": "city/corps",
	"sheet": "heroes/hero", "squads": "heroes/team", "armory": "heroes/armory",
	"guild": "alliance/guild", "trend": "alliance/trend",
	"letters": "social/letters", "mailbox": "social/mailbox", "records": "social/records",
	"expedition": "campaign/expedition", "lab": "campaign/lab",
	"ledger": "daily/ledger", "fest": "daily/fest", "mall": "shop/mall", "bag": "shop/bag",
	"settings": "account/settings"}
const PAGES := {"city": "city/city", "heroes": "heroes/heroes", "recruit": "recruit/recruit", "campaign": "campaign/campaign", "world": "world/world"}

var bg: TextureRect
var dim: ColorRect
var fx: Control
var wipe: ColorRect
var last_levels := {}
var _sway := Vector2.ZERO
var content: Control
var hud: Hud
var screen: Control
var current := ""
var panels := preload("res://scripts/ui/panels.gd").new()
var seen_chapter := 0
var power := Power.new()

func _ready() -> void:
	theme = UI.theme
	UI.root = self
	panels.main = self
	add_child(panels)
	power.main = self
	add_child(power)
	for k in PARTS:
		var n: Node = load("res://scripts/%s.gd" % PARTS[k]).new()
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
	_start_login()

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
		bg.size = Vector2(h / 1.5, h) * screen.zoom
		bg.scale = Vector2.ONE
		screen.step(delta)
		bg.position = Vector2(-screen.pan, -screen.tilt)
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

func _start_login() -> void:
	var login := preload("res://scripts/account/login.gd").new()
	login.top_inset = safe_top()
	login.address = G.saved_host() if G.saved_host() != "" else G.default_host()
	var args := OS.get_cmdline_user_args()
	login._auto = "--auto" in args and not G.auto_used
	if "--auto" in args:
		G.auto_used = true
	for a in args:
		if a.begins_with("--host="):
			login.address = a.trim_prefix("--host=")
		if "--auto" not in args:
			continue
		if a.begins_with("--drive=") and ResourceLoader.exists("res://dev/drive.gd"):
			var act := "drive"
			for x in ["fight", "follow", "stage", "contest", "rally", "cut", "account", "draw", "war", "fest", "sig", "city", "day", "audit", "play", "academy", "watch", "perf", "fill", "pinch", "host", "crest", "power", "corps", "aura", "bag", "novel", "hall", "land", "chat", "still", "site", "opening", "lines", "league", "raid", "seek", "look", "flow", "pleas", "clip"]:
				if "--" + x in OS.get_cmdline_user_args():
					act = x
			var d = load("res://dev/%s.gd" % act).new()
			d.main = self
			d.out = a.trim_prefix("--drive=")
			add_child(d)
	login.entered.connect(_build)
	add_child(login)

func _build() -> void:
	content = Control.new()
	UI.cover(content)
	add_child(content)
	hud = Hud.new()
	hud.main = self
	hud.top_safe = safe_top()
	add_child(hud)
	hud.setup()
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
	if not G.online:
		_on_net(false)
	get_tree().create_timer(2.0).timeout.connect(_warm)
	var guide = preload("res://scripts/ui/guide.gd").new()
	guide.main = self
	add_child(guide)
	_refresh()
	var args := OS.get_cmdline_user_args()
	if "keep" in G.player.get("ruined", []) and ("--auto" not in args or "--opening" in args):
		prologue()

## 序章：敌军夜袭，新主公接印。设置里也可重看。
func prologue() -> void:
	if is_instance_valid(_over):
		return
	add_child(preload("res://scripts/opening/prologue.gd").new())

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

## 换语言后重排顶栏与当前界面。
func rebuild() -> void:
	var at := current
	current = "city" if at != "city" else "heroes"
	await go(at)
	hud.remove_child(hud.chat_box)
	hud.queue_free()
	hud = Hud.new()
	hud.main = self
	hud.top_safe = safe_top()
	add_child(hud)
	move_child(hud, content.get_index() + 1)
	hud.setup()
	hud.turned(at)
	_refresh()

func go(tab: String) -> void:
	if tab == "world" and not G.map_open():
		UI.toast("完成前两章任务后开放大地图")
		return
	if tab in ["recruit", "campaign"] and int(G.quest().get("chapter", 9)) == 1:
		UI.toast("请先完成第一章「重建城池」")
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
	screen = load("res://scripts/%s.gd" % PAGES[tab]).new()
	screen.main = self
	screen.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	content.add_child(screen)
	var pics := {"city": "city", "heroes": "hall", "recruit": "hall", "campaign": "campaign", "world": "battle"}
	var pic := "res://art/scenes/%s.jpg" % pics[tab]
	bg.set_anchors_and_offsets_preset(PRESET_TOP_LEFT if tab == "city" else PRESET_FULL_RECT)
	bg.texture = UI.tex(pic) if ResourceLoader.exists(pic) else UI.tex("res://art/scenes/campaign.jpg")
	dim.color.a = {"city": 0.0, "heroes": 0.62, "recruit": 0.1, "campaign": 0.2, "world": 1.0}[tab]
	hud.turned(tab)

## 屏幕内容可用的上下边距。
func insets() -> Vector2:
	var low := Hud.NAV + (Hud.CHAT if hud != null and hud.chat_box.visible else 0.0)
	return Vector2(Hud.TOP + safe_top(), low + (Hud.QUEST + 16 if current in ["city", "world"] and not G.quest().is_empty() else 12.0))

func _refresh() -> void:
	var p := G.player
	hud.refresh()
	for id in p.buildings:
		var lv := int(p.buildings[id])
		if last_levels.has(id) and lv > last_levels[id]:
			_celebrate(id, lv)
		last_levels[id] = lv
	_chapter()

func refresh_stock() -> void:
	hud.stock()

## 建筑落成：题字、火星，并写明具体提升。
func _celebrate(id: String, lv: int) -> void:
	var c := G.get_cfg("buildings", id)
	var parts := PackedStringArray()
	for k in c.levels[lv - 1].effect:
		parts.append("%s %s → %s" % [panels.build.EFFECTS.get(k, "%s时产" % UI.nm(k)), UI.num(c.levels[lv - 2].effect[k]), UI.num(c.levels[lv - 1].effect[k])])
	if UI.has_modal() or id != "keep" and lv < 10 and lv % 5 != 0:
		# 正看着别的界面，或只是寻常升级，便只轻声一报
		Sfx.play("build")
		UI.toast("%s已升至 %d 级" % [c.name, lv])
		return
	UI.banner("%s · %d级" % [c.name, lv], "    ".join(parts), "build" if id != "keep" else "level")

## 短暂掉线只在顶栏提示，超过三秒再显示操作。
var _lost: Control

func _on_net(on: bool) -> void:
	hud.net_label.text = "" if on else "重连中……"
	if on:
		panels.guild.changed()
		panels.trend.refresh()
		if _lost != null:
			_lost.queue_free()
			_lost = null
			UI.toast("连接已恢复")
		return
	await get_tree().create_timer(3.0).timeout
	if hud.net_label.text == "" or _lost != null:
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
	for t in [UI.title("连接已断开", 72, Color("f0ddb2")), UI.label("正在重新连接，游戏进度已保存。", 32, UI.DIM)]:
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
	var actions := UI.row(v)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_child(UI.button("立即重试", G.retry_now, true))
	actions.add_child(UI.button("返回登录", func(): G.return_to_login()))

func _chapter() -> void:
	var q := G.quest()
	if q.is_empty() or int(q.chapter) == seen_chapter:
		return
	seen_chapter = int(q.chapter)
	# 首章由序章开场，不再弹卷轴
	if seen_chapter > 1 and q.id == G.cfg.quests.filter(func(x): return int(x.chapter) == seen_chapter)[0].id and G.quest_value(q) < int(q.target) and not UI.has_modal():
		get_tree().create_timer(1.7).timeout.connect(func():
			if G.quest().get("id", "") == q.id and not UI.has_modal():
				panels.chapter(q))

## 收起各页，到大地图上某一格。
func visit(at: Dictionary, orders := true) -> void:
	UI.close_all()
	await go("world")
	if not screen is WorldMap:
		return
	var h := Vector2i(int(at.q), int(at.r))
	if at.has("tier"):
		await screen.focus_report(h, orders)
	else:
		screen.focus(h)

func goto_quest(q: Dictionary) -> void:
	var m: String = q.metric
	if G.player.buildings.has(m):
		await go("city")
		m = G.first_step(m)
		screen.focus(m)
		panels.building(m)
		return
	match m:
		"fixKeep", "farmIn", "forestIn":
			await go("city")
			var b := {"fixKeep": "keep", "farmIn": "farm", "forestIn": "forest"}[m] as String
			screen.focus(b)
			if b in G.player.ruined:
				panels.building(b)
			else:
				screen.collect(b)
		"lookStock": hud.tip("wood" if hud.tipped.has("food") else "food")
		"lookStore":
			await go("city")
			screen.focus("store")
			panels.building("store")
		"draw": go("recruit")
		"team":
			await go("heroes")
			screen.show_teams()
		"level", "cultivate", "skill": go("heroes")
		"stage", "fight": go("campaign")
		"train", "trainCount": await go("city"); panels.barracks()
		"build": go("city")
		"corps": await go("city"); panels.barracks("", "promote")
		"research": await go("city"); panels.academy.open()
		"forgeCount": await go("city"); panels.forge()
		"gather", "gatherHigh":
			await go("world")
			screen.find("food", 4 if m == "gatherHigh" else 1)
		"camp", "campHigh", "raid":
			await go("world")
			screen.find("mob", 4 if m == "campHigh" else 1)
		"enter", "scout", "garrison": go("world")
		"join": panels.alliance()
		"donate": panels.guild.open("donate")
		"rally": panels.guild.open("war")
		"heed": panels.guild.open("order")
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
			UI.badge(hud.nav.mail, int(data.badge))
		if data.title != "侦察警报":
			UI.toast(data.get("text", "新邮件：%s" % data.title))
	elif kind == "scout.alert":
		Sfx.buzz(60)
		UI.toast("%s侦察了%s %s" % [data.name, data.target, G.xy(data.q, data.r)])
	elif kind == "report.new" and current != "campaign":
		UI.toast("%s：见战报" % data.title)
	elif kind == "alliance.update":
		panels.guild.changed()
		if data is Dictionary and data.get("rally") != null and data.rally.leader != G.player.id and data.rally.marchIds.size() == 1:
			UI.toast("盟中发起集结，请到同盟界面加入")
	elif kind == "alliance.pleas":
		panels.guild.pages.help.receive(data)
		if panels.guild.watched(): # 同盟界面开着，任务进度与列表一并更新
			panels.guild.changed()
	elif kind == "beacon":
		Sfx.buzz(60)
		UI.toast("烽燧示警：%s的军队正逼近 %s" % [Lang.say(data.name) if data.alliance == null else "%s·%s" % [data.alliance, data.name], G.xy(data.march.to.q, data.march.to.r)])
	elif kind == "order":
		panels.guild.changed()
		UI.toast("新作战任务：%s %s" % [G.find(G.cfg.war.orders, data.order.type).name, G.xy(data.order.q, data.order.r)])
	elif kind == "chronicle":
		UI.toast(data.text)
	elif kind == "trend":
		panels.trend.refresh()
	elif kind == "season.update":
		var s = await G.req("season.info", {}, true)
		if s != null:
			G.season = s.season
		UI.toast("赛季进入新的阶段：%s" % G.season.phase)
