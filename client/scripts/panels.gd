extends Node
## 各类弹窗面板。

var main
var members := {}
const BLURB := {"keep": "号令所出。主城等级决定其他建筑与武将的上限。", "farm": "引渠灌田，供养军民。", "forest": "依山取材，营造所需。", "quarry": "开山采石，筑城之本。", "mine": "掘矿炼铁，甲兵所系。", "store": "囤积物资，库满则产出停止。", "houses": "百姓安居，赋税自来。", "barracks": "招募操练士卒。", "drill": "扩充编队与统御。", "hall": "访求四方贤才。", "academy": "钻研农工与兵法。", "forge": "锻造兵器甲胄。", "clinic": "救治伤兵，重返行伍。", "wall": "加固城防，抵御来犯。", "embassy": "联络诸城，共结同盟。"}
const EFFECTS := {"landCap": "领地上限", "unitCap": "单将带兵", "capacity": "仓储上限", "trainRate": "每秒征兵", "reserveCap": "兵员上限", "teams": "编队数", "command": "单队统御", "drawXp": "每次招募附赠阅历", "researchBonus": "研究提速%", "forgeBonus": "锻造省费%", "healRate": "每秒治疗", "defense": "城防%", "members": "同盟人数"}
const INTRO := {
	1: "战火方歇，旧城残破。幕僚清点完仓廪，只等你一句话：先把灯火点起来。",
	2: "炊烟既起，渡口却传来马蹄。木要足，仓要满，人马也该见见阵仗了。",
	3: "四邻皆在观望。高墙未必能退敌，却能让城中百姓睡得安稳。",
	4: "兵书摊满长案。练兵、治学、整队，做完这些，便可推开城门。",
	5: "城门洞开，天下就在脚下。先寻一块落脚之地，再问远方。",
	6: "独木难支。有人愿与你共守烽烟，也有人正等你递出盟书。",
	7: "领地渐广，处处要人把守。胜负不只在沙场，也在平日的积累。",
	8: "一城坚固，非一人可破。鼓声起时，看谁与你并肩。",
	9: "旌旗已连成片。能走多远，要看麾下之人磨砺到了几分。",
	10: "十年灯火，尽在此役。山河如何落笔，由你来定。"}

