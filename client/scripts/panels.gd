extends Node
## 各类弹窗面板。

var main
var members := {}
var armory
var guild
var expedition
var ledger
var letters
var mailbox
var trend
var lab
var fest
var haste
var academy
var bag
var corps
var _posting := false
const NUMERALS := ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十", "十一", "十二", "十三", "十四", "十五", "十六"]
const BLURB := {"keep": "号令所出。主城等级决定其他建筑与武将的上限。", "farm": "生产粮食，点击气泡收取。", "forest": "生产木材，点击气泡收取。", "quarry": "生产石料，点击气泡收取。", "mine": "生产铁矿，点击气泡收取。", "store": "存放已收取的物资。", "houses": "生产铜钱，点击气泡收取。", "barracks": "招募操练士卒。", "drill": "扩充编队与统御。", "hall": "访求四方贤才。", "academy": "钻研农工与兵法。", "forge": "锻造兵器甲胄。", "clinic": "救治伤兵，重返行伍。", "wall": "加固城防，抵御来犯。", "embassy": "联络诸城，共结同盟。"}
const EFFECTS := {"landCap": "领地上限", "unitCap": "单将带兵", "capacity": "仓储上限", "trainRate": "每秒征兵", "reserveCap": "兵员上限", "teams": "编队数", "command": "单队统御", "drawXp": "每次招募附赠阅历", "researchBonus": "研究提速%", "forgeBonus": "锻造减耗%", "healRate": "每秒治疗", "defense": "城防%", "members": "同盟人数"}
const STATION_BONUS := {"train": "全城征兵速度 +%d%%", "build": "全城建造速度 +%d%%", "wall": "城防上限 +%d%%", "forge": "锻造费用 -%d%%", "clinic": "全城疗伤速度 +%d%%"}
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
			mailbox.scout_levels(b)
		var now_e: Dictionary = c.levels[lv - 1].effect
		if not station.is_empty() and not city.is_empty():
			_station_line(b, station, city)
		if id == "wall" and city.has("wallMax"):
			b.add_child(UI.label("城防上限 %s" % UI.num(city.wallMax), 32, UI.BRONZE))
		if id == "forge" and int(bonuses.get("forge", 0)) > 0:
			b.add_child(UI.label(STATION_BONUS.forge % int(bonuses.forge), 32, UI.BRONZE))
		var open := {"hall": func(): main.go("recruit"), "barracks": barracks, "academy": func(): academy.open(), "forge": forge, "clinic": barracks, "embassy": alliance, "drill": func():
			await main.go("heroes")
			main.screen.show_teams()}
		if lv >= c.levels.size():
			b.add_child(UI.label("已达最高等级", 32))
		else:
			var n: Dictionary = c.levels[lv]
			for k in now_e:
				if now_e[k] == n.effect[k]:
					continue
				var title: String = "基础时产" if k == station.get("resource", "") else EFFECTS.get(k, "%s时产" % UI.nm(k))
				var rate := 1.0 + float(bonuses.get({"trainRate": "train", "healRate": "clinic"}.get(k, ""), 0)) / 100.0
				b.add_child(UI.label("%s  %s → %s" % [title, String.num(float(now_e[k]) * rate, 2), String.num(float(n.effect[k]) * rate, 2)], 32))
			var job := {}
			var busy := 0
			for j in G.player.queues:
				if j.kind == "build":
					busy += 1
					if j.target == id:
						job = j
			if not job.is_empty():
				haste.line(b, job, "扩建中  ")
				b.add_child(UI.button("取消", func(): await G.req("city.cancel", {"queueId": job.id})))
			else:
				b.add_child(UI.label("所需物资", 28, UI.BRONZE))
				b.add_child(UI.amounts(n.cost, true))
				var seconds := ceili(float(n.seconds) * 100 / (100 + int(bonuses.get("build", 0))))
				b.add_child(UI.label("工期 %s" % UI.duration(G.ms(seconds)), 28, UI.DIM))
				var why := ""
				var blocked := false
				if id != "keep" and G.keep() < lv + 1:
					why = "需先将主城升至 %d 级" % (lv + 1)
					blocked = true
				elif id == "keep" and lv + 1 >= int(G.cfg.rules.wallFrom) and int(G.player.buildings.wall) < lv:
					why = "需先将城墙升至 %d 级" % lv
					blocked = true
				elif busy >= int(G.cfg.rules.queues):
					why = "建造队列已满"
				elif not UI.affordable(n.cost):
					why = "物资不足"
				if why != "":
					b.add_child(UI.label(why, 28, Color("d2705c")))
				if blocked:
					var to: String = "wall" if id == "keep" else "keep"
					b.add_child(UI.button("前往%s" % G.get_cfg("buildings", to).name, func():
						UI.close_all()
						main.screen.focus(to)
						building(to), true))
					if open.has(id):
						b.add_child(UI.button("进入%s" % c.name, func():
							UI.close_all()
							open[id].call()))
					return
				b.add_child(UI.button("升至 %d 级" % (lv + 1), func():
					if await G.req("city.upgrade", {"building": id}) != null:
						UI.close_all(), true, why == ""))
		if open.has(id):
			b.add_child(UI.button("进入%s" % c.name, func():
				UI.close_all()
				open[id].call())), 0.6)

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
		var actions := UI.row(b, 12)
		var best: String = ids[0] if not ids.is_empty() else ""
		actions.add_child(UI.wide(UI.button("一键驻守", func(): await _post_station(id, best), true, best != "" and best != current)))
		if current != "":
			actions.add_child(UI.wide(UI.button("撤下", func(): await _post_station(id, null))))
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

func barracks() -> void:
	corps.open()

func forge() -> void:
	armory.open("make")

