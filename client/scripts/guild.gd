extends Node
## 同盟：总览、军令与分组、外交与战争、工事、科技、成员。
var main
var tab := "home"
var info := {}
var war := {}

func open(which := "") -> void:
	if G.keep() < int(G.cfg.rules.gate.alliance):
		UI.toast("主城 4 级后开放同盟")
		return
	if G.player.allianceId == null:
		await _seek()
		return
	if which != "":
		tab = which
	if not await _load():
		return
	UI.page(info.alliance.name, "p_guild", _build, 0.13)

func _load() -> bool:
	var a = await G.req("alliance.info")
	var w = await G.req("war.info")
	if a == null or w == null:
		return false
	info = a
	war = w
	main.panels.members = {}
	for m in info.members:
		main.panels.members[m.id] = m
	return true

func act(type: String, args := {}) -> void:
	if await G.req(type, args) != null and await _load():
		UI.refresh_modal(true)

func rank() -> int:
	return G.rank_of(info.alliance.roles.get(G.player.id, "member")) if info.has("alliance") else 3

func who(id: String) -> String:
	return main.panels.members[id].name if main.panels.members.has(id) else "离盟者"

func _build(b: Node) -> void:
	if G.player.allianceId == null or info.is_empty():
		b.add_child(UI.label("已不在盟中。", 30, UI.DIM))
		return
	UI.tabs(b, [["home", "总览"], ["order", "军令"], ["war", "外交"], ["build", "工事"], ["tech", "科技"], ["people", "盟众"]], tab, func(k): tab = k)
	match tab:
		"home": _home(b)
		"order": _orders(b)
		"war": _war(b)
		"build": _builds(b)
		"tech": _tech(b)
		"people": _people(b)

func _seek() -> void:
	var found = await G.req("alliance.search", {})
	if found == null:
		return
	UI.modal("同盟", func(b):
		if G.player.allianceId != null:
			b.add_child(UI.label("已入盟，请重新打开同盟界面。", 30))
			return
		var r := UI.row(b)
		var e := LineEdit.new()
		e.placeholder_text = "为同盟取名"
		e.max_length = 16
		# 先拟好一个名字，不愿费神的径直可立
		e.text = "%s%d" % [Lang.say(["长风盟", "临江社", "同契会", "青崖盟", "归鸿社", "听涛会"][hash(G.player.id) % 6]), hash(G.player.id) % 900 + 100]
		e.custom_minimum_size.y = 88
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(e)
		var make := UI.button("创建（铜钱 %d）" % int(G.cfg.rules.allianceCost), func():
			if await G.req("alliance.create", {"name": e.text.strip_edges(), "open": true}) != null:
				UI.close_all()
				await open(), true)
		make.add_to_group("g_found")
		r.add_child(make)
		b.add_child(UI.label("或申请加入", 28, UI.DIM))
		for a in found.alliances:
			var h := UI.row(UI.card(b))
			var v := UI.col(h, 4)
			v.add_child(UI.label(a.name, 34))
			v.add_child(UI.label("成员 %d/%d   城池 %d" % [int(a.count), int(a.capacity), a.cities.size()], 27, UI.DIM))
			var free: bool = a.get("open", false) and int(a.count) < int(a.capacity)
			h.add_child(UI.button("即刻入盟" if free else "申请", func():
				if await G.req("alliance.apply", {"allianceId": a.id}) != null:
					if G.player.allianceId != null:
						UI.close_all()
						await open()
					else:
						UI.toast("申请已递交，等候盟中官员批复"), true, int(a.count) < int(a.capacity)))
		if found.alliances.is_empty():
			b.add_child(UI.label("本区尚无同盟，何不先立一面旗？", 30, UI.DIM)))

