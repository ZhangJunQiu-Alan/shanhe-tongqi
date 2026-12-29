extends WorldMap
## 大地图的点选、环形按钮、各处详情页、搜索、作战任务与集结。

var _want := {"kind": "food", "mob": false, "lv": 1}

## 搜索：选好种类与等级，直接带到最近的一处。
func _seek() -> void:
	_drop_menu()
	var top := int(G.player.get("mobLevel", 0)) + 1
	UI.sheet("搜索", func(b):
		UI.tabs(b, [["", "资源"], ["mob", "野怪"]], "mob" if _want.mob else "", func(k): _want.mob = k == "mob")
		if not _want.mob:
			var g := UI.grid(b, 5, 10)
			for k in ["food", "wood", "stone", "iron", "coin"]:
				var c := Hud.medal(k, UI.nm(k), func():
					_want.kind = k
					UI.refresh_modal(true), _pic(k), _want.kind == k)
				c.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_CENTER
				g.add_child(c)
		_want.lv = clampi(_want.lv, 1, mini(top, 8) if _want.mob else 8)
		var r := UI.row(b, 18)
		var l := UI.title("%d 级" % _want.lv, 38)
		l.custom_minimum_size.x = 130
		UI.center(l)
		var step := func(d: int):
			_want.lv = clampi(_want.lv + d, 1, 8)
			UI.refresh_modal(true)
		r.add_child(UI.button("－", step.bind(-1), false, _want.lv > 1))
		r.add_child(l)
		r.add_child(UI.button("＋", step.bind(1), false, _want.lv < (mini(top, 8) if _want.mob else 8)))
		var go := UI.button("前往", find.bind("mob" if _want.mob else _want.kind, _want.lv), true)
		go.size_flags_horizontal = SIZE_EXPAND_FILL
		go.add_to_group("g_seek")
		r.add_child(go)
		b.add_child(UI.label("打败 %d 级野怪后，可挑战下一级。" % top if _want.mob else "资源点每小时刷新一次，采完即消失。越靠近中央，等级越高。", 27, UI.DIM, true)), 0.4)

func find(kind: String, level: int) -> void:
	var parent := UI.view_id()
	var d = await G.req("map.search", {"kind": kind, "level": level})
	if d == null or UI.view_id() != parent:
		return
	UI.close_all()
	focus(Vector2i(int(d.q), int(d.r)))

func _siege_state(b: Node, city: Dictionary, st: Dictionary) -> bool:
	var tier := int(city.tier)
	var open: bool = tier <= int(main.panels.trend.tier)
	var need := int(G.cfg.war.get("cityMembers", [0, 0, 0, 0, 0, 0])[tier]) if st.get("allianceId") == null else 0
	var have := maxi(main.panels.members.size(), 1) if G.player.allianceId != null else 0
	var waves: int = city.waves.size()
	var broken := int(st.get("broken", 0))
	for x in [[open, "天下大势已达成，此城已开放" if open else "天下大势未达成，暂不可攻打"],
			[have >= need, "同盟人数 %d / %d" % [have, need] if need > 0 else "同盟人数 %d" % have],
			[broken >= waves, "守军：已击败 %d / %d 队（%d 分钟后恢复）" % [broken, waves, int(G.cfg.war.waveMinutes)]],
			[false, "城防：%s / %s（每小时恢复 %d%%）" % [UI.num(st.get("hp", city.hp)), UI.num(city.hp), int(G.cfg.war.cityRegen)]]]:
		b.add_child(UI.label(("✓ " if x[0] else "· ") + x[1], 29, UI.GREEN.lightened(0.2) if x[0] else UI.TEXT, true))
	b.add_child(UI.bar(float(st.get("hp", city.hp)), float(city.hp), 14))
	return open and have >= need

## 详情页：城池、主城、城寨、工事的底细，由环形按钮的「详情」打开。
func _tile_panel() -> void:
	_plans = {}
	var h := selected
	var t := tile(h)
	if t.is_empty():
		return
	var city := _city(t.cityId) if t.cityId != null else {}
	var seat := {}
	var parent := UI.view_id()
	if homes.get(h) != null:
		var got = await G.req("map.home", {"q": h.x, "r": h.y})
		if got == null or selected != h or UI.view_id() != parent:
			return
		seat = got
	_drop_menu()
	var here := {"q": h.x, "r": h.y}
	var s := {}
	UI.sheet(_brief(h).title, func(b):
		UI.modal_of(b).set_meta("alliance", true)
		var rel := _rel(h)
		b.add_child(UI.label("%s  %s州" % [G.xy(h.x, h.y), _region(int(t.region)).name], 28, UI.DIM))
		var acts := []
		if not city.is_empty():
			acts = _town_panel(b, h, here, city)
		elif not seat.is_empty():
			if rel != "mine":
				_plan(b, here, rel)
			acts = estate.home(b, here, rel, seat)
		elif nodes.has(h):
			_node_note(b, nodes[h])
			_plan(b, here, "")
			acts = _acts(h).filter(func(x): return x[1] != "详情")
		elif camps.has(h):
			_mob_note(b, camps[h])
			_plan(b, here, "")
			acts = _acts(h).filter(func(x): return x[1] != "详情")
		elif builds.has(h):
			acts = _build_panel(b, h, here)
		elif holds.has(h):
			acts = estate.hold(b, holds[h], here, _hold_rel(h))
		UI.acts(b, acts + _tools(here), s), 0.62)

func _hold_rel(h: Vector2i) -> String:
	return "mine" if holds[h].playerId == G.player.id else "ally" if holds[h].get("friend", false) else "enemy"

func _node_note(b: Node, x: Dictionary) -> void:
	var r := UI.row(UI.card(b, UI.BRONZE), 20)
	r.add_child(UI.image_of(_pic(x.kind), 190))
	var c := UI.col(r, 6)
	c.add_child(UI.label("剩余 %s / %s" % [UI.num(x.left), UI.num(x.total)], 34, Color("f3dfae")))
	c.add_child(UI.bar(float(x.left), float(x.total), 14))
	c.add_child(UI.label("带兵越多，一次能运回的越多。每次只能有一支队伍采集。", 28, UI.DIM, true))
	c.add_child(UI.label("每小时整点刷新，没人采的会换到别处。", 28, UI.DIM, true))
	if x.get("playerId") != null:
		b.add_child(UI.label("正在采集：%s" % x.get("name", ""), 30, REL["mine" if x.playerId == G.player.id else "ally" if x.get("ally", false) else "enemy"].lightened(0.35)))

func _mob_note(b: Node, x: Dictionary) -> void:
	var kind := G.find(G.cfg.war.camps, x.kind)
	var r := UI.row(UI.card(b, UI.BRONZE), 20)
	r.add_child(UI.image_of(_pic(mob_art(x.kind)), 180))
	var c := UI.col(r, 6)
	c.add_child(UI.label(kind.get("note", ""), 28, UI.DIM, true))
	c.add_child(UI.label("可得：%s" % "、".join(kind.get("loot", {}).keys().map(func(k): return UI.nm(k))), 29, UI.BRONZE, true))
	c.add_child(UI.label("每队消耗体力 %d。首次打败该等级另有奖励。" % int(G.cfg.war.campStamina), 28, UI.DIM, true))
	_guard(b, x.get("enemy", G.cfg.map.guards[clampi(int(x.level), 1, 8) - 1].enemy))