# ---- 武将 ----
func hero(id: String) -> void:
	var c := G.get_cfg("heroes", id)
	var s := {"tab": "grow", "busy": false, "gain": "", "type": "", "until": 0, "old_power": 0, "old_progress": 0}
	var builder := func(b):
		var h: Dictionary = G.player.heroes.get(id, {})
		match s.tab:
			"grow": _training(b, id, c, h, s)
			"skills": _hero_skills(b, id, c, h)
			"gear": _hero_gear(b, id, h)
			"bio": _hero_bio(b, c)
	var page := UI.modal(c.name, builder, 0.95)
	s.page = page
	page.set_meta("fit", false)
	page.set_meta("full", Time.get_ticks_msec())
	page.color = Color("241912")
	var panel: Control = page.get_child(0)
	panel.anchor_top = 0.46
	panel.anchor_bottom = 0.99
	var frame: Control = panel.get_child(0)
	var head: Control = frame.get_child(0)
	head.hide()
	var tabs := [["grow", "培养"], ["skills", "战法"], ["gear", "装备"], ["bio", "生平"]]
	var nav := UI.tabs(frame, tabs, s.tab, func(k):
		s.tab = k
		var bar: Container = s.tabs
		for i in tabs.size():
			var btn: Button = bar.get_child(i)
			for style in ["normal", "hover"]:
				btn.add_theme_stylebox_override(style, UI.skin("tab_on" if tabs[i][0] == k else "tab", 8))
		var scroll: ScrollContainer = frame.get_child(2)
		scroll.scroll_vertical = 0)
	s.tabs = nav
	frame.move_child(nav, 1)
	var pic := UI.picture("", Vector2.ZERO)
	pic.texture = UI.portrait(id, main.size * Vector2(1, 0.46), 1.0, 0.5)
	pic.anchor_right = 1
	pic.anchor_bottom = 0.46
	pic.material = UI.shader("breathe")
	page.add_child(pic)
	page.move_child(pic, 0)
	var view := Button.new()
	view.flat = true
	view.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	view.set_tooltip_text(Lang.say("查看海报"))
	view.anchor_right = 1
	view.anchor_bottom = 0.46
	view.pressed.connect(func():
		var p := Poster.new()
		p.hero = id
		p.dismiss_on_tap = true
		p.beauty = Beauty.ACTIONS.has(id)
		p.z_index = 60
		page.add_child(p)
		p.run())
	page.add_child(view)
	page.move_child(view, 1)
	var name_l := UI.title(c.name, 62, Color("f3dfae"))
	UI.outline(name_l, 12)
	name_l.anchor_top = 0.46
	name_l.anchor_bottom = 0.46
	name_l.offset_left = 54
	name_l.offset_top = -132
	UI.fit(name_l, main.size.x - 108)
	page.add_child(name_l)
	var meta := UI.label("%s  %s  统御 %d" % [G.rank(c.quality), G.get_cfg("troops", c.troop).name, int(c.command)], 30, UI.QUALITY[c.quality].lightened(0.35))
	UI.outline(meta, 8)
	meta.anchor_top = 0.46
	meta.anchor_bottom = 0.46
	meta.offset_left = 56
	meta.offset_top = -59
	page.add_child(meta)
	var close := UI.button("关闭", UI.close_modal)
	close.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	close.offset_left = -216
	close.offset_right = -40
	close.offset_top = 34 + main.safe_top()
	page.add_child(close)

func _growth(h: Dictionary) -> int:
	if h.is_empty():
		return 0
	return 2 * (int(h.level) - 1) + mini(int(h.stars), int(G.season.starCap)) * 6 + mini(int(h.cultivation), int(G.season.cultivationCap))

func _training(b: Node, id: String, c: Dictionary, h: Dictionary, s: Dictionary) -> void:
	var own := not h.is_empty()
	var gain: String = s.gain if Time.get_ticks_msec() < int(s.until) else ""
	var boosted := not gain.is_empty()
	if own:
		var r := UI.row(b, 12)
		r.add_child(UI.title("战力", 34, UI.BRONZE))
		var chip := Power.chip(G.hero_power(id), 44)
		r.add_child(chip)
		if boosted:
			UI.roll(chip.get_child(1), int(s.old_power), G.hero_power(id))
		UI.spacer(r)
		var notice := UI.label(gain, 28, UI.GREEN, true)
		r.add_child(notice)
		if boosted:
			var tw := notice.create_tween()
			tw.tween_property(notice, "modulate:a", 1.0, 0.12).from(0.0)
			tw.tween_interval(maxf(0, (int(s.until) - Time.get_ticks_msec()) / 1000.0 - 0.28))
			tw.tween_property(notice, "modulate:a", 0.0, 0.16)
	var attrs := UI.row(b)
	for k in UI.STATS:
		attrs.add_child(UI.wide(UI.mid(UI.label("%s  %d" % [UI.nm(k), int(c[k]) + _growth(h)], 30))))
	if c.has("civic"):
		var rules: Dictionary = G.cfg.rules.station
		var specialty: String = rules.civic.names[c.civic]
		var desc := "驻守任意资源建筑时，提高该建筑产量。"
		if c.civic != "all":
			for station in rules.buildings:
				if station.resource == c.civic:
					desc = "驻守%s时，提高%s产量。" % [G.get_cfg("buildings", station.id).name, UI.nm(station.resource)]
					break
		b.add_child(UI.label("内政特长  %s  %s" % [specialty, desc], 28, UI.BRONZE, true))
	if not own:
		b.add_child(UI.label("可在招贤馆招募", 28, UI.DIM))
		return
	var top := mini(int(G.cfg.rules.levelCap), G.keep() * 5)
	var cost := int(h.level) * int(G.cfg.rules.levelXp)
	_grow(b, "等级 %d / %d" % [int(h.level), top], {"xp": cost}, "升级", "hero.levelup", id, s, int(h.level) < top, Vector2(int(h.level), top))
	var shards := int(G.cfg.rules.starShards) * (int(h.stars) + 1)
	_grow(b, "%s  本季上限 %d 星" % ["★".repeat(int(h.stars)) + "☆".repeat(int(G.cfg.rules.starCap) - int(h.stars)), int(G.season.starCap)], {"shards": shards}, "升星", "hero.starup", id, s, int(h.stars) < int(G.cfg.rules.starCap), Vector2(int(h.stars), int(G.cfg.rules.starCap)))
	var el := int(G.cfg.rules.cultivationElixir) + int(h.cultivation)
	_grow(b, "修为 %d  本季上限 %d" % [int(h.cultivation), int(G.season.cultivationCap)], {"elixir": el}, "提升", "hero.cultivate", id, s, int(h.cultivation) < int(G.cfg.rules.cultivationCap))
	var r := UI.row(b, 12)
	r.add_child(UI.title("天赋", 34, UI.BRONZE))
	var names := PackedStringArray()
	for t in G.cfg.talents:
		var lv := int(h.talents.get(t.id, 0))
		if lv:
			names.append("%s%d" % [Lang.say(t.name), lv])
	r.add_child(UI.wide(UI.label("  ".join(names) if not names.is_empty() else "未升级", 28, UI.DIM, true)))
	var btn := UI.button("查看", func(): _talents(id, false))
	r.add_child(btn)
	if _points(h) > 0:
		UI.badge(btn, -1)

