extends Node
## 各类弹窗面板。

var main
var members := {}
var armory
var guild
var expedition
var ledger
const NUMERALS := ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十", "十一", "十二", "十三", "十四", "十五", "十六"]
const BLURB := {"keep": "号令所出。主城等级决定其他建筑与武将的上限。", "farm": "引渠灌田，供养军民。", "forest": "依山取材，营造所需。", "quarry": "开山采石，筑城之本。", "mine": "掘矿炼铁，甲兵所系。", "store": "囤积物资，库满则产出停止。", "houses": "百姓安居，赋税自来。", "barracks": "招募操练士卒。", "drill": "扩充编队与统御。", "hall": "访求四方贤才。", "academy": "钻研农工与兵法。", "forge": "锻造兵器甲胄。", "clinic": "救治伤兵，重返行伍。", "wall": "加固城防，抵御来犯。", "embassy": "联络诸城，共结同盟。"}
const EFFECTS := {"landCap": "领地上限", "unitCap": "单将带兵", "capacity": "仓储上限", "trainRate": "每秒征兵", "reserveCap": "兵员上限", "teams": "编队数", "command": "单队统御", "drawXp": "每次招募附赠阅历", "researchBonus": "研究提速%", "forgeBonus": "锻造省费%", "healRate": "每秒治疗", "defense": "城防%", "members": "同盟人数"}
func chapter(q: Dictionary) -> void:
	UI.modal("第%s章 · %s" % [NUMERALS[int(q.chapter) - 1], q.chapterName], func(b):
		b.add_child(UI.label(G.cfg.questChapters[int(q.chapter) - 1].intro, 38, UI.TEXT, true))
		var todo := PackedStringArray()
		for x in G.cfg.quests:
			if x.chapter == q.chapter:
				todo.append("· " + x.name)
		b.add_child(UI.label("\n".join(todo), 30, UI.DIM, true))
		b.add_child(UI.button("知道了", UI.close_modal, true)), 0.5)

# ---- 建筑 ----
## 建筑小景：取自城池画的对应位置，与城内所见一致。
func _view(id: String) -> TextureRect:
	var t := AtlasTexture.new()
	var look: int = preload("res://scripts/city.gd").look(int(G.player.buildings[id]))
	t.atlas = UI.tex("res://art/scenes/%s.jpg" % ["city_low", "city", "city_high"][look])
	var full := t.atlas.get_size()
	var s := Vector2(290, 290)
	var at: Vector2 = preload("res://scripts/city.gd").SPOTS[id] * full - Vector2(s.x / 2, s.y * 0.62)
	t.region = Rect2(at.clamp(Vector2.ZERO, full - s), s)
	var p := UI.picture("", Vector2(300, 300))
	p.texture = t
	return p

func building(id: String) -> void:
	var c := G.get_cfg("buildings", id)
	if G.keep() < int(c.unlock):
		UI.toast("%s需主城 %d 级" % [c.name, int(c.unlock)])
		return
	UI.modal(c.name, func(b):
		var lv := int(G.player.buildings[id])
		var h := UI.row(b)
		h.add_child(_view(id))
		var v := UI.col(h)
		v.add_child(UI.label("%d 级" % lv, 40, UI.BRONZE))
		v.add_child(UI.label(BLURB[id], 30, UI.DIM, true))
		if lv < 10:
			v.add_child(UI.label("%d 级时焕然一新" % (3 if lv < 3 else 10), 26, UI.BRONZE))
		var now_e: Dictionary = c.levels[lv - 1].effect
		var open := {"hall": func(): main.go("recruit"), "barracks": barracks, "academy": academy, "forge": forge, "clinic": barracks, "embassy": alliance, "drill": func():
			await main.go("heroes")
			main.screen.show_teams()}
		if lv >= c.levels.size():
			b.add_child(UI.label("已达最高等级", 32))
		else:
			var n: Dictionary = c.levels[lv]
			for k in now_e:
				b.add_child(UI.label("%s  %s → %s" % [EFFECTS.get(k, "%s时产" % UI.nm(k)), UI.num(now_e[k]), UI.num(n.effect[k])], 32))
			var job := {}
			var busy := 0
			for j in G.player.queues:
				if j.kind == "build":
					busy += 1
					if j.target == id:
						job = j
			if not job.is_empty():
				b.add_child(UI.countdown(job.start, job.end, "扩建中  "))
				var r := UI.row(b)
				r.add_child(UI.button("加速 1 分钟（%d）" % G.have("speedups"), func(): await G.req("city.speedup", {"queueId": job.id}), true, G.have("speedups") > 0))
				r.add_child(UI.button("取消", func(): await G.req("city.cancel", {"queueId": job.id})))
			else:
				b.add_child(UI.label("所需物资", 28, UI.BRONZE))
				b.add_child(UI.amounts(n.cost, true))
				b.add_child(UI.label("工期 %s" % UI.duration(n.seconds * 1000.0 / G.season.get("timeScale", 1)), 28, UI.DIM))
				var why := ""
				if id != "keep" and G.keep() < lv + 1:
					why = "需先将主城升至 %d 级" % (lv + 1)
				elif busy >= int(G.cfg.rules.queues):
					why = "两支工队都在忙碌"
				elif not UI.affordable(n.cost):
					why = "物资不足"
				if why != "":
					b.add_child(UI.label(why, 28, Color("d2705c")))
				b.add_child(UI.button("升至 %d 级" % (lv + 1), func():
					if await G.req("city.upgrade", {"building": id}) != null:
						UI.close_all(), true, why == ""))
		if open.has(id):
			b.add_child(UI.button("进入%s" % c.name, func():
				UI.close_all()
				open[id].call())), 0.6)

