extends "page.gd"

var section := "rally"
var _booking := false

func build(b: Node) -> void:
	var selected: String = {"orders": "orders", "groups": "orders", "record": "battles"}.get(section, section)
	var tabs := GuildLook.segments(b, [["rally", "集结"], ["wars", "盟战"], ["battles", "战报"], ["orders", "任务分组"]], selected, func(k):
		section = k
		UI.refresh_modal(true))
	for button in tabs.get_children():
		button.custom_minimum_size.y = 88
	match selected:
		"wars": _wars(b)
		"battles": _battles(b)
		"orders":
			_orders(b)
			_groups(b)
		_: _rallies(b)

func _secondary(label: String, action: Callable, enabled := true) -> Button:
	var button := GuildLook.secondary(label, action, enabled)
	button.custom_minimum_size.y = 88
	return button

func _rallies(b: Node) -> void:
	var rallies: Array = guild.info.get("rallies", [])
	if rallies.is_empty():
		GuildLook.empty(b, "暂无集结", "i_flag", "在地图选中目标可发起集结")
	else:
		for r in rallies:
			_rally_card(b, r)
	GuildLook.link(b, "自动集结", "g_gear", _muster, "已开启 %d 队" % G.player.get("muster", []).size())

func _rally_card(parent: Node, r: Dictionary) -> void:
	var v := GuildLook.card(parent, 24, 18, "card", 10)
	var site := G.town(Vector2i(int(r.target.q), int(r.target.r)))
	var hunt: bool = r.get("kind") == "hunt"
	var goal: String = r.get("hunt", {}).get("name", "目标已消失") if hunt else site.get("name", "敌方主城" if r.get("kind") == "home" else "敌方城寨")
	var kind: String = {"hunt": "狩猎", "city": "攻城", "home": "主城", "hold": "城寨"}.get(r.get("kind", ""), "攻城" if not site.is_empty() else "城寨")
	var title := UI.row(v, 10)
	title.add_child(GuildLook.icon("g_swords", 44, "战"))
	title.add_child(UI.wide(GuildLook.trim(GuildLook.caption("%s · %s" % [kind, goal], 36, GuildLook.GOLD, true))))
	var participants: Array = r.get("participants", [r.leader])
	var waiting: bool = G.now() < r.depart
	var moving: bool = not waiting and G.now() < r.end
	var status := "集结中" if waiting else "行军中" if moving else "等待战果"
	if r.get("status", "") in ["fighting", "battle"]:
		status = "交战中"
	title.add_child(GuildLook.status(status, "amber" if waiting else "blue"))
	v.add_child(GuildLook.trim(GuildLook.caption("%s   %s发起" % [G.xy(r.target.q, r.target.r), guild.who(r.leader)], 28, GuildLook.MUTED)))
	var stats := UI.row(v, 12)
	var teams := "%d队 / %d队" % [r.marchIds.size(), int(G.cfg.war.rallyCap)]
	stats.add_child(UI.wide(GuildLook.caption("%d 人   %s" % [participants.size(), "真实战损" if hunt else teams], 28, GuildLook.TEXT)))
	if r.has("size"):
		stats.add_child(GuildLook.number(GuildLook.caption("", 28, GuildLook.GOLD), int(r.size), "war.troops." + str(r.id), "兵力 "))
	var progress := UI.slot(v, 56, 4)
	if waiting or moving:
		guild.pages.arms.timed(progress, r.at if waiting else r.depart, r.depart if waiting else r.end,
			"距出发  " if waiting else "距抵达  ", "war.rally.%s.%s" % [r.id, status])
	else:
		progress.add_child(GuildLook.caption("集结已抵达", 27, GuildLook.MUTED))
	var action := rally_button(r, waiting)
	action.custom_minimum_size.y = 88
	var line := UI.row(v, 8)
	line.add_child(GuildLook.glyph("g_pin", "前往地图", guild.visit.bind(site if not site.is_empty() else r.target)))
	line.add_child(GuildLook.glyph("g_share", "分享", func(): await main.panels.letters.share({"kind": "rally", "id": r.id})))
	for k in [_secondary("参与者", func(): _names(participants, [])), action]:
		line.add_child(UI.wide(k))

