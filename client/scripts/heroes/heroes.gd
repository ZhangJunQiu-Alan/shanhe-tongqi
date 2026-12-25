extends GameScreen
var tab := "heroes"
var list: VBoxContainer
var tabs: HBoxContainer

func setup() -> void:
	tabs = UI.row(body)
	list = UI.scroll(body)

func show_teams() -> void:
	tab = "teams"
	refresh()

var _mark := 0
var _tiles := []

## 只画看得见的几排，滚到哪里画到哪里。
func _process(_d: float) -> void:
	if _tiles.is_empty() or not is_visible_in_tree():
		return
	var view: Rect2 = list.get_parent().get_global_rect().grow_individual(0, 200, 0, 700)
	var most := [4] # 每帧至多添四张，滚得再快也不顿
	_tiles = _tiles.filter(func(b):
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			return false
		if most[0] == 0 or b.size.y < 1 or not view.intersects(b.get_global_rect()):
			return true
		most[0] -= 1
		b.get_meta("fill").call()
		return false)

func refresh() -> void:
	# 与本页有关的数据没变就不重排；兵力、资源时时在动，多数与武将无关
	var p: Dictionary = G.player
	var mark := hash([tab, Lang.en, p.heroes, p.get("power", {}).get("heroes"), p.teams if tab == "teams" else p.teams.values().map(func(t): return t.heroIds), G.quest().get("id", ""), [p.buildings, p.get("caps")] if tab == "teams" else []])
	if mark == _mark:
		return
	_mark = mark
	_tiles.clear()
	UI.clear(tabs)
	for t in [["heroes", "武将"], ["teams", "编队"], ["codex", "图鉴"]]:
		var b := UI.button(t[1], func():
			tab = t[0]
			refresh(), tab == t[0])
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		tabs.add_child(b)
	UI.clear(list)
	match tab:
		"heroes": _grid(G.sorted_heroes(), true)
		"codex":
			var ids: Array = G.index.heroes.keys()
			list.add_child(UI.label("已结识 %d / %d 位名将。全部武将都可通过招贤获得。" % [G.player.heroes.size(), ids.size()], 28, UI.DIM, true))
			var r := UI.row(list)
			for k in [["战法图鉴", main.panels._learn], ["羁绊图鉴", main.panels.bonds]]:
				r.add_child(UI.wide(UI.button(k[0], func(): k[1].call())))
			var forms := {}
			for id in ids:
				var base := G.hero_base(id)
				if not forms.has(base):
					forms[base] = []
				forms[base].append(id)
			_grid(forms.keys(), false, forms)
		"teams": _teams()

func _grid(ids: Array, own: bool, forms := {}) -> void:
	var g := GridContainer.new()
	g.columns = 3 if own else 4
	list.add_child(g)
	for id in ids:
		if own and g.get_child_count() == 1:
			g.get_child(0).add_to_group("g_hero")
		var group: Array = forms.get(id, [id])
		var display: String = id
		if not own:
			for h in group:
				if G.player.heroes.has(h):
					display = h
					break
		var b := hero_tile(display, func(): _forms(id, group), Vector2(326, 470) if own else Vector2(240, 346), true)
		g.add_child(b)
		_tiles.append(b)

func _forms(id: String, group: Array) -> void:
	if group.size() == 1:
		main.panels.hero(id)
		return
	UI.modal(G.get_cfg("heroes", id).name, func(b):
		var r := UI.row(b)
		for h in group:
			r.add_child(hero_tile(h, func(): main.panels.hero(h), Vector2(320, 460))))

static func hero_tile(id: String, action: Callable, size := Vector2(326, 470), later := false) -> Control:
	var has: bool = G.player.heroes.has(id)
	var b := Button.new()
	b.custom_minimum_size = size
	for k in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	b.pressed.connect(action)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	UI.juice(b, "tab")
	var note := "尚未结识"
	if has:
		var h: Dictionary = G.player.heroes[id]
		var team := G.hero_team(id)
		note = "%d级%s%s" % [int(h.level), "  " + "★".repeat(int(h.stars)) if int(h.stars) else "", "  第%s队" % team if team != "" else ""]
	var fill := func():
		b.add_child(UI.hero_card(id, b.custom_minimum_size, note, not has))
		if has:
			var c := Power.chip(G.hero_power(id), int(size.x * 0.09))
			UI.outline(c.get_child(1), 10)
			c.position = Vector2(size.x * 0.25, 14)
			b.add_child(c)
	if later:
		b.set_meta("fill", fill)
	else:
		fill.call()
	return b

func _teams() -> void:
	var e := G.effect("drill")
	var n := int(G.player.get("caps", {}).get("teams", e.teams))
	list.add_child(UI.label("校场可编 %d 队，单队统御上限 %d，单将带兵上限 %d。" % [n, int(e.command), int(G.effect("keep").unitCap)], 28, UI.DIM, true))
	list.add_child(UI.button("沙盘推演", func(): main.panels.lab.open()))
	for i in n:
		var id := str(i + 1)
		var v := UI.card(list)
		var t: Dictionary = G.player.teams.get(id, {})
		var h := UI.row(v)
		h.add_child(UI.title("第%s队" % main.panels.NUMERALS[i], 38))
		UI.spacer(h)
		if t.is_empty():
			v.add_child(UI.label("尚未编成", 30, UI.DIM))
		else:
			h.add_child(Power.chip(t.get("power", 0), 36))
			h.add_child(UI.label("%s阵" % G.get_cfg("formations", t.formation).name, 30, UI.BRONZE))
			var r := UI.row(v)
			for k in 3:
				var hc := G.get_cfg("heroes", t.heroIds[k])
				var c := UI.col(r, 4)
				c.add_child(UI.hero_card(t.heroIds[k], Vector2(300, 420), "主将" if k == 0 else "副将"))
				c.add_child(UI.fit(UI.label(Corps.title_of(t.heroIds[k], t.get("branches", [null, null, null])[k]), 26, UI.BRONZE), 300))
				c.add_child(UI.label("%s %d" % [G.get_cfg("troops", hc.troop).name, int(t.troops[k])], 26, UI.DIM))
		var a := UI.row(v)
		a.add_child(UI.button("调整", func(): main.panels.team(id), t.is_empty()))
		if not t.is_empty():
			a.add_child(UI.button("补兵", func():
				if await G.save_team(id, t.heroIds, t.formation):
					UI.toast("各部兵员已补足")))
