extends "res://dev/tour.gd"
## 大地图兵马巡览。默认造景逐段截图并测同屏四十队的代价；加 --ranks 则在真实服务器上看高阶、两支与守方；加 --real 则走真实服务器：占地，再由两人集结攻城（--role=a|b）；--only=load --rank=8 以八阶之军测代价。不打进安装包。
var w: Node
var home: Vector2i

func mk(id: String, action: String, status: String, a: Vector2i, b: Vector2i, k: float, more := {}) -> void:
	var t := G.now()
	var m := {"id": id, "playerId": G.player.id if id[0] == "a" else "other", "teamId": "9", "action": action, "status": status, "from": {"q": a.x, "r": a.y}, "to": {"q": b.x, "r": b.y}, "start": t - k * 90000, "end": t + (1 - k) * 90000, "size": 3600, "troops": ["horse", "spear", "bow"]}
	m.merge(more, true)
	w.marches[id] = m

func fray(h: Vector2i, kind: String, win: bool, fell := false, id := "a1", foe := ["shield", "spear", "bow"]) -> void:
	w._on_push("clash", {"q": h.x, "r": h.y, "kind": kind, "marchId": id, "playerId": w.marches[id].playerId, "win": win, "fell": fell, "bouts": 2, "troops": w.marches[id].troops, "foe": foe})

func clear() -> void:
	w.marches.clear()
	w.over.fights.clear()

func look(h: Vector2i, z := 1.0) -> void:
	w.cam = w.pos(h.x, h.y)
	w._last_center = h
	w.zoom = z

func flat(c: Vector2i) -> Vector2i:
	for r in range(2, 30):
		for q in range(-r, r + 1):
			var h := c + Vector2i(q, r - absi(q))
			if [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 1)].all(func(d): var t: Dictionary = w.tile(h + d); return not t.is_empty() and t.terrain == "plain" and t.cityId == null):
				return h
	return c

