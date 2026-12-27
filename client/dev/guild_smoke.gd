extends Control

class ScriptErrors extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_SCRIPT:
			count += 1

class MockGuild extends "res://scripts/alliance/guild.gd":
	var answers := {}

	func request(type: String, _args := {}, _quiet := false):
		await get_tree().process_frame
		var d = answers.get(type)
		if d == null:
			push_error("巡览缺少接口数据：" + type)
			return null
		return d.duplicate(true)

var panels := preload("res://scripts/ui/panels.gd").new()
var current := "city"
var screen: Control
var visited := {}
var failed := 0
var guild: MockGuild

func safe_top() -> float:
	return 0

func uncover() -> void:
	pass

func visit(at: Dictionary, _orders := true) -> void:
	visited = at
	UI.close_all()

func check(ok: bool, message: String) -> void:
	if not ok:
		failed += 1
		push_error(message)

func frames(n := 4) -> void:
	for i in n:
		await get_tree().process_frame

func mount_part(name_: String, part: Node) -> void:
	part.main = self
	panels.set(name_, part)
	panels.add_child(part)

func _ready() -> void:
	Watch.set_process(false)
	Sfx.guide = false
	Sfx._pool.clear()
	theme = UI.theme
	size = Vector2(1080, 1500)
	UI.root = self
	add_child(panels)
	panels.main = self
	var errors := ScriptErrors.new()
	OS.add_logger(errors)
	get_tree().create_timer(45).timeout.connect(func():
		push_error("同盟巡览超时")
		get_tree().quit(1))
	var config := {}
	var shared := ProjectSettings.globalize_path("res://../shared").simplify_path()
	for file in DirAccess.get_files_at(shared):
		if file.ends_with(".json"):
			config[file.trim_suffix(".json")] = JSON.parse_string(FileAccess.get_file_as_string(shared.path_join(file)))
	G._index(config)
	G.player = {"id": "self", "allianceId": "guild", "daily": {}, "resources": {"coin": 100000},
		"items": {}, "buildings": {"keep": 10}, "teams": {}, "home": {"q": 2, "r": 3}}
	guild = MockGuild.new()
	mount_part("guild", guild)
	mount_part("records", preload("res://scripts/social/records.gd").new())
	mount_part("trend", preload("res://scripts/alliance/trend.gd").new())
	var card := preload("res://scripts/social/card.gd").new()
	card.main = self
	add_child(card)
	panels.letters = {"card": card}
	G.pushed.connect(func(kind, _data):
		if kind == "alliance.update":
			guild.changed())
	_fixture()
	await _tour()
	UI.close_all()
	await frames(12)
	OS.remove_logger(errors)
	failed += errors.count
	print("GUILD ", "OK" if failed == 0 else "FAILED")
	get_tree().quit(failed)