func chapter(q: Dictionary) -> void:
	UI.modal("第%d章 · %s" % [int(q.chapter), q.chapterName], func(b):
		b.add_child(UI.label(INTRO[int(q.chapter)], 38, UI.TEXT, true))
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
				b.add_child(UI.label("%s  %s → %s" % [EFFECTS.get(k, UI.nm(k) + "时产"), UI.num(now_e[k]), UI.num(n.effect[k])], 32))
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
				b.add_child(UI.label("工期 " + UI.duration(n.seconds * 1000.0 / G.season.get("timeScale", 1)), 28, UI.DIM))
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
			b.add_child(UI.button("进入" + c.name, func():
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
		h.add_child(UI.art("res://art/techs/%s.png" % t.id, 190))
		var v := UI.col(h, 8)
		v.add_child(UI.title(t.name, 44, Color("f3dfae")))
		v.add_child(UI.label("%s +%d%%" % [EFFECTS.get(t.stat, UI.nm(t.stat)), int(t.bonus)], 32, UI.BRONZE))
		if not done:
			v.add_child(UI.amounts(t.cost, true))
			v.add_child(UI.label("工期 " + UI.duration(t.seconds * 100000.0 / (100 + int(G.effect("academy").researchBonus)) / G.season.get("timeScale", 1)), 26, UI.DIM))
		h.add_child(UI.button("已通晓" if done else "研习" if open else "书院%d级" % int(t.level), func(): await G.req("tech.research", {"techId": t.id}), true, open and not done and not busy and UI.affordable(t.cost)))
		b.add_child(UI.label("书院 %d 级，已通晓 %d / %d 项。自上而下，由浅入深。" % [level, G.player.techs.size(), G.cfg.techs.size()], 28, UI.DIM))
		var g := UI.grid(b, 6, 8)
		for x in G.cfg.techs:
			var got: bool = x.id in G.player.techs
			g.add_child(UI.cell("res://art/techs/%s.png" % x.id, x.name, Vector2(0, 196), x.id == pick.id, "成" if got else "" if level >= int(x.level) else "locked", func():
				pick.id = x.id
				UI.refresh_modal(true))))

func forge() -> void:
	if G.keep() < 5:
		UI.toast("铁匠铺需主城 5 级")
		return
	var pick := {"id": G.cfg.equipment[0].id}
	UI.page("铁匠铺", "forge", func(b):
		var level := int(G.player.buildings.forge)
		var r := G.get_cfg("equipment", pick.id)
		var open: bool = level >= int(r.level)
		var h := UI.row(UI.card(b, UI.BRONZE), 24)
		h.add_child(UI.art("res://art/gear/%s.png" % r.id, 210))
		var v := UI.col(h, 8)
		v.add_child(UI.title(r.name, 46, Color("f3dfae")))
		v.add_child(UI.label("%s   %s +%d" % ["兵器" if int(r.slot) == 0 else "甲胄", UI.nm(r.stat), int(r.bonus)], 32, UI.BRONZE))
		v.add_child(UI.amounts(r.cost, true))
		v.add_child(UI.label("已有 %d 件" % G.player.equipment.filter(func(x): return x.recipeId == r.id).size(), 26, UI.DIM))
		h.add_child(UI.button("锻造" if open else "%d级" % int(r.level), func():
			if await G.req("equip.forge", {"recipeId": r.id}) != null:
				UI.sparks(UI.root.size * Vector2(0.18, 0.36), Color("ff9a4a"), 60)
				UI.banner(r.name, "炉火既成，可在武将处佩戴", "level"), true, open and G.have("ore") >= int(r.cost.ore)))
		b.add_child(UI.label("铁匠铺 %d 级   锻钢 %s   铜钱 %s" % [level, UI.num(G.have("ore")), UI.num(G.have("coin"))], 28, UI.DIM))
		var g := UI.grid(b, 4)
		for x in G.cfg.equipment:
			var n: int = G.player.equipment.filter(func(y): return y.recipeId == x.id).size()
			g.add_child(UI.cell("res://art/gear/%s.png" % x.id, x.name, Vector2(0, 224), x.id == pick.id, "locked" if level < int(x.level) else "×%d" % n if n else "", func():
				pick.id = x.id
				UI.refresh_modal(true))))

# ---- 武将 ----
func hero(id: String) -> void:
	var c := G.get_cfg("heroes", id)
	var page := UI.modal(c.name, func(b):
		var own: bool = G.player.heroes.has(id)
		var h: Dictionary = G.player.heroes.get(id, {})
		b.add_child(UI.label("%s  %s  统御 %d" % [c.quality, G.get_cfg("troops", c.troop).name, int(c.command)], 32, UI.QUALITY[c.quality]))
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
		if not own:
			b.add_child(UI.label("可在招贤馆结识", 28, UI.DIM))
			return
		var top: int = mini(int(G.cfg.rules.levelCap), G.keep() * 5)
		var cost := int(h.level) * int(G.cfg.rules.levelXp)
		_grow(b, "等级 %d / %d" % [int(h.level), top], "赛季内有效。耗阅历 %d（有 %s）" % [cost, UI.num(G.have("xp"))], "升级", "hero.levelup", id, int(h.level) < top and G.have("xp") >= cost)
		var n := int(h.stars) + 1
		var used := mini(n, int(h.copies))
		var shards := int(G.cfg.rules.starShards) * (n - used)
		_grow(b, "%s 星级" % ("★".repeat(int(h.stars)) + "☆".repeat(5 - int(h.stars))), "耗专属将印 %d、通用将魂 %d（有 %d）。本季生效上限 %d 星" % [used, shards, G.have("shards"), int(G.season.starCap)], "升星", "hero.starup", id, int(h.stars) < 5 and G.have("shards") >= shards)
		var el := int(G.cfg.rules.cultivationElixir) + int(h.cultivation)
		_grow(b, "修为 %d" % int(h.cultivation), "长期养成，跨赛季保留。耗砺心丹 %d（有 %d）。本季生效上限 %d" % [el, G.have("elixir"), int(G.season.cultivationCap)], "修行", "hero.cultivate", id, G.have("elixir") >= el)
		if G.keep() >= 4:
			b.add_child(UI.title("战法", 38))
			for i in 2:
				if i < h.skills.size():
					_skill(b, h.skills[i], "研习战法", true)
				if i <= h.skills.size():
					b.add_child(UI.button("更换第%d战法" % (i + 1) if i < h.skills.size() else "学习战法", func(): _learn(id, i)))
		if G.keep() >= 5:
			b.add_child(UI.title("装备", 38))
			for s in 2:
				var item := _item(h.equipment[s])
				var er := UI.row(UI.card(b))
				er.add_child(UI.label(["兵器  ", "甲胄  "][s] + ("空" if item.is_empty() else "%s（%s +%d）" % [item.name, UI.nm(item.stat), int(item.bonus)]), 30))
				UI.spacer(er)
				er.add_child(UI.button("更换", func(): _equip(id, s))), 0.86)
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

func _skill(b: Node, id: String, tag: String, up: bool) -> void:
	var t := G.get_cfg("tactics", id)
	var lv := int(G.player.tactics.get(id, 1))
	var r := UI.row(UI.card(b))
	var v := UI.col(r, 4)
	v.add_child(UI.label("%s · %s  %d级" % [tag, t.name, lv], 32, UI.BRONZE))
	v.add_child(UI.label("%s每级强度 +%d%%。战意满百时发动。" % [t.description, int(t.growth)], 26, UI.DIM, true))
	if up and G.keep() >= 4 and lv < int(t.maxLevel):
		var m := lv * int(G.cfg.rules.upgradeManual)
		var coin := lv * int(G.cfg.rules.upgradeCoin)
		v.add_child(UI.amounts({"manual": m, "coin": coin}, true))
		r.add_child(UI.button("精研", func(): await G.req("tactic.upgrade", {"tacticId": id}), false, G.have("manual") >= m and G.have("coin") >= coin))

func _learn(id: String, slot: int) -> void:
	UI.modal("选择战法", func(b):
		b.add_child(UI.label("学习消耗兵书残页 %d（有 %d）" % [int(G.cfg.rules.learnManual), G.have("manual")], 28, UI.DIM))
		for t in G.cfg.tactics:
			if t.exclusive or t.id in G.player.heroes[id].skills:
				continue
			var r := UI.row(UI.card(b))
			var v := UI.col(r, 4)
			v.add_child(UI.label(t.name, 32))
			v.add_child(UI.label(t.description, 26, UI.DIM, true))
			r.add_child(UI.button("学习", func():
				if await G.req("tactic.learn", {"heroId": id, "slot": slot, "tacticId": t.id}) != null:
					UI.close_modal(), true, G.have("manual") >= int(G.cfg.rules.learnManual))))

func _item(id) -> Dictionary:
	for e in G.player.equipment:
		if e.id == id:
			return G.get_cfg("equipment", e.recipeId)
	return {}

func _equip(id: String, slot: int) -> void:
	UI.modal("更换装备", func(b):
		var used := {}
		for k in G.player.heroes:
			for e in G.player.heroes[k].equipment:
				if e != null:
					used[e] = k
		var any := false
		for e in G.player.equipment:
			var c := G.get_cfg("equipment", e.recipeId)
			if int(c.slot) != slot:
				continue
			any = true
			var r := UI.row(UI.card(b))
			var v := UI.col(r, 4)
			v.add_child(UI.label("%s  %s +%d" % [c.name, UI.nm(c.stat), int(c.bonus)], 32))
			if used.has(e.id):
				v.add_child(UI.label("由%s佩戴" % G.get_cfg("heroes", used[e.id]).name, 26, UI.DIM))
			r.add_child(UI.button("佩戴", func():
				if await G.req("hero.equip", {"heroId": id, "slot": slot, "itemId": e.id}) != null:
					UI.close_modal(), true, not used.has(e.id)))
		if not any:
			b.add_child(UI.label("暂无此类装备，可去铁匠铺锻造。", 30, UI.DIM)))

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

func pick_team(heading: String, action: Callable) -> void:
	UI.modal(heading, func(b):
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
			r.add_child(UI.button("第%s队\n出征" % t.teamId, func(): await action.call(t.teamId), true))
		b.add_child(UI.label("出征前会自动补满兵员。", 26, UI.DIM)), 0.55)

func play(report: Dictionary, rewards := {}) -> void:
	var b = preload("res://scripts/battle.gd").new()
	b.report = report
	b.rewards = rewards if rewards != null else {}
	main.add_child(b)

# ---- 日常 ----
func daily_ready() -> bool:
	var p := G.player
	if p.lastSign != p.day:
		return true
	if G.keep() < 4:
		return false
	for t in G.cfg.daily.tasks:
		if not t.id in p.claimed and int(p.daily.get(t.metric, 0)) >= int(t.target):
			return true
	for c in G.cfg.daily.chests:
		if not c.id in p.claimed and int(p.daily.get("points", 0)) >= int(c.points):
			return true
	return false

func _claim(type: String, args: Dictionary) -> void:
	var d = await G.req(type, args)
	if d != null:
		UI.reward_toast(d.rewards)

func _goal(b: Node, name_: String, n: int, goal: int, rewards: Dictionary, claimed: bool, type: String, args: Dictionary, extra := "", art := "") -> void:
	var r := UI.row(UI.card(b, UI.BRONZE if not claimed and n >= goal else UI.EDGE))
	if art != "":
		r.add_child(UI.art("res://art/%s.png" % art, 84))
	var v := UI.col(r, 4)
	v.add_child(UI.label("%s（%d/%d）%s" % [name_, mini(n, goal), goal, extra], 30))
	v.add_child(UI.bar(mini(n, goal), goal, 12))
	v.add_child(UI.amounts(rewards))
	r.add_child(UI.button("已领" if claimed else "领取", func(): await _claim(type, args), true, not claimed and n >= goal))

const TASK_ART := {"collect": "icons/food", "draw": "icons/tokens", "train": "troops/spear", "build": "map/scaffold", "fight": "map/flag", "level": "icons/xp", "research": "icons/manual", "forgeCount": "icons/ore", "donate": "icons/coin", "occupy": "map/post"}

func daily() -> void:
	UI.page("日常", "desk", func(b):
		var p := G.player
		# 七日签到：一排七格，今日描金
		var today := int(p.signDays) % 7
		var signed: bool = p.lastSign == p.day
		var g := UI.grid(b, 7, 8)
		for i in 7:
			var gift: Dictionary = G.cfg.daily.sign[i].rewards
			var past: bool = i < today or (signed and today == 0)
			var c := UI.cell("res://art/icons/%s.png" % gift.keys()[0], "第%s日" % "一二三四五六七"[i], Vector2(0, 178), i == today and not signed, "成" if past else "", func():
				if i == today and not signed:
					await _claim("sign.claim", {}))
			c.disabled = i != today or signed
			g.add_child(c)
		var gift: Dictionary = G.cfg.daily.sign[today].rewards
		var line := UI.row(b)
		line.add_child(UI.amounts(gift))
		line.add_child(UI.button("明日再来" if signed else "签到领取", func(): await _claim("sign.claim", {}), true, not signed))
		# 活跃宝箱：沿进度条排开
		if G.keep() >= 4:
			var pts := int(p.daily.get("points", 0))
			var v := UI.card(b)
			var h := UI.row(v)
			h.add_child(UI.title("今日活跃", 38))
			UI.spacer(h)
			h.add_child(UI.title(str(pts), 46, Color("f0cf8c")))
			var box := UI.grid(v, 5, 6)
			for i in G.cfg.daily.chests.size():
				var c: Dictionary = G.cfg.daily.chests[i]
				var got: bool = c.id in p.claimed
				var ready: bool = not got and pts >= int(c.points)
				var k := UI.cell(_chest(i, got, c.rewards), "已开" if got else str(int(c.points)), Vector2(0, 178), ready, "", func(): await _claim("daily.chest", {"chestId": c.id}))
				k.disabled = not ready
				k.modulate = Color.WHITE if ready or got else Color(0.62, 0.6, 0.58)
				if ready:
					k.pivot_offset = Vector2(90, 89)
					var t := k.create_tween().set_loops()
					t.tween_property(k, "rotation", 0.04, 0.09)
					t.tween_property(k, "rotation", -0.04, 0.18)
					t.tween_property(k, "rotation", 0.0, 0.09)
					t.tween_interval(1.2)
				box.add_child(k)
			v.add_child(UI.bar(pts, 100, 22))
		var ev: Dictionary = G.cfg.events[int(p.eventIndex) % G.cfg.events.size()]
		b.add_child(UI.title("限时活动 · " + ev.name, 38))
		_goal(b, "三日内完成", int(p.eventStats.get(ev.metric, 0)), int(ev.target), ev.rewards, p.eventClaimed, "event.claim", {"eventId": ev.id}, "", "techs/ev%d" % (int(p.eventIndex) % G.cfg.events.size() + 1))
		b.add_child(UI.title("每日任务", 38))
		if G.keep() < 4:
			b.add_child(UI.label("主城 4 级后开放", 30, UI.DIM))
		else:
			for t in _todo(G.cfg.daily.tasks, func(x): return x.id in p.claimed, func(x): return int(p.daily.get(x.metric, 0)) >= int(x.target)):
				_goal(b, t.name, int(p.daily.get(t.metric, 0)), int(t.target), t.rewards, t.id in p.claimed, "daily.claim", {"dailyId": t.id}, "  活跃 +%d" % int(t.points), TASK_ART.get(t.metric, ""))
		b.add_child(UI.title("成就", 38))
		for a in _todo(G.cfg.achievements, func(x): return x.id in p.achievements, func(x): return int(p.lifetime.get(x.metric, 0)) >= int(x.target)):
			_goal(b, a.name, int(p.lifetime.get(a.metric, 0)), int(a.target), a.rewards, a.id in p.achievements, "achv.claim", {"achievementId": a.id}), 0.2)

## 宝箱图未备时，直接亮出箱中之物。
func _chest(i: int, got: bool, rewards: Dictionary) -> String:
	var path := "res://art/orn/%s.png" % ("chest_open" if got else "chest%d" % (i + 1))
	return path if ResourceLoader.exists(path) else "res://art/icons/%s.png" % rewards.keys()[i % rewards.size()]

## 可领取的排前，已领的沉底。
func _todo(list: Array, claimed: Callable, ready: Callable) -> Array:
	var a := list.filter(func(x): return not claimed.call(x) and ready.call(x))
	a.append_array(list.filter(func(x): return not claimed.call(x) and not ready.call(x)))
	a.append_array(list.filter(func(x): return claimed.call(x)))
	return a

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
	return "%d月%d日 %02d:%02d" % [t.month, t.day, t.hour, t.minute]

func ranks() -> void:
	await _ranks("player")

func _ranks(kind: String) -> void:
	var d = await G.req("rank.list", {"kind": kind})
	if d == null:
		return
	UI.page("榜单", "council", func(b):
		var h := UI.row(b)
		for k in [["player", "个人功勋"], ["alliance", "同盟城池"]]:
			h.add_child(UI.button(k[1], func():
				UI.close_modal()
				await _ranks(k[0]), k[0] == kind))
		if d.rows.is_empty():
			b.add_child(UI.label("暂无上榜者", 30, UI.DIM))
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
			v.add_child(UI.label(x.text, 32, UI.TEXT, true))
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
				UI.toast("已屏蔽 " + x.name), true)), 0.6)

