extends Node
## 自动试玩：真连服务器走流程并截图。不打进安装包。
var main
var out := ""
var n := 0

func shot(name_: String) -> void:
	await get_tree().create_timer(0.3).timeout
	RenderingServer.force_draw(false)
	n += 1
	get_viewport().get_texture().get_image().save_png("%s/%02d-%s.png" % [out, n, name_])
	print("SHOT ", name_)

func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func reveal_skip() -> void:
	for c in main.get_children():
		if c.get("results") != null:
			c._skip = true
			if is_instance_valid(c._omen):
				c._omen.skip = true

func reveal_close() -> void:
	for c in main.get_children():
		if c.get("results") != null:
			c.queue_free()

func claim_all() -> void:
	for i in 30:
		var q := G.quest()
		if q.is_empty() or G.quest_value(q) < int(q.target):
			return
		var d = await G.req("quest.claim", {"questId": q.id})
		if d == null:
			return

func _ready() -> void:
	while not G.online:
		await wait(0.2)
	await wait(1.0)
	await shot("开场")
	Sfx.guide = "--guide" in OS.get_cmdline_user_args()
	UI.close_all()
	await shot("城池")
	await main.goto_quest(G.quest())
	await wait(0.5)
	await claim_all()
	main.panels.building("keep")
	await shot("主城")
	await G.req("city.upgrade", {"building": "keep"})
	UI.close_all()
	await shot("扩建中")
	await wait(2.5)
	await claim_all()
	await main.go("recruit")
	await shot("招贤")
	await main.screen._recruit(10, false)
	await wait(1.0)
	await shot("引弓")
	await wait(6.0)
	await shot("登场")
	reveal_skip()
	await wait(4.0)
	await shot("十连")
	reveal_close()
	await wait(0.3)
	await claim_all()
	await main.go("heroes")
	await shot("武将")
	main.panels.hero(G.sorted_heroes()[0])
	await shot("武将详情")
	UI.close_all()
	main.panels.team("1")
	await shot("编队")
	var best: Array = main.panels._best("1", int(G.effect("drill").command))
	print("TEAM ", await G.save_team("1", best, "wedge"))
	UI.close_all()
	main.screen.show_teams()
	await shot("队伍")
	await claim_all()
	await G.req("dev.grant")
	await main.go("campaign")
	await shot("战役")
	Sfx.guide = true
	main.screen._fight(G.cfg.campaign[0], "1")
	await wait(1.5)
	for k in 3:
		var tale: Node = null
		for c in main.get_children():
			if c is Story:
				tale = c
		if tale == null:
			break
		if tale.lines.size() > 1:
			tale._next()
		await wait(1.4)
		await shot("剧情%d" % k)
		tale._end()
		await wait(0.6)
	Sfx.guide = false
	await wait(3.0)
	await shot("战斗")
	for c in main.get_children():
		if c.get("skipping") != null:
			c._cut_in(c.units["0-0"], G.cfg.tactics[0])
			await wait(1.0)
			await shot("战法特写")
			c._cut.halt = true
			for k in 3:
				c._slash(c.units["1-%d" % k], true, false)
			await wait(0.06)
			await shot("刃光")
	for c in main.get_children():
		if c.get("skipping") != null:
			c.skipping = true
	await wait(1.0)
	await shot("战果")
	for c in main.get_children():
		if c.get("skipping") != null:
			c.finish = Callable()
			c.queue_free()
	await G.req("dev.skipChapter", {"chapter": 6})
	await wait(0.4)
	UI.close_all()
	await main.go("campaign")
	for p in ["legend", "tower", "arena"]:
		await main.screen.show_tab(p)
		await wait(0.4)
		await shot(p)
	await main.go("world")
	await wait(2.5)
	await shot("天下")
	main.screen._find_land()
	await shot("地块")
	UI.close_all()
	print("REFILL ", await G.refill("1"))
	var s: Vector2i = main.screen.selected
	print("OCCUPY ", s, " ", await G.req("march.start", {"teamId": "1", "q": s.x, "r": s.y, "action": "occupy"}) != null)
	await shot("行军")
	await wait(3.0)
	print("LANDS ", G.player.lands.size(), " reports ", G.player.reports.size())
	await shot("占领后")
	for k in main.screen.camps:
		main.screen.focus(k)
		await wait(0.4)
		await shot("据点")
		break
	UI.close_all()
	for p in ["barracks", "mail", "reports", "ranks", "more", "chronicle", "bonds", "_learn"]:
		await main.panels.call(p)
		await shot(p)
		UI.close_all()
	main.panels.academy.open()
	await shot("academy")
	UI.close_all()
	for p in ["day", "week", "event", "pass", "feat", "shop"]:
		await main.panels.ledger.open(p)
		await shot("账-" + p)
		UI.close_all()
	for p in ["make", "store", "sets"]:
		await main.panels.armory.open(p)
		await shot("兵-" + p)
		UI.close_all()
	if G.player.equipment.size():
		main.panels.armory.item(G.player.equipment.values()[0].id if G.player.equipment is Dictionary else G.player.equipment[0].id)
		await shot("装备")
		UI.close_all()
	await G.req("chat.send", {"channel": "world", "text": "初到贵地，诸位多关照"})
	await main.panels.chat()
	await shot("聊天")
	UI.close_all()
	print("ALLY ", await G.req("alliance.create", {"name": "山河盟%d" % (randi() % 9999)}) != null)
	for p in ["home", "order", "war", "build", "tech", "people"]:
		await main.panels.guild.open(p)
		await wait(0.3)
		await shot("盟-" + p)
		UI.close_all()
	for x in G.player.lands:
		main.screen.focus(Vector2i(int(x.q), int(x.r)))
		await wait(0.4)
		await shot("领地")
		UI.close_all()
		for i in 10:
			await G.req("alliance.donate")
		main.screen._raise({"q": int(x.q), "r": int(x.r)})
		await wait(0.5)
		await shot("筹建")
		UI.close_all()
		print("BUILD ", await G.req("build.raise", {"kind": "beacon", "q": int(x.q), "r": int(x.r)}) != null)
		print("ORDER ", await G.req("order.issue", {"type": "defend", "q": int(x.q), "r": int(x.r), "group": null, "text": "守住渡口"}) != null)
		await main.panels.guild._load()
		main.screen._center(x)
		await wait(1.0)
		await shot("营造")
		await wait(11.0)
		await shot("烽燧")
		main.screen.focus(Vector2i(int(x.q), int(x.r)))
		await wait(0.6)
		await shot("工事面板")
		UI.close_all()
		await main.panels.guild.open("order")
		await wait(0.3)
		await shot("军令")
		UI.close_all()
		break
	main.screen.focus(Vector2i(int(G.cfg.map.cities[0].q), int(G.cfg.map.cities[0].r)))
	await wait(0.6)
	await shot("城池面板")
	print("DONE")
	get_tree().quit()
