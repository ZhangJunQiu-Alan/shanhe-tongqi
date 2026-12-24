extends Node
## 日常、周常、活动、岁功册、成就与商店。
var main
var tab := "day"
var shop := "guild"

func open(which := "") -> void:
	if which in ["guild", "arena", "market"]:
		shop = which
		tab = "shop"
	elif which != "":
		tab = which
	UI.page("日常", "desk", func(b):
		var list := []
		for t in [["day", "今日"], ["week", "本周"], ["event", "活动"], ["pass", "岁功"], ["feat", "成就"], ["shop", "商店"]]:
			list.append([t[0], t[1] + (" ●" if ready(t[0]) else "")])
		UI.tabs(b, list, tab, func(k): tab = k)
		match tab:
			"day": _day(b)
			"week": _week(b)
			"event": _event(b)
			"pass": _pass(b)
			"feat": _feat(b)
			"shop": _shop(b)
		pass, 0.2)

func ready(which: String) -> bool:
	var p := G.player
	match which:
		"day":
			if p.lastSign != p.day:
				return true
			if G.keep() < 4:
				return false
			for t in G.cfg.daily.tasks:
				if not t.id in p.claimed and int(p.daily.get(t.metric, 0)) >= int(t.target):
					return true
			for c in G.cfg.daily.chests:
				if not c.id in p.claimed and int(p.daily.get("points", 0)) >= int(c.points):
					return true
		"week":
			if main.panels.trend.ready():
				return true
			for t in G.cfg.weekly:
				if G.keep() >= 4 and not t.id in p.weekClaimed and int(p.weekly.get(t.metric, 0)) >= int(t.target):
					return true
		"event":
			var ev := _now()
			return int(p.eventClaimed) < ev.tiers.size() and int(p.eventStats.get(ev.metric, 0)) >= int(ev.tiers[int(p.eventClaimed)].target)
		"pass":
			return int(p["pass"].claimed) < G.cfg["pass"].levels.size() and int(p["pass"].points) >= (int(p["pass"].claimed) + 1) * int(G.cfg["pass"].step)
		"feat":
			for a in G.cfg.achievements:
				if not a.id in p.achievements and int(p.lifetime.get(a.metric, 0)) >= int(a.target):
					return true
	return false

func any_ready() -> bool:
	return ["day", "week", "event", "pass", "feat"].any(ready)

func _now() -> Dictionary:
	return G.cfg.events[int(G.player.eventIndex) % G.cfg.events.size()]

func _claim(type: String, args: Dictionary) -> void:
	var d = await G.req(type, args)
	if d != null:
		UI.reward_toast(d.rewards)

const TASK_ART := {"collect": "icons/food", "draw": "icons/tokens", "train": "troops/spear", "trainCount": "troops/spear", "build": "map/scaffold", "fight": "map/flag", "level": "icons/xp", "research": "icons/manual", "forgeCount": "icons/ore", "donate": "icons/coin", "occupy": "map/post", "camp": "map/c_bandit", "tower": "map/b_watch", "arena": "icons/laurel", "enhance": "icons/steel", "heed": "icons/arrows", "legend": "icons/book", "farm": "map/cart", "drill": "map/b_drum"}

func _goal(b: Node, name_: String, n: int, goal: int, rewards: Dictionary, claimed: bool, type: String, args: Dictionary, extra := "", art := "") -> void:
	var r := UI.row(UI.card(b, UI.BRONZE if not claimed and n >= goal else UI.EDGE))
	if art != "":
		r.add_child(UI.art("res://art/%s.png" % art, 84))
	var v := UI.col(r, 4)
	var h := UI.row(v, 8)
	h.add_child(UI.label(name_, 30, UI.TEXT, true))
	h.add_child(UI.label("%s / %s" % [UI.num(mini(n, goal)), UI.num(goal)], 27, UI.BRONZE))
	v.add_child(UI.bar(mini(n, goal), goal, 12))
	var g := UI.row(v, 8)
	g.add_child(UI.amounts(rewards))
	if extra != "":
		g.add_child(UI.label(extra, 25, UI.GREEN))
	r.add_child(UI.button("已领" if claimed else "领取", func(): await _claim(type, args), true, not claimed and n >= goal))

## 可领取的排前，已领的沉底。
func _todo(list: Array, claimed: Callable, done: Callable) -> Array:
	var a := list.filter(func(x): return not claimed.call(x) and done.call(x))
	a.append_array(list.filter(func(x): return not claimed.call(x) and not done.call(x)))
	a.append_array(list.filter(func(x): return claimed.call(x)))
	return a