func _home(b: Node) -> void:
	var a: Dictionary = info.alliance
	var v := UI.card(b, UI.BRONZE)
	v.add_child(UI.label("成员 %d/%d   城池 %d   我的职位：%s" % [info.members.size(), int(a.capacity), a.cities.size(), UI.nm(a.roles[G.player.id])], 28, UI.DIM, true))
	v.add_child(UI.label("同盟资金 %s   州郡积分 %s" % [UI.num(a.funds), UI.num(a.points)], 32, UI.BRONZE))
	v.add_child(UI.label(a.notice if a.notice != "" else "盟主尚未留下盟训。", 32, UI.TEXT, true))
	if war.grand:
		v.add_child(UI.label("今日会战：攻城值与破城积分翻倍", 30, Color("e0a552")))
	if rank() <= 1:
		var r := UI.row(b)
		var e := LineEdit.new()
		e.text = a.notice
		e.placeholder_text = "写下盟训"
		e.max_length = 120
		e.custom_minimum_size.y = 84
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(e)
		r.add_child(UI.button("更换", func():
			e.release_focus()
			await act("war.notice", {"text": e.text.strip_edges()})))
	var two := UI.row(b)
	var used := int(G.player.daily.get("donate", 0))
	for k in [UI.button("捐献铜钱 %d（今日 %d/%d）" % [int(G.cfg.rules.donation), used, int(G.cfg.rules.donationLimit)], func(): await act("alliance.donate"), true, used < int(G.cfg.rules.donationLimit)), UI.button("同盟军需", func(): main.panels.ledger.open("guild"))]:
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		two.add_child(k)
	two.get_child(0).add_to_group("g_donate")
	if info.rallies.size():
		b.add_child(UI.title("集结", 38))
	for r in info.rallies:
		var c := UI.card(b, UI.RED)
		var town := G.town(Vector2i(int(r.target.q), int(r.target.r)))
		var goal: String = ("%s（%d 档关隘）" if town.get("kind", "") == "gate" else "%s（%d 档城池）") % [town.name, int(town.tier)] if not town.is_empty() else ("敌军主城（%d，%d）" if r.get("kind", "") == "home" else "敌军城寨（%d，%d）") % [int(r.target.q), int(r.target.r)]
		c.add_child(UI.label(goal, 34))
		c.add_child(UI.label("已集结 %d / %d 队   器械：%s" % [r.marchIds.size(), int(G.cfg.war.rallyCap), G.find(G.cfg.war.engines, r.get("engine", "none")).name], 28, UI.DIM))
		if G.now() < r.depart:
			c.add_child(UI.countdown(r.at, r.depart, "出发 "))
			c.add_child(UI.button("加入集结", func(): main.panels.pick_team("加入集结", func(id, _o):
				if await G.req("rally.join", {"rallyId": r.id, "teamId": id}) != null:
					UI.close_all(), {"at": r.target, "action": "rally"}), true))
	_muster(b)
	if info.requests.size():
		b.add_child(UI.title("互助", 38))
	for q in info.requests:
		if q.playerId != G.player.id:
			var h := UI.row(b)
			h.add_child(UI.label("%s正在营建" % who(q.playerId), 30))
			UI.spacer(h)
			h.add_child(UI.button("援手", func(): await act("alliance.help", {"playerId": q.playerId, "queueId": q.queueId})))
	if rank() <= 1:
		var wide: bool = a.get("open", false)
		b.add_child(UI.button("入盟：来者即入" if wide else "入盟：须经批复", func(): await act("alliance.door", {"open": not wide})))
	if rank() <= 2 and a.applications.size():
		b.add_child(UI.title("入盟申请", 38))
		for id in a.applications:
			var h := UI.row(b)
			h.add_child(UI.label("城主 %s" % id.left(6), 30))
			UI.spacer(h)
			h.add_child(UI.button("准许", func(): await act("alliance.approve", {"playerId": id}), true))
			h.add_child(UI.button("婉拒", func(): await act("alliance.reject", {"playerId": id})))
	var tw := UI.row(b)
	for k in [UI.button("天下大势", main.panels.trend.open), UI.button("天下大事", main.panels.chronicle)]:
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tw.add_child(k)

## 候补：点中的队伍在盟友发起集结时自动应召。
func _muster(b: Node) -> void:
	var on: Array = G.player.get("muster", [])
	b.add_child(UI.title("候补", 38))
	b.add_child(UI.label("点中的队伍若在主城、满员且体力充足，盟中一有集结便自动应召。不必守在线上。", 27, UI.DIM, true))
	if G.player.teams.is_empty():
		return
	var g := UI.grid(b, 3, 8)
	for id in G.player.teams:
		var has: bool = id in on
		var k := UI.button(("第%s队 候补中" if has else "第%s队") % id, func():
			var next := on.duplicate()
			if has:
				next.erase(id)
			else:
				next.append(id)
			if await G.req("troop.muster", {"teamIds": next}) != null:
				UI.refresh_modal(true), has)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(k)