func _town_panel(b: Node, h: Vector2i, here: Dictionary, city: Dictionary) -> Array:
	var st: Dictionary = cities.get(h, {})
	var gate: bool = city.kind == "gate"
	var ours: bool = st.get("allianceId") != null and st.allianceId == G.player.allianceId
	var kind := G.find(G.cfg.get("alliance", {}).get("cityTypes", []), city.get("type", ""))
	var tier := int(city.tier)
	var owner := str(st.holder) if st.get("holder") != null else "我盟" if ours else "敌盟" if st.get("allianceId") != null else "未占领"
	b.add_child(UI.label("%s  %d 级  ·  %d 档" % ["关隘" if gate else kind.get("name", "城池"), int(st.get("level", 1)), tier], 34, UI.BRONZE))
	var row := UI.row(b)
	row.add_child(UI.label("归属  %s" % owner, 30, REL["ally"].lightened(0.35) if ours else UI.TEXT))
	var safe := float(st.get("safe", 0))
	var protection := UI.slot(row, 60)
	if safe > G.now():
		protection.add_child(UI.countdown(G.now(), safe, "保护期剩余 "))
		var end := Timer.new()
		end.one_shot = true
		protection.add_child(end)
		end.timeout.connect(func():
			if UI.modal_of(b) == UI.top_modal():
				UI.refresh_modal(true))
		end.start(maxf(0.1, (safe - G.now()) / 1000.0))
	var note: String = "占领后全盟行军速度 +5%，最多叠加 5 处。" if gate else kind.get("note", "")
	if city.perk.stat != "":
		note += "全盟%s +%d%%。" % [UI.nm(city.perk.stat), int(city.perk.value)]
	b.add_child(UI.label(note + "每小时产出积分 %d、贡赋 %d。" % [int(G.cfg.war.pointsHour[tier]), int(G.cfg.war.tributeHour[tier])], 28, UI.DIM, true))
	_plan(b, here, "ally" if ours else "enemy")
	if ours:
		b.add_child(UI.label("城防 %s / %s" % [UI.num(st.get("hp", city.hp)), UI.num(city.hp)], 30, UI.BRONZE))
		if st.get("idle", false):
			b.add_child(UI.label("欠缴维护，已停产，不可驻守", 32, Color("ff927b")))
		var ours_acts := [["garrison", "驻守", func(): _march(here, "garrison"), true, not st.get("idle", false)]]
		if not gate:
			ours_acts.append(["build", "经营", func(): main.panels.guild.town(city.id)])
		return ours_acts
	var ready := _siege_state(b, city, st) and safe <= G.now()
	_guard(b, city.waves[mini(int(st.get("broken", 0)), city.waves.size() - 1)])
	var open: bool = G.player.allianceId != null and tier <= int(main.panels.trend.tier)
	var set_ := _booked(city.id)
	var booking := UI.slot(b, 84)
	if not set_.is_empty():
		booking.add_child(UI.label("已预约第%s队，集结攻打此地时将自动加入。" % "、".join(set_), 28, UI.GREEN.lightened(0.2), true))
	else:
		booking.add_child(UI.label("同盟成员可单独进攻，也可发起集结。" if gate else "攻打城池须集结出征，同盟成员均可发起。", 28, UI.DIM, true))
	var out := [["occupy", "发起集结", func(): _engine(here, city.name), true, ready and open]]
	if gate:
		out.append(["attack", "进攻", func(): _march(here, "siege"), true, ready and open])
	return out + [["hour", "预约" if set_.is_empty() else "修改预约", func(): _book(city), false, open], ["scout", "侦察", func(): _march(here, "scout")]]

## 作战任务与传书。
func _tools(here: Dictionary) -> Array:
	var out := _command(here)
	out.append(["share", "分享", func(): main.panels.letters.share({"kind": "pos", "q": here.q, "r": here.r})])
	return out

func _can(key: String) -> bool:
	return G.player.allianceId != null and main.panels.guild.can(key)

## 出征前先看路程、粮道与地利。
func _plan(b: Node, here: Dictionary, rel := "") -> void:
	var v := UI.slot(b, 176, 4)
	var l := UI.label("正在估算行军……", 27, UI.DIM, true)
	v.add_child(l)
	var key := "%d,%d" % [here.q, here.r]
	if _plans.get("key") != key:
		var plan = await G.req("march.plan", here, true)
		if not is_instance_valid(l) or not l.is_inside_tree():
			return
		if plan == null:
			l.text = "行军估算失败"
			return
		_plans = {"key": key, "d": plan}
	var d = _plans.d
	if d == null or not is_instance_valid(l):
		return
	l.text = "无法通行" if d.seconds == null else "从主城行军 %s    武将体力 -%d" % [UI.duration(G.ms(d.seconds)), int(d.cost)]
	if int(d.hunger):
		l.text += "    " + "粮道过长，战力 -%d%%" % int(d.hunger)
		l.add_theme_color_override("font_color", Color("e0a552"))
	var g := G.find(G.cfg.grounds.list, d.ground)
	v.add_child(UI.label("战场 · %s    %s" % [g.name, g.note], 28, UI.BRONZE, true))
	if g.rules.size():
		_edges(v, d.ground, 1 if rel in ["mine", "ally"] else 0)

## 此地地利逐条列出：利我为绿，不利为红。side 为我方攻（0）守（1）；arms 为上阵兵种，给出时略去与己无关的兵种。
func _edges(b: Node, ground: String, side: int, arms := []) -> void:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 22)
	f.size_flags_horizontal = SIZE_EXPAND_FILL
	b.add_child(f)
	var kin := arms.map(func(x): return {"crossbow": "bow", "horsebow": "horse"}.get(x, x))
	for r in G.find(G.cfg.grounds.list, ground).rules:
		if r.has("troop") and not arms.is_empty() and not r.troop in kin:
			continue
		var gain: bool = float(r.mods.values()[0]) > 0
		var tone: Color = UI.BRONZE
		if r.has("side") or not arms.is_empty():
			tone = UI.GREEN.lightened(0.25) if gain == (int(r.get("side", side)) == side) else Color("e08a72")
		f.add_child(UI.label(r.text, 28, tone))

# ---- 预约攻城 ----
func _booked(city: String) -> Array:
	var aims: Dictionary = G.player.get("aims", {})
	return aims.keys().filter(func(k): return aims[k] == city)

