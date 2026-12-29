extends Node
## 今日总览、日常、周常、活动、岁功册、成就与商店。
var main
var tab := "now"
var shop := "arena"
var _claiming := false

func open(which := "") -> void:
	if which in ["arena", "market"]:
		shop = which
		tab = "shop"
	elif which != "":
		tab = which
	else:
		tab = "now"
	UI.page("日常", "desk", func(b):
		var list := []
		for t in [["now", "今日"], ["day", "每日任务"], ["week", "本周"], ["pass", "岁功"], ["feat", "成就"], ["shop", "商店"]]:
			list.append(t + [ready(t[0])])
		UI.tabs(b, list, tab, func(k): tab = k)
		match tab:
			"now": _now_page(b)
			"day": _day(b)
			"week": _week(b)
			"event": _event(b)
			"pass": _pass(b)
			"feat": _feat(b)
			"shop": _shop(b)
		pass, 0.1)

func ready(which: String) -> bool:
	var p := G.player
	match which:
		"day":
			if p.lastSign != p.day:
				return true
			if G.keep() < 4:
				return false
			return _day_due()
		"week":
			return main.panels.trend.ready() or (G.keep() >= 4 and G.cfg.weekly.any(_ripe.bind("weekClaimed", "weekly")))
		"event":
			var ev := _now()
			return int(p.eventClaimed) < ev.tiers.size() and int(p.eventStats.get(ev.metric, 0)) >= int(ev.tiers[int(p.eventClaimed)].target)
		"pass":
			return int(p["pass"].claimed) < G.cfg["pass"].levels.size() and int(p["pass"].points) >= (int(p["pass"].claimed) + 1) * int(G.cfg["pass"].step)
		"feat":
			return G.cfg.achievements.any(_ripe.bind("achievements", "lifetime"))
	return false

## 此项已达成而未领。got 为已领名册，stats 为所据的计数；活跃宝箱无指标，以活跃计。
func _ripe(x: Dictionary, got: String, stats: String) -> bool:
	return not x.id in G.player[got] and int(G.player[stats].get(x.get("metric", "points"), 0)) >= int(x.get("target", x.get("points", 0)))

