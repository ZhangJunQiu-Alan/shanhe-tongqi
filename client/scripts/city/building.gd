extends Node
## 建筑面板：等级、效果、升级条件、驻守。
var main
const CITY := preload("res://scripts/city/city.gd")

var _posting := false
const BLURB := {"keep": "号令所出。主城等级决定其他建筑与武将的上限。", "farm": "生产粮食，点击气泡收取。", "forest": "生产木材，点击气泡收取。", "quarry": "生产石料，点击气泡收取。", "mine": "生产铁矿，点击气泡收取。", "store": "存放已收取的物资。", "houses": "生产铜钱，点击气泡收取。", "barracks": "训练盾兵与枪兵。", "stable": "训练近战骑与骑射手。", "range": "训练弓兵与弩兵。", "workshop": "打造运粮车、攻城车与投石车。", "levy": "增加四营的单次训练数量与速度，扩充兵员上限。", "drill": "扩充编队与统御。", "hall": "访求四方贤才。", "academy": "研究农工与军事科技。", "forge": "锻造兵器甲胄。", "clinic": "容纳并治疗伤兵。", "wall": "加固城防，抵御来犯。", "embassy": "增加每条队列可受助次数，提高单次援助上限。"}
const EFFECTS := {"unitCap": "单将带兵", "capacity": "仓储上限", "batch": "单次训练数量", "haste": "训练速度%", "beds": "伤兵容量", "reserveCap": "兵员上限", "teams": "编队数", "command": "单队统御", "drawXp": "每次招募附赠阅历", "researchBonus": "研究提速%", "forgeBonus": "锻造减耗%", "healRate": "每秒治疗", "defense": "城防%", "helps": "每条队列可受助次数", "aid": "单次援助上限"}
const STATION_BONUS := {"train": "全城训练速度 +%d%%", "build": "全城建造速度 +%d%%", "wall": "城防上限 +%d%%", "forge": "锻造费用 -%d%%", "clinic": "全城疗伤速度 +%d%%"}
## 建筑小景：取自城池画的对应位置，与城内所见一致。
func _view(id: String) -> TextureRect:
	var t := AtlasTexture.new()
	var look: int = preload("res://scripts/city/city.gd").look(int(G.player.buildings[id]))
	t.atlas = UI.tex("res://art/opening/city_ruin.jpg" if id in G.player.get("ruined", []) else "res://art/scenes/%s.jpg" % ["city2_low", "city2", "city2_high"][look])
	var full := t.atlas.get_size()
	var s := Vector2(290, 290)
	var at: Vector2 = preload("res://scripts/city/city.gd").SPOTS[id] * full - Vector2(s.x / 2, s.y * 0.62)
	t.region = Rect2(at.clamp(Vector2.ZERO, full - s), s)
	var p := UI.picture("", Vector2(300, 300))
	p.texture = t
	return p

