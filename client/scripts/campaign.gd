extends GameScreen
var chapter := 0
var list: VBoxContainer
var head: HBoxContainer

func setup() -> void:
	head = UI.row(body, 8)
	list = UI.scroll(body)

func _open(i: int) -> bool:
	return i == 0 or int(G.player.stages.get(G.cfg.campaign[i - 1].id, 0)) > 0

func refresh() -> void:
	var stages: Array = G.cfg.campaign
	if chapter == 0:
		chapter = 1
		for i in stages.size():
			if _open(i):
				chapter = int(stages[i].chapter)
	UI.clear(head)
	for c in 5:
		var s: Dictionary = stages[c * 8]
		var b := UI.button(s.chapterName, func():
			chapter = c + 1
			refresh(), chapter == c + 1)
		b.custom_minimum_size.x = 0
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 28)
		head.add_child(b)
	UI.clear(list)
	for i in range((chapter - 1) * 8, chapter * 8):
		var s: Dictionary = stages[i]
		var stars := int(G.player.stages.get(s.id, 0))
		var open: bool = _open(i) and G.keep() >= int(s.unlock)
		var v := UI.card(list, UI.BRONZE if open and stars == 0 else UI.EDGE)
		var h := UI.row(v)
		h.add_child(UI.title("%d · %s" % [int(s.stage), s.name], 36, UI.TEXT if open else UI.DIM))
		UI.spacer(h)
		h.add_child(UI.label("★".repeat(stars) + "☆".repeat(3 - stars), 34, UI.BRONZE))
		if not open:
			v.add_child(UI.label("需先通过前一关" if not _open(i) else "主城达到 %d 级后开放" % int(s.unlock), 28, UI.DIM))
			continue
		var r := UI.row(v)
		for id in s.enemy.heroIds:
			r.add_child(UI.face(id, Vector2(100, 112)))
		var info := UI.col(r, 4)
		info.add_child(UI.label("守军 %d 级  兵力 %d" % [int(s.enemy.level), int(s.enemy.troops[0] + s.enemy.troops[1] + s.enemy.troops[2])], 27, UI.DIM))
		info.add_child(UI.label("消耗体力 %d" % int(s.stamina), 27, UI.DIM))
		if stars == 3:
			r.add_child(UI.button("扫荡", func():
				var d = await G.req("campaign.sweep", {"stageId": s.id})
				if d != null:
					UI.reward_toast(d.rewards)))
		r.add_child(UI.button("出战", func(): main.panels.pick_team("出战 · " + s.name, func(t): await _fight(s, t)), stars == 0))

func _fight(s: Dictionary, team: String) -> void:
	if not await G.refill(team):
		return
	var d = await G.req("campaign.fight", {"stageId": s.id, "teamId": team})
	if d == null:
		return
	UI.close_all()
	main.panels.play(d.report, d.rewards)