func rally_button(r: Dictionary, waiting: bool) -> Button:
	var people: Array = r.get("participants", [r.leader])
	if r.leader == G.player.id:
		return GuildLook.secondary("解散集结", func():
			confirm("解散集结", "确定解散这支集结？已加入的队伍将返回。", func(): await guild.act("rally.disband", {"rallyId": r.id})))
	if G.player.id in people:
		return GuildLook.secondary("退出集结", func():
			confirm("退出集结", "出发前退出，队伍返回原处。", func(): await guild.act("rally.leave", {"rallyId": r.id})), waiting)
	var open: bool = waiting and (r.get("kind") == "hunt" or r.marchIds.size() < int(G.cfg.war.rallyCap))
	var join := GuildLook.button("加入集结", func():
		await main.panels.pick_team("加入集结", func(id, _o):
			var modal := UI.top_modal()
			if await guild.request("rally.join", {"rallyId": r.id, "teamId": id}) != null:
				UI.close_if(modal)
				guild.changed(), {"at": r.target, "action": "rally"}), "btn_red", Vector2(0, 88), 34)
	join.disabled = not open
	return join

func _muster() -> void:
	GuildLook.popup("自动集结", func(b):
		b.add_child(GuildLook.note("队伍在主城且体力充足时会自动补兵并加入集结。可在地图预约指定城池。"))
		if not guild.can("rally"):
			b.add_child(GuildLook.note("当前职位无法设置自动集结"))
		if G.player.teams.is_empty():
			b.add_child(GuildLook.caption("请先编队", 30, GuildLook.MUTED))
		for id in G.player.teams:
			var on: Array = G.player.get("muster", [])
			var chosen: bool = id in on
			var aim := G.find(G.cfg.map.cities, G.player.get("aims", {}).get(id))
			var r := UI.row(GuildLook.card(b, 24, 12), 10)
			r.add_child(line("第%s队   %s" % [id, "不限目标" if aim.is_empty() else "预约 " + aim.name], GuildLook.TEXT, 28))
			var toggle := GuildLook.secondary("关闭自动集结" if chosen else "开启自动集结", _toggle_muster.bind(id, chosen), guild.can("rally"))
			toggle.custom_minimum_size = Vector2(260, 88)
			r.add_child(toggle)
	)

func _toggle_muster(id: String, chosen: bool) -> void:
	if _booking:
		return
	var next: Array = G.player.get("muster", []).duplicate()
	if chosen:
		next.erase(id)
	elif id not in next:
		next.append(id)
	_booking = true
	var modal := UI.top_modal()
	var result = await guild.request("troop.muster", {"teamIds": next})
	_booking = false
	if result != null and UI.top_modal() == modal:
		UI.refresh_modal(true)

func _orders(b: Node) -> void:
	GuildLook.heading(b, "作战任务")
	var live: Array = a.orders.filter(func(o): return o.until > G.now())
	if live.is_empty():
		b.add_child(GuildLook.note("暂无作战任务"))
	for o in live:
		var v := GuildLook.card(b, 24, 18, "card", 6)
		var g := G.find(a.groups, o.group)
		var assigned: bool = o.get("to") != null
		var scope: String = "指定成员" if assigned else g.get("name", "全盟")
		v.add_child(GuildLook.caption("%s   %s" % [G.find(G.cfg.war.orders, o.type).name, G.xy(o.q, o.r)], 34, GuildLook.GOLD, true))
		v.add_child(GuildLook.trim(GuildLook.caption("%s · %s发布   领命 %d人   完成 %d人" % [scope, guild.who(o.by), o.heeded.size(), o.done.size()], 28, GuildLook.MUTED)))
		if o.text != "":
			v.add_child(GuildLook.note(o.text, 29, GuildLook.TEXT))
		if o.get("strike", 0) > 0:
			v.add_child(GuildLook.caption("统一抵达时间  %s" % G.hour(o.strike), 29, GuildLook.BRONZE))
		v.add_child(GuildLook.clock(o.until, "任务剩余  ", guild.changed))
		var mine: bool = G.player.id in o.heeded
		var ours: bool = G.player.id in o.to if assigned else g.is_empty() or G.player.id in g.members
		var buttons := [_secondary("指派名单" if assigned else "领命名单", func(): _names(o.to if assigned else o.heeded, o.done, true)),
			_secondary("已完成" if G.player.id in o.done else "已领命" if mine else "领命",
				func(): await guild.act("order.heed", {"orderId": o.id}), ours and not mine)]
		if guild.can("order") or o.by == G.player.id:
			buttons.append(_secondary("撤回", func(): await guild.act("order.cancel", {"orderId": o.id})))
		var actions := UI.share(v, buttons, 8)
		actions.add_child(guild.pages.arms.icon_button("g_pin", "前往地图", guild.visit.bind(o)))

func _names(ids: Array, done: Array, mission := false) -> void:
	GuildLook.popup("任务进度" if mission else "集结成员", func(b):
		if ids.is_empty():
			b.add_child(GuildLook.note("暂无成员"))
		for id in ids:
			var h := UI.row(b, 10)
			var player := member(id, guild.who(id))
			player.custom_minimum_size.y = 88
			h.add_child(player)
			if mission:
				h.add_child(GuildLook.caption("已完成" if id in done else "未完成", 30, GuildLook.GREEN if id in done else GuildLook.MUTED)))