func _grow(b: Node, head: String, cost: Dictionary, act: String, type: String, id: String, s: Dictionary, ok: bool, progress := Vector2.ZERO) -> void:
	var r := UI.row(b, 14)
	var v := UI.col(r, 4)
	var title := UI.label(head, 33, UI.GREEN if s.type == type and Time.get_ticks_msec() < int(s.until) else UI.TEXT, true)
	v.add_child(title)
	if progress.y > 0:
		var bar := UI.bar(progress.x, progress.y, 10)
		v.add_child(bar)
		if s.type == type and Time.get_ticks_msec() < int(s.until):
			bar.create_tween().tween_property(bar, "value", progress.x, 0.32).from(float(s.old_progress))
	var k: String = cost.keys()[0]
	v.add_child(UI.label("%s  %s / %s" % [UI.nm(k), UI.num(G.have(k)), UI.num(cost[k])], 27, UI.DIM))
	r.add_child(UI.button(act, func():
		if s.busy:
			return
		s.busy = true
		var old: Dictionary = G.player.heroes[id]
		var old_power := G.hero_power(id)
		var result = await G.req(type, {"heroId": id})
		s.busy = false
		if result == null or not is_instance_valid(s.page) or UI.top_modal() != s.page:
			return
		var now: Dictionary = result.player.heroes[id]
		var diff := _growth(now) - _growth(old)
		s.gain = "%s · %s" % [Lang.say("升级成功" if type == "hero.levelup" else "升星成功" if type == "hero.starup" else "提升成功"), Lang.say("四维 +%d" % diff)] if diff > 0 else Lang.say("升星成功" if type == "hero.starup" else "提升成功")
		s.until = Time.get_ticks_msec() + 1250
		s.old_power = old_power
		s.old_progress = progress.x
		s.type = type
		if type != "hero.cultivate":
			Sfx.play("level")
			Sfx.buzz(24)
		UI.refresh_modal(true)
		if int(result.get("talentPointsGained", 0)) > 0 and _points(now) > 0:
			_talents(id, true), true, ok and G.have(k) >= int(cost[k]) and not s.busy))

func _points(h: Dictionary) -> int:
	var used := 0
	for n in h.talents.values():
		used += int(n)
	return maxi(0, floori(float(h.level) / int(G.cfg.rules.talentEvery)) - used)

func _effect_text(nodes: Array, lv: int) -> String:
	var totals := {}
	for n in nodes.slice(0, lv):
		totals[n.stat] = int(totals.get(n.stat, 0)) + int(n.value)
	var words := PackedStringArray()
	for k in totals:
		words.append("%s +%d%s" % [Lang.say(UI.nm(k)), totals[k], "" if k == "morale" else "%"])
	return " · ".join(words) if lv else Lang.say("无")

func _talents(id: String, pick: bool) -> void:
	var s := {"pick": pick, "selected": "", "busy": false}
	var page := UI.modal("选择天赋" if pick else "天赋", func(b):
		var h: Dictionary = G.player.heroes[id]
		var left := _points(h)
		b.add_child(UI.label("可用 %d 点" % left, 32, UI.BRONZE))
		if not s.pick:
			b.add_child(UI.label("武将每升到 5 的倍数级获得 1 点，可提升一项天赋。", 28, UI.DIM, true))
		for t in G.cfg.talents:
			var lv := int(h.talents.get(t.id, 0))
			var r := UI.row(b, 14)
			var v := UI.col(r, 4)
			v.add_child(UI.title("%s  %d / %d" % [t.name, lv, t.nodes.size()], 34, UI.BRONZE))
			v.add_child(UI.label("%s  %s" % [Lang.say("当前效果"), _effect_text(t.nodes, lv)], 29, UI.TEXT, true))
			if lv < t.nodes.size():
				v.add_child(UI.label("%s  %s" % [Lang.say("下一级效果"), _effect_text(t.nodes, lv + 1)], 28, UI.DIM, true))
			var chosen: bool = s.selected == t.id
			r.add_child(UI.button("已满级" if lv == t.nodes.size() else "已选择" if chosen else "升级", func():
				if not s.busy:
					s.selected = t.id
					UI.refresh_modal(true), chosen, lv < t.nodes.size() and left > 0 and not s.busy))
		var actions := UI.row(b)
		if s.pick:
			actions.add_child(UI.button("稍后再选", UI.close_modal, false, not s.busy))
		elif not h.talents.is_empty():
			actions.add_child(UI.button("重置", func(): _reset_talents(id, s), false, not s.busy))
		UI.spacer(actions)
		actions.add_child(UI.button("确认", func():
			if s.busy:
				return
			s.busy = true
			var result = await G.req("hero.talent", {"heroId": id, "talentId": s.selected})
			s.busy = false
			if not is_instance_valid(s.page) or UI.top_modal() != s.page:
				return
			if result != null:
				Sfx.play("reveal", 0.05)
				s.selected = ""
				if s.pick and _points(result.player.heroes[id]) == 0:
					UI.close_modal()
					return
			UI.refresh_modal(true), true, left > 0 and s.selected != "" and not s.busy)), 0.8)
	s.page = page