func _book(city: Dictionary) -> void:
	var s := {"on": _booked(city.id)}
	UI.modal("预约 · %s" % city.name, func(b):
		UI.modal_of(b).set_meta("alliance", true)
		b.add_child(UI.label("选定队伍预约此城。同盟发起攻打此城的集结时自动补兵加入，离线生效。", 30, UI.TEXT, true))
		b.add_child(UI.label("需在主城且体力充足，每次集结最多派出一队。攻占城池后预约自动取消。", 28, UI.DIM, true))
		for t in G.player.teams.values():
			var on: bool = t.teamId in s.on
			var r := UI.row(UI.card(b, UI.BRONZE if on else UI.EDGE), 14)
			for id in t.heroIds:
				r.add_child(UI.face(id, Vector2(110, 124)))
			var aim: String = G.player.get("aims", {}).get(t.teamId, "")
			var note := UI.label("" if aim in ["", city.id] else "原预约：%s" % _city(aim).name, 28, UI.DIM, true)
			r.add_child(note)
			r.add_child(UI.button("第%s队\n已选" % t.teamId if on else "第%s队\n预约" % t.teamId, func():
				if on:
					s.on.erase(t.teamId)
				else:
					s.on.append(t.teamId)
				UI.refresh_modal(true), on))
		UI.dock(b).add_child(UI.button("确定", func():
			var modal := UI.top_modal()
			var d = await G.req("troop.muster", {"teamIds": s.on, "cityId": city.id})
			if d != null and UI.top_modal() == modal:
				UI.close_all()
				UI.toast("已取消预约" if s.on.is_empty() else "当前已有集结，已立即加入" if d.joined else "已预约，等待集结"), true)), 0.7)

func _build_panel(b: Node, h: Vector2i, here: Dictionary) -> Array:
	var x: Dictionary = builds[h]
	if x.kind == "farm":
		return _farm_panel(b, x, here)
	var k := G.find(G.cfg.war.structures, x.kind)
	var foe: bool = x.get("foe", true)
	var r := UI.row(UI.card(b, UI.RED if foe else UI.GREEN), 18)
	r.add_child(UI.image_of(_pic(_work_art(x.kind)), 170))
	var v := UI.col(r, 4)
	v.add_child(UI.label("%s · %s" % [k.name, x.get("allianceName", "敌盟" if foe else "我盟")], 36, Color("f3dfae")))
	v.add_child(UI.label(k.note, 27, UI.DIM, true))
	v.add_child(UI.label("耐久 %s / %s" % [UI.num(x.hp), UI.num(k.hp)], 28, UI.BRONZE))
	var progress := UI.slot(v, 56)
	if float(x.end) > G.now():
		progress.add_child(UI.countdown(x.start, x.end, "建造中 "))
	if foe:
		return [["occupy", "拆除", func(): _march(here, "raze"), true, G.keep() >= 8]]
	return [["abandon", "拆除", func():
		var modal := UI.top_modal()
		if await G.req("build.remove", here) != null:
			UI.close_if(modal, true)]] if _can("hq" if x.kind == "hq" else "raise") else []

func _farm_panel(b: Node, x: Dictionary, here: Dictionary) -> Array:
	var farm: Dictionary = G.cfg.alliance.farm
	var foe: bool = x.allianceId != G.player.allianceId
	var row := UI.row(UI.card(b, UI.RED if foe else UI.GREEN))
	row.add_child(UI.image_of(_pic(_work_art("farm")), 166))
	var v := UI.col(row, 6)
	var level := int(x.level)
	v.add_child(UI.label("%s   农田 %d级" % [x.get("allianceName", "敌盟" if foe else "本盟"), level], 34, UI.BRONZE, true))
	var site := _city(x.city)
	var open: bool = main.panels.guild.pages.town.farms_open()
	if open:
		var daily := int(farm.levels[level - 1].daily) if level > 0 else 0
		var lost: bool = not foe and _can("farm") and site.id not in main.panels.guild.info.alliance.cities
		v.add_child(UI.label("%s已失守，农田停产" % site.name if lost else "%s   每日产粮 %d，存入同盟仓库" % [site.name, daily], 28, UI.TEXT, true))
	else:
		v.add_child(UI.label("规则待定", 28, UI.DIM))
	if x.end:
		var progress := UI.slot(v, 60)
		if float(x.end) > G.now():
			progress.add_child(UI.countdown(x.start, x.end, "升级中  " if level else "建造中  ", _farm_done.bind(UI.modal_of(b))))
		else:
			progress.add_child(UI.label("结算中", 28, UI.DIM))
	if foe:
		if farm.raid == null:
			b.add_child(UI.label("农田攻防规则待定", 30, UI.DIM))
			return []
		return [["occupy", "拆除", func(): _march(here, "raze"), true, G.keep() >= 8]]
	var acts := []
	if open and not x.end:
		if level < farm.levels.size():
			var ready := _farm_cost(b, level)
			acts.append(["build", "升级", func(): await _farm_action("farm.upgrade", here), true, ready])
		else:
			b.add_child(UI.label("农田已满级", 28, UI.DIM))
	if x.by == G.player.id or _can("raise"):
		acts.append(["abandon", "拆除", func():
			main.panels.guild.pages.town.confirm("拆除农田", "确定拆除%s的农田？" % G.xy(x.q, x.r), func(): await _farm_action("farm.remove", here))])
	return acts

func _farm_done(modal) -> void:
	if _last_center.x == -999:
		_last_center = at(cam)
	await _load(_last_center)
	if is_instance_valid(modal) and UI.top_modal() == modal:
		UI.refresh_modal(true)

func _farm_action(action: String, here: Dictionary) -> void:
	var modal := UI.top_modal()
	if await G.req(action, here) != null:
		if UI.top_modal() == modal:
			UI.close_all()
			_drop_menu()
		UI.toast("农田已拆除" if action == "farm.remove" else "农田已开工")

func _farm_cost(b: Node, level: int) -> bool:
	var farm: Dictionary = G.cfg.alliance.farm
	var next: Dictionary = farm.levels[level]
	var own: bool = farm.from == "member"
	var enough: bool = UI.affordable(next.cost) if own else main.panels.guild.pages.town.stocked(next.cost)
	var payer := "个人出料" if own else "同盟仓库出料"
	b.add_child(UI.label("%s   工期 %s   %s" % [payer, UI.duration(G.ms(next.seconds)), "建成后每日产粮 %d" % int(next.daily) if enough else "物资不足"], 28, UI.DIM if enough else Color("ef997e"), true))
	b.add_child(UI.amounts(next.cost, own))
	return enough

