extends "page.gd"

const ROLES := ["leader", "deputy", "champion", "officer", "elite", "member"]
var query := ""

func quota(role: String) -> Dictionary:
	return guild.info.get("quota", {}).get(role, {"used": guild.info.members.filter(func(m): return m.role == role).size(), "max": null})

func quota_text(role: String) -> String:
	var q := quota(role)
	return "%s %d" % [UI.nm(role), int(q.used)] if q.max == null else "%s %d/%d" % [UI.nm(role), int(q.used), int(q.max)]

func build(b: Node) -> void:
	var all: Array = guild.info.members.duplicate(true)
	all.sort_custom(_member_sort)
	var online := all.filter(func(m): return m.get("online", false)).size()
	GuildLook.identity(b, a, ["成员 %d/%d   ·   在线 %d" % [all.size(), int(a.capacity), online]], 214, guild.pages.about.open)
	if guild.can("door") or guild.can("approve") or guild.can("invite"):
		var waiting: int = guild.info.applicants.size() if guild.can("approve") else 0
		GuildLook.link(b, "招募管理", "g_group", guild.pages.recruit.open, "%d 人等待审批" % waiting if waiting > 0 else mode_name(a.get("recruit")), waiting)
	var bar := UI.row(b, 12)
	var search := GuildLook.field("搜索成员", 24, query, 50)
	search.name = "MemberSearch"
	search.custom_minimum_size.y = 88
	bar.add_child(search)
	var glass := GuildLook.icon("search", 42, "⌕")
	search.add_child(glass)
	glass.position = Vector2(20, 23)
	var more := GuildLook.secondary("更多", _more)
	more.custom_minimum_size = Vector2(170, 88)
	bar.add_child(more)
	var results := UI.col(b, 10)
	results.name = "MemberRows"
	search.text_changed.connect(func(text):
		query = text
		_draw_rows(results, all))
	_draw_rows(results, all)

func _member_sort(x: Dictionary, y: Dictionary) -> bool:
	var xr := G.rank_of(x.get("role", "member"))
	var yr := G.rank_of(y.get("role", "member"))
	if xr != yr:
		return xr < yr
	var xv := int(x.get("total", 0))
	var yv := int(y.get("total", 0))
	if xv != yv:
		return xv > yv
	return str(x.get("name", "")) < str(y.get("name", ""))

func _draw_rows(host: Node, all: Array) -> void:
	UI.clear(host)
	var needle := query.strip_edges().to_lower()
	var shown := all.filter(func(m): return needle == "" or str(m.get("name", "")).to_lower().contains(needle))
	var seat: bool = needle == "" and int(quota("champion").used) == 0
	for m in shown:
		if seat and G.rank_of(m.role) > G.rank_of("deputy") and m.role != "champion":
			_draw_champion_seat(host)
			seat = false
		_draw_member_row(host, m)
	if seat:
		_draw_champion_seat(host)
	if shown.is_empty():
		GuildLook.empty(host, "没有找到成员", "i_empty", "换个名字试试")

func _draw_champion_seat(host: Node) -> void:
	var can_appoint: bool = guild.can("role") and guild.rank() == 0
	var action := func(): _appoint_champion()
	var detail := "盟主可任命" if can_appoint else "仅盟主可任命"
	GuildLook.link(host, "战神席位", "i_seat", action if can_appoint else func(): pass, detail)