func _reset_talents(id: String, s: Dictionary) -> void:
	UI.modal("重置天赋", func(b):
		b.add_child(UI.label("重置后返还全部已用的天赋点。", 30, UI.DIM, true))
		var r := UI.row(b)
		r.add_child(UI.button("取消", UI.close_modal))
		r.add_child(UI.button("确认", func():
			if s.busy:
				return
			s.busy = true
			var top := UI.top_modal()
			var result = await G.req("hero.retalent", {"heroId": id})
			s.busy = false
			if result != null:
				s.selected = ""
				if is_instance_valid(top) and UI.top_modal() == top:
					UI.close_modal(), true)), 0.4)

func _hero_skills(b: Node, id: String, c: Dictionary, h: Dictionary) -> void:
	var own := not h.is_empty()
	_skill(b, c.tacticId, "专属战法", own)
	if not own:
		return
	if G.keep() < 4:
		b.add_child(UI.label("主城 4 级解锁战法升级和学习。", 28, UI.DIM, true))
		return
	for i in 2:
		if i < h.skills.size():
			_skill(b, h.skills[i], "已学战法", true)
		if i <= h.skills.size():
			b.add_child(UI.button("更换第%d战法" % (i + 1) if i < h.skills.size() else "学习战法", func(): _learn(id, i)))

func _hero_gear(b: Node, id: String, h: Dictionary) -> void:
	if h.is_empty():
		b.add_child(UI.label("获得武将后可穿戴装备。", 28, UI.DIM, true))
		return
	if G.keep() < 5:
		b.add_child(UI.label("主城 5 级解锁装备。", 28, UI.DIM, true))
		return
	var g := UI.grid(b, 2)
	for at in G.cfg.gear.slots.size():
		var x := G.gear(h.equipment[at])
		if x.is_empty():
			var slot := UI.cell("res://art/gear/%s.png" % ["gear1", "gear3", "gear17", "gear27"][at], G.cfg.gear.slots[at], Vector2(0, 228), false, "+", func(): armory.equip(id, at))
			slot.get_child(0).modulate = Color(0.42, 0.39, 0.36)
			g.add_child(slot)
		else:
			g.add_child(armory.tile(x, func(): armory.equip(id, at)))

func _hero_bio(b: Node, c: Dictionary) -> void:
	b.add_child(UI.label("“%s”" % c.line, 32, UI.BRONZE, true))
	if Voice.LINES.has(c.id):
		var r := UI.row(b)
		for k in [["meet", "登场"], ["cast", "出招"], ["win", "得胜"]]:
			r.add_child(UI.wide(UI.button(k[1], func(): Voice.say(c.id, k[0]))))
	b.add_child(UI.label(c.bio, 30, UI.TEXT, true))
	for x in G.cfg.bonds:
		if G.hero_base(c.id) in x.heroIds:
			b.add_child(UI.label("羁绊「%s」：%s 中任意 %d 人同队，%s +%d%%" % [x.name, "、".join(x.heroIds.map(func(i): return G.get_cfg("heroes", i).name)), int(x.need), UI.nm(x.stat), int(x.bonus)], 28, UI.DIM, true))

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
		r.add_child(UI.button("升级", func(): await G.req("tactic.upgrade", {"tacticId": id}), false, G.have("manual") >= m and G.have("coin") >= coin))

const MODES := {"active": "主动", "open": "开阵", "follow": "追击", "riposte": "反击", "tide": "循环", "brink": "背水", "slay": "乘胜"}