func barracks() -> void:
	if G.keep() < 4:
		UI.toast("主城 4 级后可征兵。此前收取物资时会自动补充少量乡勇")
		return
	var pick := {"id": "shield"}
	UI.page("兵营", "barracks", func(b):
		var p := G.player
		var e := G.effect("barracks")
		var total := 0
		var hurt := 0
		for k in p.troops:
			total += int(p.troops[k]) + int(p.wounded[k])
			hurt += int(p.wounded[k])
		var head := UI.row(b)
		head.add_child(UI.label("兵员 %s / %s" % [UI.num(total), UI.num(e.reserveCap)], 32))
		var full := UI.bar(total, e.reserveCap, 22)
		full.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(full)
		head.add_child(UI.label("每秒征 %d" % int(e.trainRate), 28, UI.DIM))
		var training := false
		var pending := 0
		for j in p.queues:
			if j.kind in ["train", "heal"]:
				pending += int(j.count)
				training = training or j.kind == "train"
				b.add_child(UI.countdown(j.start, j.end, "%s %s %d  " % ["征募" if j.kind == "train" else "疗伤", G.get_cfg("troops", j.target).name, int(j.count)]))
		var g := UI.grid(b, 4)
		for t in G.cfg.troops:
			g.add_child(UI.cell("res://art/troops/%s.png" % t.id, "%s %s" % [t.name, UI.num(p.troops[t.id])], Vector2(0, 300), pick.id == t.id, "", func():
				pick.id = t.id
				UI.refresh_modal(true)))
		var t := G.get_cfg("troops", pick.id)
		var v := UI.card(b, UI.BRONZE)
		var h := UI.row(v)
		h.add_child(UI.title(t.name, 48, Color("f3dfae")))
		UI.spacer(h)
		h.add_child(UI.label("伤兵 %s" % UI.num(p.wounded[t.id]), 28, Color("d2705c") if int(p.wounded[t.id]) else UI.DIM))
		v.add_child(UI.label("克制%s，伤害 +%d%%。被%s所克。" % [G.get_cfg("troops", t.counter).name, int(t.bonus), G.cfg.troops.filter(func(x): return x.counter == t.id)[0].name], 28, UI.DIM, true))
		var most := int(e.reserveCap) - total - pending
		for k in t.cost:
			most = mini(most, G.have(k) / int(t.cost[k]))
		most = maxi(most, 0)
		var cost := {}
		for k in t.cost:
			cost[k] = int(t.cost[k]) * 100
		v.add_child(UI.label("每征百人", 26, UI.BRONZE))
		v.add_child(UI.amounts(cost, true))
		var r := UI.row(v)
		for n in [100, 500, most]:
			var bt := UI.button("征 %d" % n if n != most else "最多 %d" % n, func(): await G.req("troop.train", {"troop": t.id, "count": n}), n == most, not training and n > 0 and n <= most)
			bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r.add_child(bt)
		b.add_child(UI.button("医馆 · 治疗全部伤兵（粮食 %d）" % (hurt * int(G.cfg.rules.healFood)), func(): await G.req("troop.heal"), true, hurt > 0)))

func academy() -> void:
	if G.keep() < 4:
		UI.toast("书院需主城 4 级")
		return
	var pick := {"id": ""}
	UI.page("书院", "academy", func(b):
		var busy := false
		for j in G.player.queues:
			if j.kind == "research":
				busy = true
				b.add_child(UI.countdown(j.start, j.end, "研习 %s  " % G.get_cfg("techs", j.target).name))
		var level := int(G.player.buildings.academy)
		if pick.id == "" or pick.id in G.player.techs:
			pick.id = G.cfg.techs[0].id
			for t in G.cfg.techs:
				if not t.id in G.player.techs:
					pick.id = t.id
					break
		var t := G.get_cfg("techs", pick.id)
		var done: bool = t.id in G.player.techs
		var open: bool = level >= int(t.level)
		var h := UI.row(UI.card(b, UI.BRONZE), 24)
		h.add_child(UI.art("res://art/techs/%s.png" % t.icon, 190))
		var v := UI.col(h, 8)
		v.add_child(UI.title(t.name, 44, Color("f3dfae")))
		v.add_child(UI.label("%s +%d%%" % [EFFECTS.get(t.stat, UI.nm(t.stat)), int(t.bonus)], 32, UI.BRONZE))
		if not done:
			v.add_child(UI.amounts(t.cost, true))
			v.add_child(UI.label("工期 %s" % UI.duration(t.seconds * 100000.0 / (100 + int(G.effect("academy").researchBonus)) / G.season.get("timeScale", 1)), 26, UI.DIM))
		h.add_child(UI.button("已通晓" if done else "研习" if open else "书院%d级" % int(t.level), func(): await G.req("tech.research", {"techId": t.id}), true, open and not done and not busy and UI.affordable(t.cost)))
		b.add_child(UI.label("书院 %d 级，已通晓 %d / %d 项。自上而下，由浅入深。" % [level, G.player.techs.size(), G.cfg.techs.size()], 28, UI.DIM))
		var g := UI.grid(b, 6, 8)
		for x in G.cfg.techs:
			var got: bool = x.id in G.player.techs
			g.add_child(UI.cell("res://art/techs/%s.png" % x.icon, x.name, Vector2(0, 196), x.id == pick.id, "成" if got else "" if level >= int(x.level) else "locked", func():
				pick.id = x.id
				UI.refresh_modal(true))))

