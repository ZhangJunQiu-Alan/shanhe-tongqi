extends "res://dev/tour.gd"
## 城内互助气泡与武将排序：--pleas，连 dev/league.mjs（每次须重起）。应得 PLEAS OK。不打进安装包。
var bad := 0

func ok(value: bool, name_: String) -> void:
	print("PLEAS ", "过 " if value else "败 ", name_)
	if not value:
		bad += 1

## 真按屏幕上的落点。
func press(c: Control) -> void:
	var at := c.get_global_transform_with_canvas() * (c.size / 2)
	for on in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = on
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)
		await wait(0.06)
	await wait(0.9)

func _ready() -> void:
	delay = 0.9
	await ready_up()
	await rich(9, 6)
	await enlist()
	await G.req("recruit.draw", {"count": 10})
	await G.req("recruit.draw", {"count": 10})
	await main.go("world")
	await wait(1.0)
	await G.req("alliance.create", {"name": "山河会"})
	await wait(2.0)
	await main.go("city")
	await wait(2.0)
	UI.close_all()
	var city: Node = main.screen
	var help: RefCounted = main.panels.guild.pages.help
	await G.req("city.upgrade", {"building": "keep"})
	if G.player.queues.is_empty():
		for id in G.player.buildings:
			if G.player.queues.is_empty() and G.lacking(id).is_empty():
				await G.req("city.upgrade", {"building": id}, true)
	await G.req("tech.research", {"techId": G.cfg.techs[0].id})
	# 工期短的可免费完工，不必求助；为看气泡，只在本机把免费时限改作零，并把工期显得长些
	G.cfg.rules.freeSeconds = 0
	for j in G.player.queues:
		j.end = G.now() + 3600000.0
	city.refresh()
	var site: String = city._site(G.player.queues[0])
	city.focus(site)
	await shot("施工求助", 1.5)
	ok(city.pleas[site].visible, "施工建筑浮起求助气泡 " + site)
	city.focus("academy")
	await shot("研究求助", 1.5)
	ok(city.pleas.academy.visible, "研究时太史院浮起求助气泡")
	main.panels.building(site)
	await shot("建筑面板")
	UI.close_all()
	await wait(0.4)
	await press(city.pleas.academy)
	var study: Dictionary = G.player.queues.filter(func(j): return j.kind == "research")[0]
	ok(study.asked and not city.pleas.academy.visible, "点气泡即求助，气泡收起")
	ok(help.guild.info.requests.any(func(q): return q.queueId == study.id), "求助推送到本盟列表")
	var before: int = G.player.daily.get("help", 0)
	var n: int = help.ready_count()
	city.focus("embassy")
	await shot("鸿胪寺帮助", 1.5)
	ok(n > 0 and city._assist.visible, "鸿胪寺浮起帮助气泡，%d 项" % n)
	await press(city._assist)
	await shot("已帮助", 0.1)
	ok(int(G.player.daily.get("help", 0)) == int(before) + n and not city._assist.visible, "一点帮完，气泡收起")
	await G.req("hero.levelup", {"heroId": G.sorted_heroes()[4]}, true)
	await G.req("hero.levelup", {"heroId": G.sorted_heroes()[7]}, true)
	# 每座建筑都摆上气泡，看有无遮挡；只改本机所见
	var fake := []
	for id in city.SPOTS:
		fake.append({"id": id, "kind": "build", "target": id, "start": G.now(), "end": G.now() + 7200000.0, "asked": false, "helpers": [], "count": 1, "cost": {}})
	var real: Array = G.player.queues
	G.player.queues = fake
	for id in ["barracks", "embassy"]:
		city.focus(id)
		await shot("满城-" + id, 1.2)
	G.player.queues = real
	await main.go("heroes")
	await wait(1.0)
	var ranks: Array = UI.QUALITY.keys()
	for k in ["quality", "level"]:
		for up in [false, true]:
			for b in main.screen.sorts.get_children():
				if b.text == ("稀有度" if k == "quality" else "等级"):
					b.pressed.emit()
					break
			await shot("武将-%s-%s" % [k, "升" if up else "降"], 1.2)
			var got: Array = main.screen._sorted().map(func(id): return ranks.find(G.get_cfg("heroes", id).quality) if k == "quality" else int(G.player.heroes[id].level))
			var want := got.duplicate()
			want.sort()
			if not up:
				want.reverse()
			ok(got == want and main.screen.rising == up, "武将按%s排序" % k)
	print("PLEAS ", "OK" if bad == 0 else "FAIL %d" % bad)
	get_tree().quit()