func _fixture() -> void:
	var now := G.now()
	var stores := {"food": 30, "wood": 50, "stone": 15, "iron": 10}
	var city: Dictionary = G.cfg.map.cities.filter(func(x): return x.kind == "city")[0]
	var a := {"id": "guild", "tag": "巡验", "name": "山河巡验", "badge": {"form": 0, "color": 0}, "level": 1, "exp": 30,
		"created": now - 86400000, "intro": "无窗口巡览", "capacity": 32, "recruit": {"mode": "review", "power": 10, "keep": 4},
		"funds": 100000, "stores": stores, "ledger": {"self": {"total": 8, "season": 2, "balance": 6}},
		"roles": {"self": "leader"}, "stewards": [], "techs": {}, "study": {}, "research": {}, "advice": [], "points": 40, "score": {},
		"orders": [], "groups": [], "cities": [city.id], "marks": [], "battles": []}
	var members := []
	for i in 14:
		members.append({"id": "self" if i == 0 else "ally%d" % i, "name": "巡验成员%d" % i, "role": "leader" if i == 0 else "officer" if i == 1 else "member",
			"online": i < 2, "seen": now - 50000, "power": 100, "total": 8, "season": 2, "balance": 6})
		a.roles[members[-1].id] = members[-1].role
	var notice := {"id": "notice", "kind": "notice", "scope": "all", "text": "今日同盟巡验", "pin": true, "by": "self",
		"at": now - 900000, "read": true, "seen": 1, "total": 14}
	var boss := {"id": "boss", "status": "alive", "spot": "center", "name": "巡验 BOSS", "q": 5, "r": 9, "hp": 800,
		"max": 1000, "level": 2, "killedAt": 0, "end": now + 3600000}
	var prey := {"id": "hunt", "tier": "normal", "name": "巡验野怪", "q": 2, "r": 4, "hp": 90, "max": 100,
		"level": 1, "weak": "", "strong": "", "end": now + 3600000, "power": 60}
	guild.answers = {
		"alliance.info": {"alliance": a, "members": members, "applicants": [], "rallies": [], "requests": [],
			"can": G.cfg.alliance.permissions.leader, "pinned": notice, "unread": 0},
		"war.info": {"builds": [], "area": 0, "limits": {}, "wars": [], "alliances": [], "grand": false},
		"alliance.notices": {"notices": [notice]},
		"alliance.search": {"total": 0, "alliances": [], "hasAlliances": false},
		"alliance.shop": {"balance": 6, "total": 8, "goods": [], "week": 1, "next": now + 86400000},
		"alliance.purse": {"page": 0, "pages": 1, "rows": []},
		"alliance.log": {"page": 0, "pages": 1, "rows": [], "book": "event"},
		"alliance.tasks": {"personal": {"daily": [{"id": "donate", "metric": "donate", "name": "捐献", "value": 0,
			"target": 1, "claimed": false, "rewards": {"coin": 1}}]}, "shared": {}},
		"league.info": {"league": {"n": 2, "start": now - 86400000, "end": now + 29 * 86400000},
			"rows": [a.merged({"area": 0}, true).merged({"cities": 1}, true)], "people": members, "past": [1], "honors": [], "mine": []},
		"league.past": {"season": {"n": 1, "start": now - 31 * 86400000, "end": now - 86400000,
			"deeds": {}, "rows": [], "people": []}},
		"boss.info": {"left": 2, "limit": 2, "list": [boss], "cycle": {"start": now - 3600000, "end": now + 3600000}},
		"boss.detail": {"boss": boss, "all": [], "guild": [], "mine": null, "rewards": {}},
		"hunt.info": {"list": [prey], "rallies": [], "end": prey.end},
		"town.info": {"town": {"allianceId": "guild", "level": 1, "works": {}, "hp": city.hp, "project": null},
			"upkeep": null, "farms": [], "effect": {"stats": {}, "daily": {}, "reach": 0}, "garrison": [],
			"next": {"level": null, "facilities": {}}, "left": 2},
		"trend.list": {"rows": [], "index": 0, "tier": 1},
		"chronicle.list": {"rows": [{"text": "巡验记录", "at": now}]}}

func button(text: String) -> Button:
	for b in UI.top_modal().find_children("*", "Button", true, false):
		if b.text == text or b.text == "" and b.tooltip_text == text:
			return b
	check(false, "入口：" + text)
	return null

func press(text: String) -> void:
	var b := button(text)
	if b != null:
		check(not b.disabled, "入口可用：" + text)
		b.pressed.emit()

func _page(action: Callable, title: String) -> void:
	var before := UI.top_modal()
	await action.call()
	await frames()
	var m := UI.top_modal()
	check(m != null and m != before and m.has_meta("scroll"), "二级整页：" + title)
	if m != before:
		UI.close_modal()
		await frames()
	check(UI.top_modal() == before, "返回来源：" + title)

