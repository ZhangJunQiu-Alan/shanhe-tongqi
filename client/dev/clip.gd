extends "res://dev/tour.gd"
## 大地图遮挡巡查：--clip --names=石渠,月潭…（城关名，或 q:r[:外观] 坐标摆一座主城）。逐处截图，不打进安装包。
func _ready() -> void:
	await ready_up(1.0)
	await rich(7, 1)
	await main.go("world")
	await wait(4.5)
	UI.close_all()
	var w: Node = main.screen
	w.zoom = float(arg("zoom", "1.25"))
	for k in arg("names").split(","):
		var h: Vector2i
		if ":" in k:
			h = Vector2i(int(k.split(":")[0]), int(k.split(":")[1]))
		else:
			for c in G.cfg.map.cities:
				if c.name == k:
					h = Vector2i(int(c.q), int(c.r))
		w._drop_menu()
		w._center({"q": h.x, "r": h.y})
		await wait(1.0)
		if ":" in k:
			w.homes[h] = "x"
			w.seats[h] = {"keep": 5 + 5 * (n % 4)}
			w.names[h] = "试城"
			if k.count(":") > 1: # q:r:beta 换外观，并在前后各摆一处资源
				w.seats[h].skin = k.split(":")[2]
				for d in [Vector2i(1, -2), Vector2i(-1, 2), Vector2i(0, -1)]:
					w.nodes[h + d] = {"kind": "wood", "level": 3, "left": 1, "total": 1}
			w.land.queue_redraw()
		await shot(k.replace(":", "_"), 0.3)
	print("DONE")
	get_tree().quit()
