extends "res://dev/tour.gd"
## 全部页面巡览：截图，并自动找出越界、截字与漏译。--part=a|b|c 选段。不打进安装包。
var part := ""
var han := RegEx.create_from_string("[\u3400-\u9fff]")
var told := {}

func snap(name_: String) -> void:
	super("%s%03d-%s" % [part, n + 1, name_])
	_lint(UI._modals.back() if UI.has_modal() else main, name_, Rect2(Vector2.ZERO, main.size))

## 长页逐屏拍下，至多 most 屏。
func pages(name_: String, most := 3, s: ScrollContainer = null) -> void:
	await shot(name_)
	if s == null and UI.has_modal():
		s = UI._modals.back().get_meta("body").get_parent()
	for i in range(1, most):
		if s == null:
			return
		var was := s.scroll_vertical
		s.scroll_vertical += int(s.size.y * 0.9)
		await get_tree().process_frame
		if s.scroll_vertical - was < 60:
			return
		await shot("%s~%d" % [name_, i], 0.3)

func _tell(name_: String, what: String, c: Control, text: String) -> void:
	var k := what + text
	if not told.has(k):
		told[k] = true
		print("LINT %s [%s] %s %s" % [name_, what, text.replace("\n", "/").left(70), c.get_global_rect()])

func _lint(c: Node, name_: String, view: Rect2) -> void:
	if c is Control:
		if c is BaseButton and c.visible and (c.global_position.x > 1080 or c.global_position.x + c.size.x < 0) and main.current != "city":
			_tell(name_, "屏外", c, c.text)
		if not c.visible or c.modulate.a < 0.1:
			return
		var r: Rect2 = c.get_global_rect()
		if c is Label or c is Button:
			var said := Lang.say(c.text)
			if said.strip_edges() != "" and r.intersects(view):
				if r.position.x < view.position.x - 3 or r.end.x > view.end.x + 3:
					_tell(name_, "越界", c, said)
				if Lang.en and han.search(said) and c.auto_translate_mode != AUTO_TRANSLATE_MODE_DISABLED:
					_tell(name_, "漏译", c, said)
				var f: Font = c.get_theme_font("font")
				var fs: int = c.get_theme_font_size("font_size")
				var wrap: bool = c.autowrap_mode != TextServer.AUTOWRAP_OFF
				if not wrap:
					var w := f.get_multiline_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
					if w > c.size.x + 3:
						_tell(name_, "截字", c, said)
				elif c is Label:
					if c.get_line_count() > c.get_visible_line_count():
						_tell(name_, "截行", c, said)
					if c.size.x < fs * 3:
						_tell(name_, "过窄", c, said)
		if c is ScrollContainer:
			view = view.intersection(r)
	for x in c.get_children():
		_lint(x, name_, view)

func _ready() -> void:
	delay = 0.75
	part = arg("part")
	await ready_up()
	await wait(0.6)
	if part in ["", "a"]:
		snap("开场")
		UI.close_all()
		await shot("新城")
		main.panels.building("barracks")
		main.panels.barracks()
		await shot("锁定提示", 0.4)
		await wait(2.5)
	await rich(10, 4)
	for i in 4:
		await G.req("recruit.draw", {"count": 10})
	await enlist()
	await wait(0.5)
	UI.close_all()
	if part in ["", "a"]:
		await _town()
	if part in ["", "b"]:
		await _road()
	if part in ["", "c"]:
		await _realm()
	if part in ["", "d"]:
		await _league()
	if part in ["", "e"]:
		await _docks()
	print("DONE")
	get_tree().quit()

## 前几段走不到的页底操作区：伤兵、委任、天赋、外观、点券、邮件、侦察报告、名战。
func _docks() -> void:
	main.panels.barracks("", "heal")
	await shot("伤兵")
	UI.close_all()
	main.panels.build.post("barracks")
	await shot("委任")
	UI.close_all()
	main.panels.build._station_page(G.cfg.stations[0] if G.cfg.has("stations") else G.cfg.rules.station.buildings[0])
	await shot("驻守")
	UI.close_all()
	main.panels._talents(G.sorted_heroes()[0], false)
	await shot("天赋")
	UI.close_all()
	for t in ["packs", "skins", "cosmetics"]:
		main.panels.mall.open(t)
		await shot("商城-" + t)
		UI.close_all()
	main.panels.mailbox.open()
	await wait(1.0)
	await shot("邮件")
	UI.close_all()
	main.panels.mailbox.report({"target": "白榆", "q": 5, "r": 5, "at": G.now(), "owner": null, "tier": 1, "kind": "city", "blocked": "veil"}, "x")
	await shot("侦察报告", 1.5)
	UI.close_all()
	main.panels.expedition.legend(G.cfg.legends[0])
	await shot("名战")
	UI.close_all()