## 战法图鉴；给出武将与栏位时即为研习。未悟得者写明出处。
func _learn(id := "", slot := 0) -> void:
	var s := {"mode": "all"}
	UI.modal("已学战法" if id != "" else "战法图鉴", func(b):
		if id != "":
			b.add_child(UI.label("学习消耗兵书残页 %d（有 %d）" % [int(G.cfg.rules.learnManual), G.have("manual")], 28, UI.DIM))
		UI.tabs(b, [["all", "全部"]] + MODES.keys().map(func(k): return [k, MODES[k]]), s.mode, func(k): s.mode = k)
		var list: Array = G.cfg.tactics.filter(func(t): return not t.exclusive and (s.mode == "all" or t.mode == s.mode))
		var known := list.filter(func(t): return t.id in G.player.library)
		b.add_child(UI.label("已学习 %d / %d" % [known.size(), list.size()], 28, UI.BRONZE))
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
				r.add_child(UI.button("已学习" if used else "学习", func():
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
		var owned := {}
		for id in G.player.heroes:
			var base := G.hero_base(id)
			if base == id or not owned.has(base):
				owned[base] = id
		for x in G.cfg.bonds:
			var have: int = x.heroIds.filter(func(i): return owned.has(i)).size()
			var v := UI.card(b, UI.BRONZE if have >= int(x.need) else UI.EDGE)
			v.add_child(UI.label("%s   任意 %d 人同队，%s +%d%%" % [x.name, int(x.need), UI.nm(x.stat), int(x.bonus)], 30, UI.BRONZE if have >= int(x.need) else UI.TEXT, true))
			var f := HFlowContainer.new()
			f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.add_child(f)
			for i in x.heroIds:
				var c := UI.face(owned.get(i, i), Vector2(96, 108))
				c.modulate = Color.WHITE if owned.has(i) else Color(0.4, 0.38, 0.36)
				f.add_child(c), 0.88)

# ---- 编队 ----
func team(id: String) -> void:
	var t: Dictionary = G.player.teams.get(id, {})
	var s := {"ids": t.get("heroIds", []).duplicate(), "f": t.get("formation", "wedge"), "b": {}}
	var old: Array = t.get("branches", [null, null, null])
	for i in s.ids.size():
		s.b[s.ids[i]] = old[i]
	UI.modal("编成第%s队" % id, func(b):
		var limit := int(G.effect("drill").command)
		var used := 0
		var r := UI.row(b)
		for i in 3:
			var v := UI.col(r, 6)
			if i < s.ids.size():
				var c := G.get_cfg("heroes", s.ids[i])
				used += int(c.command)
				v.add_child(UI.hero_card(s.ids[i], Vector2(290, 400), "主将" if i == 0 else ""))
				v.add_child(UI.fit(UI.label(c.name, 26), 290))
				_arm(v, s, s.ids[i])
				v.add_child(UI.button("撤下", func():
					s.ids.remove_at(i)
					UI.refresh_modal(true)))
			else:
				var e := Panel.new()
				e.custom_minimum_size = Vector2(290, 400)
				e.add_theme_stylebox_override("panel", UI.skin("tab"))
				v.add_child(e)
		b.add_child(UI.label("统御 %d / %d" % [used, limit], 30, UI.TEXT if used <= limit else Color("d2705c")))
		if s.ids.size() == 3 and used <= limit:
			var force := UI.row(b)
			force.add_child(UI.label("战力", 30, UI.BRONZE))
			_gauge(force, id, s)
		for x in G.cfg.bonds:
			if s.ids.filter(func(i): return G.hero_base(i) in x.heroIds).size() >= int(x.need):
				b.add_child(UI.label("羁绊「%s」已激活：全队%s +%d%%" % [x.name, UI.nm(x.stat), int(x.bonus)], 28, UI.GREEN))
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
			if await G.save_team(id, s.ids, s.f, s.ids.map(func(h): return s.b.get(h))):
				UI.close_modal(), true, s.ids.size() == 3 and used <= limit))
		if G.player.teams.has(id):
			b.add_child(UI.button("沙盘推演", func(): lab.open(id)))
		b.add_child(UI.label("点选武将上阵", 28, UI.DIM))
		var g := GridContainer.new()
		g.columns = 3
		b.add_child(g)
		var bases: Array = s.ids.map(G.hero_base)
		for hid in G.sorted_heroes():
			var other := G.hero_team(hid)
			if G.hero_base(hid) in bases or (other != "" and other != id):
				continue
			var tile = preload("res://scripts/heroes.gd").hero_tile(hid, func():
				if s.ids.size() < 3:
					s.ids.append(hid)
					UI.refresh_modal(true), Vector2(290, 418))
			g.add_child(tile), 0.9)

## 该将所带之兵：两支俱开时是一枚可换的按钮，否则只写名号。
func _arm(v: Node, s: Dictionary, hero: String) -> void:
	var troop: String = G.get_cfg("heroes", hero).troop
	var c := Corps.of(troop)
	if not c.get("both", false):
		var l := UI.fit(UI.label(Corps.title_of(hero), 25, UI.BRONZE), 290)
		# 与旁边可换支的按钮同高，下面的「撤下」方能齐平
		if G.player.corps.values().any(func(x): return x.get("both", false)):
			l.custom_minimum_size.y = 104
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.add_child(l)
		return
	var now := Corps.fielded(hero, s.b.get(hero))
	var b := UI.button("%s ⇄" % Corps.card(troop, int(c.rank), now).name, func():
		s.b[hero] = "b" if now == "a" else "a"
		var x := Corps.branch_of(troop, s.b[hero])
		UI.toast("%s：%s" % [x.name, x.trait])
		UI.refresh_modal(true))
	b.custom_minimum_size = Vector2(290, 104)
	b.icon = Crest.portrait(troop, int(c.rank), now)
	b.add_theme_constant_override("icon_max_width", 56)
	b.add_theme_font_size_override("font_size", 20 if Lang.en else 28)
	b.clip_text = true
	v.add_child(b)

## 试排的阵容由服务器估量；同一阵容只问一次。
func _gauge(r: Node, id: String, s: Dictionary) -> void:
	var arms: Array = s.ids.map(func(h): return s.b.get(h))
	var key := str(s.ids, s.f, arms)
	if s.get("asked", "") != key:
		var d = await G.req("power.team", {"teamId": id, "heroIds": s.ids.duplicate(), "formation": s.f, "branches": arms}, true)
		if d == null:
			return
		s.asked = key
		s.power = d.power
	if is_instance_valid(r) and s.asked == key:
		r.add_child(Power.chip(s.power, 40))

func _best(id: String, limit: int) -> Array:
	var pool := G.sorted_heroes().filter(func(h): return G.hero_team(h) in ["", id])
	var bases := pool.map(G.hero_base)
	var best := []
	var score := -1
	for i in pool.size():
		for j in range(i + 1, pool.size()):
			for k in range(j + 1, pool.size()):
				if bases[i] == bases[j] or bases[i] == bases[k] or bases[j] == bases[k]:
					continue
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

