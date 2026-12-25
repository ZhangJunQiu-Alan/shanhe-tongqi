extends "res://dev/tour.gd"
## 护城与迁城巡览：造几座主城，逐段截图、连拍拼图，并量数十座护罩同屏的代价。--only=shield|reel|road|real|cost 只跑一段；real 为真向服务器迁城一次并点按略过。不打进安装包。
var w: Node
var home: Vector2i
var vp: RID

## 造景时不许去服务器取图，免得把摆好的城抹掉
var still := false
func _process(_d: float) -> void:
	if still and is_instance_valid(w):
		w._last_center = w.at(w.cam)

func push(h: Vector2i, d: Dictionary) -> void:
	w._on_push("map.update", {"q": h.x, "r": h.y}.merged(d))

func look(h: Vector2i, z := 1.0) -> void:
	w.cam = w.pos(h.x, h.y)
	w._last_center = h
	w.zoom = z

func fields(c: Vector2i, need: int, gap: int) -> Array:
	var out := []
	for r in range(2, 60):
		for q in range(-r, r + 1):
			for s in [r - absi(q), absi(q) - r]:
				var h := c + Vector2i(q, s)
				var t: Dictionary = w.tile(h)
				if not t.is_empty() and t.terrain in ["plain", "forest"] and t.cityId == null and w.homes.get(h) == null and out.all(func(o): return w._hexdist(o, h) >= gap):
					out.append(h)
					if out.size() == need:
						return out
	return out

## 连拍：每隔 step 秒取一帧，拼成一张。
func reel(name_: String, count: int, step: float, area := Rect2(0.15, 0.3, 0.7, 0.32), wide := 300) -> void:
	var list := []
	var from := Time.get_ticks_msec()
	for i in count:
		while Time.get_ticks_msec() < from + i * step * 1000:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im = im.get_region(Rect2i(Rect2(area.position * Vector2(im.get_size()), area.size * Vector2(im.get_size()))))
		im.resize(wide, wide * im.get_height() / im.get_width(), Image.INTERPOLATE_BILINEAR)
		list.append(im)
	var one: Vector2i = list[0].get_size()
	var sheet := Image.create_empty(one.x * 5, one.y * ceili(count / 5.0), false, list[0].get_format())
	for i in count:
		sheet.blit_rect(list[i], Rect2i(Vector2i.ZERO, one), Vector2i(i % 5 * one.x, i / 5 * one.y))
	sheet.save_png("%s/reel-%s.png" % [out, name_])
	print("REEL ", name_, " 用时 ", Time.get_ticks_msec() - from)

func cost(name_: String, each := Callable()) -> void:
	await wait(1.4)
	var cpu := 0.0
	var gpu := 0.0
	var step := 0.0
	var draws := 0.0
	for i in 90:
		if each.is_valid():
			each.call()
		await get_tree().process_frame
		var t := Time.get_ticks_usec()
		await RenderingServer.frame_pre_draw
		step += (Time.get_ticks_usec() - t) / 1000.0
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	# 连画三十帧再取回画面，量显卡实打实的耗时
	var best := 1e9
	for k in 5:
		get_viewport().get_texture().get_image()
		var t := Time.get_ticks_usec()
		for i in 30:
			RenderingServer.force_draw(false)
		get_viewport().get_texture().get_image()
		best = minf(best, (Time.get_ticks_usec() - t) / 30000.0)
	print("COST %-14s 脚本 %.2f 渲染CPU %.2f GPU %.2f 实画 %.2fms 绘制 %d" % [name_, step / 90, cpu / 90, gpu / 90, best, draws / 90])

