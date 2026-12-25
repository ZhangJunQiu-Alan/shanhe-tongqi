extends "res://dev/tour.gd"
## 大地图填充代价：逐层开关，连画三十帧再取回画面，量每帧耗时。不打进安装包。
func _span(name_: String, w: Node, zoom: float) -> void:
	w.zoom = zoom
	await wait(0.5)
	var best := 1e9
	for k in 6:
		await get_tree().process_frame
		get_viewport().get_texture().get_image()
		var t := Time.get_ticks_usec()
		for i in 30:
			RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image() # 取回画面，逼显卡全部画完
		best = minf(best, (Time.get_ticks_usec() - t) / 30000.0)
	print("FILL %-10s 缩放 %.2f 每帧 %.2fms" % [name_, zoom, best])

func _ready() -> void:
	await ready_up()
	await rich(10)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await main.go("world")
	await wait(5)
	UI.close_all()
	var w: Node = main.screen
	for z in [1.0, 0.55]:
		await _span("全开", w, z)
		if w.get("sky") != null:
			w.sky.visible = false
			await _span("无天光", w, z)
			w.sky.visible = true
		w.land.visible = false
		await _span("无画件", w, z)
		w.land.visible = true
		w.ground.visible = false
		await _span("无地表", w, z)
		w.ground.visible = true
	print("DONE")
	get_tree().quit()
