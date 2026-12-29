extends GameScreen
## 征途：十二章战役沿路推进；另有名战、百战台与擂台。
const ROAD := [Vector2(0.2, 0.93), Vector2(0.62, 0.86), Vector2(0.82, 0.755), Vector2(0.4, 0.69), Vector2(0.16, 0.585), Vector2(0.56, 0.52), Vector2(0.83, 0.415), Vector2(0.42, 0.31)]
const TABS := [["stage", "战役"], ["legend", "名战"], ["tower", "百战台"], ["arena", "擂台"]]
var tab := "stage"
var chapter := 0
var tabs: HBoxContainer
var head: HBoxContainer
var route: Control
var list: VBoxContainer

func setup() -> void:
	tabs = UI.row(body, 4)
	for t in TABS:
		var b := UI.button(t[1], func(): show_tab(t[0]))
		b.custom_minimum_size.x = 0
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.set_meta("tab", t[0])
		tabs.add_child(b)
	head = UI.row(body, 12)
	route = Control.new()
	route.size_flags_vertical = SIZE_EXPAND_FILL
	route.mouse_filter = MOUSE_FILTER_IGNORE
	route.draw.connect(_trail)
	body.add_child(route)
	route.resized.connect(refresh)
	list = UI.scroll(body)
	show_tab.call_deferred("stage")

func show_tab(id: String) -> void:
	if id != "stage" and G.keep() < 6:
		UI.toast("主城 6 级后开放")
		return
	tab = id
	for b in tabs.get_children():
		var on: bool = b.get_meta("tab") == id
		for k in ["normal", "hover"]:
			b.add_theme_stylebox_override(k, UI.skin("tab_on" if on else "tab", 12))
	head.visible = id == "stage"
	route.visible = id == "stage"
	list.get_parent().visible = id != "stage"
	main.dim.color.a = 0.12 if id == "stage" else 0.66
	UI.clear(list)
	UI.clear(foot())
	refresh()
	UI.cascade(list)

func _open(i: int) -> bool:
	return i == 0 or int(G.player.stages.get(G.cfg.campaign[i - 1].id, 0)) > 0

func refresh() -> void:
	if route == null or main.screen != self:
		return
	if tab != "stage":
		main.bg.texture = UI.tex("res://art/scenes/%s.jpg" % {"legend": "story9", "tower": "story4", "arena": "council"}[tab])
		main.panels.expedition.build(tab, list)
		return
	if route.size.y < 10:
		return
	var stages: Array = G.cfg.campaign
	if chapter == 0:
		chapter = 1
		for i in stages.size():
			if _open(i):
				chapter = int(stages[i].chapter)
	var c: Dictionary = G.cfg.story.chapters[chapter - 1]
	main.bg.texture = UI.tex("res://art/scenes/story%d.jpg" % int(c.id))
	UI.clear(head)
	var turn := func(d: int):
		chapter = wrapi(chapter + d, 1, 13)
		Sfx.play("page")
		refresh()
	head.add_child(UI.button("‹", func(): turn.call(-1)))
	var hv := UI.col(head, 0)
	var stars := 0
	for n in 8:
		stars += int(G.player.stages.get(stages[(chapter - 1) * 8 + n].id, 0))
	for l in [UI.title("第%s章 · %s" % [main.panels.NUMERALS[chapter - 1], c.name], 40, Color("f3dfae")), UI.label("★ %d / 24" % stars, 28, UI.QUALITY["绝"])]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.outline(l, 12)
		hv.add_child(UI.fit(l, 720))
	head.add_child(UI.button("›", func(): turn.call(1)))
	for k in [head.get_child(0), head.get_child(2)]:
		k.add_theme_font_size_override("font_size", 64)
	UI.clear(route)
	route.queue_redraw()
	for n in 8:
		var i := (chapter - 1) * 8 + n
		var s: Dictionary = stages[i]
		var got := int(G.player.stages.get(s.id, 0))
		var open: bool = _open(i) and G.keep() >= int(s.unlock)
		var boss := n == 7
		var b := Button.new()
		b.custom_minimum_size = Vector2(330, 160) if boss else Vector2(270, 122)
		b.size = b.custom_minimum_size
		for k in ["normal", "hover", "disabled"]:
			b.add_theme_stylebox_override(k, UI.skin("red" if open and got == 0 else "slab_hot" if open else "btn_off", 12))
		b.add_theme_stylebox_override("pressed", UI.skin("btn_down", 12))
		UI.juice(b)
		b.position = ROAD[n] * route.size - b.size / 2
		b.position.x = clampf(b.position.x, 0, route.size.x - b.size.x)
		b.pressed.connect(func(): _stage(i, open))
		if open and got == 0:
			b.add_to_group("g_stage")
		route.add_child(b)
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 10)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 0)
		v.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(v)
		var long := Lang.say(s.name).length()
		var t := UI.title(s.name, 40 if boss else 33, Color("f0ddb2") if open else UI.DIM)
		if long > 12:
			t.add_theme_font_size_override("font_size", 25 if boss else 22)
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t.add_theme_constant_override("line_spacing", -4)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		v.add_child(UI.mid(UI.label("★".repeat(got) + "☆".repeat(3 - got) if open else "未至", 28, UI.QUALITY["绝"] if open else UI.DIM)))
		if open and got == 0:
			var tw := b.create_tween().set_loops()
			tw.tween_property(b, "modulate", Color(1.3, 1.22, 1.1), 0.8).set_trans(Tween.TRANS_SINE)
			tw.tween_property(b, "modulate", Color.WHITE, 0.8).set_trans(Tween.TRANS_SINE)