func _draw_member_row(host: Node, m: Dictionary) -> void:
	var mine: bool = m.id == G.player.id
	var row := GuildLook.button("", func(): guild.pages.member.open(m), "row_on" if mine else "panel", Vector2(0, 128))
	row.tooltip_text = str(m.get("name", ""))
	host.add_child(row)
	var inner := GuildLook.inset(row, 18, 20, 10, 10)
	UI.cover(inner)
	var h := UI.row(inner, 18)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(UI.avatar(m, 100))
	var profile := UI.col(h, 6)
	profile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var top := UI.row(profile, 12)
	var name := GuildLook.caption(str(m.get("name", "")), 34, GuildLook.IVORY, true)
	name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	top.add_child(name)
	top.add_child(GuildLook.status(UI.nm(m.role), {"leader": "red", "deputy": "amber", "champion": "amber", "officer": "blue"}.get(m.role, "gray")))
	if m.get("title", "") != "":
		top.add_child(UI.title_plate(m, 170))
	profile.add_child(GuildLook.trim(GuildLook.caption("战力 %s   ·   贡献 %s" % [UI.num(m.power) if m.get("power") != null else "暂无", UI.num(m.get("total", 0))], 27, GuildLook.MUTED)))
	var on: bool = m.get("online", false)
	var state := GuildLook.caption("在线" if on else ago(m.seen) if m.get("seen") != null else "离线", 27, GuildLook.GREEN if on else GuildLook.MUTED)
	state.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(state)
	h.add_child(GuildLook.icon("g_next", 34, "›"))

func _more() -> void:
	GuildLook.popup("成员更多", func(b):
		b.add_child(GuildLook.note("职位名额   " + "   ".join(["deputy", "champion", "officer", "elite"].map(quota_text)), 28, GuildLook.IVORY))
		b.add_child(GuildLook.secondary("战功榜", feats))
		if guild.can("invite"):
			b.add_child(GuildLook.secondary("邀请玩家", guild.pages.recruit.invite))
		if guild.can("notice"):
			b.add_child(GuildLook.secondary("全员邮件", guild.pages.mail.open))
		b.add_child(GuildLook.note("盟主连续%d小时未上线时，最先上线的副盟主接任盟主，原盟主改任%s。" % [succession_hours(), UI.nm(cfg.succession.former)], 26, GuildLook.MUTED)))

func _appoint_champion() -> void:
	GuildLook.popup("任命战神", func(b):
		b.add_child(GuildLook.note("战神与副盟主同权，席位仅一席。", 28, GuildLook.MUTED))
		for m in guild.info.members:
			if m.role == "leader":
				continue
			var choice := GuildLook.secondary(m.name, func():
				var act := func(): await guild.act("alliance.setRole", {"playerId": m.id, "role": "champion"})
				confirm("任命战神", "确定任命%s为战神？" % m.name, act))
			b.add_child(choice)
	)

func feats() -> void:
	var s := {"key": "feats"}
	page("战功榜", func(b):
		GuildLook.segments(b, [["feats", "累计战功"], ["now", "本季战功"]], s.key, func(k):
			s.key = k
			UI.refresh_modal(true))
		var rows: Array = guild.info.members.duplicate(true)
		var source := "feats" if s.key == "feats" else "now"
		rows.sort_custom(func(x, y): return int(x.get(source, {}).get("valor", 0)) > int(y.get(source, {}).get("valor", 0)))
		for i in rows.size():
			var m: Dictionary = rows[i]
			var got: Dictionary = m.get(source, {})
			var k := GuildLook.button("", func(): guild.pages.member.open(m), "row_on" if m.id == G.player.id else "panel", Vector2(0, 112))
			k.tooltip_text = m.name
			b.add_child(k)
			var inner := GuildLook.inset(k, 18, 24, 8, 8)
			UI.cover(inner)
			var row := UI.row(inner, 18)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(GuildLook.medal(i + 1))
			var copy := UI.col(row, 4)
			copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			copy.add_child(GuildLook.trim(GuildLook.caption(m.name, 32, GuildLook.IVORY, true)))
			copy.add_child(GuildLook.caption("击败 %s   ·   占领 %s   ·   守住 %s" % ["kill", "capture", "defend"].map(func(x): return UI.num(got.get(x, 0))), 26, GuildLook.MUTED))
			row.add_child(GuildLook.caption("武勋 " + UI.num(got.get("valor", 0)), 32, GuildLook.GOLD))
		if rows.is_empty():
			GuildLook.empty(b, "暂无战功记录"))