func _day(b: Node) -> void:
	var p := G.player
	# 七日签到：一排七格，今日描金
	var today := int(p.signDays) % 7
	var signed: bool = p.lastSign == p.day
	var g := UI.grid(b, 7, 8)
	for i in 7:
		var gift: Dictionary = G.cfg.daily.sign[i].rewards
		var past: bool = i < today or (signed and today == 0)
		var c := UI.cell("res://art/icons/%s.png" % gift.keys()[0], "第%d日" % (i + 1), Vector2(0, 178), i == today and not signed, "成" if past else "", func():
			if i == today and not signed:
				await _claim("sign.claim", {}))
		c.disabled = i != today or signed
		g.add_child(c)
	var gift: Dictionary = G.cfg.daily.sign[today].rewards
	var line := UI.row(b)
	line.add_child(UI.amounts(gift))
	line.add_child(UI.button("明日再来" if signed else "签到领取", func(): await _claim("sign.claim", {}), true, not signed))
	if G.keep() < 4:
		b.add_child(UI.label("主城 4 级后开放", 30, UI.DIM))
		return
	# 活跃宝箱：沿进度条排开
	var pts := int(p.daily.get("points", 0))
	var v := UI.card(b)
	var h := UI.row(v)
	h.add_child(UI.title("今日活跃", 38))
	UI.spacer(h)
	h.add_child(UI.title(str(pts), 46, Color("f0cf8c")))
	var box := UI.grid(v, 5, 6)
	for i in G.cfg.daily.chests.size():
		var c: Dictionary = G.cfg.daily.chests[i]
		var got: bool = c.id in p.claimed
		var ok: bool = not got and pts >= int(c.points)
		var k := UI.cell(_chest(i, got, c.rewards), "已开" if got else str(int(c.points)), Vector2(0, 178), ok, "", func(): await _claim("daily.chest", {"chestId": c.id}))
		k.disabled = not ok
		k.modulate = Color.WHITE if ok or got else Color(0.62, 0.6, 0.58)
		if ok:
			k.pivot_offset = Vector2(90, 89)
			var t := k.create_tween().set_loops()
			t.tween_property(k, "rotation", 0.04, 0.09)
			t.tween_property(k, "rotation", -0.04, 0.18)
			t.tween_property(k, "rotation", 0.0, 0.09)
			t.tween_interval(1.2)
		box.add_child(k)
	v.add_child(UI.bar(pts, 100, 22))
	for t in _todo(G.cfg.daily.tasks, func(x): return x.id in p.claimed, func(x): return int(p.daily.get(x.metric, 0)) >= int(x.target)):
		_goal(b, t.name, int(p.daily.get(t.metric, 0)), int(t.target), t.rewards, t.id in p.claimed, "daily.claim", {"dailyId": t.id}, "活跃 +%d" % int(t.points), TASK_ART.get(t.metric, ""))

## 宝箱图未备时，直接亮出箱中之物。
func _chest(i: int, got: bool, rewards: Dictionary) -> String:
	var path := "res://art/orn/%s.png" % ("chest_open" if got else "chest%d" % (i + 1))
	return path if ResourceLoader.exists(path) else "res://art/icons/%s.png" % rewards.keys()[i % rewards.size()]

func _week(b: Node) -> void:
	var p := G.player
	main.panels.trend.valor(b)
	b.add_child(UI.label("每七日一轮。完成周务可得岁功 %d 点。" % int(G.cfg.weekly[0].points), 28, UI.DIM, true))
	for t in _todo(G.cfg.weekly, func(x): return x.id in p.weekClaimed, func(x): return int(p.weekly.get(x.metric, 0)) >= int(x.target)):
		_goal(b, t.name, int(p.weekly.get(t.metric, 0)), int(t.target), t.rewards, t.id in p.weekClaimed, "week.claim", {"id": t.id}, "岁功 +%d" % int(t.points), TASK_ART.get(t.metric, ""))

func _event(b: Node) -> void:
	var p := G.player
	var ev := _now()
	var days := int(ev.days)
	b.add_child(UI.title(ev.name, 56, Color("f3dfae")))
	b.add_child(UI.label("为期 %d 日，还剩 %d 日" % [days, days - (int(G.season.day) - 1) % days], 28, UI.DIM))
	for i in ev.tiers.size():
		var t: Dictionary = ev.tiers[i]
		var art: String = TASK_ART.get(ev.metric, "")
		var next: bool = i == int(p.eventClaimed)
		var n := int(p.eventStats.get(ev.metric, 0))
		_goal(b, WHAT[ev.metric], n if next or i < int(p.eventClaimed) else mini(n, int(t.target) - 1), int(t.target), t.rewards, i < int(p.eventClaimed), "event.claim", {"eventId": ev.id}, "", art)
	b.add_child(UI.title("往后", 38))
	for i in range(1, 4):
		var x: Dictionary = G.cfg.events[(int(p.eventIndex) + i) % G.cfg.events.size()]
		b.add_child(UI.label("%s    %s" % [x.name, WHAT[x.metric]], 28, UI.DIM))

const WHAT := {"fight": "出战", "build": "营建", "draw": "招募武将", "enhance": "强化装备", "camp": "清剿据点", "research": "完成研究", "trainCount": "征募士卒", "tower": "登百战台", "arena": "擂台切磋", "legend": "重演名战"}