func forge() -> void:
	armory.open("make")

# ---- 武将 ----
func hero(id: String) -> void:
	var c := G.get_cfg("heroes", id)
	var page := UI.modal(c.name, func(b):
		var own: bool = G.player.heroes.has(id)
		var h: Dictionary = G.player.heroes.get(id, {})
		b.add_child(UI.label("%s  %s  统御 %d" % [G.rank(c.quality), G.get_cfg("troops", c.troop).name, int(c.command)], 32, UI.QUALITY[c.quality]))
		var r := UI.row(b)
		for k in UI.STATS:
			var grow := 0
			if own:
				grow = 2 * (int(h.level) - 1) + mini(int(h.stars), int(G.season.starCap)) * 6 + mini(int(h.cultivation), int(G.season.cultivationCap))
			var l := UI.label("%s\n%d" % [UI.nm(k), int(c[k]) + grow], 30)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			r.add_child(l)
		_skill(b, c.tacticId, "专属战法", own)
		for x in G.cfg.bonds:
			if id in x.heroIds:
				b.add_child(UI.label("羁绊「%s」：%s 中任意 %d 人同队，%s +%d%%" % [x.name, "、".join(x.heroIds.map(func(i): return G.get_cfg("heroes", i).name)), int(x.need), UI.nm(x.stat), int(x.bonus)], 26, UI.DIM, true))
		var tale := UI.card(b)
		tale.add_child(UI.label("“%s”" % c.line, 32, UI.BRONZE, true))
		tale.add_child(UI.label(c.bio, 28, UI.DIM, true))
		if own:
			b.add_child(UI.button("重看海报", func():
				var p := Poster.new()
				p.hero = id
				p.z_index = 60
				main.add_child(p)
				p.run()))
		if not own:
			b.add_child(UI.label("可在招贤馆结识", 28, UI.DIM))
			return
		var top: int = mini(int(G.cfg.rules.levelCap), G.keep() * 5)
		var cost := int(h.level) * int(G.cfg.rules.levelXp)
		_grow(b, "等级 %d / %d" % [int(h.level), top], "赛季内有效。耗阅历 %d（有 %s）" % [cost, UI.num(G.have("xp"))], "升级", "hero.levelup", id, int(h.level) < top and G.have("xp") >= cost)
		var n := int(h.stars) + 1
		var shards := int(G.cfg.rules.starShards) * n
		_grow(b, "%s 星级" % ("★".repeat(int(h.stars)) + "☆".repeat(5 - int(h.stars))), "再次招到即升一星，也可耗将魂 %d（有 %d）。本季生效上限 %d 星" % [shards, G.have("shards"), int(G.season.starCap)], "升星", "hero.starup", id, int(h.stars) < 5 and G.have("shards") >= shards)
		var el := int(G.cfg.rules.cultivationElixir) + int(h.cultivation)
		_grow(b, "修为 %d" % int(h.cultivation), "长期养成，跨赛季保留。耗砺心丹 %d（有 %d）。本季生效上限 %d" % [el, G.have("elixir"), int(G.season.cultivationCap)], "修行", "hero.cultivate", id, G.have("elixir") >= el)
		_road(b, id, h)
		if G.keep() >= 4:
			b.add_child(UI.title("战法", 38))
			for i in 2:
				if i < h.skills.size():
					_skill(b, h.skills[i], "研习战法", true)
				if i <= h.skills.size():
					b.add_child(UI.button("更换第%d战法" % (i + 1) if i < h.skills.size() else "学习战法", func(): _learn(id, i)))
		if G.keep() >= 5:
			b.add_child(UI.title("装备", 38))
			var g := UI.grid(b, 4)
			for at in 4:
				var x := G.gear(h.equipment[at])
				if x.is_empty():
					g.add_child(UI.cell("res://art/gear/%s.png" % ["gear1", "gear3", "gear17", "gear27"][at], G.cfg.gear.slots[at], Vector2(0, 224), false, "locked", func(): armory.equip(id, at)))
				else:
					g.add_child(armory.tile(x, func(): armory.equip(id, at))), 0.86)
	_portrait_page(page, c)

## 武将页不用弹窗构图：立绘铺满，名字竖排压角，信息从下方墨层升起。
func _portrait_page(page: ColorRect, c: Dictionary) -> void:
	page.set_meta("fit", false)
	page.color = Color(0.04, 0.03, 0.022, 1)
	var pic := UI.picture("res://art/heroes/%s.jpg" % c.id, Vector2.ZERO)
	pic.anchor_right = 1
	pic.anchor_bottom = 0.72
	pic.material = ShaderMaterial.new()
	pic.material.shader = load("res://shaders/breathe.gdshader")
	page.add_child(pic)
	page.move_child(pic, 0)
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.colors = [Color(0.04, 0.03, 0.022, 0), Color(0.04, 0.03, 0.022, 1)]
	g.offsets = [0.0, 0.62]
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_to = Vector2(0, 1)
	shade.texture = gt
	shade.anchor_top = 0.3
	shade.anchor_right = 1
	shade.anchor_bottom = 0.73
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(shade)
	page.move_child(shade, 1)
	var nm := UI.vertical(c.name, 96 if c.name.length() < 5 else 62, Color("f3dfae"))
	nm.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.8))
	nm.add_theme_constant_override("outline_size", 14)
	nm.position = Vector2(48, 150)
	page.add_child(nm)
	var seal := UI.icon("quality", 92)
	seal.get_child(0).text = c.quality
	seal.modulate = UI.QUALITY[c.quality].lightened(0.1)
	seal.position = Vector2(48, 48)
	page.add_child(seal)
	var panel: Control = page.get_child(2)
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	panel.anchor_top = 0.46
	panel.anchor_bottom = 0.985
	panel.get_child(0).get_child(0).get_child(0).visible = false