## 今日诸事：可领者在前，待办者居中，已毕者沉底。每项为 {name, note, state, act, art, go, warn}，warn 为真是虚耗或将过期。
func agenda() -> Array:
	var p := G.player
	var out := []
	var add := func(name_: String, note: String, state: int, art: String, act: String, go: Callable, warn := false) -> void:
		out.append({"name": name_, "note": note, "state": state, "art": art, "act": act, "go": go, "warn": warn})
	var full := G.keep() >= 4
	add.call("七日签到", "今日已签" if p.lastSign == p.day else "第 %d 日" % (int(p.signDays) % 7 + 1), 2 if p.lastSign == p.day else 0, "icons/box", "领取", func(): await _claim("sign.claim", {}))
	var haste = main.panels.haste
	if haste.gift().is_empty():
		add.call("在线奖励", "今日已领完", 2, "icons/hourglass", "", Callable())
	else:
		var wait: float = haste.gift_left()
		add.call("在线奖励", "可领取" if wait <= 0 else "再过 %s" % UI.duration(wait), 0 if wait <= 0 else 3, "icons/hourglass", "领取" if wait <= 0 else "前往", haste.claim if wait <= 0 else haste.gifts)
	if full:
		var pts := int(p.daily.get("points", 0))
		var due := ready("day") and _day_due()
		add.call("每日任务", "活跃 %d / 100" % mini(pts, 100), 0 if due else 1 if pts < 100 else 2, "icons/chart", "前往", _turn("day"))
	var fest = main.panels.fest
	if G.keep() >= int(G.cfg.fest.unlock):
		var left: int = int(G.cfg.fest.drill.entries) - int(p.daily.get("drillStage", 0))
		add.call("演武", "今日剩余 %d 次   %s" % [left, fest._drill().name], 1 if left > 0 else 2, "icons/arrows", "前往", func(): _leave(func(): fest.open("drill")))
		var at := int(p.fest.tale)
		var tale: Dictionary = fest._tale()
		add.call("外传", "%s   %d / %d   %s" % [tale.name, at, tale.stages.size(), fest._left(int(G.cfg.fest.tale.days))], 1 if at < tale.stages.size() else 2, "icons/book", "前往", func(): _leave(func(): fest.open("tale")), true)
		var ev := _now()
		var step := int(p.eventClaimed)
		if step < ev.tiers.size():
			add.call("限时 · %s" % ev.name, "%s %s / %s   %s" % [WHAT[ev.metric], UI.num(mini(int(p.eventStats.get(ev.metric, 0)), int(ev.tiers[step].target))), UI.num(ev.tiers[step].target), fest._left(int(ev.days))], 0 if ready("event") else 1, "icons/token", "领取" if ready("event") else "前往", (func(): await _claim("event.claim", {"eventId": ev.id})) if ready("event") else func(): _leave(func(): main.goto_quest({"metric": ev.metric})), true)
		else:
			add.call("限时 · %s" % ev.name, "各档已领完", 2, "icons/token", "", Callable())
	if G.keep() >= 6:
		var bouts := int(G.cfg.arena.attempts) - int(p.daily.get("bout", 0))
		add.call("擂台", "今日剩余 %d 次" % bouts, 1 if bouts > 0 else 2, "icons/laurel", "前往", func(): _leave(func(): main.goto_quest({"metric": "arena"})))
	if p.get("allianceId") != null:
		var give := int(G.cfg.rules.donationLimit) - int(p.daily.get("donate", 0))
		add.call("同盟捐献", "今日剩余 %d 次" % give, 1 if give > 0 else 2, "icons/coin", "前往", func(): _leave(main.panels.alliance))
	if full:
		var done: int = G.cfg.weekly.filter(func(x): return x.id in p.weekClaimed).size()
		add.call("每周任务", "已成 %d / %d" % [done, G.cfg.weekly.size()], 0 if ready("week") else 1 if done < G.cfg.weekly.size() else 2, "icons/cup", "前往", _turn("week"))
	if ready("pass"):
		add.call("岁功", "有新等级奖励可领", 0, "icons/honor", "前往", _turn("pass"))
	if ready("feat"):
		add.call("成就", "有成就可领", 0, "icons/ring", "前往", _turn("feat"))
	if int(p.stamina) >= 60:
		add.call("体力", "%d / %d，达到上限后不再恢复" % [int(p.stamina), int(G.cfg.rules.staminaCap)], 1, "icons/war", "前往", func(): _leave(func(): main.go("campaign")), int(p.stamina) >= int(G.cfg.rules.staminaCap))
	if not p.queues.any(func(j): return j.kind == "build"):
		add.call("建造", "建造队列空闲", 1, "icons/plan", "前往", func(): _leave(func(): main.go("city")), true)
	if main.panels.corps.ready_line() != "":
		add.call("晋升", "%s可晋升" % G.get_cfg("troops", main.panels.corps.ready_line()).name, 1, "corps/" + Crest.path(main.panels.corps.ready_line(), 1).get_file().get_basename(), "前往", func(): _leave(func(): main.goto_quest({"metric": "corps"})))
	if full and not p.queues.any(func(j): return j.kind == "research"):
		add.call("研究", "太史院研究空闲", 1, "icons/manual", "前往", func(): _leave(func(): main.goto_quest({"metric": "research"})), true)
	return out

func _day_due() -> bool:
	return (G.cfg.daily.tasks + G.cfg.daily.chests).any(_ripe.bind("claimed", "daily"))

func _turn(to: String) -> Callable:
	return func():
		tab = to
		UI.refresh_modal(true)

func _leave(then: Callable) -> void:
	UI.close_all()
	then.call()

