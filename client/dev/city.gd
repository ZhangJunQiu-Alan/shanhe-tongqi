extends Node
## 城池各等级与时辰。不打进安装包。
var main
var out := ""

func _shot(n: String) -> void:
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("SHOT ", n)

func _ready() -> void:
	Sfx.guide = false
	while not G.online or main.current != "city":
		await get_tree().create_timer(0.2).timeout
	await get_tree().create_timer(1.0).timeout
	UI.close_all()
	var c = main.screen
	var n := 0
	for x in [[2, 18.2, "keep"], [4, 13.0, "houses"], [8, 18.2, "academy"], [16, 22.0, "forge"], [20, 7.0, "keep"]]:
		for id in G.player.buildings:
			G.player.buildings[id] = x[0]
		c.hour = x[1]
		c._light()
		c.refresh()
		c.focus(x[2])
		await get_tree().create_timer(2.6).timeout
		n += 1
		_shot("%02d-lv%d-%dh" % [n, x[0], int(x[1])])
	print("FPS ", Engine.get_frames_per_second())
	get_tree().quit()
