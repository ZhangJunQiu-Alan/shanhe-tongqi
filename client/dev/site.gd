extends "res://dev/tour.gd"
## 城内施工、前置建筑、行囊、大地图点选、招募与跳过的截图。不打进安装包。
func _ready() -> void:
	delay = 0.5
	await ready_up()
	await rich(6, 3)
	UI.close_all()
	var part := arg("part")
	if part == "city":
		await main.go("city")
		await shot("城", 1.5)
		print("LACK ", G.lacking("keep"), " ", G.first_step("keep"))
		main.panels.building("keep")
		await shot("主城前置", 0.8)
		UI.close_all()
		for id in ["wall", "farm", "keep"]:
			print("UP ", id, " ", await G.req("city.upgrade", {"building": id}))
		for q in G.player.queues:
			print("QUEUE ", q)
		await shot("施工", 1.6)
		# 前置补足后，主城施工
		for id in ["wall", "barracks"]:
			main.panels.building(id)
			await shot("升级-" + id, 0.7)
			UI.close_all()
		main.panels.bag.open()
		await shot("行囊", 0.9)
		for c in UI.top_modal().find_children("*", "Button", true, false).filter(func(n): return n.has_meta("cell")).slice(2, 4):
			if is_instance_valid(c):
				c.pressed.emit()
				await shot("行囊换选%d" % n, 0.5)
		UI.close_all()
		await main.go("recruit")
		await shot("招募", 1.8)
		main.screen._recruit(10, false)
		await wait(1.6)
		var skip: Button
		for b in main.find_children("*", "Button", true, false):
			if b.text == "跳过":
				skip = b
		if skip != null:
			skip.pressed.emit()
		await shot("跳过后", 0.9)
	else:
		await main.go("world")
		await wait(5.0)
		var w = main.screen
		snap("地图")
		var list: Array = w.nodes.keys()
		var home: Vector2i = Vector2i(int(G.player.city.q), int(G.player.city.r)) if G.player.city.has("q") else list[0]
		list.sort_custom(func(a, b): return w._hexdist(a, home) < w._hexdist(b, home))
		var kinds := {}
		var good := 0
		for h in list:
			if kinds.has(w.nodes[h].kind):
				continue
			kinds[w.nodes[h].kind] = true
			w.cam = w.pos(h.x, h.y)
			await wait(1.2)
			# 点物件上部，那里离格心已有半格
			var box: Rect2
			for x in w._shown:
				if x[0] == h:
					box = x[2]
			for at in [0.35, 0.5, 0.65]:
				var p: Vector2 = (box.position + box.size * Vector2(0.5, at) - w.size / 2) / w.zoom + w.cam
				if w.hit(p) == h:
					good += 1
				else:
					print("OFF ", w.nodes[h].kind, " ", at, " ", w.hit(p))
			w._menu(h)
			await shot("选中-" + w.nodes[h].kind, 0.7)
			w._drop_menu()
		print("HIT %d / %d" % [good, kinds.size() * 3])
		for h in w.homes:
			if w.homes[h] == G.player.id:
				w.cam = w.pos(h.x, h.y)
				await wait(0.8)
				w._menu(h)
				await shot("选中-主城", 0.7)
				w._drop_menu()
				var bare := false
				for i in range(2, 9):
					for d in w.EDGE:
						if not bare and not w._something(h + d * i) and w.tile(h + d * i).get("terrain") == "plain":
							bare = true
							w._menu(h + d * i)
							await shot("选中-空地", 0.8)
				break
	print("SITE done")
	get_tree().quit()