func _tour() -> void:
	await guild.open()
	await frames()
	var shell := UI.top_modal()
	check(shell != null and guild.tab == "home", "默认首页")
	check(panels.trend.has_method("load_"), "大地图取天下大势的入口")
	if shell == null:
		return
	var look := preload("res://scripts/alliance/look.gd")
	if FileAccess.file_exists("res://art/guild/nav_home.png"):
		check(look.texture("nav_home") != null, "底栏图标按文件名读取")
	if FileAccess.file_exists("res://art/guild/s_hall.jpg"):
		check(look.texture("s_hall", "jpg") != null, "身份横幅按文件名读取")
	var nav: Node = shell.find_child("GuildNav", true, false)
	check(nav != null and nav.get_child_count() == 5, "固定五导航")
	if nav == null:
		return
	var scroll: ScrollContainer = shell.get_meta("scroll")
	check(shell.find_children("*", "Button", true, false).filter(func(x): return x.is_in_group("g_donate")).size() == 1,
		"首页捐献引导")
	for k in ["people", "grow", "arms", "season", "home"]:
		nav.get_node(k).pressed.emit()
		await frames()
		check(guild.tab == k and UI.top_modal() == shell and UI._modals.size() == 1, "一级切换：" + k)
	await guild.open("people")
	await frames()
	scroll.scroll_vertical = 440
	await frames()
	var offset := scroll.scroll_vertical
	check(offset > 0, "成员页可滚动")
	await guild.open("build")
	await guild.open("cities")
	await frames()
	check(guild.tab == "arms" and guild.pages.arms.section == "cities", "城池旧路由")
	await guild.open("order")
	check(guild.pages.arms.section == "war" and guild.pages.war.section == "orders", "作战任务旧路由")
	for part in ["groups", "wars", "battles", "rally"]:
		guild.pages.war.section = part
		UI.refresh_modal(true)
	await guild.open("people")
	await frames()
	check(scroll.scroll_vertical == offset, "切换后恢复滚动")
	guild.answers["alliance.info"].members[2].online = true
	G.pushed.emit("alliance.update", {})
	await get_tree().create_timer(0.45).timeout
	check(scroll.scroll_vertical == offset and guild.info.members[2].online, "推送后恢复滚动与更新成员")
	for key in ["about", "notice", "help", "donate", "tasks", "shop", "hunt", "boss", "recruit", "history", "trend", "chronicle", "logs", "resources", "purse"]:
		await guild.open("home")
		await guild.open(key)
		await frames()
		check(UI._modals.size() == 2 and UI.top_modal().has_meta("scroll"), "路由：" + key)
		if UI._modals.size() > 1:
			UI.close_modal()
			await frames()
	await guild.open("history")
	press("第1季")
	await frames()
	check(UI._modals.size() == 3, "往届赛季详情")
	UI.close_modal()
	UI.close_modal()
	await frames()
	await guild.open("tasks")
	press("每周")
	await frames()
	UI.close_modal()
	await frames()
	await guild.open("tasks")
	check(guild.pages.tasks.period == "weekly", "任务筛选保留")
	UI.close_modal()
	await frames()
	await guild.open("about")
	press("编辑资料")
	await frames()
	check(UI.top_modal().find_child("GuildTag", true, false) != null, "编辑同盟资料")
	UI.close_modal()
	UI.close_modal()
	await frames()
	await guild.open("grow")
	await _page(guild.pages.donate.open, "发展 → 捐献")
	await _page(guild.pages.tech.open.bind(G.cfg.alliance.techs[0].id), "科技详情")
	await _page(guild.pages.town.open.bind(guild.info.alliance.cities[0]), "城池详情")
	await _page(guild.pages.hunt.detail.bind(guild.answers["hunt.info"].list[0]), "野怪详情")
	await _page(guild.pages.boss.view.bind("boss"), "BOSS 详情")
	await guild.open("people")
	await _page(guild.pages.member.open.bind(guild.info.members[1]), "成员详情")
	await _page(guild.pages.people.feats, "战功榜")
	await _page(guild.pages.recruit.settings, "招募设置")
	await _page(guild.pages.recruit.invite, "邀请")
	await _page(guild.pages.recruit.applications, "申请")
	await _page(guild.pages.resources.grant, "资源分配")
	await _page(guild.pages.logs.open, "仓库流水")
	await _page(panels.chronicle, "原天下大事入口")
	guild.pages.mail.open()
	await frames()
	if UI._modals.size() == 2:
		var mail := UI.top_modal()
		var e: TextEdit = mail.find_children("*", "TextEdit", true, false)[0]
		e.grab_focus()
		e.text = "待发送内容"
		G.player_changed.emit()
		G.pushed.emit("alliance.update", {})
		await get_tree().create_timer(0.45).timeout
		check(UI.top_modal() == mail and is_instance_valid(e) and e.text == "待发送内容" and e.has_focus(), "邮件输入保留")
		UI.close_modal()
	else:
		check(false, "全员邮件")
	await guild.open("land")
	await guild.visit({"q": 4, "r": 5})
	await guild.open()
	check(visited == {"q": 4, "r": 5} and guild.tab == "arms" and guild.pages.arms.section == "land", "地图返回军事")
	G.set_player(G.player.merged({"allianceId": null}, true))
	await frames()
	check(UI.top_modal() != null and UI.top_modal().find_child("GuildSearch", true, false) != null, "离盟回寻盟")
	guild.pages.profile.edit(true)
	await frames()
	check(UI.top_modal().find_child("GuildTag", true, false) != null, "创建同盟")
