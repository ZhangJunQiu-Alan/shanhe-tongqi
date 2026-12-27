extends "page.gd"

const SECTIONS := [["league", "历史赛季"], ["mine", "我的历届成绩"]]

func open() -> void:
	var state := {"section": "league"}
	var build := func(b): _history(b, state)
	if not guild.league.is_empty():
		page("历史赛季", build)
	else:
		await load_page("历史赛季", build, func():
			await guild._league()
			return not guild.league.is_empty())

func _history(b: Node, state: Dictionary) -> void:
	var data: Dictionary = guild.league
	var seasons := {}
	for n in data.get("past", []):
		seasons[int(n)] = {}
	for record in data.get("honors", []):
		seasons[int(record.n)] = record
	var mine: Array = data.get("mine", [])
	if seasons.is_empty() and mine.is_empty():
		GuildLook.empty(b, "暂无往届记录", "i_history")
		return
	var tabs := GuildLook.segments(b, SECTIONS, state.section, func(key):
		state.section = key
		var scroll := b.get_parent() as ScrollContainer
		scroll.scroll_vertical = 0
		UI.refresh_modal(true))
	for tab in tabs.get_children():
		tab.custom_minimum_size.y = 88
	if state.section == "mine":
		if mine.is_empty():
			b.add_child(UI.mid(GuildLook.caption("暂无个人成绩", 28, GuildLook.MUTED)))
		for record in mine:
			_personal_entry(b, record)
	else:
		if seasons.is_empty():
			b.add_child(UI.mid(GuildLook.caption("暂无赛季归档", 28, GuildLook.MUTED)))
		var numbers := seasons.keys()
		numbers.sort()
		numbers.reverse()
		for n in numbers:
			_season_entry(b, int(n), seasons[n])

func _season_entry(b: Node, n: int, record: Dictionary) -> void:
	var title := "第%d季" % n
	var view := GuildLook.button("", _detail.bind(n), "panel", Vector2(0, 132))
	view.name = "HistorySeason%d" % n
	# 只有名次、没有存档的季次不可点开
	var archived: bool = guild.league.get("past", []).any(func(x): return int(x) == n)
	view.disabled = not archived
	view.tooltip_text = title
	view.clip_contents = true
	b.add_child(view)
	GuildLook.side_art(view, "h_%d" % posmod(n, 3))
	var inner := GuildLook.inset(view, 28, 24, 12, 12)
	UI.cover(inner)
	var row := UI.row(inner, 20)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var place := int(record.get("place", 0))
	if place > 0:
		row.add_child(GuildLook.medal(place))
	var copy := UI.col(row, 6)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.add_child(GuildLook.caption(title, 36, GuildLook.GOLD, true))
	copy.add_child(GuildLook.trim(GuildLook.caption("已归档" if record.is_empty() else "本盟%s   ·   积分 %s   ·   占城 %d" % [
		_place(place), UI.num(record.points), int(record.cities)], 28, GuildLook.IVORY)))
	if archived:
		row.add_child(GuildLook.icon("g_next", 40, "›"))

func _personal_entry(b: Node, record: Dictionary) -> void:
	var card := GuildLook.card(b, 24, 18, "card", 4)
	var row := UI.row(card, 14)
	var place := int(record.place)
	if place > 0:
		row.add_child(GuildLook.medal(place))
	row.add_child(GuildLook.caption("第%d季" % int(record.n), 32, GuildLook.IVORY, true))
	row.add_child(UI.wide(GuildLook.trim(GuildLook.caption(str(record.alliance), 29, GuildLook.IVORY))))
	row.add_child(GuildLook.caption(_place(place), 28, GuildLook.GOLD))
	card.add_child(GuildLook.note("贡献 %s  ·  武勋 %s" % [UI.num(record.season), UI.num(record.valor)], 28))

func _detail(n: int) -> void:
	var state := {"result": {}}
	await load_page("第%d季" % n, func(body):
		var season: Dictionary = state.result
		var header := GuildLook.card(body, 24, 24, "card", 6)
		header.add_child(GuildLook.caption("已结算", 32, GuildLook.GOLD, true))
		header.add_child(GuildLook.note("%s 至 %s" % [_short_date(season.start), _short_date(season.end)], 27))
		_deeds(body, season.get("deeds", {}))
		guild.pages.season._tables(body, season, -1), func():
		var data = await guild.request("league.past", {"n": n}, true)
		if data == null:
			return false
		state.result = data.season
		return true)

func _short_date(at: float) -> String:
	var t := Time.get_datetime_dict_from_unix_time(int(at / 1000) + int(Time.get_time_zone_from_system().bias) * 60)
	return "%02d-%02d %02d:%02d" % [t.month, t.day, t.hour, t.minute]

func _place(n: int) -> String:
	return "第%d名" % n if n > 0 else "未上榜"

func _deeds(b: Node, deeds: Dictionary) -> void:
	GuildLook.heading(b, "本盟战绩")
	if deeds.is_empty():
		b.add_child(GuildLook.caption("暂无记录", 28, GuildLook.MUTED))
		return
	for task in cfg.tasks.get("shared", {}).get("season", cfg.tasks.get("season", [])):
		if deeds.has(task.metric):
			var row := UI.row(GuildLook.card(b, 24, 12, "panel"), 12)
			row.add_child(UI.wide(GuildLook.trim(GuildLook.caption(task.name, 29, GuildLook.IVORY))))
			row.add_child(GuildLook.caption(UI.num(deeds[task.metric]), 30, GuildLook.GOLD))
