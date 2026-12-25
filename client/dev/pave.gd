extends "res://dev/tour.gd"
## 铺路、预约与地利巡览：在真实服务器上铺一条五格以上的路，截预览、进行中与结果。不打进安装包。
var w: Node

func _press(text: String) -> bool:
	for b in get_tree().root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and not b.is_queued_for_deletion() and (b.text.begins_with(text) or b.tooltip_text == text):
			b.pressed.emit()
			print("TAP ", text)
			return true
	print("MISSING ", text)
	return false

## 找一块须铺 count 格（least 为真则至少）方能到的空地。
func _goal(count: int, least := false):
	var home := Vector2i(int(G.player.home.q), int(G.player.home.r))
	for h in w.owners:
		if (w._hexdist(h, home) == count or least) and int(w.tile(h).get("level", 0)) > 0 and w.owners[h] == null and w.homes.get(h) == null:
			var d = await G.req("pave.plan", {"q": h.x, "r": h.y}, true)
			if d != null and (d.cells.size() == count or least and d.cells.size() > count):
				return h
	return null

func _ready() -> void:
	numbered = true
	delay = 0.6
	await ready_up()
	await rich(7, 3)
	for id in G.sorted_heroes().slice(0, 6):
		for i in 14:
			await G.req("hero.levelup", {"heroId": id}, true)
	await enlist()
	await main.go("world")
	await wait(6.0)
	UI.close_all()
	w = main.screen
	var h = await _goal(6)
	print("GOAL ", h)
	w.focus(h)
	await shot("地块")
	_press("铺路")
	await shot("预览", 1.5)
	_press("开始铺路")
	w.zoom = 0.8
	for i in 200:
		await wait(0.2)
		var on: Array = w.marches.values().filter(func(m): return m.get("pave") != null)
		if i == 0:
			w._center({"q": h.x, "r": h.y})
		if on.size() and int(on[0].pave.leg) == 2 and n < 4:
			await shot("进行中", 0.8)
		if on.is_empty():
			break
	await shot("结果")
	var far = await _goal(8, true)
	if far != null:
		w.focus(far)
		await wait(0.6)
		_press("铺路")
		await wait(14.0)
		await shot("体力不济")
		UI.close_all()
	print("LANDS ", G.player.lands.size(), " MAIL ", G.player.mail[0].title, " ", G.player.mail[0].text)
	await main.panels.mail()
	await shot("来信")
	UI.close_all()
	# 地利：各种战场的地块面板与点将
	for kind in ["forest", "river", "rock"]:
		var seen = null
		for x in G.cfg.map.tiles:
			var k := Vector2i(int(x.q), int(x.r))
			if int(x.level) > 0 and x.get("suburb") == null and w._hexdist(k, Vector2i(int(G.player.home.q), int(G.player.home.r))) < 40 and (x.terrain == kind if kind != "rock" else x.terrain == "plain" and w.tile(k + Vector2i(1, 0)).get("terrain", "") == "mountain"):
				seen = k
				break
		if seen == null:
			continue
		w._center({"q": seen.x, "r": seen.y})
		await wait(1.0)
		w.focus(seen)
		await shot("地利-" + kind)
		UI.close_all()
		if kind == "forest":
			w._march({"q": seen.x, "r": seen.y}, "occupy")
			await shot("点将", 1.2)
			UI.close_all()
	main.panels.lab.s.merge({"ids": ["h1", "h2", "h3"], "ground": "wood"}, true)
	await main.panels.lab.open("1")
	main.panels.lab.s.ids = ["h1", "h2", "h3"]
	UI.refresh_modal(true)
	await shot("沙盘")
	UI.close_all()
	await G.req("alliance.create", {"name": "巡路%d" % (randi() % 999)})
	await main.panels.guild._load()
	while G.keep() < 9:
		await wait(0.3)
	var c: Dictionary = G.cfg.map.cities.filter(func(x): return x.kind == "city" and int(x.tier) == 1)[0]
	w._center(c)
	await wait(1.0)
	w.focus(Vector2i(int(c.q), int(c.r)))
	await shot("城池")
	_press("预约")
	await wait(0.5)
	_press("第1队")
	await shot("预约")
	_press("确定")
	await wait(0.6)
	w.focus(Vector2i(int(c.q), int(c.r)))
	await shot("已预约")
	UI.close_all()
	await main.panels.guild.open("home")
	await shot("自动集结")
	print("DONE")
	get_tree().quit()
