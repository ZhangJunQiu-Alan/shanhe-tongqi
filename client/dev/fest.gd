extends "res://dev/tour.gd"
## 加速令、在线礼、时令与地块半页巡览。不打进安装包。
func _ready() -> void:
	numbered = true
	delay = 0.7
	await ready_up()
	await rich(10, 3)
	await wait(0.6)
	UI.close_all()
	await enlist()
	await G.req("city.upgrade", {"building": "store"})
	await G.req("city.upgrade", {"building": "hall"})
	await G.req("troop.train", {"unit": "shield1", "count": 200})
	await shot("城")
	main.panels.building("keep")
	await shot("主城缺城墙")
	UI.close_all()
	for i in 14:
		await G.req("dev.grant", {}, true)
		await G.req("city.upgrade", {"building": "store"}, true)
		for j in G.player.queues.duplicate():
			if main.panels.haste.due(j):
				await G.req("queue.finish", {"queueId": j.id}, true)
	for j in G.player.queues:
		if main.panels.haste.left(j) > G.ms(400):
			main.panels.haste.open(j.id)
			break
	await shot("加速")
	UI.close_all()
	main.panels.haste.gifts()
	await shot("在线奖励")
	UI.close_all()
	for t in ["tale", "drill", "trial", "event"]:
		main.panels.fest.open(t)
		await shot(t)
		UI.close_all()
	var r = await G.req("fest.tale", {"stage": 1, "teamId": "1"})
	print("TALE ", r != null and r.first, " DRILL ", await G.req("fest.drill", {"tier": 1, "teamId": "1"}) != null, " TRIAL ", await G.req("fest.trial", {"teamId": "1"}) != null)
	await main.go("world")
	await wait(1.6)
	UI.close_all()
	var w: Node = main.screen
	w._find_land()
	await shot("空地")
	UI.close_all()
	await G.req("dev.land", {"q": w.selected.x, "r": w.selected.y})
	w._last_center.x = -999
	await wait(1.0)
	w.focus(w.selected)
	await shot("己地")
	UI.close_all()
	w.focus(Vector2i(int(G.player.home.q), int(G.player.home.r)))
	await shot("主城半页")
	UI.close_all()
	var c: Dictionary = G.cfg.map.cities[0]
	w.focus(Vector2i(int(c.q), int(c.r)))
	await shot("城半页", 1.6)
	print("DONE")
	get_tree().quit()
