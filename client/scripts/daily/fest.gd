extends Node
## 时令：外传、演武、极境与限时活动。
var main
var tab := "tale"
var tier := 2
var foes := {} ## 三处敌军的战力，随主城而变，开页时问来

func _cfg() -> Dictionary:
	return G.cfg.fest

func _tale() -> Dictionary:
	return _cfg().tale.list[int(G.player.fest.taleAt) % _cfg().tale.list.size()]

func _trial() -> Dictionary:
	return _cfg().trial.list[int(G.player.fest.trialAt) % _cfg().trial.list.size()]

func _drill() -> Dictionary:
	return _cfg().drill.list[(int(G.player.day) - 1) % _cfg().drill.list.size()]

func _left(days: int) -> String:
	return "剩余 %d 天" % (days - (int(G.player.day) - 1) % days)

func strength(share: float) -> int:
	return clampi(roundi(G.keep() * 3.2 * share), 3, int(G.cfg.rules.levelCap))

func ready(which := "") -> bool:
	if G.player.get("fest") == null or G.keep() < int(_cfg().unlock):
		return false
	match which:
		"tale": return int(G.player.fest.tale) < 4
		"drill": return int(G.player.daily.get("drillStage", 0)) < int(_cfg().drill.entries)
		"trial": return false
		"event": return main.panels.ledger.ready("event")
	return ready("drill") or ready("event")

func open(which := "") -> void:
	if G.keep() < int(_cfg().unlock):
		UI.toast("主城 %d 级后开放" % int(_cfg().unlock))
		return
	if which != "":
		tab = which
	UI.page("活动", "p_event", func(b):
		UI.tabs(b, [["tale", "外传"], ["drill", "演武"], ["trial", "极境"], ["event", "限时"]].map(func(t): return t + [ready(t[0])]), tab, func(k): tab = k)
		match tab:
			"tale": _tales(b)
			"drill": _drills(b)
			"trial": _trials(b)
			"event": main.panels.ledger._event(b)
		pass, 0.16)
	var page := UI.top_modal()
	var d = await G.req("power.fest", {}, true)
	if d != null:
		foes = d
		if UI.top_modal() == page:
			UI.refresh_modal(true)

func _art(n: int) -> String:
	return "t_%d" % n if ResourceLoader.exists("res://art/scenes/t_%d.jpg" % n) else "story%d" % (n * 2)

## 出战：选队、开战、回看，胜后若得武将则揭晓。
func _go(heading: String, type: String, args: Dictionary, foe := 0, before := [], after := [], scene := "", boss := "") -> void:
	main.panels.pick_team(heading, func(team):
		var d = await G.req(type, args.merged({"teamId": team}))
		if d == null:
			return
		UI.close_all()
		if not before.is_empty() and Sfx.guide:
			await Story.play(main, before, scene, boss, heading)
		await main.panels.play(d.report, _spoils(d), true)
		if not after.is_empty() and d.get("first", false) and Sfx.guide and is_inside_tree():
			await Story.play(main, after, scene, boss, heading)
		_welcome(d)
		if not UI.has_modal():
			open(), {}, foe, true)

func _spoils(d: Dictionary) -> Dictionary:
	return d.rewards

func _welcome(d: Dictionary) -> void:
	if d.get("hero") != null:
		var h := G.get_cfg("heroes", d.hero.heroId)
		UI.banner(h.name, "获得新武将" if not d.hero.duplicate else "重复获得，升至 %d 星" % int(d.hero.stars) if int(d.hero.shards) == 0 else "转化为将魂 %d" % int(d.hero.shards), "reveal")

