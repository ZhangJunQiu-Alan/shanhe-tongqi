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
	print("DONE")
	get_tree().quit()
