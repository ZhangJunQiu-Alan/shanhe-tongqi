extends "page.gd"

const DAILY := [["help", "同盟互助", "i_help", "助"], ["donate", "同盟捐献", "i_donate", "捐"],
	["tasks", "同盟任务", "i_tasks", "令"], ["shop", "同盟商店", "i_shop", "商"],
	["hunt", "同盟狩猎", "i_hunt", "猎"], ["boss", "世界BOSS", "i_boss", "战"]]

func build(b: Node) -> void:
	var lv: Dictionary = cfg.levels[int(a.level) - 1]
	var maxed: bool = lv.exp == 0
	var id := GuildLook.identity(b, a, ["%d级   ·   成员 %d/%d" % [int(a.level), guild.info.members.size(), int(a.capacity)]], 300, guild.pages.about.open)
	GuildLook.gap(id, 2)
	id.add_child(GuildLook.progress(1 if maxed else a.exp, 1 if maxed else lv.exp, 20, "guild.exp"))
	id.add_child(GuildLook.caption("已满级" if maxed else "同盟经验  %s / %s" % [UI.num(a.exp), UI.num(lv.exp)], 26, GuildLook.MUTED))
	_focus(b)
	_pinned(b)
	_season(b)
	GuildLook.heading(b, "同盟日常")
	var tiles := UI.grid(b, 3, 14)
	var tall := clampf((UI.root.size.y - 1260) / 2, 256, 380)
	var claimable: int = guild.pages.tasks.claimable()
	var requests := _requests()
	var statuses := {
		"help": "%d 人求助" % requests if requests > 0 else "暂无请求",
		"donate": "今日剩余 %d 次" % donations_left() if donations_left() > 0 else "今日已捐满",
		"tasks": "可领取 %d 项" % claimable if claimable > 0 else "进行中" if guild.tasks_ready() else "",
		"shop": "贡献 %s" % UI.num(a.ledger.get(G.player.id, {}).get("balance", 0)),
		"hunt": _hunt_status(), "boss": _boss_status()}
	for entry in DAILY:
		var key: String = entry[0]
		var tile := GuildLook.button("", guild.pages[key].open, "card", Vector2(0, tall))
		tile.tooltip_text = entry[1]
		tiles.add_child(UI.wide(tile))
		var v := UI.col(tile, 2)
		UI.cover(v)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(GuildLook.centered(GuildLook.icon(entry[2], int(tall * 0.5), entry[3])))
		v.add_child(UI.mid(GuildLook.caption(entry[1], 35, GuildLook.IVORY, true)))
		var count: int = claimable if key == "tasks" else requests if key == "help" else 0
		var sub := GuildLook.trim(GuildLook.caption(statuses[key], 26, GuildLook.AMBER if count > 0 else GuildLook.MUTED))
		sub.custom_minimum_size.y = 36
		v.add_child(UI.mid(sub))
		if key == "donate":
			tile.add_to_group("g_donate")
		GuildLook.red_dot(tile, count)

## 盟友的求助中，我还没帮过的。
func _requests() -> int:
	return guild.info.requests.filter(func(q): return q.playerId != G.player.id and not guild.pages.help.helped.has(q.queueId) and q.end > G.now()).size()

## 眼下最值得做的一件事，全页只此一枚红钮；次序：可领奖励、神兽在场、盟友求助、今日捐献。
func _focus(b: Node) -> void:
	var boss = guild.pages.boss
	var claimable: int = guild.pages.tasks.claimable()
	var raid := _boss_open() and int(boss.info.get("left", 0)) > 0
	var x: Array
	if claimable > 0:
		x = ["e_settle", "任务奖励待领取", "%d 项任务已完成" % claimable, "去领取", guild.pages.tasks.open]
	elif raid:
		x = ["e_war", "五方神兽现世", "剩余挑战 %d 次，只作模拟战损" % int(boss.info.left), "去讨伐", boss.open]
	elif _requests() > 0:
		x = ["e_build", "盟友正在求助", "%d 项工程等你搭把手" % _requests(), "去帮忙", guild.pages.help.open]
	elif donations_left() > 0:
		x = ["e_city", "今日捐献未满", "还可捐献 %d 次" % donations_left(), "去捐献", guild.pages.donate.open]
	else:
		x = ["e_member", "今日事务已了", "养精蓄锐，静候号令", "", Callable()]
	var base := GuildLook.panel("card", 2, 2)
	b.add_child(base)
	var art := Control.new()
	art.custom_minimum_size.y = 214
	art.clip_contents = true
	base.add_child(art)
	GuildLook.backdrop_of(art, x[0], 0.9, 0)
	var h := UI.row(art, 20)
	UI.cover(h)
	h.offset_left = 34
	h.offset_right = -34
	var v := UI.col(h, 6)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(GuildLook.trim(GuildLook.caption(x[1], 42, GuildLook.GOLD, true)))
	v.add_child(GuildLook.trim(GuildLook.caption(x[2], 28, GuildLook.IVORY)))
	if raid and claimable == 0:
		v.add_child(GuildLook.clock(boss.info.cycle.end, "离去倒计时  ", guild.changed))
	GuildLook.rim(art)
	if x[3] != "":
		var go := GuildLook.button(x[3], x[4], "btn_red", Vector2(236, 96), 40)
		go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(go)

func _boss_open() -> bool:
	var boss = guild.pages.boss
	var cycle = boss.info.get("cycle")
	return cycle != null and float(cycle.end) > G.now() and boss._running()

func _pinned(b: Node) -> void:
	var x = guild.info.get("pinned")
	var n = guild.pages.notice
	var tab: String = x.get("scope", "all") if x != null else "war" if n.unread("war") > 0 and n.unread("all") == 0 and n.unread("staff") == 0 else "all"
	GuildLook.link(b, "置顶公告" if x != null else "同盟消息", "g_horn", n.open.bind(tab),
		str(x.text).replace("\n", " ") if x != null else "", int(guild.info.get("unread", 0)))

func _season(b: Node) -> void:
	var d: Dictionary = guild.league
	var text := "读取失败" if guild.league_failed else "读取中…"
	if not d.is_empty():
		var idx: int = d.rows.find_custom(func(x): return x.id == a.id and x.points > 0)
		text = "%s   积分 %s" % ["第%d名" % (idx + 1) if idx >= 0 else "暂未上榜", UI.num(a.points)]
	var row := GuildLook.link(b, "第%d赛季" % int(d.league.n) if not d.is_empty() else "赛季", "nav_season", guild.select.bind("season"), text)
	if not d.is_empty():
		var h: Node = row.get_child(0).get_child(0)
		var left := GuildLook.clock(d.league.end, "剩余 ", guild.changed) if float(d.league.end) > G.now() else GuildLook.caption("结算中", 27, GuildLook.MUTED)
		h.add_child(left)
		h.move_child(left, h.get_child_count() - 2)

func _hunt_status() -> String:
	var d: Dictionary = guild.pages.hunt.data
	if d.is_empty() or d.get("end", 0) <= G.now():
		return ""
	return "野怪 %d 只" % d.get("list", []).size()

func _boss_status() -> String:
	if guild.pages.boss.info.is_empty():
		return ""
	return "剩余挑战 %d 次" % int(guild.pages.boss.info.get("left", 0)) if _boss_open() else "待刷新"