# ---- 外传 ----
func _tales(b: Node) -> void:
	var x := _tale()
	var f: Dictionary = G.player.fest
	var c: Dictionary = _cfg().tale
	var n: int = c.list.find(x) + 1
	var v := UI.card(b, UI.BRONZE)
	var pic := UI.picture("res://art/scenes/%s.jpg" % _art(n), Vector2(0, 430))
	# 景在画的上半，下半多为留白
	var view := AtlasTexture.new()
	view.atlas = pic.texture
	var full: Vector2 = view.atlas.get_size()
	view.region = Rect2(0, full.y * 0.08, full.x, full.x * 0.46)
	pic.texture = view
	v.add_child(pic)
	var h := UI.row(v)
	h.add_child(UI.title(x.name, 52, Color("f3dfae")))
	UI.spacer(h)
	h.add_child(UI.label(_left(int(c.days)), 30, UI.BRONZE))
	v.add_child(UI.label(x.intro, 31, UI.TEXT, true))
	for i in x.stages.size():
		var s: Dictionary = x.stages[i]
		var open_: bool = i <= int(f.tale)
		var won: bool = i < int(f.tale)
		var r := UI.row(UI.card(b, UI.BRONZE if open_ and not won else UI.EDGE), 18)
		r.add_child(UI.face(s.heroIds[0], Vector2(140, 158)))
		var w := UI.col(r, 4)
		w.add_child(UI.title(s.name, 38, Color("f3dfae") if open_ else UI.DIM))
		w.add_child(UI.label("敌军 %d 级   奖励%s ×%d" % [strength(s.share), x.relic, int(s.drop)], 28, UI.DIM, true))
		var foe := int(foes.tale[i]) if foes.has("tale") else 0
		if open_ and foe:
			var line := UI.row(w, 14)
			line.add_child(Power.chip(foe, 28))
			if not Power.best(true).is_empty():
				line.add_child(Power.seal(Power.best(true).n, foe, 28))
		if won:
			var k := UI.button("扫荡", func():
				var d = await G.req("fest.tale", {"stage": i + 1})
				if d != null:
					UI.reward_toast(d.rewards)
					UI.toast("获得%s ×%d" % [x.relic, int(d.relics)]))
			r.add_child(k)
		r.add_child(UI.button("再次挑战" if won else "挑战" if open_ else "未至", func(): _go(s.name, "fest.tale", {"stage": i + 1}, foe, [] if won else s.before, s.after, _art(n), s.heroIds[0]), not won, open_))
	b.add_child(UI.label("每次挑战消耗体力 %d，无战损。敌军强度随主城等级提升。" % int(c.stamina), 28, UI.DIM, true))
	var top := UI.row(b)
	top.add_child(UI.title("兑换商店", 42))
	UI.spacer(top)
	top.add_child(UI.label("%s %d" % [x.relic, int(f.relics)], 32, UI.BRONZE))
	var g := UI.grid(b, 2, 12)
	for w in c.wares:
		var had := int(f.bought.get(w.id, 0))
		var k := UI.card(g)
		if w.hero:
			var r := UI.row(k, 12)
			r.add_child(UI.face(x.hero, Vector2(96, 108)))
			r.add_child(UI.label(G.get_cfg("heroes", x.hero).name, 32, UI.QUALITY[G.get_cfg("heroes", x.hero).quality].lightened(0.2)))
		else:
			k.add_child(UI.amounts(w.gives))
		k.add_child(UI.label("剩余 %d 次" % (int(w.limit) - had), 26, UI.DIM))
		k.add_child(UI.button("%d 兑换" % int(w.cost), func():
			var d = await G.req("fest.buy", {"wareId": w.id})
			if d != null:
				UI.reward_toast(d.rewards)
				_welcome(d), true, had < int(w.limit) and int(f.relics) >= int(w.cost)))