func _groups(b: Node) -> void:
	GuildLook.heading(b, "分组")
	var h := UI.row(b, 10)
	h.add_child(GuildLook.caption("%d / %d 组" % [a.groups.size(), int(G.cfg.war.groups)], 32, GuildLook.BRONZE))
	if guild.can("group"):
		var full: bool = a.groups.size() >= G.cfg.war.groups
		GuildLook.dock(b).add_child(_secondary("分组已满" if full else "新建分组", func(): _group({}), not full))
	if a.groups.is_empty():
		b.add_child(GuildLook.note("暂无分组"))
	for g in a.groups:
		var card := GuildLook.card(b, 24, 18)
		var row := UI.row(card, 10)
		row.add_child(UI.wide(GuildLook.trim(GuildLook.caption("%s   %d人" % [g.name, g.members.size()], 34, GuildLook.GOLD, true))))
		if guild.can("group"):
			row.add_child(_secondary("调整", func(): _group(g)))
			row.add_child(_secondary("解散", func(): confirm("解散分组", "确定解散%s？" % g.name, func(): await guild.act("group.remove", {"groupId": g.id}))))
		card.add_child(GuildLook.caption("组长  %s" % (guild.who(g.leader) if g.leader != null else "未指定"), 28, GuildLook.MUTED))
		card.add_child(GuildLook.note("、".join(g.members.map(guild.who)), 28, GuildLook.TEXT))

func _group(g: Dictionary) -> void:
	var s := {"name": g.get("name", ""), "leader": g.get("leader"), "members": g.get("members", []).duplicate()}
	if g.has("id"):
		s.groupId = g.id
	GuildLook.popup("编辑分组", func(b):
		var h := UI.row(b)
		guild.pages.profile.field(h, s, "name", "输入组名", 8)
		var save := GuildLook.button("保存分组", _save_group.bind(s), "btn_red", Vector2(0, 96), 38)
		save.disabled = not guild.can("group")
		GuildLook.dock(b).add_child(save)
		for m in guild.info.members:
			var on: bool = m.id in s.members
			var row := UI.row(GuildLook.card(b, 24, 12, "row_on" if on else "card"), 10)
			row.add_child(UI.wide(GuildLook.trim(GuildLook.caption(m.name, 28, GuildLook.TEXT))))
			row.add_child(_secondary("设为组长" if s.leader != m.id else "当前组长", _group_leader.bind(s, m.id), on and s.leader != m.id))
			row.add_child(_secondary("移出" if on else "入组", _group_toggle.bind(s, m.id, on)))
	)

func _save_group(s: Dictionary) -> void:
	var modal := UI.top_modal()
	if await guild.act("group.save", s) and UI.top_modal() == modal:
		UI.close_modal()

func _group_leader(s: Dictionary, id: String) -> void:
	s.leader = id
	UI.refresh_modal(true)

func _group_toggle(s: Dictionary, id: String, on: bool) -> void:
	if on:
		s.members.erase(id)
		if s.leader == id:
			s.leader = null
	else:
		s.members.append(id)
	UI.refresh_modal(true)


func _wars(b: Node) -> void:
	var rules: Dictionary = G.cfg.war
	var wars: Array = guild.war.get("wars", [])
	var alliances: Array = guild.war.get("alliances", [])
	var opening: bool = G.season.get("phase") == G.cfg.season.phases[0].name
	var issued := wars.filter(func(x): return x.a == a.id).size()
	var enemies := []
	var heading := UI.row(b, 10)
	heading.add_child(UI.wide(GuildLook.caption("进行中的盟战", 38, GuildLook.IVORY, true)))
	heading.add_child(guild.pages.arms.icon_button("g_info", "盟战规则", _war_rules))
	if guild.war.get("grand", false):
		b.add_child(GuildLook.note("今日会战，攻城值与破城积分翻倍", 28, GuildLook.GOLD))
	for x in wars:
		var other: String = x.b if x.a == a.id else x.a
		if x.end > G.now():
			enemies.append(other)
		_war_card(b, x, other, G.find(alliances, other))
	if wars.is_empty():
		b.add_child(GuildLook.note("暂无盟战"))
	GuildLook.heading(b, "可宣战同盟")
	if not guild.can("declare"):
		b.add_child(GuildLook.note("当前职位无宣战权限"))
	elif opening:
		b.add_child(GuildLook.note("开荒期内不可宣战"))
	else:
		b.add_child(GuildLook.caption("已发起 %d / %d   同盟铜钱 %s" % [issued, int(rules.maxWars), UI.num(a.funds)], 28, GuildLook.BRONZE))
	if alliances.is_empty():
		b.add_child(GuildLook.note("本区暂无其他同盟"))
	for x in alliances:
		var row := UI.row(GuildLook.card(b, 24, 14), 12)
		row.add_child(_flag(x, 96))
		var col := UI.col(row, 4)
		col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		col.add_child(GuildLook.trim(GuildLook.caption(x.name, 34, GuildLook.GOLD, true)))
		col.add_child(GuildLook.caption("成员 %d   城池 %d" % [int(x.count), int(x.cities)], 27, GuildLook.MUTED))
		if guild.can("declare"):
			var declare := _secondary("已宣战" if x.id in enemies else "宣战", _declare.bind(x),
				not opening and x.id not in enemies and a.funds >= rules.warCost and issued < rules.maxWars)
			declare.custom_minimum_size.x = 176
			declare.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(declare)