## 选一队行事。field 为空时只选队伍（战役等）；为 {at, action, times} 时是大地图出征，
## action 收到（队伍，{stay, arrive}），并可由野外驻地接着出发。
## foe 为敌军战力，full 为真则按满编演武计；大地图上由所指地块自行查得。
func pick_team(heading: String, action: Callable, field := {}, foe := 0, full := false, rank := 0) -> void:
	var s := {"arrive": 0.0, "stay": false}
	var away := {}
	var strikes := []
	if not field.is_empty():
		var d = await G.req("map.view", {"q": field.at.q, "r": field.at.r, "radius": 0}, true)
		if d == null:
			return
		var post := Power.guard(d, field)
		foe = int(post.get("power", 0))
		rank = int(post.get("rank", 0))
		for m in d.marches:
			if m.playerId == G.player.id:
				away[m.teamId] = m
		for o in guild.info.get("alliance", {}).get("orders", []) if G.player.allianceId != null else []:
			if float(o.get("strike", 0)) > G.now() and int(o.q) == int(field.at.q) and int(o.r) == int(field.at.r):
				strikes.append([float(o.strike), "军令 %s" % G.hour(o.strike)])
	var kind: String = field.get("action", "")
	var world: Node = main.screen if main.current == "world" else null
	# 与人为敌之举会摘下自家的免战牌，点将时先说明白
	var hostile := false
	if world != null and kind in ["contest", "siege", "raze", "scout", "rally"]:
		var h := Vector2i(int(field.at.q), int(field.at.r))
		var holder = world.cities.get(h, {}).get("allianceId")
		hostile = world._rel(h) == "enemy" or holder != null and holder != G.player.allianceId
	var sheet := UI.modal(heading, func(b):
		if kind == "scout":
			mailbox.scout_levels(b)
		if hostile and bag.shield().size() and not G.rookie():
			b.add_child(UI.label("当前处于免战状态，此操作将解除免战。", 30, Color("e08a72"), true))
		if G.player.teams.is_empty():
			b.add_child(UI.label("尚未编成队伍。", 32, UI.DIM))
			b.add_child(UI.button("前往编队", func(): team("1"), true))
			return
		# 约时与留驻是会战的讲究，初来乍到者先不必看
		if world != null and not kind in ["", "rally"] and G.keep() >= 5:
			b.add_child(UI.label("抵达时间", 28, UI.BRONZE))
			world._times(b, s, "arrive", "立即", strikes)
			if kind in ["occupy", "contest", "sweep", "farm", "drill"]:
				var k := UI.button("完成后：原地驻守" if s.stay else "完成后：返回营地", func():
					s.stay = not s.stay
					UI.refresh_modal(true))
				b.add_child(k)
		for t in G.player.teams.values():
			_team_card(b, t, away.get(t.teamId, {}), field, func(): await action.callv([t.teamId, s] if not field.is_empty() else [t.teamId]), foe, full, rank)
		b.add_child(UI.label("从主城或营地出征时，会自动补满兵力。", 26, UI.DIM)), 0.55 if field.is_empty() else 0.86)
	if field.is_empty():
		return
	# 队伍在外归来，页上随即可点，不必关了重开
	var heard := func(what: String, data):
		if what == "march.update" and data.playerId == G.player.id:
			if data.status == "done":
				away.erase(data.teamId)
			else:
				away[data.teamId] = data
			if UI.top_modal() == sheet:
				UI.refresh_modal(true)
	G.pushed.connect(heard)
	sheet.tree_exiting.connect(func(): G.pushed.disconnect(heard))

func _team_card(b: Node, t: Dictionary, m: Dictionary, field: Dictionary, go: Callable, foe := 0, full := false, rank := 0) -> void:
	var v := UI.card(b)
	var war: bool = not field.is_empty() and not field.action in ["garrison", "scout"]
	var cost := int(G.cfg.rules.vigor.rookie if G.rookie() else G.cfg.rules.vigor.cost) * int(field.get("times", 1)) if war else 0
	var idle: bool = m.is_empty() or m.status == "stationed"
	if not field.is_empty():
		var where: String = "在主城" if m.is_empty() else "驻于（%d，%d）" % [int(m.to.q), int(m.to.r)] if m.status == "stationed" else "行军中或忙碌中"
		var h := UI.row(v)
		h.add_child(UI.label(where, 28, UI.DIM if m.is_empty() else UI.BRONZE))
		UI.spacer(h)
		var eta := UI.label("", 27, UI.DIM)
		h.add_child(eta)
		if idle:
			_eta(eta, UI.col(v, 0), t, field)
		elif m.status in ["outbound", "returning"]:
			h.add_child(UI.countdown(m.start, m.end, "返回 " if m.status == "returning" else "抵达 "))
	var based: bool = m.is_empty() or m.get("base") != null
	var mine := int(t.get("full" if full else "ready" if based else "power", 0))
	if foe > 0:
		Power.versus(v, mine, foe)
		Power.hint(v, t, mine, foe, rank)
	else:
		v.add_child(Power.chip(mine, 34))
	var r := UI.row(v)
	for i in 3:
		var c := UI.col(r, 2)
		c.add_child(UI.hero_card(t.heroIds[i], Vector2(216, 268)))
		var stock := G.vigor(t.heroIds[i])
		c.add_child(UI.label("兵 %d" % int(t.troops[i]), 25, UI.DIM))
		if not field.is_empty():
			c.add_child(UI.label("体力 %d" % stock, 25, UI.DIM if stock >= cost else Color("d2705c")))
	var fit := not war or G.team_vigor(t) >= cost
	if not fit and idle and bag.has("vigor") > 0:
		v.add_child(UI.button("使用壮行酒，全队体力 +%d（剩余 %d）" % [int(G.get_cfg("items", "vigor").value), bag.has("vigor")], func(): await bag.toast_to(t.teamId)))
	r.add_child(UI.button("第%s队\n出征" % t.teamId if fit else "第%s队\n体力不足" % t.teamId, func():
		# 主城与营地里的队伍先补员；驻在野外的，有多少兵便带多少
		var base: bool = m.is_empty() or (m.get("base") != null and int(m.base.q) == int(m.to.q) and int(m.base.r) == int(m.to.r))
		if (field.is_empty() or base) and not await G.refill(t.teamId):
			return
		await go.call(), true, idle and fit))

