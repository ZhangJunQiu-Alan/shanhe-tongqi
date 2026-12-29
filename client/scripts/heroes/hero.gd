extends Node
## 武将详情：培养、战法、装备、生平、天赋与羁绊。
var main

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
	var meta := UI.label("%s  统御 %d  带%s攻击生命 +%d%%" % [G.rank(c.quality), int(c.command), Lang.say(Corps.camp_of(c.troop).arm), G.affinity(id, c.troop)], 30, UI.QUALITY[c.quality].lightened(0.35))
	UI.outline(meta, 8)
	meta.anchor_top = 0.46
	meta.anchor_bottom = 0.46
	meta.offset_left = 56
	meta.offset_top = -59
	page.add_child(meta)
	var close := UI.glyph("g_close", "关闭", UI.close_modal)
	close.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	close.offset_left = -128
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
		if not is_instance_valid(s.page) or UI.top_modal() != s.page:
			return
		if result == null:
			UI.refresh_modal(true)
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
		var actions := UI.row(UI.dock(b))
		if s.pick:
			actions.add_child(UI.wide(UI.button("稍后再选", UI.close_modal, false, not s.busy)))
		elif not h.talents.is_empty():
			actions.add_child(UI.wide(UI.button("重置", func(): _reset_talents(id, s), false, not s.busy)))
		actions.add_child(UI.wide(UI.button("确认", func():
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
			UI.refresh_modal(true), true, left > 0 and s.selected != "" and not s.busy))), 0.8)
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
			var slot := UI.cell("res://art/gear/%s.png" % ["gear1", "gear3", "gear17", "gear27"][at], G.cfg.gear.slots[at], Vector2(0, 228), false, "+", func(): main.panels.armory.equip(id, at))
			slot.get_child(0).modulate = Color(0.42, 0.39, 0.36)
			g.add_child(slot)
		else:
			g.add_child(main.panels.armory.tile(x, func(): main.panels.armory.equip(id, at)))

func _hero_bio(b: Node, c: Dictionary) -> void:
	b.add_child(UI.label("“%s”" % c.line, 32, UI.BRONZE, true))
	var r := UI.row(b)
	for k in [["meet", "登场"], ["cast", "出招"], ["win", "得胜"]] if Voice.LINES.has(c.id) else [["meet", "登场"]]:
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
					var modal := UI.top_modal()
					if await G.req("tactic.learn", {"heroId": id, "slot": slot, "tacticId": t.id}) != null:
						UI.close_if(modal), true, not used and G.have("manual") >= int(G.cfg.rules.learnManual))), 0.88)

func _source(x: String) -> String:
	if x == "shop":
		return "出处：同盟商店"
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