# ---- 演武 ----
func _drills(b: Node) -> void:
	var c: Dictionary = _cfg().drill
	var x := _drill()
	var left := int(c.entries) - int(G.player.daily.get("drillStage", 0))
	var v := UI.card(b, UI.BRONZE)
	var h := UI.row(v)
	h.add_child(UI.title(x.name, 52, Color("f3dfae")))
	UI.spacer(h)
	h.add_child(UI.label("今日剩余 %d 次" % left, 30, UI.BRONZE if left else UI.DIM))
	v.add_child(UI.label(x.note, 31, UI.TEXT, true))
	var faces := UI.row(v, 16)
	for id in x.heroIds:
		faces.add_child(UI.hero_card(id, Vector2(230, 320)))
	UI.tabs(v, range(1, 4).map(func(i): return [str(i), ["初级", "中级", "上阵"][i - 1]]), str(tier), func(k): tier = int(k))
	v.add_child(UI.label("敌军 %d 级，不消耗体力，无战损。战败不扣除次数。" % strength(c.shares[tier - 1]), 28, UI.DIM, true))
	var foe := int(foes.drill[tier - 1]) if foes.has("drill") else 0
	Power.facing(v, foe, true)
	var gain := {}
	for k in x.gives:
		gain[k] = maxi(1, roundi(float(x.gives[k]) * G.keep() * float(c.times[tier - 1])))
	v.add_child(UI.amounts(gain))
	var a := UI.row(UI.dock(b))
	if int(G.player.fest.drill.get(x.id, 0)) >= tier:
		a.add_child(UI.button("扫荡", func():
			var d = await G.req("fest.drill", {"tier": tier})
			if d != null:
				UI.reward_toast(d.rewards), false, left > 0))
	a.add_child(UI.wide(UI.button("点将迎战", func(): _go(x.name, "fest.drill", {"tier": tier}, foe), true, left > 0)))
	b.add_child(UI.title("七日轮换", 42))
	var at: int = (int(G.player.day) - 1) % c.list.size()
	var g := UI.grid(b, 4, 10)
	for i in c.list.size():
		var y: Dictionary = c.list[(at + i) % c.list.size()]
		g.add_child(UI.cell("res://art/icons/%s.png" % y.gives.keys()[0], "今日" if i == 0 else "明日" if i == 1 else "%d 日后" % i, Vector2(0, 178), i == 0, "", func(): UI.toast(y.note)))

# ---- 极境 ----
func _trials(b: Node) -> void:
	var c: Dictionary = _cfg().trial
	var x := _trial()
	var at := int(G.player.fest.trial)
	var v := UI.card(b, UI.BRONZE)
	var h := UI.row(v, 24)
	h.add_child(UI.hero_card(x.hero, Vector2(330, 466)))
	var w := UI.col(h, 10)
	w.add_child(UI.label(_left(int(c.days)), 30, UI.BRONZE))
	w.add_child(UI.title("%d / %d 阶" % [at, int(c.rungs)], 52, Color("f3dfae")))
	w.add_child(UI.label(x.note, 30, UI.TEXT, true))
	var near: Array = c.gift.filter(func(r): return int(r) > at)
	if not near.is_empty():
		w.add_child(UI.label("通关第 %d 阶可获得%s；已拥有则升1星。" % [int(near[0]), G.get_cfg("heroes", x.hero).name], 28, UI.GREEN.lightened(0.2), true))
	if at >= int(c.rungs):
		w.add_child(UI.label("本期已通关", 32, UI.GREEN.lightened(0.2)))
	else:
		v.add_child(UI.label("第 %d 阶   敌军 %d 级   消耗体力 %d，无战损" % [at + 1, roundi(float(c.base) + (at + 1) * float(c.step)), int(c.stamina)], 28, UI.DIM, true))
		var foe := int(foes.get("trial", 0))
		Power.facing(v, foe, true)
		v.add_child(UI.amounts(c.reward[at]))
		var go := UI.button("挑战", func(): _go("第 %d 阶" % (at + 1), "fest.trial", {}, foe), true)
		go.custom_minimum_size.y = 108
		UI.dock(b).add_child(go)
	var g := UI.grid(b, 5, 8)
	for i in c.reward.size():
		var r: Dictionary = c.reward[i]
		var gift: bool = c.gift.any(func(n): return int(n) == i + 1)
		var art: String = r.keys()[0]
		var cell := UI.cell("res://art/heroes/%s.jpg" % x.hero if gift else "res://art/icons/%s.png" % art, "%d阶" % (i + 1), Vector2(0, 164), i == at, "成" if i < at else "", func(): UI.toast("、".join(r.keys().map(func(k): return "%s ×%s" % [UI.nm(k), UI.num(r[k])]))))
		if gift:
			cell.get_child(0).texture = UI.portrait(x.hero, Vector2(100, 100), 0.6)
		cell.modulate = Color(0.6, 0.58, 0.55) if i < at else Color.WHITE
		g.add_child(cell)
	b.add_child(UI.title("后来者", 42))
	var row := UI.row(b, 12)
	for i in range(1, 6):
		var y: Dictionary = c.list[(int(G.player.fest.trialAt) + i) % c.list.size()]
		var col := UI.col(row, 4)
		col.add_child(UI.face(y.hero, Vector2(150, 170)))
		var l := UI.label(G.get_cfg("heroes", y.hero).name, 26, UI.DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(UI.fit(l, 170))