# ---- 同盟 ----
func alliance() -> void:
	if G.keep() < 7:
		UI.toast("主城 7 级后开放同盟")
		return
	if G.player.allianceId == null:
		var found = await G.req("alliance.search", {})
		if found == null:
			return
		UI.modal("同盟", func(b):
			if G.player.allianceId != null:
				b.add_child(UI.label("已入盟，请重新打开同盟界面。", 30))
				return
			var r := UI.row(b)
			var e := LineEdit.new()
			e.placeholder_text = "为同盟取名"
			e.max_length = 16
			e.custom_minimum_size.y = 88
			e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r.add_child(e)
			r.add_child(UI.button("创建（铜钱 %d）" % int(G.cfg.rules.allianceCost), func():
				if await G.req("alliance.create", {"name": e.text.strip_edges()}) != null:
					UI.close_all()
					await alliance(), true))
			b.add_child(UI.label("或申请加入", 28, UI.DIM))
			for a in found.alliances:
				var h := UI.row(UI.card(b))
				var v := UI.col(h, 4)
				v.add_child(UI.label(a.name, 34))
				v.add_child(UI.label("成员 %d/%d   城池 %d" % [int(a.count), int(a.capacity), a.cities.size()], 27, UI.DIM))
				h.add_child(UI.button("申请", func():
					if await G.req("alliance.apply", {"allianceId": a.id}) != null:
						UI.toast("申请已递交，等候盟中官员批复"), true))
			if found.alliances.is_empty():
				b.add_child(UI.label("本区尚无同盟，何不先立一面旗？", 30, UI.DIM)))
		return
	var d = await G.req("alliance.info")
	if d == null:
		return
	members = {}
	for m in d.members:
		members[m.id] = m
	var again := func(type: String, args := {}):
		if await G.req(type, args) != null:
			UI.close_all()
			await alliance()
	UI.page(d.alliance.name, "council", func(b):
		var a: Dictionary = d.alliance
		var me: String = a.roles.get(G.player.id, "member")
		var rank: int = ["leader", "deputy", "officer", "member"].find(me)
		b.add_child(UI.label("成员 %d/%d   城池 %d   同盟资金 %s   我的职位：%s" % [d.members.size(), int(a.capacity), a.cities.size(), UI.num(a.funds), UI.nm(me)], 28, UI.DIM, true))
		b.add_child(UI.button("捐献铜钱 %d（今日 %d/%d）" % [int(G.cfg.rules.donation), int(G.player.daily.get("donate", 0)), int(G.cfg.rules.donationLimit)], func(): await again.call("alliance.donate"), true, int(G.player.daily.get("donate", 0)) < int(G.cfg.rules.donationLimit)))
		if d.rallies.size():
			b.add_child(UI.title("集结", 38))
		for r in d.rallies:
			var v := UI.card(b, UI.RED)
			var goal := "（%d，%d）" % [int(r.target.q), int(r.target.r)]
			for c in G.cfg.map.cities:
				if int(c.q) == int(r.target.q) and int(c.r) == int(r.target.r):
					goal = "%s（%d 档城池）" % [c.name, int(c.tier)]
			v.add_child(UI.label("%s  已集结 %d 队" % [goal, r.marchIds.size()], 32))
			if G.now() < r.depart:
				v.add_child(UI.countdown(r.depart - G.cfg.map.rallySeconds * 1000.0 / G.season.timeScale, r.depart, "出发 "))
				v.add_child(UI.button("加入集结", func(): pick_team("加入集结", func(id):
					if await G.refill(id) and await G.req("rally.join", {"rallyId": r.id, "teamId": id}) != null:
						UI.close_all()), true))
		b.add_child(UI.title("同盟科技", 38))
		for t in G.cfg.season.allianceTechs:
			var lv := int(a.techs[t.id])
			var cost := (lv + 1) * int(G.cfg.rules.allianceResearch)
			var h := UI.row(UI.card(b))
			h.add_child(UI.label("%s %d级  每级 +%d%%" % [t.name, lv, int(t.bonus)], 30))
			UI.spacer(h)
			h.add_child(UI.button("提升 %s" % UI.num(cost), func(): await again.call("alliance.tech", {"techId": t.id}), false, rank <= 1 and a.funds >= cost and lv < int(t.maxLevel)))
		if d.requests.size():
			b.add_child(UI.title("互助", 38))
		for q in d.requests:
			if q.playerId != G.player.id:
				var h := UI.row(b)
				h.add_child(UI.label(members[q.playerId].name + " 正在营建", 30))
				UI.spacer(h)
				h.add_child(UI.button("援手", func(): await again.call("alliance.help", {"playerId": q.playerId, "queueId": q.queueId})))
		if rank <= 2 and a.applications.size():
			b.add_child(UI.title("入盟申请", 38))
			for id in a.applications:
				var h := UI.row(b)
				h.add_child(UI.label("城主 " + id.left(6), 30))
				UI.spacer(h)
				h.add_child(UI.button("准许", func(): await again.call("alliance.approve", {"playerId": id}), true))
				h.add_child(UI.button("婉拒", func(): await again.call("alliance.reject", {"playerId": id})))
		b.add_child(UI.title("成员", 38))
		for m in d.members:
			var h := UI.row(UI.card(b), 8)
			h.add_child(UI.label("%s  %s\n功勋 %s" % [UI.nm(a.roles[m.id]), m.name, UI.num(m.merit)], 28))
			UI.spacer(h)
			if rank == 0 and m.id != G.player.id:
				for role in ["deputy", "officer", "member"]:
					if a.roles[m.id] != role:
						h.add_child(UI.button(UI.nm(role), func(): await again.call("alliance.setRole", {"playerId": m.id, "role": role})))
			if rank <= 1 and rank < ["leader", "deputy", "officer", "member"].find(a.roles[m.id]):
				h.add_child(UI.button("移出", func(): await again.call("alliance.kick", {"playerId": m.id})))
		b.add_child(UI.button("退出同盟", func():
			if await G.req("alliance.leave") != null:
				UI.close_all()
				UI.toast("已离开同盟"))), 0.22)

