extends Node
## 沙盘：两军推演与全区对战统计。
var main
var s := {"tab": "run", "a": "1", "side": "foe", "ids": [], "f": "wedge", "level": 30, "ground": "plain", "out": null, "find": "全部", "meta": {}}

func open(team := "") -> void:
	if G.keep() < 5:
		UI.toast("主城 5 级后开放沙盘")
		return
	if G.player.teams.is_empty():
		UI.toast("请先配置队伍")
		return
	s.a = team if team != "" else s.a if G.player.teams.has(s.a) else G.player.teams.keys()[0]
	s.out = null
	var parent := UI.view_id()
	var m = await G.req("lab.meta")
	if m == null or UI.view_id() != parent:
		return
	s.meta = m
	UI.page("沙盘推演", "council", _build, 0.13)

func _build(b: Node) -> void:
	UI.tabs(b, [["run", "推演"], ["hero", "武将胜率"], ["squad", "热门阵容"]], s.tab, func(k): s.tab = k)
	match s.tab:
		"run": _run(b)
		"hero": _heroes(b)
		"squad": _squads(b)

func _line(b: Node, ids: Array, tap := Callable()) -> void:
	var r := UI.row(b, 10)
	for i in 3:
		if i < ids.size():
			var c := UI.face(ids[i], Vector2(150, 168))
			r.add_child(c)
			if tap.is_valid():
				c.mouse_filter = Control.MOUSE_FILTER_STOP
				c.gui_input.connect(func(e):
					if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
						tap.call(i))
		else:
			var e := Panel.new()
			e.custom_minimum_size = Vector2(150, 168)
			e.add_theme_stylebox_override("panel", UI.skin("tab"))
			r.add_child(e)
	r.add_child(UI.label((", " if Lang.en else "、").join(ids.map(func(i): return Lang.say(G.get_cfg("heroes", i).name))), 27, UI.DIM, true))

func _run(b: Node) -> void:
	b.add_child(UI.label("双方按你的带兵上限满兵出战，连续模拟60场，无战损。", 28, UI.DIM, true))
	var mine := UI.card(b, UI.BRONZE)
	mine.add_child(UI.title("我军", 36))
	UI.tabs(mine, G.player.teams.keys().map(func(k): return [k, "%s队" % k]), s.a, func(k): s.a = k; s.out = null)
	_line(mine, G.player.teams[s.a].heroIds)
	var foe := UI.card(b, UI.RED)
	foe.add_child(UI.title("假想敌", 36))
	_line(foe, s.ids, func(i):
		s.ids.remove_at(i)
		s.out = null
		UI.refresh_modal(true))
	var fr := UI.tabs(foe, G.cfg.formations.map(func(x): return [x.id, x.name]), s.f, func(k): s.f = k; s.out = null)
	fr.add_theme_constant_override("separation", 6)
	var lr := UI.row(foe, 10)
	lr.add_child(UI.label("武将 %d 级" % int(s.level), 30))
	UI.spacer(lr)
	for d in [-10, -1, 1, 10]:
		lr.add_child(UI.button("%+d" % d, func():
			s.level = clampi(int(s.level) + d, 1, int(G.cfg.rules.levelCap))
			s.out = null
			UI.refresh_modal(true)))
	var where := UI.card(b)
	var land := G.find(G.cfg.grounds.list, s.ground)
	where.add_child(UI.title("战场", 36))
	UI.tabs(where, G.cfg.grounds.list.map(func(x): return [x.id, x.name]), s.ground, func(k): s.ground = k; s.out = null)
	where.add_child(UI.label("我军为攻方。%s" % land.note, 28, UI.DIM, true))
	for r in land.rules:
		where.add_child(UI.label(r.text, 28, UI.BRONZE))
	UI.dock(b).add_child(UI.button("推演", func():
		var modal := UI.view_id()
		var args := _args()
		var d = await G.req("lab.run", args)
		if d != null and UI.view_id() == modal and args == _args():
			s.out = d
			UI.refresh_modal(true), true, s.ids.size() == 3))
	if s.out != null:
		var o: Dictionary = s.out
		var v := UI.card(b, UI.BRONZE)
		var rate := roundi(100.0 * float(o.win) / float(o.n))
		v.add_child(UI.title("胜率 %d%%" % rate, 60, Color("f0cf8c") if rate >= 50 else Color("d2705c")))
		v.add_child(UI.bar(rate, 100, 20))
		v.add_child(UI.label("胜 %d   平 %d   负 %d   平均 %.1f 回合" % [int(o.win), int(o.draw), int(o.loss), float(o.rounds)], 30))
		v.add_child(UI.label("平均战损 %d%%   歼敌 %d%%" % [roundi(float(o.lossRate) * 100), roundi(float(o.killRate) * 100)], 28, UI.DIM))
		v.add_child(UI.button("观看战斗回放", func(): main.panels.play(o.report, {}, true)))
	if s.ids.size() < 3:
		b.add_child(UI.label("选择武将，配置对手阵容", 28, UI.BRONZE))
		UI.tabs(b, [["全部", "全部"]] + G.cfg.troops.filter(func(x): return G.cfg.heroes.any(func(h): return h.troop == x.id)).map(func(x): return [x.id, x.name]), s.find, func(k): s.find = k)
		var g := UI.grid(b, 6, 8)
		var bases: Array = s.ids.map(G.hero_base)
		for h in G.cfg.heroes:
			if G.hero_base(h.id) in bases or (s.find != "全部" and h.troop != s.find):
				continue
			var k := Button.new()
			k.custom_minimum_size = Vector2(150, 206)
			for st in ["normal", "hover", "pressed", "focus"]:
				k.add_theme_stylebox_override(st, StyleBoxEmpty.new())
			k.mouse_filter = Control.MOUSE_FILTER_PASS
			var f := UI.face(h.id, Vector2(150, 168))
			k.add_child(f)
			var l := UI.label(h.name, 25)
			l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			l.offset_top = -58 if Lang.en else -36
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			if Lang.en:
				# 英文名折两行，字号齐一
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				l.add_theme_font_size_override("font_size", 23)
				l.add_theme_constant_override("line_spacing", -6)
				k.custom_minimum_size.y = 228
			else:
				UI.fit(l, 160)
			k.add_child(l)
			UI.juice(k, "tab")
			k.pressed.connect(func():
				if s.ids.size() < 3:
					s.ids.append(h.id)
				s.out = null
				UI.refresh_modal(true))
			g.add_child(k)