func _pass(b: Node) -> void:
	var s: Dictionary = G.player["pass"]
	var c: Dictionary = G.cfg["pass"]
	var step := int(c.step)
	var level := mini(int(s.points) / step, c.levels.size())
	b.add_child(UI.label("岁功全部免费。做完每日与每周事务即有进益，一季五十级。", 28, UI.DIM, true))
	var h := UI.row(b, 20)
	h.add_child(UI.title("%d 级" % level, 60, Color("f3dfae")))
	var v := UI.col(h, 6)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(UI.label("%d / %d" % [int(s.points) % step, step], 28, UI.BRONZE))
	v.add_child(UI.bar(int(s.points) % step, step, 18))
	h.add_child(UI.button("全部领取", func():
		var sum := {}
		for i in range(int(s.claimed), level):
			var d = await G.req("pass.claim")
			if d == null:
				break
			for k in d.rewards:
				sum[k] = sum.get(k, 0) + d.rewards[k]
		UI.reward_toast(sum), true, level > int(s.claimed)))
	var g := UI.grid(b, 5, 8)
	for x in c.levels:
		var n := int(x.level)
		var got := n <= int(s.claimed)
		var art: String = x.rewards.keys()[0]
		var cell := UI.cell("res://art/icons/%s.png" % art, "%d级 ×%s" % [n, UI.num(x.rewards[art])], Vector2(0, 170), n == int(s.claimed) + 1 and n <= level, "成" if got else "", func(): UI.toast("、".join(x.rewards.keys().map(func(k): return "%s ×%s" % [UI.nm(k), UI.num(x.rewards[k])]))))
		cell.modulate = Color(0.55, 0.53, 0.5) if got else Color.WHITE if n <= level or n % 5 == 0 else Color(0.8, 0.78, 0.75)
		g.add_child(cell)

func _feat(b: Node) -> void:
	var p := G.player
	b.add_child(UI.label("已成 %d / %d" % [p.achievements.size(), G.cfg.achievements.size()], 30, UI.BRONZE))
	# 同一指标只列最近一档，免得满屏同类
	var seen := {}
	for a in _todo(G.cfg.achievements, func(x): return x.id in p.achievements, func(x): return int(p.lifetime.get(x.metric, 0)) >= int(x.target)):
		var done := int(p.lifetime.get(a.metric, 0)) >= int(a.target)
		if a.id in p.achievements or (not done and seen.has(a.metric)):
			continue
		seen[a.metric] = true
		_goal(b, a.name, int(p.lifetime.get(a.metric, 0)), int(a.target), a.rewards, false, "achv.claim", {"achievementId": a.id})

func _shop(b: Node) -> void:
	if G.keep() < 5:
		b.add_child(UI.label("主城 5 级后开放", 30, UI.DIM))
		return
	UI.tabs(b, G.cfg.shops.list.map(func(x): return [x.id, x.name]), shop, func(k): shop = k)
	var money: String = G.find(G.cfg.shops.list, shop).currency
	b.add_child(UI.amounts({money: maxi(G.have(money), 0)}) if G.have(money) else UI.label("尚无%s" % UI.nm(money), 28, UI.DIM))
	b.add_child(UI.label({"guild": "捐献、领命、集结与征战可得盟勋。", "arena": "擂台切磋与每日名次可得擂勋。", "market": "行商每日一来，货少先到先得。"}[shop], 26, UI.DIM, true))
	for x in G.cfg.shops.wares:
		if x.shop != shop:
			continue
		var had: Dictionary = G.player.bought.get(x.id, {"at": -1, "n": 0})
		var at := int(G.player.day if x.period == "day" else G.player.week)
		var left := int(x.limit) - (int(had.n) if int(had.at) == at else 0)
		var r := UI.row(UI.card(b, UI.BRONZE if x.tactic != "" else UI.EDGE), 18)
		var v := UI.col(r, 4)
		var known: bool = x.tactic != "" and x.tactic in G.player.library
		if x.tactic != "":
			var t := G.get_cfg("tactics", x.tactic)
			v.add_child(UI.label("战法「%s」" % t.name, 32, UI.QUALITY[t.grade].lightened(0.2)))
			v.add_child(UI.label(t.description, 25, UI.DIM, true))
		else:
			v.add_child(UI.amounts(x.gives))
			v.add_child(UI.label(("今日还可换 %d 次" if x.period == "day" else "本周还可换 %d 次") % left, 25, UI.DIM))
		var c := UI.col(r, 4)
		c.size_flags_horizontal = Control.SIZE_SHRINK_END
		c.add_child(UI.amounts(x.cost, true))
		c.add_child(UI.button("已习得" if known else "兑换", func(): await _claim("shop.buy", {"wareId": x.id}), true, left > 0 and not known and UI.affordable(x.cost)))