func more() -> void:
	UI.modal("更多", func(b):
		var s := G.season
		b.add_child(UI.label("第 %d 赛季 · 第 %d 天 · %s" % [int(s.number), int(s.day), s.phase], 34, UI.BRONZE))
		b.add_child(UI.label("赛季共 %d 天。结束后城池、领地、资源、兵力、科技与武将等级重置；武将、星级、修为、战法、装备、求贤令与保底进度全部保留。" % int(G.cfg.season.days), 28, UI.DIM, true))
		b.add_child(UI.label("行囊", 34))
		b.add_child(UI.amounts(G.player.items))
		var r := UI.row(b)
		var e := LineEdit.new()
		e.text = G.player.name
		e.max_length = 16
		e.custom_minimum_size.y = 88
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(e)
		r.add_child(UI.button("改名", func():
			var n := e.text.strip_edges()
			e.release_focus()
			if await G.req("player.rename", {"name": n}) != null:
				UI.toast("名号已更改")))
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
		var show_g := func(): gb.text = "军师指引：开" if Sfx.guide else "军师指引：关"
		show_g.call()
		gb.pressed.connect(func():
			Sfx.guide = not Sfx.guide
			Sfx.save()
			show_g.call())
		var two := UI.row(b)
		for x in [hb, gb]:
			x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			two.add_child(x)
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
