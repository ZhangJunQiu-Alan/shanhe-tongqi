extends "res://dev/tour.gd"
## 主界面与大地图巡览。不打进安装包。

func _ready() -> void:
	await ready_up(1.0)
	await wait(1.0)
	if UI.has_modal():
		await shot("hall-daily", 0.4)
	UI.close_all()
	await G.req("mall.daily")
	await rich(7, 3)
	await wait(7.0)
	UI.close_all()
	for tab in ["city", "heroes", "recruit", "campaign", "world"]:
		await main.go(tab)
		await shot("hall-" + tab, 2.5)
	main.go("city")
	await wait(1.0)
	main.hud._more()
	await shot("hall-more", 0.6)
	UI.close_all()
	main.panels.mall.open("packs")
	await shot("hall-packs", 1.2)
	main.panels.mall._confirm(G.cfg.mall.packs[0])
	await shot("hall-buy", 0.6)
	UI.close_modal()
	main.panels.mall._tab = "recharge"
	UI.refresh_modal(true)
	await shot("hall-recharge", 0.6)
	main.panels.mall._tab = "skins"
	main.panels.mall._preview = "beta"
	UI.refresh_modal(true)
	await shot("hall-skins", 0.6)
	UI.close_all()
	await G.req("skin.wear", {"skinId": "beta"})
	await shot("hall-beta", 1.5)
	await main.go("world")
	await shot("hall-betaworld", 3.0)
	get_tree().quit()