func _ready() -> void:
	numbered = true
	await ready_up()
	await rich(10, 3)
	if has("ranks"):
		await _ranks()
		print("DONE")
		get_tree().quit()
		return
	if has("real"):
		await _real()
		print("DONE")
		get_tree().quit()
		return
	await main.go("world")
	w = main.screen
	await wait(6.0)
	UI.close_all()
	home = Vector2i(int(G.player.home.q), int(G.player.home.r))
	for t in w.get_children(): # 造景时不许刷新，免得兵马被清掉
		if t is Timer:
			t.stop()
	var f := flat(home)
	var only := arg("only")
	if only in ["", "march"]:
		clear()
		look(f)
		mk("a1", "occupy", "outbound", f + Vector2i(-4, 0), f + Vector2i(3, 0), 0.72, {"path": [[f.x - 4, f.y], [f.x, f.y], [f.x + 3, f.y - 3]]})
		mk("b2", "contest", "outbound", f + Vector2i(2, 3), f + Vector2i(-5, 3), 0.6, {"troops": ["shield", "shield", "spear"], "size": 6000})
		mk("a3", "siege", "outbound", f + Vector2i(-1, -4), f + Vector2i(-5, 4), 0.62, {"troops": ["spear", "shield", "bow"], "size": 9500})
		mk("a4", "scout", "outbound", f + Vector2i(3, -5), f + Vector2i(1, 5), 0.3)
		mk("a5", "occupy", "returning", f + Vector2i(3, 2), f + Vector2i(-3, 6), 0.4, {"size": 1100})
		await shot("行军", 1.0)
		await shot("行军", 0.25)
		w.zoom = 1.6
		await shot("行军近", 0.5)
		w.zoom = 0.6
		await shot("行军远", 0.5)
	if only in ["", "rank"]:
		# 同一支军三档六样，自上而下：素甲、五阶两支、八阶两支
		clear()
		look(f, 1.25)
		for i in 5:
			mk("a%d" % i, "occupy", "outbound", f + Vector2i(-6 - i + 2, i * 2 - 4), f + Vector2i(4 - i + 2, i * 2 - 4), 0.62, {"size": 6000, "rank": [1, 5, 5, 8, 8][i], "branch": ["", "a", "b", "a", "b"][i]})
		await shot("品阶", 1.0)
		w.zoom = 0.9
		await shot("品阶远", 0.5)
		clear()
		look(f, 1.35)
		mk("b1", "occupy", "outbound", f + Vector2i(-4, 1), f, 1.0, {"size": 5200, "rank": 8, "branch": "a"})
		await wait(0.4)
		w._on_push("clash", {"q": f.x, "r": f.y, "kind": "land", "marchId": "b1", "playerId": "other", "win": true, "fell": false, "bouts": 2, "troops": ["horse", "spear", "bow"], "foe": ["shield", "spear", "bow"], "foeRank": 6, "foeBranch": "b"})
		await shot("品阶混战", 2.4)
	if only in ["", "camp"]:
		clear()
		look(f)
		for i in 3:
			mk("a%d" % i, "siege", "waiting", f + Vector2i(-2, -2) if i == 0 else f + Vector2i(20 + i, 0), f + Vector2i(4, 4), 0.75, {"rallyId": "r"})
		mk("a5", "garrison", "stationed", f, f, 1)
		mk("a6", "farm", "working", f + Vector2i(-2, 2), f + Vector2i(-2, 2), 0.4)
		mk("a7", "drill", "working", f + Vector2i(1, 2), f + Vector2i(1, 2), 0.4, {"troops": ["spear", "shield", "bow"]})
		await shot("营中", 1.0)
		w.zoom = 1.5
		await shot("营中近", 0.7)
	if only in ["", "field"]:
		for win in [true, false]:
			clear()
			look(f, 1.25)
			mk("a1", "occupy", "outbound", f + Vector2i(-4, 1), f, 1.0, {"size": 5200})
			await wait(0.4)
			fray(f, "land", win)
			for x in [["列阵", 0.7], ["混战", 2.0], ["混战", 1.2], ["收场", 2.7], ["散去", 1.0]]:
				await shot(("野战胜" if win else "野战败") + x[0], x[1])
	if only in ["", "siege"]:
		var c: Dictionary = G.cfg.map.cities[0]
		var h := Vector2i(int(c.q), int(c.r))
		for x in [["home", home, true, true], ["city", h, true, true], ["city", h, false, false], ["city", h, true, false]]:
			clear()
			look(x[1], 1.1)
			mk("a1", "siege", "outbound", x[1] + Vector2i(-5, 2), x[1], 0.97, {"size": 9800, "troops": ["spear", "shield", "bow"]})
			await shot("临城", 1.0)
			fray(x[1], x[0], x[2], x[3])
			for y in [["合围", 1.6], ["攻城", 3.6], ["攻城", 3.0], ["收场", 5.4], ["散去", 1.6]]:
				await shot("%s%s%s" % [x[0], "破" if x[3] else "退" if x[2] else "败", y[0]], y[1])
	if only in ["", "load"]:
		await _load_test(f)
	print("DONE")
	get_tree().quit()