func _farm_limit(h: Vector2i) -> String:
	var farm: Dictionary = G.cfg.alliance.farm
	if not _ours(_owners.get(h)):
		return "此处不在本盟领土内"
	var near := false
	var room := false
	var war: Dictionary = main.panels.guild.war
	for id in main.panels.guild.info.alliance.cities:
		var city := _city(id)
		if city.kind == "gate" or _hexdist(h, Vector2i(city.q, city.r)) > farm.range:
			continue
		near = true
		if war.builds.filter(func(x): return x.kind == "farm" and x.city == id).size() < farm.limit:
			room = true
			break
	if not near:
		return "距本盟城池超过%d格" % int(farm.range)
	if not room:
		return "附近城池的农田已达上限"
	for city in G.cfg.map.cities:
		if _hexdist(h, Vector2i(city.q, city.r)) <= (2 if city.tier > 3 else 1):
			return "离城池太近，请另选空地"
	for d in EDGE:
		var at: Vector2i = h + d
		if homes.get(at) != null or builds.has(at) or holds.has(at):
			return "离城寨或工事太近"
		if nodes.get(at, {}).get("playerId") != null:
			return "附近有队伍正在采集"
	return ""

func _raise_farm(b: Node, here: Dictionary, h: Vector2i) -> void:
	var farm: Dictionary = G.cfg.alliance.farm
	var row := UI.row(UI.card(b, UI.BRONZE))
	row.add_child(UI.image_of(_pic(_work_art("farm")), 140))
	var v := UI.col(row, 6)
	v.add_child(UI.title("同盟农田", 34))
	var ready := false
	if main.panels.guild.pages.town.farms_open():
		v.add_child(UI.label("限本盟领土，距本盟城池%d格内，每城最多%d块" % [int(farm.range), int(farm.limit)], 27, UI.DIM, true))
		var why := _farm_limit(h)
		ready = _farm_cost(v, 0) and why == ""
		if why != "":
			v.add_child(UI.label(why, 28, Color("ef997e"), true))
	else:
		v.add_child(UI.label("规则待定", 28, UI.DIM))
	row.add_child(UI.button("建造农田", func(): await _farm_action("farm.raise", here), true, ready))

func _raise(here: Dictionary) -> void:
	if not await main.panels.guild._load():
		return
	UI.modal("建造工事", func(b):
		UI.modal_of(b).set_meta("alliance", true)
		var war: Dictionary = main.panels.guild.war
		var funds := int(main.panels.guild.info.get("alliance", {}).get("funds", 0))
		var h := Vector2i(here.q, here.r)
		b.add_child(UI.label("同盟资金 %s" % UI.num(funds), 32, UI.BRONZE))
		_raise_farm(b, here, h)
		# 总部与旗帜是领土根本，列在最前
		for k in G.cfg.war.structures.filter(func(x): return x.id in ["hq", "flag"]) + G.cfg.war.structures.filter(func(x): return x.id not in ["hq", "flag", "farm"]):
			var n: int = war.get("builds", []).filter(func(x): return x.kind == k.id).size()
			var limit := int(k.limit) if int(k.limit) > 0 else int(war.get("limits", {}).get(k.id, 0))
			var why := ""
			if k.id == "hq" and not _can("hq"):
				why = "仅盟主、副盟主可建造总部"
			elif k.id in ["hq", "flag"] and _owners.has(h) and not _ours(_owners[h]):
				why = "此处已是其他同盟的领土"
			elif k.id == "flag" and not _connected(h):
				why = "此处未与本盟领土相接"
			elif k.id != "hq" and not _can("raise"):
				why = "无建造权限"
			var r := UI.row(UI.card(b), 16)
			r.add_child(UI.image_of(_pic(_work_art(k.id)), 140))
			var v := UI.col(r, 4)
			v.add_child(UI.label("%s   %d / %d" % [k.name, n, limit], 34))
			v.add_child(UI.label(k.note, 26, UI.DIM, true))
			var line := UI.slot(v, 48)
			line.add_child(UI.label(why if why != "" else "工期 %s" % UI.duration(G.ms(k.seconds)), 25, Color("e08a72") if why != "" else UI.DIM))
			r.add_child(UI.button("建造 %s" % UI.num(k.cost), func():
				var modal := UI.top_modal()
				if await G.req("build.raise", here.merged({"kind": k.id})) != null:
					UI.close_if(modal, true)
					UI.toast("工队已出发"), true, why == "" and funds >= k.cost and n < limit)), 0.8)

func _command(here: Dictionary) -> Array:
	var g = main.panels.guild
	if G.player.allianceId == null or g.info.is_empty():
		return []
	var groups: Array = g.info.get("alliance", {}).get("groups", [])
	var to := [["", "全盟"]] if _can("order") else []
	for group in groups:
		if _can("order") or group.get("leader") == G.player.id:
			to.append([group.id, group.name])
	if to.is_empty() and not _can("mission"):
		return []
	return [["order", "作战任务", func():
		var s := {"type": "attack", "group": to[0][0] if not to.is_empty() else "", "members": [], "text": "", "strike": 0.0}
		UI.modal("作战任务 %s" % G.xy(here.q, here.r), func(m):
			UI.modal_of(m).set_meta("alliance", true)
			UI.tabs(m, G.cfg.war.orders.map(func(x): return [x.id, x.name]), s.type, func(k): s.type = k)
			if not to.is_empty():
				UI.tabs(m, to, s.group if s.members.is_empty() else "personal", func(k):
					s.group = k
					s.members.clear())
			if _can("mission"):
				m.add_child(UI.button("指派成员", func(): _assign(s), not s.members.is_empty()))
			m.add_child(UI.label("设置统一抵达时间，盟友出征时可一键同步。", 27, UI.DIM, true))
			_times(m, s, "strike", "不定时")
			var e := UI.field("备注", 48, 84, s.text)
			e.text_changed.connect(func(t): s.text = t)
			m.add_child(e)
			var foot := UI.foot(m, 210)
			var target := "请选择成员"
			for x in to:
				if x[0] == s.group:
					target = x[1]
			if not s.members.is_empty():
				target = "已选 %d 人" % s.members.size()
			foot.add_child(UI.label("任务对象    " + target, 30, UI.BRONZE))
			foot.add_child(UI.button("发布", func():
				var args := here.merged({"type": s.type, "group": null if s.group == "" else s.group, "text": s.text.strip_edges()})
				if not s.members.is_empty():
					args.members = s.members
					args.group = null
				if s.strike > 0:
					args.strike = int(s.strike)
				var modal := UI.top_modal()
				if await G.req("order.issue", args) != null:
					UI.close_if(modal, true)
					UI.toast("作战任务已发布"), true, not s.members.is_empty() or not to.is_empty())), 0.76)]]

func _assign(s: Dictionary) -> void:
	var chosen: Array = s.members.duplicate()
	UI.modal("指派成员", func(b):
		var foot := UI.foot(b, 210)
		var count := UI.label("", 30, UI.BRONZE)
		foot.add_child(count)
		var ok := UI.button("确定", func():
			s.members = chosen
			UI.close_modal(), true)
		foot.add_child(ok)
		var update := func():
			count.text = "已选 %d 人" % chosen.size()
			ok.disabled = chosen.is_empty()
		update.call()
		for x in main.panels.guild.info.get("members", []):
			var r := UI.row(UI.card(b))
			r.add_child(UI.label(x.name, 32))
			UI.spacer(r)
			r.add_child(UI.label("战力 %s" % UI.num(x.get("power", 0)), 28, UI.DIM))
			var mark := UI.label("已选" if x.id in chosen else "", 28, UI.GREEN)
			mark.custom_minimum_size.x = 80
			r.add_child(mark)
			r.add_child(UI.button("选择", func():
				if x.id in chosen:
					chosen.erase(x.id)
				else:
					chosen.append(x.id)
				mark.text = "已选" if x.id in chosen else ""
				update.call())), 0.76)

