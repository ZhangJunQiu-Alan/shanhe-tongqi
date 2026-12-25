extends "res://dev/tour.gd"
## 舆图巡览：几处地貌各截一张。不打进安装包。
func shot(name_: String, t := 1.0) -> void:
	await wait(t)
	UI.close_all()
	await get_tree().process_frame
	snap(name_)

func _ready() -> void:
	await ready_up()
	await G.req("dev.skipChapter", {"chapter": 10})
	await main.go("world")
	await wait(1.5)
	UI.close_all()
	var w: Node = main.screen
	w._center(G.player.home)
	await shot("a家")
	for x in [["b城", 12], ["c江", -1], ["d桥", -2], ["e畿", 36]]:
		if x[1] >= 0:
			w._center(G.cfg.map.cities[x[1]])
		elif x[1] == -2:
			w.cam = Vector2(Terrain._bridges[0][0], Terrain._bridges[0][1])
		else:
			for t in G.cfg.map.tiles:
				if t.terrain == "river" and int(t.r) > 40:
					w._center(t)
					break
		await shot(x[0])
	# 九州各取一处野地，再拉远看山川大势
	for i in 9:
		w.cam = Vector2(w.S * sqrt(3.0) * (25 + i % 3 * 50 + (4 if i % 2 else -4)), w.S * 1.5 * (25 + i / 3 * 50))
		await shot("f州%d" % (i + 1), 0.7)
	w.zoom = 0.55
	for x in [["g远", 36], ["h远", 0], ["i远", 20]]:
		w._center(G.cfg.map.cities[x[1]])
		await shot(x[0])
	w.zoom = 1.6
	await shot("j近")
	w.zoom = 1.0
	await w._find_land()
	await wait(1.0)
	snap("k点选")
	UI.close_all()
	await wait(0.5)
	snap("l家近旁")
	await w._seek()
	await wait(1.0)
	snap("m寻地")
	UI.close_all()
	w._want = {"kind": "iron", "lv": 6}
	await w._seek()
	await wait(0.8)
	snap("n寻六级铁")
	UI.close_all()
	w.focus(w._lands(await w._held())[0][1])
	await wait(1.0)
	snap("o六级铁")
	UI.close_all()
	# 编一队占下三处，看强弱评语、自家领地与可占之地的淡边
	await rich(8)
	await enlist()
	w._want = {"kind": "", "lv": 0}
	for i in 3:
		var h: Vector2i = w._lands(await w._held())[0][1]
		print("占 ", h, await G.req("march.start", {"teamId": "1", "q": h.x, "r": h.y, "action": "occupy"}) != null)
		await wait(6.0)
		UI.close_all()
	await w._find_land()
	await wait(1.0)
	snap("p自家")
	for x in [["q三级", 3], ["r五级", 5]]:
		w._want = {"kind": "", "lv": x[1]}
		UI.close_all()
		w.focus(w._lands(await w._held())[0][1])
		await wait(1.0)
		snap(x[0])
	UI.close_all()
	w._center(G.player.home)
	await wait(6.0)
	snap("s领地")
	print("DONE")
	get_tree().quit()