func _ready() -> void:
	numbered = true
	await ready_up()
	await rich(10)
	await main.go("world")
	w = main.screen
	await wait(5.0)
	UI.close_all()
	home = Vector2i(int(G.player.home.q), int(G.player.home.r))
	for t in w.get_children(): # 造景时不许刷新
		if t is Timer:
			t.stop()
	still = arg("only") != "real"
	process_priority = -1
	vp = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var only := arg("only")
	var hour := 3600000.0
	if only == "real":
		await _real()
		print("DONE")
		get_tree().quit()
		return
	var spots := fields(home, 4, 3)
	for i in 3:
		push(spots[i], {"home": "p%d" % i, "ownerName": ["北陵客", "白沙君", "晚渡"][i]})
	await wait(1.0)
	if only in ["", "shield"]:
		look(home)
		await shot("无罩", 1.5)
		push(home, {"shield": G.now() + 24 * hour})
		for i in 3:
			push(spots[i], {"shield": G.now() + 24 * hour})
		await shot("护罩", 1.6)
		w.zoom = 1.6
		await shot("护罩近", 0.6)
		look(spots[0], 1.6)
		await shot("他人近", 0.6)
		look(home, 0.55)
		await shot("护罩远", 0.6)
		look(home)
		push(home, {"shield": G.now() + G.ms(700)})
		await shot("将尽", 0.6)
		push(home, {"shield": 0})
		for i in 3:
			push(spots[i], {"shield": 0})
		await wait(1.5)
	if only in ["", "reel", "road"]:
		look(home, 1.3)
		await wait(0.8)
		push(home, {"shield": G.now() + 24 * hour})
		await reel("立罩", 10, 0.12)
		var foe := {"id": "b1", "playerId": "p1", "teamId": "1", "action": "siege", "status": "outbound", "from": {"q": home.x - 4, "r": home.y + 3}, "to": {"q": home.x, "r": home.y}, "start": G.now() - 60000, "end": G.now(), "size": 3000, "troops": ["horse", "spear"]}
		w._on_push("march.update", foe)
		await wait(0.2)
		w._on_push("march.update", foe.merged({"status": "returning", "start": G.now(), "end": G.now() + 60000}, true))
		print("STRIKE ", w.aura.acts.map(func(a): return a.kind))
		await reel("受撞", 10, 0.12)
		w.marches.clear()
		push(home, {"shield": 0})
		await reel("撤罩", 10, 0.12)
		look(home)
		if only == "road":
			await _field()
			print("DONE")
			get_tree().quit()
			return
		# 自家迁城：远近各一
		var near: Vector2i = fields(home, 1, 1)[0] + Vector2i(2, -4)
		for far in [Vector2i(home.x + (40 if home.y < 90 else -40), home.y + (20 if home.y < 90 else -20)), near]:
			var goal: Vector2i = fields(far, 1, 1)[0]
			var from := Vector2i(int(G.player.home.q), int(G.player.home.r))
			G.player.home = {"q": goal.x, "r": goal.y}
			push(from, {"home": null})
			push(goal, {"home": G.player.id, "ownerName": G.player.name})
			await reel("迁城" + ("近" if far == near else "远"), 20, 0.17, Rect2(0, 0.08, 1, 0.75), 300)
			await shot("迁毕", 0.8)
			look(from)
			await wait(1.0)
		home = Vector2i(int(G.player.home.q), int(G.player.home.r))
		# 他人迁城
		look(spots[0], 1.2)
		await wait(1.0)
		push(spots[0], {"home": null})
		push(spots[0] + Vector2i(2, 0), {"home": "p0", "ownerName": "北陵客"})
		await reel("他人迁城", 20, 0.15, Rect2(0, 0.3, 1, 0.35))
		# 急行、回营
		var t := G.now()
		var m := {"id": "a1", "playerId": G.player.id, "teamId": "9", "action": "occupy", "status": "outbound", "from": {"q": home.x - 3, "r": home.y}, "to": {"q": home.x + 5, "r": home.y - 2}, "start": t - 9000, "end": t + 20000, "size": 3600, "troops": ["horse", "spear", "bow"]}
		look(home + Vector2i(0, 0))
		w._on_push("march.update", m)
		await wait(1.0)
		var quick := m.duplicate()
		quick.end = t + 14000
		w._on_push("march.update", quick)
		await reel("急行", 10, 0.12)
		await shot("急行", 0.1)
		w._on_push("march.update", quick.merged({"status": "done", "end": G.now()}, true))
		await reel("回营", 10, 0.13)
		await _field()
	if only in ["", "cost"]:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		look(home, 0.55)
		var many := fields(home, 40, 2)
		for i in many.size():
			push(many[i], {"home": "x%d" % i, "ownerName": "城主%d" % i})
		await cost("四十城无罩")
		await cost("四十城无罩拖", func(): w.cam.x += 3)
		look(home, 0.55)
		for h in many:
			push(h, {"shield": G.now() + 24 * hour})
		await cost("四十城有罩")
		await shot("四十城", 0.2)
		await cost("四十城有罩拖", func(): w.cam.x += 3)
		look(home, 0.55)
		for h in many:
			w.aura.shields[h].until = G.now() + G.ms(3000)
		await cost("四十城将尽")
		print("在视野内 ", many.filter(func(h): return w.aura._shown(w.aura._at(h))).size())
	print("DONE")
	get_tree().quit()

## 增产
func _field() -> void:
	var keep: Array = G.player.lands
	G.player.lands = fields(home, 9, 1).map(func(h): return {"q": h.x, "r": h.y})
	for l in G.player.lands:
		push(Vector2i(l.q, l.r), {"owner": G.player.id})
	var mine: Array = G.player.lands
	look(home, 1.2)
	await wait(6.0) # 等头一块地的横幅散去
	G.player.lands = mine
	G.player["buffs"] = {"yield": G.now() + 3600000.0}
	G.player_changed.emit()
	await shot("增产", 0.1)
	G.player.lands = keep
	G.player.buffs = {}
	G.player_changed.emit()

## 真迁一次：服务器推送触发演出，途中点按略过。
func _real() -> void:
	var seen := G.now()
	for h in fields(home, 60, 1):
		if await G.req("dev.land", {"q": h.x, "r": h.y}, true) == null:
			continue
		await wait(0.3)
		if await G.req("map.move", {"q": h.x, "r": h.y}, true) != null:
			print("MOVED ", home, " → ", h, " 演出 ", w.aura._trip.size() > 0, " 耗 ", int(G.now() - seen))
			await wait(0.95)
			snap("途中")
			for down in [true, false]:
				var e := InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = down
				e.position = Vector2(get_window().size) * 0.5
				e.global_position = e.position
				Input.parse_input_event(e)
			await wait(0.12)
			print("SKIP 已收 ", w.aura._trip.is_empty(), " 镜头到位 ", w.at(w.cam) == h, " 未误点地块 ", w.selected.x == -999)
			await shot("迁毕", 2.2)
			print("HOME ", w.homes.get(h) == G.player.id, " 遮罩已撤 ", not w.aura.hides(h), " 演出余 ", w.aura.acts.size())
			return
	print("MOVED 无处可迁")