func building(id: String) -> void:
	var c := G.get_cfg("buildings", id)
	if G.keep() < int(c.unlock):
		UI.toast("%s需主城 %d 级" % [c.name, int(c.unlock)])
		return
	if id in G.player.get("ruined", []) and id != "store":
		_wreck(id, c)
		return
	if id == "store" and G.quest().get("metric", "") == "lookStore":
		G.req("quest.look", {"id": "store"}, true)
	UI.modal(c.name, func(b):
		var lv := int(G.player.buildings[id])
		var station := G.find(G.cfg.rules.get("station", {}).get("buildings", []), id)
		var city: Dictionary = G.player.get("city", {})
		var bonuses: Dictionary = city.get("bonuses", {})
		var h := UI.row(b)
		h.add_child(_view(id))
		var v := UI.col(h)
		v.add_child(UI.label("%d 级" % lv, 40, UI.BRONZE))
		v.add_child(UI.label(BLURB[id], 30, UI.DIM, true))
		if lv < 10:
			v.add_child(UI.label("%d 级解锁新外观" % (3 if lv < 3 else 10), 26, UI.BRONZE))
		if id == "drill":
			main.panels.mailbox.scout_levels(b)
		var now_e: Dictionary = c.levels[lv - 1].effect
		if not station.is_empty() and not city.is_empty():
			_station_line(b, station, city)
		if id in G.cfg.rules.station.camps and not city.is_empty():
			_post_line(b, id, city)
		if id == "store":
			_stock(b)
		if id == "wall" and city.has("wallMax"):
			b.add_child(UI.label("城防上限 %s" % UI.num(city.wallMax), 32, UI.BRONZE))
		if id == "forge" and int(bonuses.get("forge", 0)) > 0:
			b.add_child(UI.label(STATION_BONUS.forge % int(bonuses.forge), 32, UI.BRONZE))
		var open := {"hall": func(): main.go("recruit"), "levy": main.panels.barracks.bind("", "queue"), "academy": func(): main.panels.academy.open(), "forge": main.panels.forge, "clinic": main.panels.barracks.bind("", "heal"), "embassy": main.panels.alliance, "drill": func():
			await main.go("heroes")
			main.screen.show_teams()}
		var acts := []
		for x in G.cfg.camps:
			open[x.id] = main.panels.barracks.bind(x.id)
		if lv >= c.levels.size():
			b.add_child(UI.label("已达最高等级", 32))
		else:
			var n: Dictionary = c.levels[lv]
			for k in now_e:
				if now_e[k] == n.effect[k]:
					continue
				var title: String = "基础时产" if k == station.get("resource", "") else EFFECTS.get(k, "%s时产" % UI.nm(k))
				var rate := 1.0 + float(bonuses.get({"healRate": "clinic"}.get(k, ""), 0)) / 100.0
				b.add_child(UI.label("%s  %s → %s" % [title, String.num(float(now_e[k]) * rate, 2).trim_suffix(".0"), String.num(float(n.effect[k]) * rate, 2).trim_suffix(".0")], 32))
			var job := {}
			var busy := 0
			for j in G.player.queues:
				if j.kind == "build":
					busy += 1
					if j.target == id:
						job = j
			if not job.is_empty():
				main.panels.haste.line(b, job, "扩建中  ")
				acts.append(UI.button("取消扩建", func(): await G.req("city.cancel", {"queueId": job.id})))
				var help: RefCounted = main.panels.guild.pages.help
				if help.askable(job):
					acts.append(UI.button("请求帮助", func(): await help.ask(job), true))
				elif G.player.allianceId != null and job.get("asked", true):
					b.add_child(UI.label("已向盟友求助，获帮助 %d / %d 次" % [job.helpers.size(), int(G.effect("embassy").helps)], 28, UI.BRONZE))
			else:
				b.add_child(UI.label("所需物资", 28, UI.BRONZE))
				b.add_child(UI.amounts(n.cost, true))
				var seconds := ceili(float(n.seconds) * 100 / (100 + int(bonuses.get("build", 0))))
				b.add_child(UI.label("工期 %s" % UI.duration(G.ms(seconds)), 28, UI.DIM))
				var why := ""
				_needs(b, id, lv)
				if G.lacking(id).size():
					why = "前置建筑等级不足"
				elif busy >= int(G.cfg.rules.queues):
					why = "建造队列已满"
				elif not UI.affordable(n.cost):
					why = "物资不足"
				if why != "":
					UI.dock(b).add_child(UI.mid(UI.label(why, 28, Color("d2705c"))))
				acts.append(UI.button("升至 %d 级" % (lv + 1), func():
					var modal := UI.top_modal()
					if await G.req("city.upgrade", {"building": id}) != null:
						UI.close_if(modal, true), true, why == ""))
		if open.has(id):
			acts.push_front(UI.button("进入%s" % c.name, func():
				UI.close_all()
				open[id].call()))
		if acts.size():
			UI.share(UI.dock(b), acts), 0.7)

## 战后残损的建筑：只有一件事可做，便是修复。
func _wreck(id: String, c: Dictionary) -> void:
	UI.modal(c.name, func(b):
		var h := UI.row(b)
		h.add_child(_view(id))
		var v := UI.col(h)
		v.add_child(UI.label("%d 级" % int(G.player.buildings[id]), 40, UI.BRONZE))
		v.add_child(UI.label("状态：受损", 32, Color("e08a72")))
		v.add_child(UI.label(BLURB[id], 30, UI.DIM, true))
		var station := G.find(G.cfg.rules.station.buildings, id)
		var gain := "修复后可以升级，并恢复全城运转。"
		if not station.is_empty():
			gain = "修复后每小时生产%s %s" % [Lang.say(UI.nm(station.resource)), UI.num(c.levels[int(G.player.buildings[id]) - 1].effect[station.resource])]
		b.add_child(UI.label(gain, 32, UI.TEXT, true))
		b.add_child(UI.label("军民合力抢修，不消耗物资。", 28, UI.DIM, true))
		UI.dock(b).add_child(UI.button("修复", func():
			var modal := UI.top_modal()
			if await G.req("city.repair", {"building": id}) != null:
				UI.close_if(modal, true), true)), 0.6)

