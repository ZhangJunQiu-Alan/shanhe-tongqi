extends "res://dev/tour.gd"
## 双指缩放检查：0.55 到 1.6 再回来，逐帧取图，把每帧按比例对到上一帧相减，跳变处差值会突起。加 --frames 则逐帧存图，供逐块细比。不打进安装包。
const N := 90

func _ready() -> void:
	await ready_up()
	await rich(10)
	await main.go("world")
	await wait(5)
	UI.close_all()
	var w: Node = main.screen
	for spot in [["畿", 36], ["村", 12]]:
		w._center(G.cfg.map.cities[spot[1]])
		w.zoom = 0.55
		await wait(0.8)
		var was: Image
		var old := 0.0
		var list := []
		for i in N * 2:
			var k := float(i if i < N else N * 2 - 1 - i) / (N - 1)
			w.zoom = 0.55 * pow(1.6 / 0.55, k)
			var drawn: Vector3 = w._drawn
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var full := get_viewport().get_texture().get_image()
			full.convert(Image.FORMAT_L8)
			if i % 15 == 0:
				full.save_png("%s/%s%03d.png" % [out, spot[0], i])
			var c := full.get_size() / 2
			var now := full.get_region(Rect2i(c - Vector2i(160, 240), Vector2i(320, 400)))
			if "--frames" in OS.get_cmdline_user_args():
				full.save_png("%s/f_%s%03d_%.4f_%d.png" % [out, spot[0], i, w.zoom, int(w._drawn != drawn)])
			if was != null:
				var f: float = w.zoom / old
				# 取两帧共有的画面，缩到同样大小再比
				var a := _crop(was, minf(1.0, f))
				var b := _crop(now, minf(1.0, 1.0 / f))
				var m: Dictionary = a.compute_image_metrics(b, true)
				list.append([m.mean, i, w.zoom, w._drawn != drawn])
			was = now
			old = w.zoom
		var means := list.map(func(x): return x[0])
		means.sort()
		print("PINCH %s 中位差 %.2f 九成 %.2f 最大 %.2f" % [spot[0], means[means.size() / 2], means[means.size() * 9 / 10], means[-1]])
		for x in list:
			if x[3]:
				print("  重画于第 %d 帧 缩放 %.3f 差 %.2f" % [x[1], x[2], x[0]])
		list.sort_custom(func(x, y): return x[0] > y[0])
		for x in list.slice(0, 5):
			print("  最大 第 %d 帧 缩放 %.3f 差 %.2f%s" % [x[1], x[2], x[0], " 重画" if x[3] else ""])
	print("DONE")
	get_tree().quit()

func _crop(im: Image, part: float) -> Image:
	var s := Vector2(im.get_size()) * part
	var o := im.get_region(Rect2i(Vector2i((Vector2(im.get_size()) - s) / 2), Vector2i(s)))
	o.resize(240, 300, Image.INTERPOLATE_BILINEAR)
	return o
