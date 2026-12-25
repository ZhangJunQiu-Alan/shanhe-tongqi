extends Node
## 今日总览、日课与一键领取；并在夜间看满级城池。不打进安装包。
var main
var out := ""

func _shot(n: String) -> void:
	await get_tree().create_timer(0.8).timeout
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("SHOT ", n)

func _ready() -> void:
	Sfx.guide = false
	while not G.online or main.current != "city":
		await get_tree().create_timer(0.2).timeout
	await G.req("dev.skipChapter", {"chapter": 10})
	await G.req("dev.grant")
	await G.req("city.collect")
	await G.req("alliance.create", {"name": "盟%d" % (randi() % 9999), "tag": "T%d" % (randi() % 99)}, true)
	UI.close_all()
	main.panels.daily()
	await _shot("1-now")
	await main.panels.ledger._sweep()
	await get_tree().create_timer(2.2).timeout
	await _shot("2-swept")
	print("LEFT ", main.panels.ledger.agenda().filter(func(x): return x.state == 0).map(func(x): return x.name))
	main.panels.ledger.open("day")
	await _shot("3-day")
	UI.close_all()
	for id in ["academy", "forge", "wall", "embassy", "drill"]:
		main.panels.ledger._leave(func(): main.goto_quest({"metric": id}))
		await get_tree().create_timer(0.5).timeout
	UI.close_all()
	for x in G.cfg.daily.tasks:
		main.panels.ledger._leave(func(): main.goto_quest({"metric": x.metric}))
		await get_tree().create_timer(0.7).timeout
		print("GO ", x.metric, " ", main.current, " ", UI.has_modal())
	UI.close_all()
	await main.go("city")
	main.screen.hour = 22.5
	main.screen._light()
	main.screen.life.settle({"keep": 20, "houses": 20, "academy": 15, "hall": 18, "wall": 20, "drill": 9, "barracks": 12, "store": 14, "forge": 9, "clinic": 7, "embassy": 11, "mine": 9})
	await _shot("4-night")
	get_tree().quit()