## 仓库存量：各项占上限几成，其中多少受保护。
func _stock(b: Node) -> void:
	var cap := int(G.player.get("caps", {}).get("store", G.effect("store").capacity))
	var safe := int(cap * float(G.cfg.war.home.shelter) / 100)
	b.add_child(UI.label("当前储量", 28, UI.BRONZE))
	for k in ["food", "wood", "stone", "iron", "coin"]:
		var r := UI.row(b, 14)
		r.add_child(UI.icon(k, 52))
		var v := UI.col(r, 2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UI.label("%s  %s / %s" % [Lang.say(UI.nm(k)), UI.num(G.have(k)), UI.num(cap)], 30))
		v.add_child(UI.bar(mini(G.have(k), cap), cap, 16))
	b.add_child(UI.label("每种物资有 %s 受仓库保护，不会被掠夺" % UI.num(safe), 28, UI.GREEN.lightened(0.2), true))

## 前置条件逐条列出：达标打勾，未达标可直接前往。
func _needs(b: Node, id: String, lv: int) -> void:
	var list: Array = G.get_cfg("buildings", id).levels[lv].needs if id == "keep" else [{"id": "keep", "level": lv + 1}]
	if list.is_empty():
		return
	b.add_child(UI.label("前置建筑", 28, UI.BRONZE))
	for x in list:
		var ok := int(G.player.buildings[x.id]) >= int(x.level)
		var r := UI.row(b, 14)
		r.custom_minimum_size.y = 76
		r.add_child(UI.icon_of(CITY.PINS[x.id], 60))
		var l := UI.label("%s %d 级" % [G.get_cfg("buildings", x.id).name, int(x.level)], 32, UI.TEXT if ok else Color("e08a72"))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		r.add_child(l)
		if ok:
			r.add_child(UI.label("已达成", 28, UI.GREEN))
		else:
			r.add_child(UI.label("当前 %d 级" % int(G.player.buildings[x.id]), 28, UI.DIM))
			var go := UI.button("前往", func():
				UI.close_all()
				if main.current != "city":
					await main.go("city")
				main.screen.focus(x.id)
				building(x.id))
			go.add_to_group("g_ahead")
			r.add_child(go)

func _station_line(b: Node, station: Dictionary, city: Dictionary) -> void:
	var id: String = station.id
	var hero: String = G.player.stations.get(id, "")
	b.add_child(UI.label("当前时产 %s" % UI.num(city.rates[id]), 32, UI.BRONZE))
	var r := UI.row(b, 14)
	if hero == "":
		r.add_child(UI.wide(UI.label("未驻守", 30, UI.DIM)))
	else:
		r.add_child(_station_face(hero, 80))
		var v := UI.col(r, 4)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UI.label(G.get_cfg("heroes", hero).name, 30))
		var score: Dictionary = city.candidates[id][hero]
		v.add_child(UI.label("本建筑产量 +%d%%" % int(score.output), 28, UI.BRONZE))
		v.add_child(UI.label(STATION_BONUS[station.stat] % int(score.city), 28, UI.BRONZE))
	r.add_child(UI.button("驻守" if hero == "" else "更换", func(): _station_page(station)))

func _station_face(id: String, width: float) -> TextureRect:
	var p := UI.picture("", Vector2(width, width))
	p.texture = UI.portrait(id, Vector2(width, width), 0.55)
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	return p

## 兵营委任：训练提速与单次加量。
func _post_line(b: Node, id: String, city: Dictionary) -> void:
	var hero: String = G.player.stations.get(id, "")
	var r := UI.row(b, 14)
	r.custom_minimum_size.y = 90
	if hero == "":
		r.add_child(UI.wide(UI.label("未委任武将", 30, UI.DIM)))
	else:
		r.add_child(_station_face(hero, 80))
		var v := UI.col(r, 4)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UI.label(G.get_cfg("heroes", hero).name, 30))
		v.add_child(UI.label(_gain(city.candidates[id].get(hero, {"speed": 0, "batch": 0})), 28, UI.BRONZE))
	r.add_child(UI.button("委任" if hero == "" else "更换", post.bind(id)))

