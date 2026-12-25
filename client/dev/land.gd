extends "res://dev/tour.gd"
## 大地图：散点资源、野怪、主城、环形按钮、搜索、舆图。不打进安装包。

func _ready() -> void:
	await ready_up(1.0)
	await rich(7, 3)
	await enlist()
	await wait(7.0)
	UI.close_all()
	await main.go("world")
	await wait(4.5)
	UI.close_all()
	var w: Node = main.screen
	await shot("land-home", 0.5)
	w.zoom = 0.62
	await shot("land-far", 1.0)
	w.zoom = 1.0
	if w.nodes.size():
		w._menu(w.nodes.keys()[0])
		await shot("land-node", 0.8)
		w._tile_panel()
		await shot("land-nodenote", 0.8)
		UI.close_all()
	if w.camps.size():
		w._menu(w.camps.keys()[0])
		await shot("land-mob", 0.8)
	var home := Vector2i(int(G.player.home.q), int(G.player.home.r))
	w._menu(home)
	await shot("land-own", 0.8)
	w._drop_menu()
	w._seek()
	await shot("land-seek", 0.8)
	await w.find("food", 1)
	await shot("land-found", 1.0)
	var h: Vector2i = w.selected
	var d = await G.req("march.start", {"teamId": "1", "q": h.x, "r": h.y, "action": "gather"})
	w._drop_menu()
	await shot("land-march", 1.5)
	print("MARCH ", d)
	w.cam = w.pos(35, 80)
	await shot("land-mid", 1.6)
	w._atlas()
	await shot("land-atlas", 1.2)
	get_tree().quit()