func _now_page(b: Node) -> void:
	var list := agenda()
	var n := list.filter(func(x): return x.state == 2).size()
	var top := UI.row(b)
	top.add_child(UI.title("已完成 %d / %d" % [n, list.size()], 44, Color("f3dfae")))
	UI.spacer(top)
	if list.any(func(x): return x.state == 0):
		UI.dock(b).add_child(UI.button("一键领取", _sweep, true))
	b.add_child(UI.bar(n, list.size(), 16))
	for state in [0, 1, 3, 2]:
		for x in list:
			if x.state != state:
				continue
			var r := UI.row(UI.card(b, UI.BRONZE if state == 0 else UI.EDGE), 18)
			r.add_child(UI.art("res://art/%s.png" % x.art, 84))
			var v := UI.col(r, 2)
			v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			v.add_child(UI.label(x.name, 34, UI.DIM if state == 2 else UI.TEXT))
			v.add_child(UI.label(x.note, 28, UI.BRONZE if state == 0 else Color("f0a63c") if x.warn and state == 1 else UI.DIM, true))
			if state == 2:
				r.add_child(UI.label("已完成", 30, UI.GREEN))
				r.modulate = Color(0.75, 0.73, 0.7)
			else:
				r.add_child(UI.button(x.act, x.go, state == 0))

## 把当下能领的一次领尽；领取日课会添活跃与岁功，故次第在后。
func _sweep() -> void:
	if _claiming:
		return
	_claiming = true
	var p := G.player
	var sum := {}
	var take := func(type: String, args: Dictionary) -> bool:
		var d = await G.req(type, args, true)
		if d == null:
			return false
		for k in d.rewards:
			sum[k] = sum.get(k, 0) + d.rewards[k]
		return true
	if p.lastSign != p.day:
		await take.call("sign.claim", {})
	while not main.panels.haste.gift().is_empty() and main.panels.haste.gift_left() <= 0:
		if not await take.call("online.claim", {}):
			break
	if G.keep() >= 4:
		for t in G.cfg.daily.tasks:
			if _ripe(t, "claimed", "daily"):
				await take.call("daily.claim", {"dailyId": t.id})
		for c in G.cfg.daily.chests:
			if _ripe(c, "claimed", "daily"):
				await take.call("daily.chest", {"chestId": c.id})
		for t in G.cfg.weekly:
			if _ripe(t, "weekClaimed", "weekly"):
				await take.call("week.claim", {"id": t.id})
	if G.keep() >= int(G.cfg.fest.unlock):
		while ready("event"):
			if not await take.call("event.claim", {"eventId": _now().id}):
				break
	while ready("pass"):
		if not await take.call("pass.claim", {}):
			break
	for a in G.cfg.achievements:
		if _ripe(a, "achievements", "lifetime"):
			await take.call("achv.claim", {"achievementId": a.id})
	_claiming = false
	UI.reward_toast(sum)

func any_ready() -> bool:
	return ["day", "week", "pass", "feat"].any(ready)

func _now() -> Dictionary:
	return G.cfg.events[int(G.player.eventIndex) % G.cfg.events.size()]

func _claim(type: String, args: Dictionary) -> void:
	var d = await G.req(type, args)
	if d != null:
		UI.reward_toast(d.rewards)

const TASK_ART := {"collect": "icons/food", "draw": "icons/tokens", "train": "troops/spear", "trainCount": "troops/spear", "build": "map/scaffold", "fight": "map/flag", "level": "icons/xp", "research": "icons/manual", "forgeCount": "icons/ore", "donate": "icons/coin", "gather": "icons/food", "camp": "map2/m_blade", "tower": "map/b_watch", "arena": "icons/laurel", "enhance": "icons/steel", "heed": "icons/arrows", "legend": "icons/book", "farm": "map/cart", "drill": "map/b_drum"}

