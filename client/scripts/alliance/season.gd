extends "page.gd"

func build(b: Node) -> void:
	var d: Dictionary = guild.league
	_season_card(b, d)
	if not d.is_empty():
		_standing(b, d)
		_tables(b, d, 3)
		var more := UI.row(b, 12)
		more.add_child(UI.wide(GuildLook.secondary("完整排行", _rankings_popup.bind(d))))
		more.add_child(UI.wide(GuildLook.secondary("赛季奖励", _rewards)))
		more.add_child(UI.wide(GuildLook.secondary("积分来源", _scores)))
		for k in more.get_children():
			k.custom_minimum_size.y = 88
	GuildLook.gap(b, 6)
	for entry in [["天下大势", main.panels.trend.open], ["天下大事", guild.pages.chronicle.open],
		["历史赛季", guild.pages.history.open], ["同盟大事记", func(): guild.pages.logs.open("event")]]:
		GuildLook.link(b, entry[0], _entry_icon(entry[0]), entry[1])

func _standing(b: Node, d: Dictionary) -> void:
	var p := GuildLook.panel("panel_red", 30, 18)
	b.add_child(p)
	var h := UI.row(p, 20)
	h.custom_minimum_size.y = 128
	for x in [["本盟排名", _place_for(d.get("rows", []), a.id)], ["赛季积分", ""]]:
		var c := UI.col(h, 4)
		c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		c.add_child(UI.mid(GuildLook.caption(x[0], 28, GuildLook.GOLD)))
		var big := GuildLook.caption(x[1], 56, GuildLook.IVORY, true)
		if x[1] == "":
			GuildLook.number(big, int(a.points), "alliance.season.points")
		UI.center(big)
		c.add_child(big)
		if x[0] == "本盟排名":
			var bar := GuildLook.rule(GuildLook.BRONZE, 0)
			bar.custom_minimum_size = Vector2(2, 90)
			h.add_child(bar)

func _entry_icon(message: String) -> String:
	return {"天下大势": "i_trend", "天下大事": "i_events", "历史赛季": "i_history", "同盟大事记": "g_clock"}.get(message, "i_history")

func _season_card(b: Node, d: Dictionary) -> void:
	var card := GuildLook.panel("card", 18, 14)
	b.add_child(card)
	var art := Control.new()
	art.custom_minimum_size.y = 276
	art.clip_contents = true
	card.add_child(art)
	GuildLook.backdrop_of(art, "s_season", 0.92, 8)
	var v := UI.col(art, 10)
	UI.cover(v)
	v.offset_left = 30
	v.offset_right = -30
	v.offset_top = 22
	v.offset_bottom = -18
	if d.is_empty():
		if guild.league_failed:
			v.add_child(GuildLook.caption("赛季信息读取失败", 34, GuildLook.IVORY, true))
			var retry := GuildLook.secondary("重新获取赛季信息", guild.refresh)
			retry.custom_minimum_size.y = 88
			v.add_child(retry)
		else:
			GuildLook.loading(v)
		return
	var league: Dictionary = d.get("league", {})
	var n := int(league.get("n", 0))
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.offset_right = -330
	v.add_child(GuildLook.caption("第%d赛季" % n, 56, GuildLook.GOLD, true))
	var start := float(league.get("start", 0))
	var end := float(league.get("end", 0))
	if end <= start or end <= 0:
		v.add_child(GuildLook.caption("赛季周期待定", 29, GuildLook.MUTED))
		return
	v.add_child(GuildLook.clock(end, "剩余 ", guild.changed) if end > G.now() else GuildLook.caption("结算中", 28, GuildLook.AMBER))
	v.add_child(GuildLook.progress(clampf(G.now() - start, 0, end - start), end - start, 22, "alliance.season.progress"))
	var total := maxi(1, int(cfg.season.days))
	v.add_child(GuildLook.caption("第 %d 天 / 共 %d 天" % [clampi(floori((G.now() - start) / (end - start) * total) + 1, 1, total), total], 27, GuildLook.MUTED))

func _place_for(rows: Array, id: String) -> String:
	for i in rows.size():
		if rows[i].id == id and int(rows[i].points) > 0:
			return "第%d名" % (i + 1)
	return "暂未上榜"