## 关隘之间的路：已走过的描金，未至的隐在尘里。
func _trail() -> void:
	for n in 7:
		var a: Vector2 = ROAD[n] * route.size
		var b: Vector2 = ROAD[n + 1] * route.size
		var past := int(G.player.stages.get(G.cfg.campaign[(chapter - 1) * 8 + n].id, 0)) > 0
		var bend := (b - a).orthogonal() * (0.12 if n % 2 else -0.12)
		var pts := PackedVector2Array()
		for k in 17:
			var t := k / 16.0
			pts.append(a.lerp(b, t) + bend * sin(t * PI))
		route.draw_polyline(pts, Color(0.04, 0.03, 0.02, 0.6), 20, true)
		for k in 16:
			if past or k % 2 == 0:
				route.draw_line(pts[k], pts[k + 1], Color("c79a4b") if past else Color(0.6, 0.52, 0.4, 0.45), 6, true)

func _stage(i: int, open: bool) -> void:
	var s: Dictionary = G.cfg.campaign[i]
	if not open:
		Sfx.play("deny")
		UI.toast("先打通前方关隘" if not _open(i) else "主城达到 %d 级，方可深入" % int(s.unlock))
		return
	var stars := int(G.player.stages.get(s.id, 0))
	UI.modal(s.name, func(b):
		b.add_child(UI.label("守将", 30, UI.BRONZE))
		var r := UI.row(b, 20)
		for id in s.enemy.heroIds:
			r.add_child(UI.hero_card(id, Vector2(276, 390), "%d级" % int(s.enemy.level)))
		var sum := 0
		for n in s.enemy.troops:
			sum += int(n)
		b.add_child(UI.label("守军 %d    列%s阵    耗体力 %d" % [sum, G.get_cfg("formations", s.enemy.formation).name, int(s.stamina)], 31, UI.DIM))
		Power.facing(b, int(s.enemy.power), false, int(s.enemy.rank))
		b.add_child(UI.label("可得", 30, UI.BRONZE))
		var gain: Dictionary = s.rewards.duplicate()
		if stars == 0:
			for k in s.first:
				gain[k] = gain.get(k, 0) + s.first[k]
		b.add_child(UI.amounts(gain))
		main.panels.expedition.insight(b, "s%d" % (i + 1))
		main.panels.bag.ration(b, int(s.stamina))
		var a := UI.row(UI.dock(b))
		if stars > 0:
			a.add_child(UI.button("重温", func():
				var x: Dictionary = _script(i)
				await Story.play(main, x.before + x.after, "story%d" % int(s.chapter), s.enemy.heroIds[0], s.name)))
		if stars == 3:
			for n in [1, 5]:
				a.add_child(UI.button("扫荡" if n == 1 else "连续扫荡 %d 次" % n, func():
					var d = await G.req("campaign.sweep", {"stageId": s.id, "count": n})
					if d != null:
						UI.reward_toast(d.rewards), false, int(G.player.stamina) >= int(s.stamina) * n))
		var go := UI.button("点将出战", func(): main.panels.pick_team("点将", func(t): await _fight(s, t), {}, int(s.enemy.power), false, int(s.enemy.rank)), true)
		go.size_flags_horizontal = SIZE_EXPAND_FILL
		go.custom_minimum_size.y = 116
		a.add_child(go), 0.62)

func _script(i: int) -> Dictionary:
	return G.cfg.story.chapters[i / 8].stages[i % 8]

func _fight(s: Dictionary, team: String) -> void:
	var i: int = G.cfg.campaign.find(s)
	var fresh := int(G.player.stages.get(s.id, 0)) == 0
	var scene := "story%d" % int(s.chapter)
	var d = await G.req("campaign.fight", {"stageId": s.id, "teamId": team})
	if d == null:
		return
	UI.close_all()
	if fresh and Sfx.guide:
		if i % 8 == 0:
			await Story.play(main, [{"who": "n", "text": G.cfg.story.chapters[i / 8].intro}], scene, "", G.cfg.story.chapters[i / 8].name)
		await Story.play(main, _script(i).before, scene, s.enemy.heroIds[0], s.name)
	var more := []
	var next: Dictionary = G.cfg.campaign[i + 1] if i + 1 < G.cfg.campaign.size() else {}
	if not next.is_empty() and G.keep() >= int(next.unlock) and int(G.player.stamina) >= int(next.stamina):
		more.append(["next", "下一关：%s" % next.name, "win"])
	if int(G.player.stamina) >= int(s.stamina):
		more.append(["again", "补兵再战", "loss"])
	var pick: String = await main.panels.play(d.report, d.rewards, false, more)
	if fresh and int(d.stars) > 0 and is_inside_tree():
		if Sfx.guide:
			await Story.play(main, _script(i).after, scene, s.enemy.heroIds[0], s.name)
		main.panels.expedition.learned(d.tactic)
		if i % 8 == 7:
			chapter = mini(chapter + 1, 12)
			refresh()
	if pick != "" and is_inside_tree() and await G.refill(team):
		_fight(next if pick == "next" else s, team)