static func _gain(x: Dictionary) -> String:
	return "训练速度 +%d%%　单次数量 +%d%%" % [int(x.speed), int(x.batch)]

func post(id: String) -> void:
	UI.modal("委任武将", func(b):
		var now: String = G.player.stations.get(id, "")
		var scores: Dictionary = G.player.city.candidates[id]
		var ids := scores.keys().filter(func(h): return h == now or h not in G.player.stations.values())
		ids.sort_custom(func(a, z): return scores[a].speed > scores[z].speed if scores[a].speed != scores[z].speed else a < z)
		b.add_child(UI.label("擅长本营兵种的武将加成更高。进行中的训练不受换将影响，已编入队伍的武将不可委任。", 28, UI.DIM, true))
		var best: String = ids[0] if not ids.is_empty() else ""
		UI.share(UI.dock(b), [UI.button("撤下", func(): await _post_station(id, null), false, now != ""), UI.button("一键委任", func(): await _post_station(id, best), true, best != "" and best != now)])
		if ids.is_empty():
			b.add_child(UI.label("没有可委任的武将", 30, UI.DIM))
		for h in ids:
			var hero: Dictionary = G.player.heroes[h]
			var c := G.get_cfg("heroes", h)
			var r := UI.row(b, 14)
			r.add_child(_station_face(h, 100))
			var v := UI.col(r, 4)
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.add_child(UI.label("%s  %d 级  ★%d" % [c.name, int(hero.level), int(hero.stars)], 30, UI.QUALITY[c.quality]))
			v.add_child(UI.label(_gain(scores[h]), 27, UI.BRONZE))
			r.add_child(UI.button("委任中" if h == now else "委任", func(): await _post_station(id, h), false, h != now)), 0.72)

func _station_page(station: Dictionary) -> void:
	var id: String = station.id
	UI.modal("选择驻守武将", func(b):
		var current: String = G.player.stations.get(id, "")
		var scores: Dictionary = G.player.city.candidates[id]
		var ids := scores.keys().filter(func(h): return h == current or h not in G.player.stations.values())
		ids.sort_custom(func(a, z):
			if scores[a].output != scores[z].output:
				return scores[a].output > scores[z].output
			if scores[a].civic != scores[z].civic:
				return scores[a].civic > scores[z].civic
			return a < z)
		var actions := UI.row(UI.dock(b), 12)
		var best: String = ids[0] if not ids.is_empty() else ""
		if current != "":
			actions.add_child(UI.wide(UI.button("撤下", func(): await _post_station(id, null))))
		actions.add_child(UI.wide(UI.button("一键驻守", func(): await _post_station(id, best), true, best != "" and best != current)))
		if ids.is_empty():
			b.add_child(UI.label("没有可驻守的武将", 30, UI.DIM))
		for h in ids:
			var hero: Dictionary = G.player.heroes[h]
			var c := G.get_cfg("heroes", h)
			var r := UI.row(b, 14)
			r.add_child(_station_face(h, 100))
			var v := UI.col(r, 4)
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.add_child(UI.label("%s  %d 级  ★%d" % [c.name, int(hero.level), int(hero.stars)], 30, UI.QUALITY[c.quality]))
			if c.has("civic"):
				var specialty: String = G.cfg.rules.station.civic.names[c.civic]
				var extra := int(scores[h].civic)
				var detail := "%s  %s产量 +%d%%" % [specialty, UI.nm(station.resource), extra] if extra > 0 else specialty
				v.add_child(UI.label(detail, 28, UI.BRONZE if extra > 0 else UI.DIM, true))
			v.add_child(UI.label("本建筑产量 +%d%%" % int(scores[h].output), 27, UI.BRONZE))
			v.add_child(UI.label(STATION_BONUS[station.stat] % int(scores[h].city), 27, UI.DIM))
			r.add_child(UI.button("驻守中" if h == current else "驻守", func(): await _post_station(id, h), false, h != current)), 0.72)

func _post_station(id: String, hero) -> void:
	if _posting:
		return
	_posting = true
	var page := UI.top_modal()
	var result = await G.req("city.station", {"building": id, "heroId": hero})
	_posting = false
	if result != null and UI.top_modal() == page:
		UI.close_modal()