## 一排可选的整点半点时刻；选中的存入 s[key]，0 为不定时。
func _times(b: Node, s: Dictionary, key: String, none: String, extra := []) -> void:
	var step := G.ms(1800)
	var first := ceilf(G.now() / step) * step
	var list := [[0.0, none]] + extra
	for i in range(1, 8):
		list.append([first + i * step, G.hour(first + i * step)])
	var g := UI.grid(b, 4, 6)
	for x in list:
		var on: bool = absf(float(s[key]) - float(x[0])) < 1
		var k := UI.button(x[1], func():
			s[key] = x[0]
			UI.refresh_modal(true))
		k.custom_minimum_size = Vector2(0, 72)
		k.size_flags_horizontal = SIZE_EXPAND_FILL
		k.add_theme_font_size_override("font_size", 27)
		for st in ["normal", "hover"]:
			k.add_theme_stylebox_override(st, UI.skin("tab_on" if on else "tab", 8))
		g.add_child(k)

## 发起集结：先定时限与器械，再点将。
func _engine(here: Dictionary, title_: String) -> void:
	var s := {"wait": str(int(G.cfg.map.rallyWaits[0]))}
	UI.modal("集结 · %s" % title_, func(b):
		b.add_child(UI.label("设置集结等待时间，时间越长，远处盟友越容易赶到。", 28, UI.DIM, true))
		UI.tabs(b, G.cfg.map.rallyWaits.map(func(x): return [str(int(x)), UI.duration(G.ms(x))]), s.wait, func(k): s.wait = k)
		b.add_child(UI.label("选择攻城器械，消耗同盟资金，由官员以上选用。", 28, UI.DIM, true))
		for k in G.cfg.war.engines:
			var r := UI.row(UI.card(b), 16)
			r.add_child(UI.art("res://art/map/%s.png" % {"none": "foot", "ram": "ram", "ladder": "tower", "catapult": "catapult"}[k.id], 130))
			var v := UI.col(r, 4)
			v.add_child(UI.label(k.name, 34))
			v.add_child(UI.label(k.note, 27, UI.DIM, true))
			r.add_child(UI.button("选用 %s" % UI.num(k.cost) if k.cost else "选用", func(): _rally(here, title_, k.id, int(s.wait)), true, k.cost == 0 or _can("spend"))), 0.78)

func _rally(here: Dictionary, title_: String, engine: String, wait: int) -> void:
	main.panels.pick_team("集结 · %s" % title_, func(id, _o):
		var modal := UI.top_modal()
		if await G.req("rally.create", here.merged({"teamId": id, "engine": engine, "wait": wait})) != null:
			UI.close_if(modal, true)
			UI.toast("集结令已发出，请盟友在同盟界面加入"), {"at": here, "action": "rally"})

## 狩猎集结：沿用集结时限，不带器械；到点自动出发，真实战损。
func hunt_rally(x: Dictionary) -> void:
	if G.player.allianceId == null:
		UI.toast("加入同盟后才能发起狩猎集结")
		return
	var here := {"q": int(x.q), "r": int(x.r)}
	var s := {"wait": str(int(G.cfg.map.rallyWaits[0]))}
	UI.modal("集结 · %s" % x.name, func(b):
		UI.modal_of(b).set_meta("alliance", true)
		b.add_child(UI.label("设置集结等待时间，定时到点自动出发，不必凑满人数。", 28, UI.DIM, true))
		UI.tabs(b, G.cfg.map.rallyWaits.map(func(w): return [str(int(w)), UI.duration(G.ms(w))]), s.wait, func(k): s.wait = k)
		var c := UI.card(b, UI.RED)
		for t in ["真实战损：按普通战斗结算伤亡与伤兵", "不设人数与兵力上限，一人也可出发", "不可携带攻城器械"]:
			c.add_child(UI.label("· " + t, 28, UI.TEXT, true))
		var late := UI.slot(b, 96)
		late.add_child(UI.countdown(float(x.end) - float(G.cfg.alliance.hunt.hours) * 3600000.0, float(x.end), "距换批  "))
		var over: bool = G.now() + G.ms(int(s.wait)) >= float(x.end)
		late.add_child(UI.label("出发前就会换批，换批时未出发的集结自动解散" if over else "换批时未出发的集结自动解散，行军中的队伍折返", 27, Color("e08a72") if over else UI.DIM, true))
		var go := UI.button("选择队伍", func(): _rally(here, str(x.name), "none", int(s.wait)), true, _can("rally"))
		if not _can("rally"):
			UI.dock(b).add_child(UI.mid(UI.label("职位权限不足，无法发起集结", 27, Color("e08a72"))))
		UI.dock(b).add_child(go), 0.62)

func _guard(b: Node, e: Dictionary) -> void:
	var c := UI.card(b)
	var top := UI.row(c, 20)
	top.add_child(UI.label("守军 %d 级" % int(e.level), 32, UI.BRONZE))
	top.add_child(UI.label("兵力 %s" % UI.num(_sum(e.troops)), 30))
	var r := UI.row(c, 18)
	for i in e.heroIds.size():
		var hero := G.get_cfg("heroes", e.heroIds[i])
		var one := UI.row(r, 10)
		one.add_child(UI.face(e.heroIds[i], Vector2(100, 112)))
		var t := UI.col(one, 0)
		t.size_flags_vertical = SIZE_SHRINK_CENTER
		t.add_child(UI.label(hero.name, 28))
		t.add_child(UI.label(G.get_cfg("troops", hero.troop).name, 26, UI.DIM))
		t.add_child(UI.label(UI.num(e.troops[i]), 26, UI.DIM))
	Power.facing(c, int(e.get("power", 0)), false, int(e.get("rank", 1)))

func _sum(list: Array) -> int:
	return list.reduce(func(a, x): return a + int(x), 0)

func _aid_limit() -> int:
	return int(G.effect("embassy").get("aid", 0)) if int(G.player.get("buildings", {}).get("embassy", 0)) > 0 else 0

