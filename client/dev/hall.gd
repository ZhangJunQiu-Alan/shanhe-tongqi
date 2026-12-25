extends "res://dev/tour.gd"
## 主界面与大地图巡览。不打进安装包。

func _ready() -> void:
	await ready_up(1.0)
	await rich(7, 3)
	await wait(9.0)
	UI.close_all()
	for tab in ["city", "heroes", "recruit", "campaign", "world"]:
		await main.go(tab)
		await shot("hall-" + tab, 2.5)
	main.go("city")
	await wait(1.0)
	main.hud._more()
	await shot("hall-more", 0.6)
	get_tree().quit()