func _grow(b: Node, head: String, desc: String, act: String, type: String, id: String, ok: bool) -> void:
	var r := UI.row(UI.card(b))
	var v := UI.col(r, 4)
	v.add_child(UI.label(head, 34))
	v.add_child(UI.label(desc, 26, UI.DIM, true))
	r.add_child(UI.button(act, func(): await G.req(type, {"heroId": id}), true, ok))

## 将路：每五级得一点，三条路各五层。
func _road(b: Node, id: String, h: Dictionary) -> void:
	var used := 0
	for k in h.talents:
		used += int(h.talents[k])
	var left := int(h.level) / int(G.cfg.rules.talentEvery) - used
	var top := UI.row(b)
	top.add_child(UI.title("将路", 38))
	top.add_child(UI.label("可用 %d 点" % left, 28, UI.BRONZE if left else UI.DIM))
	UI.spacer(top)
	if used:
		top.add_child(UI.button("重走", func(): await G.req("hero.retalent", {"heroId": id})))
	for t in G.cfg.talents:
		var at := int(h.talents.get(t.id, 0))
		var r := UI.row(UI.card(b), 12)
		r.add_child(UI.title(t.name, 34, UI.BRONZE))
		var v := UI.col(r, 4)
		var pips := UI.row(v, 6)
		for i in t.nodes.size():
			pips.add_child(UI.art("res://art/orn/%s.png" % ("star" if i < at else "star_off"), 40))
		if at < t.nodes.size():
			var n: Dictionary = t.nodes[at]
			v.add_child(UI.label("下一层  %s %s%d" % [UI.nm(n.stat), "+" if n.stat != "reduce" else "-", int(n.value)] + ("" if n.stat == "morale" else "%"), 26, UI.DIM))
		else:
			v.add_child(UI.label("此路已通", 26, UI.GREEN))
		r.add_child(UI.button("点亮", func():
			if await G.req("hero.talent", {"heroId": id, "talentId": t.id}) != null:
				Sfx.play("reveal", 0.05), true, left > 0 and at < t.nodes.size()))

func _skill(b: Node, id: String, tag: String, up: bool) -> void:
	var t := G.get_cfg("tactics", id)
	var lv := int(G.player.tactics.get(id, 1))
	var r := UI.row(UI.card(b))
	var v := UI.col(r, 4)
	v.add_child(UI.label("%s · %s  %d级" % [tag, t.name, lv], 32, UI.QUALITY[t.grade].lightened(0.2)))
	v.add_child(UI.label(t.description + "每级强度 +%d%%。" % int(t.growth), 26, UI.DIM, true))
	if up and G.keep() >= 4 and lv < int(t.maxLevel):
		var m := lv * int(G.cfg.rules.upgradeManual)
		var coin := lv * int(G.cfg.rules.upgradeCoin)
		v.add_child(UI.amounts({"manual": m, "coin": coin}, true))
		r.add_child(UI.button("精研", func(): await G.req("tactic.upgrade", {"tacticId": id}), false, G.have("manual") >= m and G.have("coin") >= coin))

const MODES := {"active": "主动", "open": "开阵", "follow": "追击", "riposte": "反击"}

## 战法图鉴；给出武将与栏位时即为研习。未悟得者写明出处。
func _learn(id := "", slot := 0) -> void:
	var s := {"mode": "all"}
	UI.modal("研习战法" if id != "" else "战法图鉴", func(b):
		if id != "":
			b.add_child(UI.label("学习消耗兵书残页 %d（有 %d）" % [int(G.cfg.rules.learnManual), G.have("manual")], 28, UI.DIM))
		UI.tabs(b, [["all", "全部"], ["active", "主动"], ["open", "开阵"], ["follow", "追击"], ["riposte", "反击"]], s.mode, func(k): s.mode = k)
		var list: Array = G.cfg.tactics.filter(func(t): return not t.exclusive and (s.mode == "all" or t.mode == s.mode))
		var known := list.filter(func(t): return t.id in G.player.library)
		b.add_child(UI.label("已悟得 %d / %d" % [known.size(), list.size()], 28, UI.BRONZE))
		var worth := func(t): return ["良", "优", "绝"].find(t.grade)
		known.sort_custom(func(x, y): return worth.call(x) > worth.call(y))
		for t in known + list.filter(func(t): return not t.id in G.player.library):
			var has: bool = t.id in G.player.library
			var r := UI.row(UI.card(b))
			var v := UI.col(r, 4)
			v.add_child(UI.label("%s   %s" % [t.name, MODES[t.mode]], 32, UI.QUALITY[t.grade].lightened(0.2) if has else UI.DIM))
			v.add_child(UI.label(t.description, 26, UI.DIM, true))
			if not has:
				v.add_child(UI.label(_source(t.source), 26, UI.BRONZE))
			if id != "" and has:
				var used: bool = t.id in G.player.heroes[id].skills
				r.add_child(UI.button("已研习" if used else "学习", func():
					if await G.req("tactic.learn", {"heroId": id, "slot": slot, "tacticId": t.id}) != null:
						UI.close_modal(), true, not used and G.have("manual") >= int(G.cfg.rules.learnManual))), 0.88)

