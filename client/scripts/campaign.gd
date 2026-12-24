extends GameScreen
## 战役：沿山路自下而上推进，关隘标在画中道路上。
const ROAD := [Vector2(0.47, 0.905), Vector2(0.78, 0.83), Vector2(0.42, 0.735), Vector2(0.7, 0.635), Vector2(0.17, 0.545), Vector2(0.62, 0.42), Vector2(0.42, 0.265), Vector2(0.68, 0.135)]
var chapter := 0
var head: HBoxContainer
var route: Control

func setup() -> void:
	head = UI.row(body, 4)
	route = Control.new()
	route.size_flags_vertical = SIZE_EXPAND_FILL
	route.mouse_filter = MOUSE_FILTER_IGNORE
	body.add_child(route)
	route.resized.connect(refresh)

func _open(i: int) -> bool:
	return i == 0 or int(G.player.stages.get(G.cfg.campaign[i - 1].id, 0)) > 0

func refresh() -> void:
	if route == null or route.size.y < 10:
		return
	var stages: Array = G.cfg.campaign
	if chapter == 0:
		chapter = 1
		for i in stages.size():
			if _open(i):
				chapter = int(stages[i].chapter)
	UI.clear(head)
	for c in 5:
		var b := UI.button(stages[c * 8].chapterName, func():
			chapter = c + 1
			Sfx.play("page")
			refresh())
		for k in ["normal", "hover"]:
			b.add_theme_stylebox_override(k, UI.skin("tab_on" if chapter == c + 1 else "tab", 12))
		b.custom_minimum_size.x = 0
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 28)
		head.add_child(b)
	UI.clear(route)
	for n in 8:
		var i := (chapter - 1) * 8 + n
		var s: Dictionary = stages[i]
		var stars := int(G.player.stages.get(s.id, 0))
		var open: bool = _open(i) and G.keep() >= int(s.unlock)
		var boss := n == 7
		var b := Button.new()
		b.custom_minimum_size = Vector2(300, 150) if boss else Vector2(250, 118)
		b.size = b.custom_minimum_size
		for k in ["normal", "hover", "disabled"]:
			b.add_theme_stylebox_override(k, UI.skin("red" if open and stars == 0 else "slab_hot" if open else "btn_off", 12))
		b.add_theme_stylebox_override("pressed", UI.skin("btn_down", 12))
		UI.juice(b)
		b.position = ROAD[n] * route.size - b.size / 2
		b.position.x = clampf(b.position.x, 0, route.size.x - b.size.x)
		b.pressed.connect(func(): _stage(i, open))
		if open and stars == 0:
			b.add_to_group("g_stage")
		route.add_child(b)
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 14)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 0)
		v.mouse_filter = MOUSE_FILTER_IGNORE
		b.add_child(v)
		var t := UI.title(s.name, 40 if boss else 33, Color("f0ddb2") if open else UI.DIM)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		var l := UI.label("★".repeat(stars) + "☆".repeat(3 - stars) if open else "未至", 28, UI.QUALITY["绝"] if open else UI.DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		if open and stars == 0:
			var tw := b.create_tween().set_loops()
			tw.tween_property(b, "modulate", Color(1.3, 1.22, 1.1), 0.8).set_trans(Tween.TRANS_SINE)
			tw.tween_property(b, "modulate", Color.WHITE, 0.8).set_trans(Tween.TRANS_SINE)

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
		b.add_child(UI.label("可得", 30, UI.BRONZE))
		b.add_child(UI.amounts(s.rewards.merged(s.first) if stars == 0 else s.rewards))
		var a := UI.row(b)
		if stars == 3:
			a.add_child(UI.button("扫荡", func():
				var d = await G.req("campaign.sweep", {"stageId": s.id})
				if d != null:
					UI.reward_toast(d.rewards)))
		var go := UI.button("点将出战", func(): main.panels.pick_team("点将", func(t): await _fight(s, t)), true)
		go.size_flags_horizontal = SIZE_EXPAND_FILL
		go.custom_minimum_size.y = 116
		a.add_child(go), 0.56)

func _fight(s: Dictionary, team: String) -> void:
	if not await G.refill(team):
		return
	var d = await G.req("campaign.fight", {"stageId": s.id, "teamId": team})
	if d == null:
		return
	UI.close_all()
	main.panels.play(d.report, d.rewards)