func _tables(b: Node, d: Dictionary, limit := -1) -> void:
	var rows: Array = d.get("rows", [])
	if rows.is_empty():
		GuildLook.empty(b, "暂无排行", "i_empty")
		return
	var count := rows.size() if limit < 0 else mini(limit, rows.size())
	for i in count:
		var x: Dictionary = rows[i]
		var active: bool = x.id == a.id
		var h := GuildLook.table_row(b, [], active)
		h.custom_minimum_size.y = 104
		h.add_child(GuildLook.medal(i + 1))
		var flag: Control = guild.pages.profile.flag(x, 72)
		flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(flag)
		var names := UI.col(h, 2)
		names.add_child(title_line("【%s】%s" % [x.get("tag", ""), x.get("name", "")], 470, 31))
		names.add_child(line("%d级   城池 %d   领土 %d格" % [int(x.level), int(x.cities), int(x.area)], GuildLook.MUTED, 27))
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var score := GuildLook.caption("%s分" % UI.num(int(x.points)), 32, GuildLook.GREEN if active else GuildLook.IVORY, true)
		score.custom_minimum_size.x = 160
		score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(score)
	if limit < 0:
		GuildLook.heading(b, "本盟赛季贡献")
		board(b, d.get("people", []), "season")

func _rankings_popup(d: Dictionary) -> void:
	GuildLook.popup("完整排行", func(body):
		_tables(body, d, -1))

func _scores() -> void:
	GuildLook.popup("积分来源", func(body):
		var points: Dictionary = cfg.season.points
		var rules := {"first": ["first"], "defend": ["defend"], "war": ["victory", "kill", "siege", "gate", "raze", "rally"],
			"territory": ["territoryHour"], "build": ["cityLevel", "facility"], "mission": ["mission"]}
		for score in cfg.season.scores:
			var row := UI.row(body, 10)
			row.custom_minimum_size.y = 76
			row.add_child(GuildLook.caption(score.name, 30, GuildLook.BRONZE, true))
			var note: String = score.note
			if rules.has(score.id) and rules[score.id].all(func(x): return points.get(x) == null):
				note = "规则待定"
			elif score.id == "first" and points.get("first") != null:
				note = "每处 +%d × 档次平方" % int(points.first)
			elif score.id == "defend" and points.get("defend") != null:
				note = "守住据点 +%d" % int(points.defend)
			elif score.id == "war" and points.get("victory") != null:
				note = "盟战获胜 +%d" % int(points.victory)
			row.add_child(UI.wide(GuildLook.caption(note, 27, GuildLook.MUTED)))
			var value := GuildLook.caption(UI.num(int(a.score.get(score.id, 0))), 30, GuildLook.IVORY)
			value.custom_minimum_size.x = 140
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(value))

func _rewards() -> void:
	GuildLook.popup("赛季奖励", func(b):
		b.add_child(GuildLook.caption("同盟排名奖励", 35, GuildLook.GOLD, true))
		var first := 1
		for x in G.cfg.season.places:
			var h := UI.row(b, 10)
			h.custom_minimum_size.y = 78
			h.add_child(GuildLook.caption("第%d名" % first if first == x.rank else "第%d名以后" % first if x == G.cfg.season.places.back() else "第%d至%d名" % [first, int(x.rank)], 29, GuildLook.IVORY))
			h.add_child(UI.wide(UI.amounts({"tokens": x.tokens})))
			first = int(x.rank) + 1
		b.add_child(GuildLook.note("每占领一座城关，额外获得%d枚求贤令" % int(G.cfg.season.tokensPerCity), 28, GuildLook.MUTED))
		for x in cfg.season.titles:
			b.add_child(GuildLook.caption("同盟第%s名   %s · %s" % ["1" if x.rank == 1 else "2至%d" % int(x.rank), UI.cosmetic(x.id).name, UI.cosmetic(x.frameId).name], 28, GuildLook.BRONZE))
		for x in cfg.season.personal:
			b.add_child(GuildLook.caption("全服个人贡献第%d名   %s · %s" % [int(x.rank), UI.cosmetic(x.id).name, UI.cosmetic(x.frameId).name], 28, GuildLook.BRONZE)))