func _aid(here: Dictionary, who: String) -> void:
	_drop_menu()
	var goods := {}
	UI.modal("援助 · %s" % who, func(b):
		var limit := _aid_limit()
		var sliders := {}
		var amounts := {}
		var foot := UI.foot(b, 220)
		var total := UI.label("", 32, UI.BRONZE)
		foot.add_child(total)
		var go := UI.button("选择护送队伍", func(): _march(here, "aid", 1, goods.duplicate()), true)
		foot.add_child(go)
		var update := func():
			var sent := _sum(goods.values())
			total.text = "援助总量    %d / %d" % [sent, limit] if limit > 0 else "建造鸿胪寺后可援助盟友"
			go.disabled = sent == 0 or sent > limit
			for k in sliders:
				var amount := int(goods.get(k, 0))
				var most := mini(G.have(k), limit - sent + amount)
				var sl: HSlider = sliders[k]
				sl.max_value = maxi(1, most)
				sl.editable = most > 0
				sl.set_value_no_signal(amount)
				amounts[k].text = str(amount)
		b.add_child(UI.label("由主城运送物资。盟友仓库放不下的部分将通过邮件送达。", 28, UI.DIM, true))
		var left := limit
		for k in ["food", "wood", "stone", "iron", "coin"]:
			var amount := clampi(int(goods.get(k, 0)), 0, mini(left, G.have(k)))
			left -= amount
			if amount > 0:
				goods[k] = amount
			else:
				goods.erase(k)
			var r := UI.row(UI.card(b), 16)
			r.add_child(UI.image_of(_pic(k), 90))
			var v := UI.col(r, 0)
			v.custom_minimum_size.x = 210
			v.size_flags_horizontal = SIZE_SHRINK_BEGIN
			v.add_child(UI.label(UI.nm(k), 30))
			v.add_child(UI.label("库存 %s" % UI.num(G.have(k)), 26, UI.DIM))
			var sl := UI.slider()
			r.add_child(sl)
			sliders[k] = sl
			var n := UI.title("", 34, UI.BRONZE)
			n.custom_minimum_size.x = 160
			n.clip_text = true
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			r.add_child(n)
			amounts[k] = n
			sl.value_changed.connect(func(value):
				if int(value) > 0:
					goods[k] = int(value)
				else:
					goods.erase(k)
				update.call())
		update.call(), 0.74)

func _march(here: Dictionary, action: String, times := 1, goods := {}) -> void:
	var title_ := "选择护送队伍" if action == "aid" else "%s · 选择队伍" % ACTS[action]
	main.panels.pick_team(title_, func(id, o):
		var args := here.merged({"teamId": id, "action": action})
		if action == "aid":
			if goods.is_empty() or _sum(goods.values()) > _aid_limit() or goods.keys().any(func(k): return goods[k] > G.have(k)):
				UI.close_modal()
				UI.toast("可援助数量已变动，请重新确认")
				return
			args.goods = goods
		if o.stay:
			args.stay = true
		if o.arrive > 0:
			args.arrive = int(o.arrive)
		if times > 1:
			args.times = times
		var modal := UI.top_modal()
		var d = await G.req("march.start", args)
		if d != null:
			if UI.top_modal() == modal:
				UI.close_all()
				_drop_menu()
			marches[d.march.id] = d.march
			_march_list(), {"at": here, "action": action, "times": times})

var _show_hunt := false ## 舆图上是否标出狩猎野怪

## 天下舆图：州界、江河、势力与路线，点按即达。
func _atlas() -> void:
	var parent := UI.view_id()
	var d = await G.req("map.powers")
	if d == null or UI.view_id() != parent:
		return
	if G.player.allianceId != null:
		await main.panels.guild._load()
	var raid = await G.req("boss.info", {}, true)
	var prey = await G.req("hunt.info", {}, true)
	if UI.view_id() != parent:
		return
	var s := {"mode": "land", "zoom": 1.0, "off": Vector2.ZERO, "draw": null, "color": 0, "hunt": _show_hunt}
	UI.modal("世界地图", func(b):
		UI.modal_of(b).set_meta("alliance", true)
		UI.tabs(b, [["land", "地形"], ["power", "势力"]], s.mode, func(k): s.mode = k)
		var view := preload("res://scripts/world/atlas.gd").new()
		view.world = self
		view.powers = d
		view.s = s
		view.bosses = raid.list if raid != null else []
		view.hunts = prey.list if prey != null else []
		b.add_child(view)
		view.tools(b)
		if s.draw != null:
			return
		if s.mode == "power":
			view.legend(b)
			return
		b.add_child(UI.label("越靠近正中，资源点和野怪的等级越高：最外圈 1 级，正中 8 级。", 28, UI.DIM, true))
		b.add_child(UI.label("金圈为世界BOSS，每日北京时间 %d:00 刷新，次日 %02d:00 截止。" % [int(G.cfg.alliance.boss.start), (int(G.cfg.alliance.boss.start) + int(G.cfg.alliance.boss.hours)) % 24], 28, UI.DIM, true))
		var towns: Array = G.cfg.map.cities.duplicate()
		towns.sort_custom(func(x, y): return _hexdist(Vector2i(int(x.q), int(x.r)), at(cam)) < _hexdist(Vector2i(int(y.q), int(y.r)), at(cam)))
		b.add_child(UI.title("附近城关", 38))
		for c in towns.slice(0, 16):
			var r := UI.row(UI.card(b))
			r.add_child(UI.label(("%s  %d 档关隘 · %s州" if c.kind == "gate" else "%s  %d 档 · %s州") % [c.name, int(c.tier), _region(int(tile(Vector2i(int(c.q), int(c.r))).region)).name], 30))
			UI.spacer(r)
			r.add_child(UI.button("前往", func():
				UI.close_all()
				focus(Vector2i(int(c.q), int(c.r))))), 0.92)

# ---- 界面 ----
var _back: Button

## 左上坐标、左下队列、右下搜索，其余都留给地图。
func _frame_ui() -> void:
	var top := UI.row(body, 10)
	top.mouse_filter = MOUSE_FILTER_IGNORE
	var pill := UI.button("", _jump)
	pill.custom_minimum_size = Vector2(300, 58)
	for k in ["normal", "hover", "pressed"]:
		pill.add_theme_stylebox_override(k, UI.skin("tab", 8))
	_where = UI.label("", 28, Color("f0ddb2"))
	_where.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	UI.center(_where)
	pill.add_child(_where)
	top.add_child(pill)
	UI.spacer(body)
	var low := UI.row(body, 10)
	low.mouse_filter = MOUSE_FILTER_IGNORE
	march_box = UI.col(low, 6)
	march_box.mouse_filter = MOUSE_FILTER_IGNORE
	march_box.size_flags_horizontal = SIZE_SHRINK_BEGIN
	march_box.size_flags_vertical = SIZE_SHRINK_END
	march_box.custom_minimum_size.x = 470
	UI.spacer(low)
	var right := UI.col(low, 6)
	right.mouse_filter = MOUSE_FILTER_IGNORE
	right.size_flags_horizontal = SIZE_SHRINK_END
	right.size_flags_vertical = SIZE_SHRINK_END
	right.add_child(Hud.medal("atlas", "地图", _atlas))
	var find_ := Hud.medal("search", "搜索", _seek)
	find_.add_to_group("g_find")
	right.add_child(find_)
	# 主城出了画面，便在屏边指路
	_back = Button.new()
	_back.size = Vector2(120, 120)
	for k in ["normal", "hover", "pressed", "focus"]:
		_back.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	_back.pressed.connect(func():
		_drop_menu()
		var to := pos(G.player.home.q, G.player.home.r)
		if cam.distance_to(to) > 4000:
			cam = to
		else:
			create_tween().tween_method(func(v): cam = v, cam, to, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT))
	_back.draw.connect(func():
		var c := _back.size / 2
		var d: Vector2 = _back.get_meta("dir", Vector2.UP)
		_back.draw_colored_polygon(PackedVector2Array([c + d * 56, c + d.rotated(0.55) * 40, c + d.rotated(-0.55) * 40]), Color("e6c98a"))
		_back.draw_circle(c, 40, Color("241912"), true, -1, true)
		_back.draw_arc(c, 39, 0, TAU, 40, Color("c79a4b"), 3, true)
		_back.draw_texture_rect(_pic(home_art(G.keep())), Rect2(c - Vector2(30, 28), Vector2(60, 52)), false)
		var text: String = _back.get_meta("far", "")
		var w := UI.body_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
		_back.draw_string_outline(UI.body_font, c + Vector2(-w / 2, 40), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, 7, Color.BLACK)
		_back.draw_string(UI.body_font, c + Vector2(-w / 2, 40), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color("f4e2b8")))
	add_child(_back)