## 同屏四十队，另加两场攻城四场野战：各缩放下的排布耗时、绘制次数与帧耗时。
func _load_test(f: Vector2i) -> void:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for x in [["空", 1.0, 0, false], ["四十队", 1.0, 40, false], ["四十队", 0.55, 40, false], ["四十队又六战", 0.8, 40, true], ["十队", 1.0, 10, false]]:
		clear()
		look(f, x[1])
		for i in x[2]:
			var at := f + Vector2i(i % 5 - 2 - (i / 5 - 4) / 2, i / 5 - 4)
			var to: Vector2i = at + [Vector2i(6, 0), Vector2i(-6, 0), Vector2i(0, 6), Vector2i(0, -6), Vector2i(6, -6)][i % 5]
			mk("%s%d" % ["ab"[i % 2], i], "occupy", "outbound", at - (to - at), to, 0.45, {"size": 6000, "rank": int(arg("rank", "1")), "branch": "b", "troops": [["horse", "spear", "bow"], ["shield", "spear", "spear"]][i % 2]})
		if x[3]:
			for i in 6:
				fray(f + [Vector2i(0, 0), Vector2i(0, 4), Vector2i(-2, 2), Vector2i(3, -3), Vector2i(-3, -1), Vector2i(2, 2)][i], "city" if i > 9 else "hold" if i < 2 else "land", true, true, ["a0", "a2", "a4", "a6", "a8", "a10"][i])
		await wait(2.0)
		for on in [false, true]:
			w.over.visible = on
			w.over.set_process(on)
			await wait(0.3)
			var sum := [0.0, 0.0, 0.0, 0.0, 0.0]
			var worst := 0.0
			for i in 180:
				await get_tree().process_frame
				var from := Time.get_ticks_usec()
				await RenderingServer.frame_pre_draw
				sum[0] += (Time.get_ticks_usec() - from) / 1000.0
				sum[1] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
				sum[2] += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
				sum[3] += RenderingServer.viewport_get_measured_render_time_gpu(vp)
				sum[4] += w.over.cost
				worst = maxf(worst, w.over.cost)
			print("HOST %s 缩放%.2f %s 队%d 画件%d 绘制%d 脚本%.2f 渲染CPU%.2f GPU%.2f 单次排布%.2f(最长%.2f)ms" % [x[0], x[1], "开" if on else "关", w.over.armies, w.over.count, sum[1] / 180, sum[0] / 180, sum[2] / 180, sum[3] / 180, sum[4] / 180, worst])
		await shot("同屏" + x[0], 0.1)

## 真实流程：先占一地看野战，再建盟（乙入盟），集结攻下中立城。
## 以八阶甲支、五阶乙支先后去占八级地，看两军甲色旗帜；再改以旁人之眼看同一支行军，所据只有服务器给出的字段。
func _ranks() -> void:
	await enlist()
	await main.go("world")
	w = main.screen
	await wait(6.0)
	UI.close_all()
	var last := [null]
	G.pushed.connect(func(kind, data): if kind == "clash": last[0] = data)
	home = Vector2i(int(G.player.home.q), int(G.player.home.r))
	var aims := []
	for t in G.cfg.map.tiles:
		var h := Vector2i(int(t.q), int(t.r))
		if int(t.level) >= 7 and not w.homes.has(h) and t.cityId == null:
			aims.append(h)
	aims.sort_custom(func(a, b): return w.pos(a.x, a.y).distance_to(w.pos(home.x, home.y)) < w.pos(b.x, b.y).distance_to(w.pos(home.x, home.y)))
	var k := 0
	for x in [[8, "a"], [5, "b"]]:
		await G.req("dev.corps", {"rank": x[0], "branch": x[1]})
		await G.req("dev.grant")
		for t in ["shield", "spear", "bow", "horse"]:
			await G.req("troop.train", {"troop": t, "count": 1000}, true)
			for j in G.player.queues.duplicate():
				await G.req("queue.speed", {"queueId": j.id, "items": {"writ8": 9}}, true)
			await wait(0.4)
		await G.sync()
		await G.save_team("1", G.player.teams["1"].heroIds, "wedge", [x[1], x[1], x[1]])
		# 有的地被山水隔着去不了，便换一块
		var h: Vector2i
		var got = null
		while got == null and k < 40:
			h = aims[k]
			k += 1
			for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
				if await G.req("dev.land", {"q": h.x + d.x, "r": h.y + d.y}, true) != null:
					break
			got = await G.req("march.start", {"teamId": "1", "q": h.x, "r": h.y, "action": "occupy"})
			await wait(0.3)
		if got == null:
			print("STUCK")
			continue
		var m: Dictionary = got.march
		print("MARCH ", m.rank, " ", m.get("branch"), " ", (m.end - m.start) / 1000.0, "s")
		w.marches[m.id] = m
		w._last_center = home
		w.zoom = 1.6
		await wait(0.5)
		var way := func(): return clampf((G.now() - m.start) / (m.end - m.start), 0, 1)
		w.cam = w.pos(m.from.q, m.from.r).lerp(w.pos(h.x, h.y), way.call())
		await shot("行军%d%s" % x, 0.2)
		# 旁人所见：改主人之名，编队与军籍便无从查起
		print("SEEN ", w.over._class(m.merged({"playerId": "other"}, true)))
		w.cam = w.pos(h.x, h.y)
		last[0] = null
		for i in 1500:
			if last[0] != null:
				break
			await wait(0.1)
		print("CLASH ", last[0])
		await shot("交锋%d%s" % x, 1.8)
		for i in 600:
			if not w.marches.values().any(func(y): return y.playerId == G.player.id):
				break
			await wait(0.2)