func _town() -> void:
	await shot("城池", 2.0)
	await G.req("city.upgrade", {"building": "farm"})
	await G.req("city.upgrade", {"building": "hall"})
	await G.req("troop.train", {"unit": "shield1", "count": 200})
	await G.req("tech.research", {"techId": G.cfg.techs[0].id})
	for id in G.player.buildings:
		main.panels.building(id)
		await shot("建-" + id, 0.5)
		UI.close_all()
	main.panels.barracks()
	await pages("兵营")
	UI.close_all()
	main.panels.academy.open()
	await pages("书院")
	UI.close_all()
	G.player.queues.append({"id": "x", "kind": "build", "target": "store", "start": G.now(), "end": G.now() + G.ms(36000000)})
	main.panels.haste.open("x")
	await pages("加速", 2)
	UI.close_all()
	G.player.queues.pop_back()
	main.panels.haste.gifts()
	await shot("在线奖励")
	UI.close_all()
	for p in ["make", "store", "sets"]:
		main.panels.armory.open(p)
		await pages("兵-" + p)
		UI.close_all()
	for i in 6:
		await G.req("equip.forge", {"recipeId": G.cfg.equipment[i % 2].id}, true)
	main.panels.armory.open("store")
	await pages("兵-库", 2)
	UI.close_all()
	if G.player.equipment.size():
		var x: Dictionary = G.player.equipment.values()[0] if G.player.equipment is Dictionary else G.player.equipment[0]
		main.panels.armory.item(x.id)
		await pages("装备", 2)
		UI.close_all()
	await main.go("heroes")
	await pages("武将", 3, main.screen.list.get_parent())
	main.screen.tab = "codex"
	main.screen.refresh()
	await pages("图鉴", 4, main.screen.list.get_parent())
	main.screen.show_teams()
	await pages("编队", 2, main.screen.list.get_parent())
	main.panels.team("1")
	await pages("编成", 2)
	UI.close_all()
	var ids := G.sorted_heroes()
	main.panels.hero(ids[0])
	await pages("将详", 4)
	UI.close_all()
	main.panels.armory.equip(ids[0], 0)
	await shot("配装")
	UI.close_all()
	main.panels._learn(ids[0], 0)
	await shot("研究")
	UI.close_all()
	main.panels.bonds()
	await pages("羁绊", 2)
	UI.close_all()
	main.panels.lab.open("1")
	await pages("沙盘", 3)
	UI.close_all()
	await main.go("recruit")
	await shot("招贤", 1.4)
	await main.screen._recruit(10, false)
	await shot("引弓", 1.2)
	for c in main.get_children():
		if c.get("results") != null:
			c._skip = true
			if is_instance_valid(c._omen):
				c._omen.rush = true
	await shot("十连", 6.0)
	for c in main.get_children():
		if c.get("results") != null:
			c.queue_free()

func _road() -> void:
	for i in 2:
		await G.req("campaign.fight", {"stageId": G.cfg.campaign[i].id, "teamId": "1"})
	await main.go("campaign")
	await shot("战役", 1.0)
	main.screen._stage(0, true)
	await shot("关隘")
	UI.close_all()
	main.panels.pick_team("点将", func(_t): pass)
	await shot("点将")
	UI.close_all()
	for c in [2, 6, 12]:
		main.screen.chapter = c
		main.screen.refresh()
		await shot("战役%d" % c)
	for p in ["legend", "tower", "arena"]:
		main.screen.show_tab(p)
		await pages(p, 3, main.screen.list.get_parent())
	main.panels.expedition.legend(G.cfg.legends[0])
	await pages("名战详", 2)
	UI.close_all()
	var ch: Dictionary = G.cfg.story.chapters[0]
	var cast: Array = G.cfg.story.cast.keys()
	for who in ["n", "b"] + cast:
		var s := Story.new()
		s.lines = [{"who": who, "text": ch.intro if who == "n" else ch.stages[0].before[0].text}]
		s.scene = "story%d" % (1 + cast.find(who) % 12 if who in cast else 1)
		s.boss = G.cfg.campaign[7].enemy.heroIds[0]
		s.heading = ch.name
		main.add_child(s)
		await wait(0.8)
		s._typing.kill()
		s._text.visible_ratio = 1
		await wait(0.2)
		snap("剧情-" + who)
		s.queue_free()
	for t in ["tale", "drill", "trial", "event"]:
		main.panels.fest.open(t)
		await pages("时令-" + t)
		UI.close_all()
	for p in ["now", "day", "week", "pass", "feat", "guild", "arena", "market"]:
		main.panels.ledger.open(p)
		await pages("账-" + p)
		UI.close_all()
	await G.req("sign.claim", {}, true)
	main.panels.ledger.open("day")
	await shot("账-day已签")
	UI.close_all()
	main.panels.more()
	await pages("更多", 4)
	UI.close_all()
	main.panels._erase()
	await shot("注销")
	UI.close_all()
	var c1 := G.quest()
	if not c1.is_empty():
		main.panels.chapter(c1)
		await shot("章节")
		UI.close_all()
	for p in ["ranks", "chronicle", "mail", "reports"]:
		await main.panels.call(p)
		await pages(p, 2)
		UI.close_all()