func _follow() -> void:
	var home := Vector2i(int(G.player.home.q), int(G.player.home.r))
	var o := _screen(pos(home.x, home.y))
	var i: Vector2 = main.insets()
	var room := Rect2(70, i.x + 150, size.x - 140, size.y - i.x - i.y - 420)
	_back.visible = not Rect2(Vector2.ZERO, size).has_point(o) and not arriving
	if _back.visible:
		var d := (o - room.get_center()).normalized()
		var k := minf(room.size.x / 2 / maxf(absf(d.x), 0.001), room.size.y / 2 / maxf(absf(d.y), 0.001))
		_back.position = room.get_center() + d * k - _back.size / 2
		var far := str(_hexdist(home, at(cam)))
		if _back.get_meta("far", "") != far or not d.is_equal_approx(_back.get_meta("dir", Vector2.ZERO)):
			_back.set_meta("far", far)
			_back.set_meta("dir", d)
			_back.queue_redraw()
	if is_instance_valid(_round):
		_round.position = _screen(pos(_round_at.x, _round_at.y)) + Vector2(0, -8) * zoom

## 输入坐标直接过去。
func _jump() -> void:
	UI.modal("前往坐标", func(b):
		var now := at(cam)
		var r := UI.row(b, 14)
		var edits := []
		for x in [["X", now.x + floori(now.y / 2.0)], ["Y", now.y]]:
			r.add_child(UI.title(x[0], 36))
			var e := UI.field("", 3, 84, str(x[1]), true)
			e.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
			r.add_child(e)
			edits.append(e)
		b.add_child(UI.button("前往", func():
			var x := clampi(int(edits[0].text), 0, wide - 1)
			var y := clampi(int(edits[1].text), 0, wide - 1)
			UI.close_all()
			focus(Vector2i(x - floori(y / 2.0), y)), true))
		b.add_child(UI.label("横向 0–%d，纵向 0–%d。" % [wide - 1, wide - 1], 27, UI.DIM)), 0.34)

# ---- 点选与环形按钮 ----
var _round: Control
var _round_at := Vector2i.ZERO

## 画件比格子高，点在屋顶也算点中：先找手指附近的物件，再论空地。
func _tap(p: Vector2) -> void:
	# 点在哪件东西上便选中哪件，落空了才算脚下的地
	var found = hit(p)
	var target: Vector2i = found if found != null else at(p)
	var open := is_instance_valid(_round)
	if tile(target).is_empty() or open and not _something(target):
		_drop_menu()
		return
	Sfx.play("tap")
	selected = target
	land.queue_redraw()
	_menu(target)

func _menu_open() -> bool:
	return is_instance_valid(_round)

func _drop_menu() -> void:
	if is_instance_valid(_round):
		var r := _round
		_round = null
		r.queue_free()
	selected = Vector2i(-999, 0)
	if land != null:
		land.queue_redraw()

## 一处的名称与一两句要紧话。
func _brief(h: Vector2i) -> Dictionary:
	var t := tile(h)
	if t.get("cityId") != null:
		var c := _city(t.cityId)
		var st: Dictionary = cities.get(h, {})
		if st.get("idle", false) and st.get("allianceId") == G.player.allianceId:
			return {"title": c.name, "line": "欠缴维护，已停产，不可驻守"}
		return {"title": c.name, "line": ("%d 档关隘" if c.kind == "gate" else "%d 档城池") % int(c.tier) + ("" if st.get("holder") == null else " · 归属「%s」" % st.holder)}
	if homes.get(h) != null:
		var x: Dictionary = seats.get(h, {})
		var mine: bool = homes[h] == G.player.id
		var clan = x.get("alliance")
		var force = G.player.power.total if mine else x.get("power")
		return {"title": G.player.name if mine else str(names.get(h, "主城")), "line": "主城等级 %d%s%s" % [G.keep() if mine else int(x.get("keep", 1)), "" if force == null else " · 战力 %s" % UI.num(force), "" if clan == null or str(clan) == "" else " · %s" % clan]}
	if nodes.has(h):
		var x: Dictionary = nodes[h]
		return {"title": "%d 级%s" % [int(x.level), SITES[x.kind]], "line": "剩余 %s" % UI.num(x.left) + ("" if x.get("playerId") == null else " · %s采集中" % x.get("name", ""))}
	if camps.has(h):
		var foe: Dictionary = camps[h].get("enemy", G.cfg.map.guards[clampi(int(camps[h].level), 1, 8) - 1].enemy)
		return {"title": "%d 级%s" % [int(camps[h].level), G.find(G.cfg.war.camps, camps[h].kind).get("name", "野怪")], "line": "战力 %s · 体力 -%d" % [UI.num(foe.get("power", 0)), int(G.cfg.war.campStamina)]}
	if bosses.has(h):
		var x: Dictionary = bosses[h]
		return {"title": "世界BOSS·%s" % x.name, "line": "%d 级 · %s" % [int(x.level), "已击杀" if x.status == "killed" else "本轮已结束" if x.status != "alive" else "生命 %s / %s" % [UI.num(x.hp), UI.num(x.max)]]}
	if hunts.has(h):
		var x: Dictionary = hunts[h]
		return {"title": str(x.name), "line": "%d 级%s · 生命 %s / %s" % [int(x.level), TIERS.get(x.tier, ""), UI.num(x.hp), UI.num(x.max)]}
	if builds.has(h):
		return {"title": G.find(G.cfg.war.structures, builds[h].kind).name, "line": str(builds[h].get("allianceName", "敌盟" if builds[h].get("foe", true) else "我盟"))}
	if holds.has(h):
		return {"title": holds[h].name, "line": "%s · %d级" % [holds[h].ownerName, int(holds[h].level)]}
	return {"title": G.find(G.cfg.map.terrain, t.terrain).get("name", ""), "line": "空地" if t.terrain in ["plain", "forest"] else "不可通行" if t.terrain == "mountain" else ""}