func _source(x: String) -> String:
	if x == "shop":
		return "出处：同盟军需"
	if x == "arena":
		return "出处：擂台兑换"
	var n := int(x.substr(1))
	match x.left(1):
		"s": return "出处：战役「%s」" % G.cfg.campaign[n - 1].name
		"l": return "出处：名战「%s」" % G.cfg.legends[n - 1].name
	return "出处：百战台第 %d 层" % n

func bonds() -> void:
	UI.modal("羁绊图鉴", func(b):
		for x in G.cfg.bonds:
			var have: int = x.heroIds.filter(func(i): return G.player.heroes.has(i)).size()
			var v := UI.card(b, UI.BRONZE if have >= int(x.need) else UI.EDGE)
			v.add_child(UI.label("%s   任意 %d 人同队，%s +%d%%" % [x.name, int(x.need), UI.nm(x.stat), int(x.bonus)], 30, UI.BRONZE if have >= int(x.need) else UI.TEXT, true))
			var f := HFlowContainer.new()
			f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.add_child(f)
			for i in x.heroIds:
				var c := UI.face(i, Vector2(96, 108))
				c.modulate = Color.WHITE if G.player.heroes.has(i) else Color(0.4, 0.38, 0.36)
				f.add_child(c), 0.88)

# ---- 编队 ----
func team(id: String) -> void:
	var t: Dictionary = G.player.teams.get(id, {})
	var s := {"ids": t.get("heroIds", []).duplicate(), "f": t.get("formation", "wedge")}
	UI.modal("编成第%s队" % id, func(b):
		var limit := int(G.effect("drill").command)
		var used := 0
		var r := UI.row(b)
		for i in 3:
			var v := UI.col(r, 6)
			if i < s.ids.size():
				var c := G.get_cfg("heroes", s.ids[i])
				used += int(c.command)
				v.add_child(UI.hero_card(s.ids[i], Vector2(252, 356), "主将" if i == 0 else ""))
				v.add_child(UI.label("%s · %s" % [c.name, G.get_cfg("troops", c.troop).name], 25))
				v.add_child(UI.button("撤下", func():
					s.ids.remove_at(i)
					UI.refresh_modal(true)))
			else:
				var e := Panel.new()
				e.custom_minimum_size = Vector2(252, 356)
				e.add_theme_stylebox_override("panel", UI.skin("tab"))
				v.add_child(e)
		b.add_child(UI.label("统御 %d / %d" % [used, limit], 30, UI.TEXT if used <= limit else Color("d2705c")))
		for x in G.cfg.bonds:
			if s.ids.filter(func(i): return i in x.heroIds).size() >= int(x.need):
				b.add_child(UI.label("羁绊「%s」已成：全队%s +%d%%" % [x.name, UI.nm(x.stat), int(x.bonus)], 28, UI.GREEN))
		var fr := UI.row(b, 8)
		for f in G.cfg.formations:
			var fb := UI.button("%s\n%s+%d%%" % [f.name, UI.nm(f.stat), int(f.bonus)], func():
				s.f = f.id
				UI.refresh_modal(true), s.f == f.id)
			fb.add_theme_font_size_override("font_size", 27)
			fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			fr.add_child(fb)
		var a := UI.row(b)
		a.add_child(UI.button("一键上阵", func():
			s.ids = _best(id, limit)
			UI.refresh_modal(true)))
		a.add_child(UI.button("保存编队", func():
			if await G.save_team(id, s.ids, s.f):
				UI.close_modal(), true, s.ids.size() == 3 and used <= limit))
		b.add_child(UI.label("点选武将上阵", 28, UI.DIM))
		var g := GridContainer.new()
		g.columns = 3
		b.add_child(g)
		for hid in G.sorted_heroes():
			var other := G.hero_team(hid)
			if hid in s.ids or (other != "" and other != id):
				continue
			var tile = preload("res://scripts/heroes.gd").hero_tile(hid, func():
				if s.ids.size() < 3:
					s.ids.append(hid)
					UI.refresh_modal(true), Vector2(276, 398))
			g.add_child(tile), 0.9)

func _best(id: String, limit: int) -> Array:
	var pool := G.sorted_heroes().filter(func(h): return G.hero_team(h) in ["", id])
	var best := []
	var score := -1
	for i in pool.size():
		for j in range(i + 1, pool.size()):
			for k in range(j + 1, pool.size()):
				var x := [pool[i], pool[j], pool[k]]
				var cost := 0
				var v := 0
				for h in x:
					cost += int(G.get_cfg("heroes", h).command)
					v += G.hero_power(h)
				if cost <= limit and v > score:
					score = v
					best = x
	return best

