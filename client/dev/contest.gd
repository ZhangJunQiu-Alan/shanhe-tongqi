extends "res://dev/tour.gd"
## 两名真实玩家争夺领地：本机为甲，对手由测试脚本操控。不打进安装包。

func _ready() -> void:
	await ready_up()
	await rich(7)
	main.panels.team("1")
	await enlist()
	UI.close_all()
	await main.go("world")
	await wait(1.5)
	for n in 6:
		var at: Vector2i = Vector2i(int(G.player.home.q), int(G.player.home.r)) + [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 1)][n]
		if main.screen.tile(at).get("level", 0) and await G.req("dev.land", {"q": at.x, "r": at.y}, true) != null:
			break
	await wait(4.0) # 对手在此间插旗
	await G.req("state.get", {}, true)
	UI.close_all()
	var w = main.screen
	w._center(G.player.home)
	w._last_center.x = -999
	await wait(1.5)
	snap("1-border")
	w._atlas()
	await wait(1.2)
	snap("2-atlas")
	UI.close_all()
	var goal := Vector2i(-999, 0)
	for h in w.owners:
		if w.owners[h] != null and w.relation(w.owners[h]) == "enemy" and w._adjacent(h) and w.homes.get(h) == null:
			if goal.x == -999 or int(w.tile(h).level) < int(w.tile(goal).level):
				goal = h
	print("GOAL ", goal, " ", w.tile(goal).get("level"))
	w.selected = goal
	w._tile_panel()
	await wait(1.0)
	snap("3-panel")
	UI.close_all()
	await G.refill("1")
	var d = await G.req("march.start", {"q": goal.x, "r": goal.y, "teamId": "1", "action": "contest"})
	print("MARCH ", d != null)
	for i in 80:
		await wait(0.1)
		if w.owners.get(goal) == G.player.id:
			break
	print("TAKEN ", w.owners.get(goal) == G.player.id)
	await wait(0.4)
	snap("4-taken")
	w._tile_panel()
	await wait(0.8)
	snap("5-mine")
	UI.close_all()
	for i in 150:
		await wait(0.05)
		if w.marches.values().any(func(m): return m.playerId != G.player.id and m.status == "outbound"):
			break
	snap("6-alert")
	await wait(2.5)
	snap("7-after")
	print("LANDS ", G.player.lands.size(), " MAIL ", G.player.mail.slice(0, 2).map(func(m): return m.title + m.text))
	var gate := {}
	for t in G.cfg.map.cities:
		if t.get("kind") == "gate":
			gate = t
	for x in [["8-pass", gate], ["9-heart", {"q": 38, "r": 75}], ["9-middle", {"q": 90, "r": 64}]]:
		w._center(x[1])
		await wait(1.0)
		snap(x[0])
	get_tree().quit()