const SITES := {"food": "农田", "wood": "林场", "stone": "石矿", "iron": "铁矿", "coin": "钱庄"}
const TIERS := {"normal": "普通", "elite": "精英", "chief": "首领"}

## 每项 [图, 字, 行动, 主次, 可用]，与 UI.acts 同一写法。
func _acts(h: Vector2i) -> Array:
	var here := {"q": h.x, "r": h.y}
	var rel := _rel(h)
	var more := ["info", "详情", _tile_panel]
	if tile(h).get("cityId") != null:
		var st: Dictionary = cities.get(h, {})
		if st.get("allianceId") != null and st.allianceId == G.player.allianceId:
			return [more, ["garrison", "驻守", func(): _march(here, "garrison"), true, not st.get("idle", false)]]
		return [more, ["attack", "攻城", _tile_panel, true], ["scout", "侦察", func(): _march(here, "scout")]]
	if homes.get(h) != null:
		var id: String = homes[h]
		if rel == "mine":
			return [["gohome", "进城", func(): main.go("city"), true], more] + _tools(here)
		var who := ["info", "名片", func(): main.panels.letters.card.open(id)]
		if rel == "ally":
			return [who, ["garrison", "协防", func(): _march(here, "garrison"), true], ["gift", "援助", func(): _aid(here, str(names.get(h, "盟友")))], more]
		return [who, ["attack", "攻城", _tile_panel, true], ["scout", "侦察", func(): _march(here, "scout")]]
	if nodes.has(h):
		var x: Dictionary = nodes[h]
		var who = x.get("playerId")
		if who == null:
			return [more, ["gather", "采集", func(): _march(here, "gather"), true]]
		var card := ["alliance", "名片", func(): main.panels.letters.card.open(who)]
		if who == G.player.id:
			return [more, ["gohome", "召回", func():
				for m in marches.values():
					if m.playerId == who and m.status == "working" and int(m.to.q) == h.x and int(m.to.r) == h.y:
						var d = await G.req("march.recall", {"marchId": m.id})
						if d != null:
							_on_push("march.update", d.march)
							_drop_menu(), true]]
		if x.get("ally", false):
			return [more, card]
		return [more, ["attack", "抢占", func(): _march(here, "gather"), true], ["scout", "侦察", func(): _march(here, "scout")], card]
	if camps.has(h):
		return [more, ["attack", "攻击", func(): _march(here, "raid"), true]]
	if bosses.has(h):
		var x: Dictionary = bosses[h]
		var page = main.panels.guild.pages.boss
		return [["info", "详情", func(): await page.open(x.id)], ["attack", "挑战", func(): await page.attack(x.id, str(x.name)), true, x.status == "alive"]]
	if hunts.has(h):
		var x: Dictionary = hunts[h]
		return [["info", "详情", func(): main.panels.guild.pages.hunt.detail(x)], ["occupy", "发起集结", func(): hunt_rally(x), true, G.player.allianceId != null]]
	if builds.has(h) or holds.has(h):
		return [["info", "详情", _tile_panel, true]]
	var out := []
	if tile(h).terrain in ["mountain", "river"]:
		return out
	out.append(["raise", "筑城", func(): estate.raise(here)])
	if main.panels.bag.fits(self, h):
		out.append(["move", "迁城", func(): main.panels.bag.preview("move_any", here), true])
	else:
		out.append(["move", "迁城", func(): estate.move(here), true])
	if G.player.allianceId != null:
		out.append(["build", "工事", func(): _raise(here)])
	return out

## 环形按钮：上方名牌，下方一圈去处；随地图一起移动。
func _menu(h: Vector2i) -> void:
	if is_instance_valid(_round):
		_round.queue_free()
	selected = h
	land.queue_redraw()
	_round_at = h
	var here := {"q": h.x, "r": h.y}
	var x := _brief(h)
	var list := _acts(h)
	if homes.get(h) != G.player.id:
		list += _tools(here)
	if list.size() > 6:
		var rest := list.slice(5)
		list = list.slice(0, 5)
		list.append(["more", "更多", func(): UI.sheet(x.title, func(b): UI.acts(b, rest, {"more": true}), 0.3)])
	var ring := Control.new()
	ring.mouse_filter = MOUSE_FILTER_IGNORE
	_round = ring
	add_child(ring)
	move_child(ring, _back.get_index())
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.skin("slab_hot", 16))
	p.mouse_filter = MOUSE_FILTER_IGNORE
	ring.add_child(p)
	var v := UI.col(p, 0)
	for l in [UI.title(x.title, 36, Color("f3dfae")), UI.label(x.line, 27, UI.TEXT) if x.line != "" else null, UI.label("%s · %s州" % [G.xy(h.x, h.y), _region(int(tile(h).region)).name], 24, UI.DIM)]:
		if l != null:
			UI.center(l)
			v.add_child(l)
	p.reset_size()
	var tall: bool = homes.get(h) != null or tile(h).cityId != null or bosses.has(h)
	var lift := 150.0 if tall else 96.0
	# 世界BOSS 立得高，名牌让到画件顶上
	if bosses.has(h):
		var art := _pic("boss_" + str(bosses[h].spot))
		if art != null:
			lift = maxf(lift, (boss_width(h) * art.get_height() / art.get_width() * 0.72 - 16) * zoom + 14)
	p.position = Vector2(-p.size.x / 2, -p.size.y - lift)
	var n := list.size()
	var gap := minf(deg_to_rad(44), PI * 1.15 / maxf(n - 1, 1))
	for i in n:
		var a: Array = list[i]
		var b := Hud.medal(a[0], a[1], func():
			if a.size() > 4 and not a[4]:
				return
			await a[2].call(), null, a.size() > 3 and a[3])
		if a.size() > 4 and not a[4]:
			b.disabled = true
			b.modulate = Color("888888")
		b.add_to_group("g_" + str(UI.GUIDE.get(a[1], a[0])))
		ring.add_child(b)
		var to := Vector2.from_angle(PI / 2 + (n - 1) * gap / 2 - i * gap) * Vector2(232, 214) - Vector2(61, 54)
		b.position = to * 0.4 - Vector2(36, 32)
		b.modulate.a = 0
		var tw := b.create_tween().set_parallel()
		tw.tween_property(b, "position", to, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(i * 0.02)
		tw.tween_property(b, "modulate:a", 1.0, 0.12).set_delay(i * 0.02)
	_follow()
	# 离屏边太近时把镜头挪开，名牌与按钮都要看得全
	var i: Vector2 = main.insets()
	var o := _screen(pos(h.x, h.y))
	var ok := o.clamp(Vector2(330, i.x + p.size.y + maxf(260, lift + 110)), Vector2(size.x - 330, size.y - i.y - 330))
	if ok != o:
		create_tween().tween_method(func(c: Vector2): cam = c, cam, cam + (o - ok) / zoom, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
