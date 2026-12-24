extends Node
## 两名真实玩家争夺领地：本机为甲，对手由测试脚本操控。不打进安装包。
var main
var out := ""

func _shot(n: String) -> void:
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("SHOT ", n)

func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _ready() -> void:
	Sfx.guide = false
	while not G.online or main.current == "":
		await _wait(0.2)
	await G.req("dev.skipChapter", {"chapter": 7})
	await G.req("dev.grant")
	main.panels.team("1")
	await G.save_team("1", main.panels._best("1", int(G.effect("drill").command)), "wedge")
	UI.close_all()
	await main.go("world")
	await _wait(1.5)
	for n in 6:
		var at: Vector2i = Vector2i(int(G.player.home.q), int(G.player.home.r)) + [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 1)][n]
		if main.screen.tile(at).get("level", 0) and await G.req("dev.land", {"q": at.x, "r": at.y}, true) != null:
			break
	await _wait(4.0) # 对手在此间插旗
	await G.req("state.get", {}, true)
	UI.close_all()
	var w = main.screen
	w._center(G.player.home)
	w._last_center.x = -999
	await _wait(1.5)
	_shot("1-border")
	w._atlas()
	await _wait(1.2)
	_shot("2-atlas")
	UI.close_all()
	var goal := Vector2i(-999, 0)
	for h in w.owners:
		if w.owners[h] != null and w.relation(w.owners[h]) == "enemy" and w._adjacent(h) and w.homes.get(h) == null:
			if goal.x == -999 or int(w.tile(h).level) < int(w.tile(goal).level):
				goal = h
	print("GOAL ", goal, " ", w.tile(goal).get("level"))
	w.selected = goal
	w._tile_panel()
	await _wait(1.0)
	_shot("3-panel")
	UI.close_all()
	await G.refill("1")
	var d = await G.req("march.start", {"q": goal.x, "r": goal.y, "teamId": "1", "action": "contest"})
	print("MARCH ", d != null)
	for i in 80:
		await _wait(0.1)
		if w.owners.get(goal) == G.player.id:
			break
	print("TAKEN ", w.owners.get(goal) == G.player.id)
	await _wait(0.4)
	_shot("4-taken")
	w._tile_panel()
	await _wait(0.8)
	_shot("5-mine")
	UI.close_all()
	for i in 150:
		await _wait(0.05)
		if w.marches.values().any(func(m): return m.playerId != G.player.id and m.status == "outbound"):
			break
	_shot("6-alert")
	await _wait(2.5)
	_shot("7-after")
	print("LANDS ", G.player.lands.size(), " MAIL ", G.player.mail.slice(0, 2).map(func(m): return m.title + m.text))
	var gate := {}
	for t in G.cfg.map.cities:
		if t.get("kind") == "gate":
			gate = t
	for x in [["8-pass", gate], ["9-heart", {"q": 38, "r": 75}], ["9-middle", {"q": 90, "r": 64}]]:
		w._center(x[1])
		await _wait(1.0)
		_shot(x[0])
	get_tree().quit()
