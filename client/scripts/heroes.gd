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

func refresh() -> void:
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
			_grid(ids, false)
		"teams": _teams()

func _grid(ids: Array, own: bool) -> void:
	var g := GridContainer.new()
	g.columns = 4
	list.add_child(g)
	for id in ids:
		g.add_child(hero_tile(id, func(): main.panels.hero(id), own))

static func hero_tile(id: String, action: Callable, own := true) -> Control:
	var c := G.get_cfg("heroes", id)
	var has: bool = G.player.heroes.has(id)
	var b := Button.new()
	b.custom_minimum_size = Vector2(238, 350)
	b.pressed.connect(action)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	v.add_child(UI.face(id, Vector2(214, 236)))
	v.add_child(UI.label("%s %s" % [c.quality, c.name], 27 if c.name.length() < 5 else 22, UI.QUALITY[c.quality]))
	if has:
		var h: Dictionary = G.player.heroes[id]
		var team := G.hero_team(id)
		v.add_child(UI.label("%d级 %d星%s" % [int(h.level), int(h.stars), "  队" + team if team != "" else ""], 24, UI.DIM))
	else:
		b.modulate = Color(0.55, 0.55, 0.55)
		v.add_child(UI.label("尚未结识", 24, UI.DIM))
	return b

func _teams() -> void:
	var e := G.effect("drill")
	list.add_child(UI.label("校场可编 %d 队，单队统御上限 %d，单将带兵上限 %d。" % [int(e.teams), int(e.command), int(G.effect("keep").unitCap)], 28, UI.DIM, true))
	for i in int(e.teams):
		var id := str(i + 1)
		var v := UI.card(list)
		var t: Dictionary = G.player.teams.get(id, {})
		var h := UI.row(v)
		h.add_child(UI.title("第%s队" % ["一", "二", "三", "四", "五", "六"][i], 38))
		UI.spacer(h)
		if t.is_empty():
			v.add_child(UI.label("尚未编成", 30, UI.DIM))
		else:
			h.add_child(UI.label(G.get_cfg("formations", t.formation).name + "阵", 30, UI.BRONZE))
			var r := UI.row(v)
			for k in 3:
				var hc := G.get_cfg("heroes", t.heroIds[k])
				var c := UI.col(r, 4)
				c.add_child(UI.face(t.heroIds[k], Vector2(180, 200)))
				c.add_child(UI.label(("主将 " if k == 0 else "副将 ") + hc.name, 26))
				c.add_child(UI.label("%s %d" % [G.get_cfg("troops", hc.troop).name, int(t.troops[k])], 26, UI.DIM))
		var a := UI.row(v)
		a.add_child(UI.button("调整", func(): main.panels.team(id), t.is_empty()))
		if not t.is_empty():
			a.add_child(UI.button("补兵", func():
				if await G.save_team(id, t.heroIds, t.formation):
					UI.toast("各部兵员已补足")))
