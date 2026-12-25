extends "res://dev/tour.gd"
## 战力巡览：增幅动效、构成页、列表、编队、关卡、擂台、榜单。不打进安装包。
func _ready() -> void:
	numbered = true
	delay = 0.8
	await ready_up(1.0)
	await shot("初见")
	await rich(9, 2)
	await wait(3.0)
	UI.close_all()
	await enlist()
	await shot("城", 2.6)
	var id: String = G.sorted_heroes()[0]
	await main.go("heroes")
	await wait(0.8)
	main.panels.hero(id)
	await wait(0.8)
	for i in 5:
		await G.req("hero.levelup", {"heroId": id})
		await wait(0.12)
	await shot("连升", 0.75)
	await shot("连升后", 2.4)
	UI.close_all()
	for h in G.sorted_heroes():
		for i in 24:
			await G.req("hero.levelup", {"heroId": h}, true)
	await shot("武将", 3.0)
	await main.go("recruit")
	await wait(1.0)
	main.screen._recruit(1, true)
	await wait(2.5)
	print("REVEAL held ", main.power._gain, " pop ", main.power._pop != null)
	for c in main.get_children():
		if c.get("results") != null:
			c.queue_free()
	await shot("揭晓之后", 1.2)
	await main.go("heroes")
	await wait(0.8)
	main.screen.show_teams()
	await shot("编队")
	main.panels.team("1")
	await shot("调整")
	UI.close_all()
	main.power.open()
	await shot("构成", 1.4)
	print("TIPS ", main.power._tips)
	UI.close_all()
	# 三条建言逐一点「前往」
	for i in 3:
		await main.go("city")
		main.power.open()
		await wait(0.9)
		var go := UI.top_modal().find_children("*", "Button", true, false).filter(func(b): return b.text == "前往" and b.is_visible_in_tree())
		go[i].pressed.emit()
		await shot("去往%d" % i, 1.3)
		UI.close_all()
	await main.go("city")
	# 多处同时变化，只报一次
	await G.req("troop.train", {"unit": "shield1", "count": 200})
	for h in G.sorted_heroes():
		await G.req("hero.starup", {"heroId": h}, true)
	await shot("合报", 0.9)
	await wait(1.5)
	UI.close_all()
	await main.go("campaign")
	await wait(0.8)
	for i in [0, 24]:
		main.screen._stage(i, true)
		await shot("关卡%d" % i)
		UI.close_all()
	var s: Dictionary = G.cfg.campaign[24]
	main.panels.pick_team("点将", func(_t): pass, {}, int(s.enemy.power))
	await shot("点将")
	UI.close_all()
	for t in ["tower", "arena"]:
		main.screen.show_tab(t)
		await shot(t, 1.2)
	main.panels.expedition.legend(G.cfg.legends[0])
	await shot("名战")
	UI.close_all()
	for t in ["tale", "drill", "trial"]:
		main.panels.fest.open(t)
		await shot(t, 1.0)
		UI.close_all()
	for k in ["power", "might"]:
		await main.panels._ranks(k)
		await shot("榜-" + k)
		UI.close_all()
	# 损兵不报，伤愈与落成才报
	var was := Power.total()
	await G.req("campaign.fight", {"stageId": G.cfg.campaign[0].id, "teamId": "1"})
	await wait(1.0)
	print("AFTER FIGHT ", Power.total() - was, " POP ", main.power._pop != null)
	await main.go("world")
	await wait(4.0)
	UI.close_all()
	main.screen._find_land()
	await wait(0.8)
	var at := {"q": main.screen.selected.x, "r": main.screen.selected.y}
	UI.close_all()
	main.screen._march(at, "occupy")
	await shot("出征", 1.4)
	UI.close_all()
	main.screen.focus(Vector2i(int(G.player.home.q), int(G.player.home.r)))
	await shot("主城")
	print("DONE")
	get_tree().quit()
