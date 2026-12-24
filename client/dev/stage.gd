extends Node
## 摆拍：城池三种样貌、施工、各类行军与攻城，仅用于检查画面。不打进安装包。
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
	await _wait(2.5)
	UI.close_all()
	main.go("city")
	await _wait(1.5)
	var real: Dictionary = G.player.buildings.duplicate()
	for lv in [2, 5, 12]:
		for id in G.player.buildings:
			G.player.buildings[id] = lv
		main.screen.refresh()
		await _wait(2.2)
		for id in G.player.buildings:
			G.player.buildings[id] = lv
		main.screen.refresh()
		await _wait(1.8)
		_shot("1-city%02d" % lv)
	for id in ["keep", "barracks", "academy", "recruit"]:
		if real.has(id):
			G.player.queues.append({"kind": "build", "target": id, "start": G.now(), "end": G.now() + 60000})
	main.screen.refresh()
	await _wait(0.5)
	_shot("2-works")
	G.player.buildings = real
	G.player.queues = G.player.queues.filter(func(j): return j.kind != "build")
	main.go("world")
	await _wait(2.5)
	var w = main.screen
	var h := Vector2i(int(G.player.home.q), int(G.player.home.r))
	var team: String = G.player.teams.keys()[0]
	var mk := func(id, action, status, a, b, k):
		var n := G.now()
		w.marches[id] = {"id": id, "playerId": G.player.id if id < "c" else "other", "teamId": team, "action": action, "status": status, "from": {"q": h.x + a.x, "r": h.y + a.y}, "to": {"q": h.x + b.x, "r": h.y + b.y}, "start": n - k * 60000, "end": n + (1 - k) * 60000}
	mk.call("a1", "occupy", "outbound", Vector2i(0, 0), Vector2i(4, -4), 0.5)
	mk.call("a2", "siege", "outbound", Vector2i(-3, 3), Vector2i(1, 3), 0.55)
	mk.call("a3", "occupy", "returning", Vector2i(3, -1), Vector2i(-1, -1), 0.4)
	mk.call("a4", "scout", "outbound", Vector2i(0, 0), Vector2i(-2, -3), 0.6)
	mk.call("a5", "garrison", "stationed", Vector2i(0, 0), Vector2i(2, 1), 1.0)
	mk.call("c1", "sweep", "outbound", Vector2i(-1, 5), Vector2i(-4, 5), 0.3)
	mk.call("c2", "siege", "waiting", Vector2i(-2, 1), Vector2i(0, 0), 0.0)
	await _wait(0.4)
	_shot("3-march")
	w._burst(h + Vector2i(1, 3), true, false)
	w._burst(h + Vector2i(3, -4), false, false)
	await _wait(0.5)
	_shot("4-burst")
	await _wait(1.5)
	_shot("5-burst")
	get_tree().quit()