## 该队的路程，以及目的地的地利于它是好是坏。
func _eta(l: Label, geo: Node, t: Dictionary, field: Dictionary) -> void:
	var d = await G.req("march.plan", {"teamId": t.teamId, "q": field.at.q, "r": field.at.r}, true)
	if d != null and is_instance_valid(l):
		l.text = "无法通行" if d.seconds == null else "行军 %s" % UI.duration(G.ms(d.seconds))
		if main.current == "world" and not field.action in ["scout", "farm", "drill"]:
			main.screen._edges(geo, d.ground, 1 if field.action == "garrison" else 0, t.heroIds)

## 播放战报，至玩家返回为止。drill 为演武，不计伤亡。
## more 为战果页上接着打的去处：[标识, 字样, 何种胜负时出现（空为皆可）]；返回玩家所选的标识。
func play(report: Dictionary, rewards = {}, drill := false, more := []) -> String:
	var w := G.Waiter.new()
	var b = preload("res://scripts/battle.gd").new()
	b.report = report
	b.rewards = rewards if rewards != null else {}
	b.drill = drill
	b.more = more
	var pick := {"id": ""}
	b.finish = func(id := ""):
		pick.id = id
		w.done.emit(null)
	main.add_child(b)
	await w.done
	return pick.id

func daily_ready() -> bool:
	return ledger.any_ready() or fest.ready()

func daily() -> void:
	ledger.open()

## 天下大事：结盟、宣战、破城，全区可见。
func chronicle() -> void:
	var d = await G.req("chronicle.list")
	if d == null:
		return
	UI.page("天下大事", "p_trend", func(b):
		if d.rows.is_empty():
			UI.empty(b, "res://art/map/b_beacon.png", "暂无军情")
		for x in d.rows:
			var v := UI.card(b)
			v.add_child(UI.label(x.text, 31, UI.TEXT, true))
			v.add_child(UI.label(_when(x.at), 25, UI.DIM)), 0.16)

func mail() -> void:
	mailbox.open()

func reports() -> void:
	UI.page("战报", "council", func(b):
		if G.player.reports.is_empty():
			UI.empty(b, "res://art/icons/spear.png", "暂无战报")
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
			if x.has("arms"):
				v.add_child(UI.label("敌军 %s" % Corps.roll(x.arms[1]), 25, UI.DIM, true))
			v.add_child(UI.label(_when(x.at), 25, UI.DIM))
			var two := UI.col(r, 8)
			two.size_flags_horizontal = Control.SIZE_SHRINK_END
			two.add_child(UI.button("观战", func():
				var d = await G.req("report.get", {"reportId": x.id})
				if d != null and d.get("report") != null:
					UI.close_all()
					play(d.report)))
			two.add_child(UI.button("分享", func(): letters.share({"kind": "report", "id": x.id}))), 0.16)

func _when(at: float) -> String:
	var z := int(Time.get_time_zone_from_system().bias) * 60
	var t := Time.get_datetime_dict_from_unix_time(int(at / 1000) + z)
	return ("%d/%d %02d:%02d" if Lang.en else "%d月%d日 %02d:%02d") % [t.month, t.day, t.hour, t.minute]

func ranks() -> void:
	await _ranks("power")

func _ranks(kind: String) -> void:
	var d = await G.req("rank.list", {"kind": kind})
	if d == null:
		return
	UI.page("榜单", "p_rank", func(b):
		var h := UI.grid(b, 3, 10)
		for k in [["power", "个人战力"], ["might", "同盟战力"], ["player", "个人功勋"], ["alliance", "州郡积分"]]:
			h.add_child(UI.button(k[1], func():
				UI.close_modal()
				await _ranks(k[0]), k[0] == kind))
		if d.rows.is_empty():
			UI.empty(b, "res://art/icons/laurel.png", "暂无上榜者")
		h.add_child(UI.button("天下大事", chronicle))
		for k in h.get_children():
			k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for i in d.rows.size():
			var x: Dictionary = d.rows[i]
			var r := UI.row(UI.card(b, UI.BRONZE if i < 3 else UI.EDGE), 22)
			var medal := UI.art("res://art/orn/boss.png", 84)
			medal.self_modulate = [Color(1.25, 1.1, 0.8), Color(0.95, 1, 1.05), Color(0.95, 0.72, 0.55)][i] if i < 3 else Color(0.42, 0.4, 0.38)
			r.add_child(medal)
			var n := UI.title("%d" % (i + 1), 44 if i < 3 else 34, Color("fff0cf") if i < 3 else UI.DIM)
			n.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			UI.center(n)
			UI.outline(n, 10, Color(0.1, 0.06, 0.03))
			medal.add_child(n)
			if kind in ["power", "player"]:
				r.add_child(letters.card.name_button(x.id, x.name))
			else:
				r.add_child(UI.label(x.name, 34))
			UI.spacer(r)
			r.add_child(UI.title(UI.num(x.score), 38)), 0.16)

func chat() -> void:
	await letters.open()

func alliance() -> void:
	await guild.open()

const TERMS := "https://github.com/ZhangJunQiu-Alan/shanhe-tongqi/blob/main/docs/PRIVACY.md"

