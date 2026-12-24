extends Node
## 战争与经营新界面巡览：逐一打开并截图。不打进安装包。
var main
var out := ""
var n := 0

func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func shot(name_: String, t := 0.6) -> void:
	await wait(t)
	RenderingServer.force_draw(false)
	n += 1
	get_viewport().get_texture().get_image().save_png("%s/%02d-%s.png" % [out, n, name_])
	print("SHOT ", name_)

func down() -> void:
	var b: Node = UI._modals.back().get_meta("body")
	var s: Node = b.get_parent()
	while s != null and not s is ScrollContainer:
		s = s.get_parent()
	if s != null:
		s.scroll_vertical = 100000

func _ready() -> void:
	Sfx.guide = false
	while not G.online or main.current == "":
		await wait(0.2)
	await G.req("player.rename", {"name": "巡览%d" % (randi() % 999)})
	await G.req("dev.skipChapter", {"chapter": 7})
	for i in 3:
		await G.req("dev.grant")
	await G.save_team("1", main.panels._best("1", int(G.effect("drill").command)), "wedge")
	await main.go("world")
	await wait(2.0)
	UI.close_all()
	await G.req("alliance.create", {"name": "巡山%d" % (randi() % 999)})
	await main.panels.guild._load()
	var w: Node = main.screen
	if "--quick" in OS.get_cmdline_user_args():
		w.focus(Vector2i(int(G.player.home.q), int(G.player.home.r)))
		print("HOME ", await G.req("map.home", G.player.home))
		await shot("主城", 1.0)
		print("DONE")
		get_tree().quit()
		return
	w._find_land()
	await shot("空地")
	var h: Vector2i = w.selected
	w._march({"q": h.x, "r": h.y}, "occupy")
	await shot("点将")
	UI.close_all()
	print("OCCUPY ", await G.req("march.start", {"teamId": "1", "q": h.x, "r": h.y, "action": "occupy", "stay": true}) != null)
	await wait(4.0)
	w._last_center.x = -999
	await wait(1.0)
	await shot("留驻")
	w.focus(h)
	await shot("领地")
	down()
	await shot("领地下")
	UI.close_all()
	var here := {"q": h.x, "r": h.y}
	w.estate.work(here, "farm")
	await shot("屯田")
	UI.close_all()
	w.estate.raise(here, 1)
	await shot("筑寨")
	UI.close_all()
	print("FARM ", await G.req("march.start", {"teamId": "1", "q": h.x, "r": h.y, "action": "farm", "times": 1, "stay": true}) != null)
	w._last_center.x = -999
	await shot("屯田中", 1.2)
	while G.keep() < 7:
		await wait(0.3)
	print("HOLD ", await G.req("hold.raise", {"kind": "stockade", "q": h.x, "r": h.y}) != null)
	w._last_center.x = -999
	await wait(16.0)
	w._last_center.x = -999
	await shot("营寨", 1.2)
	w.focus(h)
	await shot("营寨面板")
	UI.close_all()
	var home: Dictionary = G.player.home
	w.focus(Vector2i(int(home.q), int(home.r)))
	await shot("主城面板")
	UI.close_all()
	w.estate.move(here)
	await shot("迁城")
	UI.close_all()
	for kind in ["city", "gate"]:
		var c: Dictionary = G.cfg.map.cities.filter(func(x): return x.kind == kind)[0]
		w._center(c)
		await wait(1.0)
		await shot(kind)
		w.focus(Vector2i(int(c.q), int(c.r)))
		await shot(kind + "面板")
		UI.close_all()
	w._engine({"q": 0, "r": 0}, "青石")
	await shot("集结")
	UI.close_all()
	print("ROUTE ", await G.req("route.draw", {"points": [home, {"q": int(home.q) + 9, "r": int(home.r) + 4}, {"q": int(home.q) + 16, "r": int(home.r) + 2}], "text": "先取关口", "color": 1}) != null)
	print("ORDER ", await G.req("order.issue", {"type": "attack", "q": h.x, "r": h.y, "group": null, "text": "同时到", "strike": int(G.now() + G.ms(7200))}) != null)
	await w._atlas()
	await shot("舆图")
	UI.close_all()
	await w._atlas()
	var tabs: Node = UI._modals.back().get_meta("body").get_child(0)
	tabs.get_child(1).pressed.emit()
	await shot("势力")
	for c in UI._modals.back().get_meta("body").get_children():
		if c.has_method("_magnify"):
			c._magnify(2.6, c._at(home.q, home.r))
	await shot("势力放大")
	UI.close_all()
	w._command(w, here)
	w.get_child(w.get_child_count() - 1).pressed.emit()
	await shot("下令")
	UI.close_all()
	w.get_child(w.get_child_count() - 1).queue_free()
	for k in ["home", "order"]:
		await main.panels.guild.open(k)
		await shot("盟-" + k)
		UI.close_all()
	await main.panels.trend.open()
	await shot("大势")
	UI.close_all()
	main.panels.lab.s.ids = ["h1", "h2", "h3"]
	await main.panels.lab.open("1")
	await shot("沙盘")
	main.panels.lab.s.out = await G.req("lab.run", {"a": {"teamId": "1"}, "b": {"heroIds": ["h1", "h2", "h3"], "formation": "wedge", "level": 30}})
	UI.refresh_modal(true)
	down()
	await shot("推演结果")
	main.panels.lab.s.ids = []
	main.panels.lab.s.out = null
	UI.refresh_modal(true)
	await shot("选敌")
	UI.close_all()
	await main.panels.ledger.open("week")
	await shot("武勋")
	UI.close_all()
	await G.req("chat.send", {"channel": "world", "text": "在此会合", "link": {"kind": "pos", "q": h.x, "r": h.y}})
	await main.panels.letters.open()
	await shot("聊天")
	UI.close_all()
	await main.panels.letters.open("friends")
	await shot("私信")
	UI.close_all()
	await main.panels.letters.share({"kind": "pos", "q": 1, "r": 1})
	await shot("传告")
	UI.close_all()
	main.panels._learn()
	await shot("战法")
	print("DONE")
	get_tree().quit()