## bases 为真时可另选要塞出兵，action 收到（队伍，出发地）。
func pick_team(heading: String, action: Callable, bases := false) -> void:
	var s := {"from": null}
	var forts := []
	if bases and G.player.allianceId != null:
		var d = await G.req("war.info", {}, true)
		if d != null:
			forts = d.builds.filter(func(x): return x.kind == "fort" and not x.end)
	UI.modal(heading, func(b):
		if forts.size():
			var list := [["", "主城"]]
			for f in forts:
				list.append(["%d,%d" % [int(f.q), int(f.r)], "要塞（%d，%d）" % [int(f.q), int(f.r)]])
			UI.tabs(b, list, "" if s.from == null else "%d,%d" % [int(s.from.q), int(s.from.r)], func(k): s.from = null if k == "" else {"q": int(k.get_slice(",", 0)), "r": int(k.get_slice(",", 1))})
		if G.player.teams.is_empty():
			b.add_child(UI.label("尚未编成队伍。", 32, UI.DIM))
			b.add_child(UI.button("前往编队", func(): team("1"), true))
			return
		for t in G.player.teams.values():
			var v := UI.card(b)
			var r := UI.row(v)
			for i in 3:
				var c := UI.col(r, 2)
				c.add_child(UI.hero_card(t.heroIds[i], Vector2(190, 268)))
				c.add_child(UI.label(str(int(t.troops[i])), 25, UI.DIM))
			r.add_child(UI.button("第%s队\n出征" % t.teamId, func(): await action.callv([t.teamId, s.from] if bases else [t.teamId]), true))
		b.add_child(UI.label("出征前会自动补满兵员。", 26, UI.DIM)), 0.55)

## 播放战报，至玩家返回为止。drill 为演武，不计伤亡。
func play(report: Dictionary, rewards = {}, drill := false) -> void:
	var w := G.Waiter.new()
	var b = preload("res://scripts/battle.gd").new()
	b.report = report
	b.rewards = rewards if rewards != null else {}
	b.drill = drill
	b.finish = func(): w.done.emit(null)
	main.add_child(b)
	await w.done

func daily_ready() -> bool:
	return ledger.any_ready()

func daily() -> void:
	ledger.open()

## 天下大事：结盟、宣战、破城，全区可见。
func chronicle() -> void:
	var d = await G.req("chronicle.list")
	if d == null:
		return
	UI.page("天下大事", "council", func(b):
		if d.rows.is_empty():
			b.add_child(UI.label("四方无事。", 32, UI.DIM))
		for x in d.rows:
			var v := UI.card(b)
			v.add_child(UI.label(x.text, 31, UI.TEXT, true))
			v.add_child(UI.label(_when(x.at), 25, UI.DIM)), 0.24)

func mail() -> void:
	UI.page("邮件", "desk", func(b):
		if G.player.mail.is_empty():
			b.add_child(UI.label("暂无来信", 30, UI.DIM))
		for m in G.player.mail.slice(0, 50):
			var h := UI.row(UI.card(b, UI.EDGE if m.read else UI.BRONZE), 18)
			var letter := UI.art("res://art/techs/letter.png", 96)
			letter.self_modulate = Color(0.55, 0.52, 0.5) if m.read else Color.WHITE
			h.add_child(letter)
			var v := UI.col(h, 8)
			v.add_child(UI.label(m.title, 34))
			v.add_child(UI.label(m.text, 28, UI.DIM, true))
			if m.rewards.size():
				v.add_child(UI.amounts(m.rewards))
			if m.rewards.size() and not m.claimed:
				v.add_child(UI.button("领取附件", func():
					var d = await G.req("mail.claim", {"mailId": m.id})
					if d != null:
						UI.reward_toast(m.rewards), true))
			elif not m.read:
				v.add_child(UI.button("标为已读", func(): await G.req("mail.read", {"mailId": m.id}))))

func reports() -> void:
	UI.page("战报", "council", func(b):
		if G.player.reports.is_empty():
			b.add_child(UI.label("帐中尚无战报。", 32, UI.DIM))
		for x in G.player.reports.slice(0, 40):
			var won: String = x.get("won", x.result)
			var r := UI.row(UI.card(b), 20)
			var seal := UI.icon("quality", 96)
			seal.get_child(0).text = {"win": "胜", "loss": "败", "draw": "平"}[won]
			seal.modulate = {"win": Color("d8a04a"), "loss": Color("8b5148"), "draw": Color("8d8778")}[won]
			r.add_child(seal)
			if x.get("foe") != null:
				r.add_child(UI.face(x.foe, Vector2(100, 112)))
			var v := UI.col(r, 4)
			v.add_child(UI.label(x.title, 34, UI.TEXT if won != "loss" else Color("d9a297")))
			if x.has("lost"):
				v.add_child(UI.label("折损 %s   杀敌 %s" % [UI.num(x.lost), UI.num(x.killed)], 28, UI.BRONZE))
			v.add_child(UI.label(_when(x.at), 25, UI.DIM))
			r.add_child(UI.button("观战", func():
				var d = await G.req("report.get", {"reportId": x.id})
				if d != null and d.get("report") != null:
					UI.close_all()
					play(d.report))), 0.24)

func _when(at: float) -> String:
	var z := int(Time.get_time_zone_from_system().bias) * 60
	var t := Time.get_datetime_dict_from_unix_time(int(at / 1000) + z)
	return ("%d/%d %02d:%02d" if Lang.en else "%d月%d日 %02d:%02d") % [t.month, t.day, t.hour, t.minute]

func ranks() -> void:
	await _ranks("player")