func _flag(data: Dictionary, side: int) -> Control:
	if data.has("badge"):
		return guild.pages.profile.flag(data, side)
	return GuildLook.icon("i_flag", side, "旗")

func _war_card(parent: Node, x: Dictionary, other: String, opponent: Dictionary) -> void:
	var card := GuildLook.card(parent, 24, 18)
	var row := UI.row(card, 12)
	var mine := int(x.score.get(a.id, 0))
	var theirs := int(x.score.get(other, 0))
	for entry in [[a, a.name, mine, a.id], [opponent, x.names.get(other, "已解散同盟"), theirs, other]]:
		var side := UI.col(row, 2)
		side.add_child(GuildLook.centered(_flag(entry[0], 182)))
		side.add_child(UI.mid(GuildLook.trim(GuildLook.caption(entry[1], 30, GuildLook.IVORY, true))))
		side.add_child(UI.mid(GuildLook.number(GuildLook.caption("", 34, GuildLook.GOLD, true), entry[2], "war.score.%s.%s.%s" % [x.a, x.b, entry[3]])))
	var score := GuildLook.progress(mine, maxi(1, mine + theirs), 18, "war.balance.%s.%s" % [x.a, x.b])
	score.add_theme_stylebox_override("background", UI.box(Color("764432") if mine + theirs > 0 else Color("493528"), Color("938164"), 1, 5))
	score.add_theme_stylebox_override("fill", UI.box(Color("638c75"), Color("a5b78d"), 1, 5))
	card.add_child(score)
	var state := UI.row(card, 12)
	var waiting: bool = x.start > G.now()
	var live: bool = x.end > G.now()
	state.add_child(GuildLook.status("备战中" if waiting else "交战中" if live else "已结束", "amber" if waiting else "red" if live else "gray"))
	if live:
		state.add_child(GuildLook.clock(x.start if waiting else x.end, "距开战  " if waiting else "距结束  ", guild.changed))

func _war_rules() -> void:
	var rules: Dictionary = G.cfg.war
	GuildLook.popup("盟战规则", func(b):
		b.add_child(GuildLook.note("宣战消耗同盟铜钱 %s。备战 %d 小时，交战 %d 小时。" % [UI.num(rules.warCost), int(rules.warPrepHours), int(rules.warHours)]))
	)

func _declare(other: Dictionary) -> void:
	confirm("宣战", "确定向「%s」宣战？需消耗同盟铜钱 %s，宣战后无法撤回。" % [other.name, UI.num(G.cfg.war.warCost)],
		func(): await guild.act("war.declare", {"allianceId": other.id}))

func _battles(b: Node) -> void:
	var list: Array = guild.war.get("battles", a.get("battles", []))
	if list.is_empty():
		GuildLook.empty(b, "近期暂无战事", "i_events")
	for x in list:
		var attack: bool = x.side == "attack"
		var kind: String = {"city": "城池", "gate": "关隘", "build": "工事"}.get(x.kind, "战场")
		var result := ("已攻破" if x.fell else "未攻破") if attack else ("已失守" if x.fell else "已守住")
		var row: HBoxContainer = guild.pages.arms.detail_row(b, x.name, guild.visit.bind(x), 144)
		row.add_child(GuildLook.icon("g_swords" if attack else "g_shield", 64, "战"))
		var v := UI.col(row, 4)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		v.add_child(GuildLook.trim(GuildLook.caption("%s%s · %s" % ["进攻" if attack else "防守", kind, x.name], 32, GuildLook.GOLD, true)))
		var detail := "%s   %s" % [ago(x.at), G.xy(x.q, x.r)]
		if x.get("foe", "") != "":
			detail += "   对阵 " + str(x.foe)
		v.add_child(GuildLook.trim(GuildLook.caption(detail, 27, GuildLook.MUTED)))
		var status := GuildLook.status(result, "green" if attack == x.fell else "gray")
		status.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(status)
		row.add_child(GuildLook.icon("g_next", 40, "›"))