# ---- 军令与分组 ----
func _orders(b: Node) -> void:
	var a: Dictionary = info.alliance
	b.add_child(UI.label("在大地图上点选地块即可下令。领命后按令行事，记盟勋 %d。官员可号令全盟，组长可号令本组。" % int(G.cfg.war.orderHonor), 27, UI.DIM, true))
	var live: Array = a.orders.filter(func(o): return o.until > G.now())
	if live.is_empty():
		b.add_child(UI.label("眼下没有军令。", 30, UI.DIM))
	for o in live:
		var v := UI.card(b, UI.RED)
		var h := UI.row(v, 16)
		h.add_child(UI.art("res://art/icons/arrows.png", 84))
		var c := UI.col(h, 4)
		var g: Dictionary = G.find(a.groups, o.group) if o.group != null else {}
		c.add_child(UI.label("%s（%d，%d）" % [G.find(G.cfg.war.orders, o.type).name, int(o.q), int(o.r)], 36, Color("f3dfae")))
		c.add_child(UI.label("%s 下令 · %s · 领命 %d 人，已成 %d 人" % [who(o.by), "全盟" if g.is_empty() else g.name, o.heeded.size(), o.done.size()], 26, UI.DIM, true))
		if o.text != "":
			c.add_child(UI.label("“%s”" % o.text, 30, UI.TEXT, true))
		if float(o.get("strike", 0)) > G.now():
			c.add_child(UI.label("约定 %s 同时抵达" % G.hour(o.strike), 30, Color("e0a552")))
		c.add_child(UI.countdown(o.at, o.until, "时限 "))
		var r := UI.row(v)
		var mine: bool = G.player.id in o.heeded
		var ours: bool = g.is_empty() or G.player.id in g.members
		for k in [UI.button("已成" if G.player.id in o.done else "已领命" if mine else "领命", func(): await act("order.heed", {"orderId": o.id}), true, ours and not mine), UI.button("前往", func():
			UI.close_all()
			await main.go("world")
			main.screen.focus(Vector2i(int(o.q), int(o.r))))]:
			k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r.add_child(k)
		if rank() <= 2 or o.by == G.player.id:
			r.add_child(UI.button("撤回", func(): await act("order.cancel", {"orderId": o.id})))
	b.add_child(UI.title("分组", 38))
	for g in a.groups:
		var h := UI.row(UI.card(b), 12)
		var c := UI.col(h, 4)
		c.add_child(UI.label(g.name, 34, UI.BRONZE))
		c.add_child(UI.label("组长 %s · %d 人" % [who(g.leader) if g.leader != null else "未定", g.members.size()], 27, UI.DIM))
		c.add_child(UI.label("、".join(g.members.map(who)), 26, UI.DIM, true))
		if rank() <= 1:
			h.add_child(UI.button("调整", func(): _group(g)))
			h.add_child(UI.button("解散", func(): await act("group.remove", {"groupId": g.id})))
	if rank() <= 1 and a.groups.size() < int(G.cfg.war.groups):
		b.add_child(UI.button("新编一组", func(): _group({}), true))

func _group(g: Dictionary) -> void:
	var s := {"name": g.get("name", ""), "leader": g.get("leader"), "ids": g.get("members", []).duplicate()}
	UI.modal("编组", func(b):
		var e := LineEdit.new()
		e.text = s.name
		e.placeholder_text = "组名"
		e.max_length = 8
		e.custom_minimum_size.y = 84
		e.text_changed.connect(func(t): s.name = t)
		b.add_child(e)
		b.add_child(UI.label("点名入组，再点「组长」指定带队之人。", 27, UI.DIM, true))
		for m in info.members:
			var on: bool = m.id in s.ids
			var h := UI.row(UI.card(b, UI.BRONZE if on else UI.EDGE), 10)
			h.add_child(UI.label(m.name, 30, UI.TEXT, true))
			if on:
				h.add_child(UI.button("组长", func():
					s.leader = m.id
					UI.refresh_modal(true), s.leader == m.id))
			h.add_child(UI.button("移出" if on else "入组", func():
				if on:
					s.ids.erase(m.id)
					if s.leader == m.id:
						s.leader = null
				else:
					s.ids.append(m.id)
				UI.refresh_modal(true)))
		b.add_child(UI.button("保存", func():
			var args := {"name": s.name.strip_edges(), "leader": s.leader, "members": s.ids}
			if g.has("id"):
				args.groupId = g.id
			if await G.req("group.save", args) != null and await _load():
				UI.close_modal(), true)), 0.8)