func _real() -> void:
	var me := arg("role", "a")
	await enlist()
	await main.go("world")
	w = main.screen
	await wait(6.0)
	UI.close_all()
	var seen := []
	G.pushed.connect(func(kind, data): if kind == "clash": seen.append(data); print("CLASH ", data))
	while G.keep() < 9:
		await wait(0.3)
		await G.req("state.get", {}, true)
	var city: Dictionary = G.cfg.map.cities[0]
	if me == "b":
		for i in 80:
			var d = await G.req("alliance.search", {}, true)
			if d != null and d.alliances.size():
				await G.req("alliance.apply", {"allianceId": d.alliances[0].id})
				break
			await wait(0.4)
		for i in 200:
			await wait(0.4)
			if G.player.allianceId != null:
				var d = await G.req("alliance.info", {}, true)
				if d != null and d.rallies.size():
					print("JOIN ", await G.req("rally.join", {"rallyId": d.rallies[0].id, "teamId": "1"}) != null)
					break
		await wait(40)
		return
	w._find_land()
	UI.close_all()
	var h: Vector2i = w.selected
	w.zoom = 1.2
	w.cam = w.pos(h.x, h.y)
	var got = await G.req("march.start", {"teamId": "1", "q": h.x, "r": h.y, "action": "occupy"})
	print("PATH ", got.march.path, " SIZE ", got.march.size, " ", got.march.troops)
	w.marches[got.march.id] = got.march
	for i in 60:
		if seen.size():
			break
		await wait(0.1)
	await shot("真占地行军", 0.6)
	await shot("真占地混战", 2.2)
	print("OWNER HELD ", w.owners.get(h) != G.player.id)
	await shot("真占地收场", 3.6)
	print("OWNER ", w.owners.get(h) == G.player.id, " CLASHES ", seen.size())
	await wait(2.0)
	print("ALLIANCE ", await G.req("alliance.create", {"name": "长风渡"}) != null)
	await G.req("dev.land", {"q": int(city.q) + 1, "r": int(city.r)})
	for i in 200:
		var d = await G.req("alliance.info", {}, true)
		if d != null and d.alliance.applications.size():
			await G.req("alliance.approve", {"playerId": d.alliance.applications[0]})
			break
		await wait(0.4)
	await main.panels.guild._load()
	UI.close_all()
	var rally = await G.req("rally.create", {"q": city.q, "r": city.r, "teamId": "1", "wait": 600})
	print("RALLY ", rally != null)
	UI.close_all()
	w._center(G.player.home)
	w._last_center.x = -999
	await shot("真集结扎营", 5.0)
	w._center(city)
	seen.clear()
	for i in 600:
		if seen.size():
			break
		await wait(0.1)
	for x in [["合围", 1.6], ["攻城", 4.0], ["攻城", 4.0], ["破城", 5.0], ["散去", 2.0]]:
		await shot("真" + x[0], x[1])
	print("CITY ", w.cities.get(Vector2i(int(city.q), int(city.r)), {}).get("allianceId") == G.player.allianceId, " CLASHES ", seen.size())
