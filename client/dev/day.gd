extends "res://dev/tour.gd"
## 今日总览、日课与一键领取；并在夜间看满级城池。不打进安装包。

func _ready() -> void:
	delay = 0.8
	await ready_up(0.0, "city")
	await rich(10)
	await G.req("city.collect")
	await G.req("alliance.create", {"name": "盟%d" % (randi() % 9999), "tag": "T%d" % (randi() % 99)}, true)
	UI.close_all()
	main.panels.daily()
	await shot("1-now")
	await main.panels.ledger._sweep()
	await wait(2.2)
	await shot("2-swept")
	print("LEFT ", main.panels.ledger.agenda().filter(func(x): return x.state == 0).map(func(x): return x.name))
	main.panels.ledger.open("day")
	await shot("3-day")
	UI.close_all()
	for id in ["academy", "forge", "wall", "embassy", "drill"]:
		main.panels.ledger._leave(func(): main.goto_quest({"metric": id}))
		await wait(0.5)
	UI.close_all()
	for x in G.cfg.daily.tasks:
		main.panels.ledger._leave(func(): main.goto_quest({"metric": x.metric}))
		await wait(0.7)
		print("GO ", x.metric, " ", main.current, " ", UI.has_modal())
	UI.close_all()
	await main.go("city")
	main.screen.hour = 22.5
	main.screen._light()
	main.screen.life.settle({"keep": 20, "houses": 20, "academy": 15, "hall": 18, "wall": 20, "drill": 9, "barracks": 12, "store": 14, "forge": 9, "clinic": 7, "embassy": 11, "mine": 9})
	await shot("4-night")
	get_tree().quit()