# ---- 外交与战争 ----
func _war(b: Node) -> void:
	var me: String = info.alliance.id
	var busy := {}
	for x in war.wars:
		var other: String = x.b if x.a == me else x.a
		busy[other] = true
		var v := UI.card(b, UI.RED)
		var h := UI.row(v, 16)
		h.add_child(UI.art("res://art/icons/war.png", 90))
		var c := UI.col(h, 4)
		c.add_child(UI.label("对%s之战" % x.names[other], 36, Color("f3dfae")))
		c.add_child(UI.label("战绩  我盟 %d ： %d 敌盟" % [int(x.score.get(me, 0)), int(x.score.get(other, 0))], 30))
		if x.start > G.now():
			c.add_child(UI.countdown(x.start - G.ms(G.cfg.war.warPrepHours * 3600), x.start, "整军，开战尚余 "))
		else:
			c.add_child(UI.countdown(x.start, x.end, "罢兵尚余 "))
	for x in war.pacts:
		var other: String = x.b if x.a == me else x.a
		busy[other] = true
		var h := UI.row(UI.card(b, UI.GREEN), 16)
		h.add_child(UI.art("res://art/icons/pact.png", 90))
		var c := UI.col(h, 4)
		c.add_child(UI.label(x.names[other], 36))
		c.add_child(UI.label({"active": "友盟：互不侵犯，可互相驻防", "ending": "盟约将止", "offer": "等候对方答复" if x.a == me else "愿与我盟结好"}[x.state], 28, UI.DIM, true))
		if x.state == "ending":
			c.add_child(UI.countdown(x.end - G.ms(G.cfg.war.breakHours * 3600), x.end))
		if rank() <= 1:
			if x.state == "offer" and x.b == me:
				h.add_child(UI.button("应允", func(): await act("pact.accept", {"pactId": x.id}), true))
			if x.state == "offer":
				h.add_child(UI.button("收回" if x.a == me else "谢绝", func(): await act("pact.refuse", {"pactId": x.id})))
			if x.state == "active":
				h.add_child(UI.button("解约", func(): await act("pact.break", {"pactId": x.id})))
	b.add_child(UI.title("诸盟", 38))
	b.add_child(UI.label("宣战耗资金 %d，备战 %d 小时，交战 %d 小时。战时夺地、拔寨、破城皆计战绩，安民期减半。" % [int(G.cfg.war.warCost), int(G.cfg.war.warPrepHours), int(G.cfg.war.warHours)], 27, UI.DIM, true))
	if war.alliances.is_empty():
		b.add_child(UI.label("本区眼下只有我盟一家。", 30, UI.DIM))
	for x in war.alliances:
		var h := UI.row(UI.card(b), 12)
		var c := UI.col(h, 4)
		c.add_child(UI.label(x.name, 34))
		c.add_child(UI.label("成员 %d   城池 %d" % [int(x.count), int(x.cities)], 27, UI.DIM))
		if rank() <= 1 and not busy.has(x.id):
			h.add_child(UI.button("结盟", func(): await act("pact.offer", {"allianceId": x.id})))
			h.add_child(UI.button("宣战", func(): _declare(x), true, info.alliance.funds >= G.cfg.war.warCost))

func _declare(x: Dictionary) -> void:
	UI.modal("宣战", func(b):
		b.add_child(UI.art("res://art/icons/war.png", 180))
		b.add_child(UI.label("向%s递上战书？此举耗同盟资金 %d，战书一出，不可收回。" % [x.name, int(G.cfg.war.warCost)], 34, UI.TEXT, true))
		b.add_child(UI.button("递交战书", func():
			UI.close_modal()
			await act("war.declare", {"allianceId": x.id}), true)), 0.5)

