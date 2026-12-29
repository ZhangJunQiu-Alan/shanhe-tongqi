extends Node
## 名战、百战台与擂台。
var main

func build(tab: String, b: Node) -> void:
	match tab:
		"legend": _legends(b)
		"tower": _tower(b)
		"arena": _arena(b)

## 首次通过可悟得的战法。
func insight(b: Node, source: String) -> void:
	for t in G.cfg.tactics:
		if t.source == source:
			var v := UI.card(b, UI.BRONZE)
			v.add_child(UI.label("首胜可悟得战法「%s」%s" % [t.name, " · 已悟得" if t.id in G.player.library else ""], 30, UI.BRONZE))
			v.add_child(UI.label(t.description, 26, UI.DIM, true))

func learned(id) -> void:
	if id != null:
		var t := G.get_cfg("tactics", id)
		UI.banner(t.name, "学会新战法，可在武将页学习", "level")

func goal_text(g: Dictionary) -> String:
	match g.type:
		"hero": return "%s上阵" % G.get_cfg("heroes", g.value).name
		"rounds": return "%d 回合内取胜" % int(g.value)
		"loss": return "折损不超过 %d%%" % int(g.value)
		"troop": return "至少两支%s上阵" % G.get_cfg("troops", g.value).name
	return "至少两位%s武将上阵" % CAMPS[g.value]

const CAMPS := {"wei": "魏", "shu": "蜀", "wu": "吴", "qun": "群雄", "east": "东瀛诸国", "west": "欧罗巴", "orient": "西域诸国"}

func _legends(b: Node) -> void:
	UI.clear(b)
	var total := 0
	for k in G.player.legends:
		total += int(G.player.legends[k])
	b.add_child(UI.label("二十四场旧史，换你来打。规则依当年情势而定，每场三星：取胜、折损过半以内、达成附加条件。", 28, UI.DIM, true))
	b.add_child(UI.label("★ %d / %d" % [total, G.cfg.legends.size() * 3], 32, UI.QUALITY["绝"]))
	for i in G.cfg.legends.size():
		var x: Dictionary = G.cfg.legends[i]
		var stars := int(G.player.legends.get(x.id, 0))
		var ready: bool = i == 0 or G.player.legends.has(G.cfg.legends[i - 1].id)
		var open: bool = ready and G.keep() >= int(x.unlock)
		var r := UI.row(UI.card(b, UI.BRONZE if open and stars == 0 else UI.EDGE), 18)
		r.add_child(UI.face(x.heroIds[0], Vector2(150, 170)))
		var v := UI.col(r, 4)
		v.add_child(UI.title(x.name, 40, Color("f3dfae") if open else UI.DIM))
		v.add_child(UI.label(x.place, 26, UI.BRONZE))
		v.add_child(UI.label(x.rule, 26, UI.DIM, true))
		v.add_child(UI.label("★".repeat(stars) + "☆".repeat(3 - stars), 30, UI.QUALITY["绝"]))
		var k := UI.button("观势" if open else "未至" if not ready else "主城%d级" % int(x.unlock), func(): legend(x), stars == 0, open)
		k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(k)

func legend(x: Dictionary) -> void:
	UI.modal(x.name, func(b):
		b.add_child(UI.label(x.place, 30, UI.BRONZE))
		b.add_child(UI.label(x.before, 32, UI.TEXT, true))
		var r := UI.row(b, 20)
		for id in x.heroIds:
			r.add_child(UI.hero_card(id, Vector2(276, 390), "%d级" % int(x.level)))
		b.add_child(UI.label(x.rule, 30, UI.BRONZE, true))
		Power.facing(b, int(x.enemy.power), false, int(x.enemy.rank))
		b.add_child(UI.label("附加条件：%s" % goal_text(x.goal), 30, UI.TEXT, true))
		var stars := int(G.player.legends.get(x.id, 0))
		var gain: Dictionary = x.rewards.duplicate()
		if stars == 0:
			for k in x.first:
				gain[k] = gain.get(k, 0) + x.first[k]
		b.add_child(UI.amounts(gain))
		insight(b, "l" + x.id.trim_prefix("legend"))
		main.panels.bag.ration(b, int(x.stamina))
		var go := UI.button("点将出战（体力 %d）" % int(x.stamina), func(): main.panels.pick_team("点将", func(t): await _legend_fight(x, t), {}, int(x.enemy.power), false, int(x.enemy.rank)), true)
		go.custom_minimum_size.y = 110
		UI.dock(b).add_child(go), 0.86)

func _legend_fight(x: Dictionary, team: String) -> void:
	var fresh: bool = not G.player.legends.has(x.id)
	var d = await G.req("legend.fight", {"legendId": x.id, "teamId": team})
	if d == null:
		return
	UI.close_all()
	var pick: String = await main.panels.play(d.report, d.rewards, false, [["again", "补兵再战", "loss"]] if int(G.player.stamina) >= int(x.stamina) else [])
	if pick != "":
		if await G.refill(team):
			_legend_fight(x, team)
		return
	if int(d.stars) > 0:
		if fresh:
			await Story.play(main, [{"who": "n", "text": x.after}], "story9", "", x.name)
		learned(d.tactic)