func _rate(x: Dictionary) -> String:
	return "%d 战   胜率 %d%%" % [int(x.n), roundi(100.0 * float(x.win) / float(x.n))]

func _heroes(b: Node) -> void:
	b.add_child(UI.label("我的对战：%d 战 %d 胜" % [int(s.meta.duel), int(s.meta.win)], 32, UI.BRONZE))
	b.add_child(UI.label("本赛季本区玩家对战统计，出场过少不计入。", 27, UI.DIM, true))
	if s.meta.heroes.is_empty():
		b.add_child(UI.label("暂无足够战报数据。", 30, UI.DIM))
	for i in s.meta.heroes.size():
		var x: Dictionary = s.meta.heroes[i]
		var r := UI.row(UI.card(b, UI.BRONZE if i < 3 else UI.EDGE), 18)
		r.add_child(UI.title(str(i + 1), 40, UI.BRONZE))
		r.add_child(UI.face(x.id, Vector2(110, 124)))
		var v := UI.col(r, 4)
		v.add_child(UI.label(G.get_cfg("heroes", x.id).name, 32))
		v.add_child(UI.label(_rate(x), 28, UI.DIM))

func _squads(b: Node) -> void:
	if s.meta.squads.is_empty():
		b.add_child(UI.label("暂无足够战报数据。", 30, UI.DIM))
	for x in s.meta.squads:
		var v := UI.card(b)
		var ids: Array = Array(x.id.split(","))
		_line(v, ids)
		var r := UI.row(v)
		r.add_child(UI.label(_rate(x), 30, UI.BRONZE))
		UI.spacer(r)
		r.add_child(UI.button("设为对手", func():
			s.ids = ids
			s.out = null
			s.tab = "run"
			UI.refresh_modal(true)))

func _args() -> Dictionary:
	return {"a": {"teamId": s.a}, "b": {"heroIds": s.ids.duplicate(), "formation": s.f, "level": int(s.level)}, "ground": s.ground}