func _goal(b: Node, name_: String, n: int, goal: int, rewards: Dictionary, claimed: bool, type: String, args: Dictionary, extra := "", art := "", go := "") -> void:
	var r := UI.row(UI.card(b, UI.BRONZE if not claimed and n >= goal else UI.EDGE))
	if art != "":
		r.add_child(UI.art("res://art/%s.png" % art, 84))
	var v := UI.col(r, 4)
	var h := UI.row(v, 8)
	h.add_child(UI.label(name_, 30, UI.TEXT, true))
	if extra != "":
		h.add_child(UI.label(extra + "  ", 25, UI.GREEN))
	h.add_child(UI.label("%s / %s" % [UI.num(mini(n, goal)), UI.num(goal)], 27, UI.BRONZE))
	v.add_child(UI.bar(mini(n, goal), goal, 12))
	v.add_child(UI.gains(rewards))
	if go != "" and not claimed and n < goal:
		r.add_child(UI.button("前往", func(): _leave(func(): main.goto_quest({"metric": go}))))
	else:
		r.add_child(UI.button("已领" if claimed else "领取", func(): await _claim(type, args), true, not claimed and n >= goal))

## 可领取的排前，已领的沉底。
func _todo(list: Array, claimed: Callable, done: Callable) -> Array:
	var a := list.filter(func(x): return not claimed.call(x) and done.call(x))
	a.append_array(list.filter(func(x): return not claimed.call(x) and not done.call(x)))
	a.append_array(list.filter(func(x): return claimed.call(x)))
	return a

func _day(b: Node) -> void:
	var p := G.player
	# 七日签到：上四下三，末日独占两格，今日描金
	var today := int(p.signDays) % 7
	var signed: bool = p.lastSign == p.day
	var rows := UI.col(b, 8)
	var g := UI.row(rows, 8)
	for i in 7:
		if i == 4:
			g = UI.row(rows, 8)
		var gift: Dictionary = G.cfg.daily.sign[i].rewards
		var past: bool = i < today or (signed and today == 0)
		var c := UI.cell("res://art/icons/%s.png" % gift.keys()[0], "第%d日" % (i + 1), Vector2(0, 178), i == today and not signed, "", func():
			if i == today and not signed:
				await _claim("sign.claim", {}))
		c.disabled = i != today or signed
		if i == 6:
			c.size_flags_stretch_ratio = 2.034
		if past:
			UI.stamp(c, "已领")
		g.add_child(c)
	var gift: Dictionary = G.cfg.daily.sign[today].rewards
	var line := UI.row(b)
	line.custom_minimum_size.y = 100 # 今明两日的奖励行数不同，占好高度
	line.add_child(UI.amounts(gift))
	if signed:
		UI.spacer(line)
		line.add_child(UI.label("今日已签", 28, UI.GREEN))
	else:
		UI.dock(b).add_child(UI.button("签到领取", func(): await _claim("sign.claim", {}), true))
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
		_goal(b, t.name, int(p.daily.get(t.metric, 0)), int(t.target), t.rewards, t.id in p.claimed, "daily.claim", {"dailyId": t.id}, "活跃 +%d" % int(t.points), TASK_ART.get(t.metric, ""), t.metric)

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
	b.add_child(UI.label("为期 %d 日，还剩 %d 日" % [days, days - (int(G.player.day) - 1) % days], 28, UI.DIM))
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

const WHAT := {"fight": "出战", "build": "营建", "draw": "招募武将", "enhance": "强化装备", "camp": "击败野怪", "gather": "采集资源", "research": "完成研究", "trainCount": "征募士卒", "tower": "登百战台", "arena": "擂台切磋", "legend": "重演名战"}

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
	if level > int(s.claimed):
		UI.dock(b).add_child(UI.button("全部领取", func():
			if _claiming:
				return
			_claiming = true
			var sum := {}
			for i in range(int(s.claimed), level):
				var d = await G.req("pass.claim")
				if d == null:
					break
				for k in d.rewards:
					sum[k] = sum.get(k, 0) + d.rewards[k]
			_claiming = false
			UI.reward_toast(sum), true))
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
	b.add_child(UI.label({"arena": "擂台切磋与每日名次可得擂勋。", "market": "行商每日一来，货少先到先得。"}.get(shop, ""), 26, UI.DIM, true))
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
		c.get_child(-1).size_flags_horizontal = Control.SIZE_SHRINK_END
