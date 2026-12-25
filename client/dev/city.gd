extends "res://dev/tour.gd"
## 城池各等级与时辰。不打进安装包。

func _ready() -> void:
	await ready_up(1.0, "city")
	var c = main.screen
	var n := 0
	for x in [[2, 18.2, "keep"], [4, 13.0, "houses"], [8, 18.2, "academy"], [16, 22.0, "forge"], [20, 7.0, "keep"]]:
		for id in G.player.buildings:
			G.player.buildings[id] = x[0]
		c.hour = x[1]
		c._light()
		c.refresh()
		c.focus(x[2])
		await wait(2.6)
		n += 1
		snap("%02d-lv%d-%dh" % [n, x[0], int(x[1])])
	print("FPS ", Engine.get_frames_per_second())
	get_tree().quit()