# ---- 工事 ----
func _builds(b: Node) -> void:
	b.add_child(UI.label("离粮源超过 %d 格，每多一格战力减 %d%%，至多减 %d%%。要塞与粮台可把粮道推向前线。" % [int(G.cfg.war.supplyRange), int(G.cfg.war.supplyStep), int(G.cfg.war.supplyMax)], 27, UI.DIM, true))
	b.add_child(UI.label("官员在大地图上点选本盟领地，即可筹建。", 27, UI.BRONZE, true))
	for k in G.cfg.war.structures:
		var mine: Array = war.builds.filter(func(x): return x.kind == k.id)
		var v := UI.card(b, UI.BRONZE if mine.size() else UI.EDGE)
		var h := UI.row(v, 18)
		h.add_child(UI.art("res://art/map/b_%s.png" % k.id, 170))
		var c := UI.col(h, 4)
		c.add_child(UI.label("%s   %d / %d" % [k.name, mine.size(), int(k.limit)], 36))
		c.add_child(UI.label(k.note, 27, UI.DIM, true))
		c.add_child(UI.label("资金 %s   工期 %s   耐久 %s   范围 %d 格" % [UI.num(k.cost), UI.duration(G.ms(k.seconds)), UI.num(k.hp), int(k.range)], 25, UI.BRONZE, true))
		for x in mine:
			var r := UI.row(v, 10)
			if x.end:
				r.add_child(UI.countdown(x.start, x.end, "（%d，%d）营造中 " % [int(x.q), int(x.r)]))
			else:
				r.add_child(UI.label("（%d，%d） 耐久 %s" % [int(x.q), int(x.r), UI.num(x.hp)], 28, UI.TEXT, true))
				if rank() <= 2 and x.hp < k.hp:
					r.add_child(UI.button("修缮 %s" % UI.num(ceili((k.hp - x.hp) * k.cost / k.hp / 2)), func(): await act("build.repair", {"q": x.q, "r": x.r})))
			r.add_child(UI.button("前往", func():
				UI.close_all()
				await main.go("world")
				main.screen.focus(Vector2i(int(x.q), int(x.r)))))

func _tech(b: Node) -> void:
	var a: Dictionary = info.alliance
	b.add_child(UI.label("同盟资金 %s" % UI.num(a.funds), 32, UI.BRONZE))
	for t in G.cfg.season.allianceTechs:
		var lv := int(a.techs.get(t.id, 0))
		var cost := (lv + 1) * int(G.cfg.rules.allianceResearch)
		var h := UI.row(UI.card(b))
		var v := UI.col(h, 4)
		v.add_child(UI.label("%s %d级" % [t.name, lv], 34))
		v.add_child(UI.label("%s +%d%%（每级 +%d%%）" % [UI.nm(t.id), lv * int(t.bonus), int(t.bonus)], 28, UI.DIM))
		h.add_child(UI.button("提升 %s" % UI.num(cost), func(): await act("alliance.tech", {"techId": t.id}), false, rank() <= 1 and a.funds >= cost and lv < int(t.maxLevel)))
	if a.cities.size():
		b.add_child(UI.title("城池之利", 38))
	for id in a.cities:
		var c := G.find(G.cfg.map.cities, id)
		b.add_child(UI.label("%s   %s +%d%%   积分每时 %d   贡赋每时 %d" % [c.name, UI.nm(c.perk.stat), int(c.perk.value), int(G.cfg.war.pointsHour[int(c.tier)]), int(G.cfg.war.tributeHour[int(c.tier)])], 28, UI.TEXT, true))

func _people(b: Node) -> void:
	var a: Dictionary = info.alliance
	var list: Array = info.members.duplicate()
	list.sort_custom(func(x, y): return [G.rank_of(a.roles[x.id]), -x.merit] < [G.rank_of(a.roles[y.id]), -y.merit])
	for m in list:
		var v := UI.card(b)
		var h := UI.row(v, 8)
		h.add_child(UI.label("%s  %s" % [UI.nm(a.roles[m.id]), m.name], 31, UI.BRONZE if m.id == G.player.id else UI.TEXT, true))
		h.add_child(UI.label("功勋 %s" % UI.num(m.merit), 28, UI.DIM))
		var mine := rank()
		if m.id == G.player.id:
			continue
		main.panels.letters.person(v, m)
		if mine > 1:
			continue
		var r := UI.row(v, 8)
		if mine == 0:
			for role in ["deputy", "officer", "member"]:
				if a.roles[m.id] != role:
					r.add_child(UI.button(UI.nm(role), func(): await act("alliance.setRole", {"playerId": m.id, "role": role})))
		if mine < G.rank_of(a.roles[m.id]):
			r.add_child(UI.button("移出", func(): await act("alliance.kick", {"playerId": m.id})))
	b.add_child(UI.button("退出同盟", func():
		if await G.req("alliance.leave") != null:
			UI.close_all()
			UI.toast("已离开同盟")))