## 主城近旁的一块空地。
func _land(w: Node) -> Vector2i:
	var home := Vector2i(int(G.player.home.q), int(G.player.home.r))
	for d in range(3, 9):
		for q in range(-d, d + 1):
			var h := home + Vector2i(q, d - maxi(q, 0))
			if w.selectable(h) if w.has_method("selectable") else not (w.nodes.has(h) or w.camps.has(h) or w.homes.has(h) or w.builds.has(h)):
				return h
	return home + Vector2i(4, 0)

func _realm() -> void:
	await main.go("world")
	await shot("天下", 2.5)
	var w: Node = main.screen
	var h := _land(w)
	w.focus(h)
	await pages("空地", 2)
	UI.close_all()
	w._march({"q": h.x, "r": h.y}, "garrison")
	await pages("出征", 2)
	UI.close_all()
	await G.req("dev.land", {"q": h.x, "r": h.y})
	w._last_center.x = -999
	await wait(1.2)
	w.focus(h)
	await pages("己地", 2)
	if UI.has_modal():
		UI.close_all()
	var here := {"q": h.x, "r": h.y}
	for x in [["筑寨", func(): w.estate.raise(here)], ["迁城", func(): w.estate.move(here)]]:
		x[1].call()
		await pages(x[0], 2)
		UI.close_all()
	w.focus(Vector2i(int(G.player.home.q), int(G.player.home.r)))
	await pages("主城半页", 2)
	UI.close_all()
	for k in w.camps:
		w.focus(k)
		await pages("据点", 2)
		UI.close_all()
		break
	for kind in ["city", "gate"]:
		var c: Dictionary = G.cfg.map.cities.filter(func(x): return x.kind == kind)[0]
		w._center(c)
		await shot(kind, 1.2)
		w.focus(Vector2i(int(c.q), int(c.r)))
		await pages(kind + "半页", 2)
		UI.close_all()
	w._engine({"q": 0, "r": 0}, G.cfg.map.cities[0].name)
	await shot("器械")
	UI.close_all()
	await w._atlas()
	await pages("地图", 2)
	UI._modals.back().get_meta("body").get_child(0).get_child(1).pressed.emit()
	await pages("势力", 2)
	UI.close_all()
	await G.refill("1")
	await G.req("march.start", {"teamId": "1", "q": h.x, "r": h.y, "action": "garrison"})
	w._center(here)
	await shot("行军", 1.0)
	await wait(6.0)
	main.panels.reports()
	await shot("战报")
	UI.close_all()

func _league() -> void:
	await main.go("world")
	await wait(1.5)
	await main.panels.alliance()
	await shot("寻盟")
	UI.close_all()
	await G.req("alliance.create", {"name": "Riverfort %d" % (randi() % 999) if Lang.en else "长风渡%d" % (randi() % 999)})
	var w: Node = main.screen
	var h := _land(w)
	await G.req("dev.land", {"q": h.x, "r": h.y})
	for i in 10:
		await G.req("alliance.donate", {}, true)
	await main.panels.guild._load()
	w._last_center.x = -999
	await wait(1.0)
	w._raise({"q": h.x, "r": h.y})
	await pages("筹建", 2)
	UI.close_all()
	var cmd: Array = w._command({"q": h.x, "r": h.y})
	if cmd.size():
		cmd[0][2].call()
		await pages("发布", 2)
		UI.close_all()
	await G.req("build.raise", {"kind": "beacon", "q": h.x, "r": h.y})
	await G.req("order.issue", {"type": "defend", "q": h.x, "r": h.y, "group": null, "text": "Hold the ford" if Lang.en else "守住渡口"})
	await G.req("group.create", {"name": "Vanguard" if Lang.en else "先锋"}, true)
	for p in ["home", "order", "war", "build", "tech", "people"]:
		await main.panels.guild.open(p)
		await pages("盟-" + p)
		UI.close_all()
	w.focus(h)
	await pages("工事地", 2)
	UI.close_all()
	await main.panels.trend.open()
	await pages("大势", 2)
	UI.close_all()
	for x in ["Hello from the north, anyone near the ford tonight?" if Lang.en else "初到贵地，诸位多关照。今夜渡口一带可有人同行？", "ok"]:
		await G.req("chat.send", {"channel": "world", "text": x})
		await wait(1.2)
	await G.req("chat.send", {"channel": "world", "text": "Meet here" if Lang.en else "在此会合", "link": {"kind": "pos", "q": h.x, "r": h.y}})
	G.player.peers = {"p": {"unread": 12}}
	main._refresh()
	for t in ["world", "alliance", "friends"]:
		await main.panels.letters.open(t)
		await shot("聊-" + t)
		UI.close_all()
	await main.panels.letters.share({"kind": "pos", "q": 1, "r": 1})
	await shot("分享")
	UI.close_all()
