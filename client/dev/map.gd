extends Node
## 舆图巡览：几处地貌各截一张。不打进安装包。
var main
var out := ""
func shot(name_: String, t := 1.0) -> void:
	await get_tree().create_timer(t).timeout
	UI.close_all()
	await get_tree().process_frame
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name_])
	print("SHOT ", name_)

func _ready() -> void:
	Sfx.guide = false
	while not G.online or main.current == "":
		await get_tree().create_timer(0.2).timeout
	await G.req("dev.skipChapter", {"chapter": 10})
	await main.go("world")
	await get_tree().create_timer(1.5).timeout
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