func _ranks(kind: String) -> void:
	var d = await G.req("rank.list", {"kind": kind})
	if d == null:
		return
	UI.page("榜单", "council", func(b):
		var h := UI.row(b)
		for k in [["player", "个人功勋"], ["alliance", "州郡积分"]]:
			h.add_child(UI.button(k[1], func():
				UI.close_modal()
				await _ranks(k[0]), k[0] == kind))
		if d.rows.is_empty():
			b.add_child(UI.label("暂无上榜者", 30, UI.DIM))
		h.add_child(UI.button("天下大事", chronicle))
		for i in d.rows.size():
			var x: Dictionary = d.rows[i]
			var r := UI.row(UI.card(b, UI.BRONZE if i < 3 else UI.EDGE), 22)
			var medal := UI.art("res://art/orn/boss.png", 84)
			medal.self_modulate = [Color(1.25, 1.1, 0.8), Color(0.95, 1, 1.05), Color(0.95, 0.72, 0.55)][i] if i < 3 else Color(0.42, 0.4, 0.38)
			r.add_child(medal)
			var n := UI.title("%d" % (i + 1), 44 if i < 3 else 34, Color("fff0cf") if i < 3 else UI.DIM)
			n.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			n.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03))
			n.add_theme_constant_override("outline_size", 10)
			medal.add_child(n)
			r.add_child(UI.label(x.name, 34, UI.BRONZE if x.id == G.player.id else UI.TEXT))
			UI.spacer(r)
			r.add_child(UI.title(UI.num(x.score), 38)), 0.26)

func chat() -> void:
	await _chat("world")

func _chat(channel: String) -> void:
	var d = await G.req("chat.history", {"channel": channel})
	if d == null:
		return
	var lines: Array = d.messages
	var m := UI.modal("聊天", func(b):
		var h := UI.row(b)
		h.add_child(UI.button("世界", func():
			UI.close_modal()
			await _chat("world"), channel == "world"))
		h.add_child(UI.button("同盟", func():
			if G.player.allianceId == null:
				UI.toast("尚未加入同盟")
				return
			UI.close_modal()
			await _chat("alliance"), channel == "alliance"))
		var r := UI.row(b)
		var e := LineEdit.new()
		e.placeholder_text = "说点什么"
		e.max_length = 180
		e.custom_minimum_size.y = 88
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(e)
		var send := func():
			if e.text.strip_edges() != "" and await G.req("chat.send", {"channel": channel, "text": e.text.strip_edges()}) != null:
				if is_instance_valid(e):
					e.clear()
					e.release_focus()
				UI.refresh_modal(true)
		r.add_child(UI.button("发送", send, true))
		e.text_submitted.connect(func(_t): send.call())
		var recent := lines.slice(-60)
		recent.reverse()
		for x in recent:
			if x.playerId in G.player.get("blocked", []):
				continue
			var mine: bool = x.playerId == G.player.id
			var h2 := UI.row(UI.card(b, UI.BRONZE if mine else UI.EDGE), 16)
			var v := UI.col(h2, 4)
			v.add_child(UI.label("%s   %s" % [x.name, _when(x.at)], 26, UI.BRONZE if mine else UI.DIM))
			var said := UI.label(x.text, 32, UI.TEXT, true)
			said.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			v.add_child(said)
			if not mine:
				var more_ := UI.button("…", func(): _speaker(channel, x))
				more_.custom_minimum_size = Vector2(84, 72)
				more_.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				h2.add_child(more_)
		if G.player.get("blocked", []).size():
			b.add_child(UI.button("解除全部屏蔽（%d 人）" % G.player.blocked.size(), func():
				for id in G.player.blocked.duplicate():
					await G.req("player.unblock", {"playerId": id})
				UI.close_modal()
				await _chat(channel))), 0.86)
	var hear := func(kind, msg):
		if kind == "chat.message" and msg.channel == channel:
			lines.append(msg)
			UI.refresh_modal()
	G.pushed.connect(hear)
	m.tree_exited.connect(func(): G.pushed.disconnect(hear))

## 对某人的发言：屏蔽或举报。
func _speaker(channel: String, x: Dictionary) -> void:
	UI.modal(x.name, func(b):
		b.add_child(UI.label("“%s”" % x.text, 32, UI.TEXT, true))
		b.add_child(UI.label("举报缘由", 28, UI.BRONZE))
		var g := UI.grid(b, 3)
		for reason in ["辱骂", "广告", "诈骗", "色情", "其他"]:
			var k := UI.button(reason, func():
				if await G.req("chat.report", {"channel": channel, "messageId": x.id, "reason": reason}) != null:
					UI.close_modal()
					UI.toast("已收到举报，管理员会复核"))
			k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g.add_child(k)
		b.add_child(UI.label("屏蔽后不再看到此人发言，对方不会得知。", 28, UI.DIM, true))
		b.add_child(UI.button("屏蔽此人", func():
			if await G.req("player.block", {"playerId": x.playerId}) != null:
				UI.close_modal()
				UI.refresh_modal(true)
				UI.toast("已屏蔽 %s" % x.name), true)), 0.6)

func alliance() -> void:
	await guild.open()

const TERMS := "https://github.com/ZhangJunQiu-Alan/shanhe-tongqi/blob/main/docs/PRIVACY.md"

