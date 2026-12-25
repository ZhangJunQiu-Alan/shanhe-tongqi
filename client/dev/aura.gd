extends "res://dev/tour.gd"
## 护城与迁城巡览：造几座主城，逐段截图、连拍拼图，并量数十座护罩同屏的代价。--only=shield|reel|road|real|cost 只跑一段；real 为真向服务器迁城一次并点按略过；live 全程用真道具，另起 dev/foe.mjs 作对手。不打进安装包。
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
	still = not arg("only") in ["real", "live"]
	process_priority = -1
	vp = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var only := arg("only")
	var hour := 3600000.0
	if only == "live":
		await _live()
		print("DONE")
		get_tree().quit()
		return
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
		await reel("行军加速", 10, 0.12)
		await shot("行军加速", 0.1)
		w._on_push("march.update", quick.merged({"status": "done", "end": G.now()}, true))
		await reel("立即回城", 10, 0.13)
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

# ── 真道具、真对手 ──

func here() -> Vector2i:
	return Vector2i(int(G.player.home.q), int(G.player.home.r))

## 吩咐对手行事，wait_ 为假则不等它办完。
func foe(act: String, wait_ := true) -> String:
	var file := "%s/cmd" % out
	DirAccess.remove_absolute(file + ".ack")
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string("%s %d %d" % [act, here().x, here().y])
	f.close()
	if not wait_:
		return ""
	for i in 200:
		await wait(0.05)
		if FileAccess.file_exists(file + ".ack"):
			await wait(0.05)
			var said := FileAccess.get_file_as_string(file + ".ack")
			print("FOE ", act, " ", said.left(110))
			return said
	print("FOE ", act, " 无回音")
	return ""

func till(ok: Callable, most: float) -> bool:
	var t := Time.get_ticks_msec()
	while not ok.call():
		if Time.get_ticks_msec() - t > most * 1000:
			return false
		await get_tree().process_frame
	return true

func kinds() -> Array:
	return w.aura.acts.map(func(a): return a.kind)

func foes() -> Array:
	return w.homes.keys().filter(func(h): return w.homes[h] != null and w.homes[h] != G.player.id)

func _live() -> void:
	var bag = main.panels.bag
	const FULL := Rect2(0, 0.08, 1, 0.75)
	await enlist()
	for t in w.get_children():
		if t is Timer:
			t.start()
	# 他人迁城至近旁
	look(home, 0.8)
	await wait(1.5)
	foe("near", false)
	print("LIVE 他人迁来 ", await till(func(): return kinds().has("land"), 12))
	await reel("真-他人迁来", 10, 0.2, FULL)
	# 敌军在途时挂牌，抵达即折返
	await wait(1.5)
	await foe("siege")
	print("LIVE 来犯可见 ", await till(func(): return w.marches.values().any(func(m): return m.action == "siege"), 5))
	bag.use("truce24")
	print("LIVE 立罩 ", await till(func(): return w.aura.guarded(home), 5))
	await reel("真-立罩", 10, 0.12, FULL)
	print("LIVE 撞罩 ", await till(func(): return kinds().has("strike"), 60))
	await reel("真-撞罩", 10, 0.12, FULL)
	print("LIVE 罩仍在 ", w.aura.guarded(home), " 城防 ", (await G.req("map.home", {"q": home.x, "r": home.y})).hp)
	# 主动侦察他人，牌即落
	await till(func(): return w.marches.values().all(func(m): return m.action != "siege"), 60)
	var them := foes()
	var r = await G.req("march.start", {"teamId": "1", "action": "scout", "q": them[0].x, "r": them[0].y})
	print("LIVE 出手落牌 ", await till(func(): return not w.aura.guarded(home), 5), " ", G.player.shield)
	await reel("真-落牌", 10, 0.12, FULL)
	await bag.use("recall", {"marchId": r.march.id})
	# 短牌到期（测试服把八时牌改短）
	await bag.use("truce8")
	print("LIVE 短牌 ", await till(func(): return w.aura.guarded(home), 5))
	print("LIVE 到期 ", await till(func(): return not w.aura.guarded(home), 40))
	await reel("真-到期", 10, 0.12, FULL)
	await bag.use("truce24")
	# 他人视角：对手挂牌
	await till(func(): return w.marches.values().all(func(m): return m.action != "siege"), 60)
	foe("truce", false)
	print("LIVE 他人立罩 ", await till(func(): return foes().any(func(h): return w.aura.guarded(h)), 12))
	await wait(1.4)
	await shot("真-两家护罩", 0.1)
	# 增产
	G.player_changed.emit()
	await bag.use("yield")
	print("LIVE 增产 ", w.aura._farms.size(), " 地 ", G.player.lands.size())
	foe("away")
	print("LIVE 他人带罩迁走 ", await till(func(): return kinds().has("land"), 12))
	await reel("真-他人带罩迁走", 10, 0.2, FULL)
	# 急行与回营：往远处空地侦察
	var goal = null
	for h in w.owners:
		if w.owners[h] == null and w.homes.get(h) == null and w.tile(h).get("terrain", "") == "plain" and int(w.tile(h).get("level", 0)) > 0 and w._hexdist(h, home) in range(8, 13):
			goal = h
			break
	look(home, 1.0)
	var d = await G.req("march.start", {"teamId": "1", "action": "scout", "q": goal.x, "r": goal.y})
	print("LIVE 出兵后罩 ", w.aura.guarded(home), "（侦察空地，应仍在）")
	await wait(3.0)
	await bag.use("haste", {"marchId": d.march.id})
	print("LIVE 急行 ", w.aura._fast.has(d.march.id))
	await reel("真-急行", 10, 0.12, FULL)
	await bag.use("recall", {"marchId": d.march.id})
	print("LIVE 回营 ", await till(func(): return kinds().has("vanish"), 1.5))
	await reel("真-回营", 10, 0.13, FULL)
	# 三种迁城；依盟投奔另一位假人的「巡盟」
	var found = await G.req("alliance.search", {"query": "巡盟"}, true)
	if found != null and found.alliances.size():
		await G.req("alliance.apply", {"allianceId": found.alliances[0].id})
	for x in [["move_wild", {}], ["move_any", null], ["move_ally", {}]]:
		var from := here()
		var with = x[1]
		if with == null:
			for h in w.owners:
				if bag.fits(w, h) and w._hexdist(h, from) in range(4, 9):
					var p = await G.req("item.plan", {"itemId": "move_any", "q": h.x, "r": h.y}, true)
					if p != null and p.why == null:
						with = {"q": h.x, "r": h.y}
						break
		bag._leave(x[0], with if with != null else {})
		var on := await till(func(): return w.aura._trip.size() > 0, 3)
		print("LIVE %s 演出 %s" % [x[0], on])
		if on:
			await reel("真-" + x[0], 20, 0.17, FULL)
			await wait(1.2)
			print("LIVE 落定 ", from, " → ", here(), " 镜头 ", w.at(w.cam), " 罩随城走 ", w.aura.guarded(here()), " 旧址无罩 ", not w.aura.guarded(from), " 残留 ", w.aura._hid.size(), " ", w.aura.acts.size())
			await shot("真-%s落定" % x[0], 1.0)
	# 增产之地
	var land_: Dictionary = G.player.lands[0]
	look(Vector2i(int(land_.q), int(land_.r)), 1.2)
	await wait(1.2)
	print("LIVE 增产之地 ", w.aura._farms)
	await shot("真-增产", 0.5)