func _tower(b: Node) -> void:
	UI.clear(b)
	var foot: Node = main.screen.foot()
	UI.clear(foot)
	var at := int(G.player.tower)
	var floors: Array = G.cfg.tower.floors
	b.add_child(UI.label("台高百层，一层一将。登台以满编兵力演武，不损一兵一卒，每次耗体力 %d。" % int(G.cfg.tower.stamina), 28, UI.DIM, true))
	b.add_child(UI.title("已登 %d 层" % at, 60, Color("f3dfae")))
	b.add_child(UI.bar(at, floors.size(), 22))
	if at >= floors.size():
		b.add_child(UI.label("台顶风大，四野无人。你是第一批站在这里的人。", 32, UI.TEXT, true))
		return
	for i in range(at, mini(at + 6, floors.size())):
		var f: Dictionary = floors[i]
		var now := i == at
		var v := UI.card(b, UI.BRONZE if now else UI.EDGE)
		var r := UI.row(v, 18)
		var n := UI.title(str(i + 1), 64 if now else 44, Color("f3dfae") if now else UI.DIM)
		n.custom_minimum_size.x = 120
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		r.add_child(n)
		for id in f.enemy.heroIds:
			r.add_child(UI.face(id, Vector2(120, 136)))
		var c := UI.col(r, 4)
		c.add_child(UI.label("守台 %d 级" % int(f.enemy.level), 28, UI.DIM))
		c.add_child(Power.chip(f.enemy.power, 28))
		c.add_child(UI.amounts(f.rewards))
		if now:
			Power.facing(v, int(f.enemy.power), true, int(f.enemy.rank))
			insight(v, "t%d" % (i + 1))
			var go := UI.button("登台", func(): main.panels.pick_team("登台", _climb, {}, int(f.enemy.power), true, int(f.enemy.rank)), true)
			go.custom_minimum_size.y = 104
			foot.add_child(go)
	var gifts: Array = G.cfg.tactics.filter(func(t): return t.source.begins_with("t") and int(t.source.substr(1)) > at)
	gifts.sort_custom(func(x, y): return int(x.source.substr(1)) < int(y.source.substr(1)))
	var g := UI.grid(UI.card(b), 1 if Lang.en else 2)
	for t in gifts:
		g.add_child(UI.wide(UI.label("第 %d 层可悟得「%s」" % [int(t.source.substr(1)), t.name], 28, UI.BRONZE)))

func _climb(team: String) -> void:
	var d = await G.req("tower.fight", {"teamId": team})
	if d == null:
		return
	UI.close_all()
	var more := []
	if int(G.player.stamina) >= int(G.cfg.tower.stamina) and int(G.player.tower) < G.cfg.tower.floors.size():
		more = [["next", "下一层", "win"], ["again", "再次挑战", "loss"]]
	var pick: String = await main.panels.play(d.report, d.rewards, true, more)
	learned(d.tactic)
	if pick != "":
		_climb(team)

func _arena(b: Node) -> void:
	var d = await G.req("arena.info", {}, true)
	if not is_instance_valid(b) or main.screen.get("tab") != "arena":
		return
	UI.clear(b)
	var foot: Node = main.screen.foot()
	UI.clear(foot)
	if d == null:
		b.add_child(UI.label("先编成第一队，才能登擂。第一队即为你的守擂之师。", 32, UI.DIM, true))
		foot.add_child(UI.button("前往编队", func(): main.panels.team("1"), true))
		return
	var head := UI.row(UI.card(b, UI.BRONZE), 20)
	var hv := UI.col(head, 4)
	hv.add_child(UI.title("我的名次  第 %d 位" % int(d.rank), 46, Color("f3dfae")))
	hv.add_child(UI.label("今日还可切磋 %d 次。双方均以满编兵力出阵，不计伤亡。" % int(d.left), 28, UI.DIM, true))
	hv.add_child(UI.label("每日擂勋 %d（有 %d）" % [int(d.laurel), G.have("laurel")], 28, UI.BRONZE))
	var acts := [UI.button("擂台兑换", func(): main.panels.ledger.open("arena"))]
	if d.claimed:
		head.add_child(UI.label("今日已领", 28, UI.GREEN))
	else:
		acts.append(UI.button("领取今日擂勋", func():
			var x = await G.req("arena.claim")
			if x != null:
				UI.reward_toast(x.rewards), true))
	UI.share(foot, acts)
	b.add_child(UI.title("对手", 40))
	if d.rivals.is_empty():
		b.add_child(UI.label("榜首在此，静候来者。", 30, UI.DIM))
	for x in d.rivals:
		_rival(b, x, func(): main.panels.pick_team("登擂", func(t):
			var f = await G.req("arena.fight", {"rank": x.rank, "rivalId": x.id, "teamId": t})
			if f == null:
				main.screen.refresh()
				return
			UI.close_all()
			await main.panels.play(f.report, f.rewards, true), {}, int(x.power), true), int(d.left) > 0)
	b.add_child(UI.title("擂台十杰", 40))
	for x in d.top:
		_rival(b, x, Callable(), false)

func _rival(b: Node, x: Dictionary, act: Callable, ok: bool) -> void:
	var r := UI.row(UI.card(b), 14)
	var n := UI.title(str(int(x.rank)), 46, Color("f3dfae") if int(x.rank) <= 3 else UI.DIM)
	n.custom_minimum_size.x = 84
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.add_child(n)
	for id in x.heroIds:
		r.add_child(UI.face(id, Vector2(104, 118)))
	var v := UI.col(r, 2)
	v.add_child(UI.label(x.name if x.name != null else "守擂武士", 32, UI.BRONZE if x.id == G.player.id else UI.TEXT))
	var h := UI.row(v, 14)
	h.add_child(Power.chip(x.power, 28))
	var mine := Power.best(true)
	if act.is_valid() and not mine.is_empty():
		h.add_child(Power.seal(mine.n, x.power, 28))
	else:
		h.add_child(UI.label("%d级" % int(x.level), 26, UI.DIM))
	if act.is_valid():
		r.add_child(UI.button("切磋", act, true, ok))