func _transfer() -> void:
	var d = await G.req("account.code")
	if d == null:
		return
	UI.modal("换机迁移", func(b):
		b.add_child(UI.label("在新设备的登录画面选「凭迁移码登录」，填入下面的迁移码。请勿告诉他人，得到它的人就能接管你的账号。", 28, UI.DIM, true))
		var l := UI.title(d.code, 64, UI.BRONZE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(l)
		b.add_child(UI.label("%d 分钟内有效，只能使用一次" % int(d.seconds / 60), 28, UI.DIM))
		b.add_child(UI.button("复制", func():
			DisplayServer.clipboard_set(d.code)
			UI.toast("已复制"), true)), 0.5)

func _erase() -> void:
	UI.modal("注销账号", func(b):
		b.add_child(UI.label("角色、武将、装备、领地与聊天记录会立即删除，无法恢复。请输入当前名号以确认。", 30, UI.TEXT, true))
		var who := UI.label(G.player.name, 34, UI.BRONZE)
		b.add_child(who)
		var e := LineEdit.new()
		e.max_length = 16
		e.custom_minimum_size.y = 88
		b.add_child(e)
		b.add_child(UI.button("永久注销", func():
			# 默认名号在英文界面显示为译名，照所见输入亦可
			var typed := e.text.strip_edges()
			if await G.req("account.erase", {"name": G.player.name if typed == Lang.say(G.player.name) else typed}) != null:
				UI.close_all()
				G.forget(), true)), 0.55)

func more() -> void:
	UI.modal("更多", func(b):
		var s := G.season
		b.add_child(UI.label("第 %d 赛季 · 第 %d 天 · %s" % [int(s.number), int(s.day), s.phase], 34, UI.BRONZE))
		b.add_child(UI.label("赛季共 %d 天。结束后城池、领地、资源、兵力、科技与武将等级重置；武将、星级、修为、战法、装备、求贤令与保底进度全部保留。" % int(G.cfg.season.days), 28, UI.DIM, true))
		b.add_child(UI.label("行囊", 34))
		b.add_child(UI.amounts(G.player.items))
		var r := UI.row(b)
		var e := LineEdit.new()
		e.text = Lang.say(G.player.name)
		e.max_length = 16
		e.custom_minimum_size.y = 88
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(e)
		r.add_child(UI.button("改名", func():
			var n := e.text.strip_edges()
			e.release_focus()
			if await G.req("player.rename", {"name": n}) != null:
				UI.toast("名号已更改")))
		b.add_child(UI.label("语言 / Language", 34))
		var lr := UI.row(b)
		for k in [["zh", "中文"], ["en", "English"]]:
			var lb := UI.button(k[1], func():
				Lang.use(k[0])
				UI.close_all()
				main.rebuild(), Lang.en == (k[0] == "en"))
			lb.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lr.add_child(lb)
		b.add_child(UI.label("声音与触感", 34))
		for k in [["bgm", "配乐"], ["sfx", "音效"]]:
			var vr := UI.row(b, 20)
			vr.add_child(UI.label(k[1], 30, UI.DIM))
			var sl := HSlider.new()
			sl.max_value = 1.0
			sl.step = 0.05
			sl.value = Sfx.volume[k[0]]
			sl.custom_minimum_size.y = 72
			sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sl.add_theme_stylebox_override("slider", UI.skin("bar", 8))
			for f in ["grabber_area", "grabber_area_highlight"]:
				sl.add_theme_stylebox_override(f, UI.fill("gold"))
			for f in ["grabber", "grabber_highlight"]:
				sl.add_theme_icon_override(f, UI.knob())
			sl.value_changed.connect(func(v): Sfx.set_volume(k[0], v))
			sl.drag_ended.connect(func(_c): Sfx.play("tap"))
			vr.add_child(sl)
		var hb := UI.button("", func(): pass)
		var show_h := func(): hb.text = "触感反馈：开" if Sfx.haptic else "触感反馈：关"
		show_h.call()
		hb.pressed.connect(func():
			Sfx.haptic = not Sfx.haptic
			Sfx.save()
			Sfx.buzz(25)
			show_h.call())
		var gb := UI.button("", func(): pass)
		var show_g := func(): gb.text = "指引与剧情：开" if Sfx.guide else "指引与剧情：关"
		show_g.call()
		gb.pressed.connect(func():
			Sfx.guide = not Sfx.guide
			Sfx.save()
			show_g.call())
		var two := UI.row(b)
		for x in [hb, gb]:
			x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			two.add_child(x)
		b.add_child(UI.label("账号", 34))
		var ar := UI.row(b)
		for x in [["换机迁移", _transfer], ["隐私与条款", func(): OS.shell_open(TERMS)], ["注销账号", _erase]]:
			var ab := UI.button(x[0], x[1])
			ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ar.add_child(ab)
		if float(s.timeScale) > 1:
			b.add_child(UI.title("试玩工具（仅测试服有效）", 36))
			b.add_child(UI.label("当前时间流速 %d 倍" % int(s.timeScale), 28, UI.DIM))
			b.add_child(UI.button("补给一批物资", func():
				if await G.req("dev.grant") != null:
					UI.toast("物资已送达")))
			var ch := int(G.quest().get("chapter", 0))
			if ch > 0:
				b.add_child(UI.button("直接完成%s" % ("前四章，解锁天下" if ch <= 4 else "第 %d 章" % ch), func():
					if await G.req("dev.skipChapter", {"chapter": maxi(ch, 4)}) != null:
						UI.close_all()
						UI.toast("城门已开" if ch <= 4 else "本章已成"))))
