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
	for x in [["b城", 12], ["c江", -1], ["d远", 36]]:
		if x[1] >= 0:
			w._center(G.cfg.map.cities[x[1]])
		else:
			for t in G.cfg.map.tiles:
				if t.terrain == "river" and int(t.r) > 40:
					w._center(t)
					break
		if x[0] == "d远":
			w.zoom = 0.6
		await shot(x[0])
	print("DONE")
	get_tree().quit()