func _account_credentials(binding: bool) -> void:
	var caption := "绑定账号" if binding else "修改密码"
	var sheet := UI.modal(caption, func(b):
		var first: LineEdit
		var form := preload("res://scripts/login.gd")
		if binding:
			b.add_child(UI.label("绑定后可在其他设备登录，游戏进度会保留。", 30, UI.DIM, true))
			first = UI.field("用户名", 20, 88, "", true)
			b.add_child(first)
		else:
			first = form.password_field(b, "当前密码")
		var secret := form.password_field(b, "密码" if binding else "新密码")
		var busy := [false]
		b.add_child(UI.button("确认", func():
			if busy[0]:
				return
			busy[0] = true
			var args := {"password": secret.text}
			args["username" if binding else "current"] = first.text.strip_edges() if binding else first.text
			var d = await G.req("account.bind" if binding else "account.password", args)
			busy[0] = false
			if d != null:
				G.update_account(d, binding)
				UI.close_all()
				UI.toast("账号已绑定" if binding else "密码已修改"), true)), 0.5)
	sheet.set_meta("static", true)

func _erase() -> void:
	var sheet := UI.modal("注销账号", func(b):
		b.add_child(UI.label("注销会删除账号和所有区服的角色，无法恢复。请输入当前角色名以确认。", 30, UI.TEXT, true))
		var who := UI.label(G.player.name, 34, UI.BRONZE)
		b.add_child(who)
		var e := UI.field("", 32, 88)
		b.add_child(e)
		b.add_child(UI.button("永久注销", func():
			# 默认名号在英文界面显示为译名，照所见输入亦可
			var typed := e.text.strip_edges()
			if await G.req("account.erase", {"name": G.player.name if typed == Lang.say(G.player.name) else typed}) != null:
				UI.close_all()
				G.return_to_login("", true), true)), 0.55)
	sheet.set_meta("static", true)

func more() -> void:
	UI.modal("更多", func(b):
		var s := G.season
		b.add_child(UI.label("第 %d 赛季 · 第 %d 天 · %s" % [int(s.number), int(s.day), s.phase], 34, UI.BRONZE))
		b.add_child(UI.label("赛季共 %d 天。结束后城池、领地、资源、兵力、科技与武将等级重置；武将、星级、修为、战法、装备、求贤令与保底进度全部保留。" % int(G.cfg.season.days), 28, UI.DIM, true))
		b.add_child(UI.button("行囊", func(): bag.open(), true))
		var r := UI.row(b)
		var e := UI.field("", 8, 88, Lang.say(G.player.name), true)
		r.add_child(e)
		r.add_child(UI.button("改名", func():
			var n := e.text.strip_edges()
			e.release_focus()
			if await G.req("player.rename", {"name": n}) != null:
				UI.toast("角色名已更改")))
		var name_: String = G.player.name
		var old_name := name_.length() == 8 and name_.begins_with("城主") and name_.substr(2).is_valid_hex_number()
		b.add_child(UI.label("首次改名免费。" if old_name else "改名消耗 1 张更名帖，现有 %d 张。" % bag.has("rename"), 26, UI.DIM, true))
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
		for k in [["bgm", "配乐"], ["sfx", "音效"], ["voice", "武将语音"]]:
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
		b.add_child(UI.toggle(func(): return "战法特写：%s" % ["每次完整播放", "每将每日完整播放一次", "仅精简播放"][Sfx.show], func():
			Sfx.show = (Sfx.show + 1) % 3
			Sfx.save()))
		b.add_child(UI.toggle(func(): return "消息推送：开" if Sfx.herald else "消息推送：关", func():
			Sfx.herald = not Sfx.herald
			Sfx.save()
			Herald.refresh(true)))
		b.add_child(UI.label("离线时，敌军来袭、同盟集结、建筑建成、队伍返回都会推送手机通知。战况约每15分钟检测一次。", 26, UI.DIM, true))
		UI.share(b, [UI.toggle(func(): return "触感反馈：开" if Sfx.haptic else "触感反馈：关", func():
			Sfx.haptic = not Sfx.haptic
			Sfx.save()
			Sfx.buzz(25)), UI.toggle(func(): return "指引与剧情：开" if Sfx.guide else "指引与剧情：关", func():
			Sfx.guide = not Sfx.guide
			Sfx.save())])
		b.add_child(UI.label("武将语音由人工智能合成，声线均为虚构。", 26, UI.DIM, true))
		b.add_child(UI.toggle(func(): return "协助改进（上报错误）：开" if Watch.on else "协助改进（上报错误）：关", func(): Watch.use(not Watch.on)))
		b.add_child(UI.label("仅在出错或闪退时上报版本、机型、系统、内存、当前界面与错误信息，不含昵称、聊天与账号。", 26, UI.DIM, true))
		b.add_child(UI.label("账号", 34))
		b.add_child(UI.label("%s  ·  %s" % [G.username, G.realm_label(G.realm_number)], 28, UI.DIM))
		UI.share(b, [UI.button("绑定账号", func(): _account_credentials(true)) if G.username.is_empty() else UI.button("修改密码", func(): _account_credentials(false)), UI.button("切换账号", G.switch_account)])
		UI.share(b, [UI.button("隐私与条款", func(): OS.shell_open(TERMS)), UI.button("注销账号", _erase)])
		if G.dev:
			b.add_child(UI.title("试玩工具", 36))
			b.add_child(UI.label("当前时间流速 %d 倍" % int(s.timeScale), 28, UI.DIM))
			b.add_child(UI.button("补给一批物资", func():
				if await G.req("dev.grant") != null:
					UI.toast("物资已送达")))
			var ch := int(G.quest().get("chapter", 0))
			if ch > 0:
				b.add_child(UI.button("直接完成%s" % ("完成前四章，解锁世界" if ch <= 4 else "第 %d 章" % ch), func():
					if await G.req("dev.skipChapter", {"chapter": maxi(ch, 4)}) != null:
						UI.close_all()
						UI.toast("前四章已完成" if ch <= 4 else "本章已完成"))))
