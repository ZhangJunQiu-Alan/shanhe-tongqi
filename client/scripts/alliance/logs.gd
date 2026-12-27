extends "page.gd"

const BOOKS := [["stock", "收支"], ["grant", "分配"], ["upkeep", "维护"], ["study", "科技捐献"]]
const REASONS := {
	"donate": "成员捐献", "crop": "城池产出", "farmed": "农田产粮", "refund": "工程退料",
	"tribute": "攻城所得", "ransom": "赎城所得", "victory": "盟战奖励", "grant": "资源分配",
	"upkeep": "城池维护", "garrison": "驻军口粮", "research": "科技补料", "build": "城建补料",
	"upgrade": "同盟升级", "war": "宣战", "raise": "建造工事", "repair": "修缮工事",
	"engine": "制造器械", "farm": "农田用料", "entrust": "授予分配权", "revoke": "收回分配权",
	"paid": "已缴维护费", "unpaid": "欠缴维护费", "study": "科技捐献"}
const EVENT_NAMES := {
	"join": "入盟", "leave": "退盟", "kick": "移出", "role": "职位", "succeed": "继任",
	"capture": "占领", "retake": "夺回", "lost": "失守", "built": "建设", "studied": "研究",
	"level": "升级", "declare": "宣战", "declared": "被宣战", "warWon": "胜利", "warLost": "失利",
	"warDrawn": "平局", "raze": "拆除", "razed": "被拆除", "idle": "停产", "resume": "复产"}

const FILTERS := [["all", "全部"], ["member", "成员"], ["city", "城池"], ["war", "战争"], ["grow", "发展"]]
const CATEGORIES := {
	"join": "member", "leave": "member", "kick": "member", "role": "member", "succeed": "member",
	"capture": "city", "retake": "city", "lost": "city", "built": "city", "idle": "city", "resume": "city",
	"declare": "war", "declared": "war", "warWon": "war", "warLost": "war", "warDrawn": "war", "raze": "war", "razed": "war",
	"studied": "grow", "level": "grow"}
const STOCK_ART := {"stock": "g_castle", "grant": "g_group", "upkeep": "g_shield", "study": "g_gift"}

func open(book := "stock") -> void:
	var events := book == "event"
	var state := {"book": book, "page": 0, "filter": "all", "cache": {}, "pending": {}, "failed": {}}
	page("同盟大事记" if events else "仓库流水", func(b):
		if G.player.get("allianceId") == null:
			GuildLook.empty(b, "加入同盟后可查看", "i_flag")
			return
		var tabs := GuildLook.segments(b, FILTERS if events else BOOKS, state.filter if events else state.book, func(key):
			if events:
				state.filter = key
			elif key != state.book:
				state.book = key
				state.page = 0
			_redraw_top(b))
		for tab in tabs.get_children():
			tab.custom_minimum_size.y = 88
		_load(b, state, events))

func _redraw_top(b: Node) -> void:
	var scroll := b.get_parent() as ScrollContainer
	scroll.scroll_vertical = 0
	UI.refresh_modal(true)

func _load(b: Control, state: Dictionary, events: bool) -> void:
	var key := "%s/%d" % [state.book, state.page]
	var data: Dictionary = state.cache.get(key, {})
	if data.is_empty():
		if state.failed.has(key):
			var retry := GuildLook.secondary("读取失败，重试", func():
				state.failed.erase(key)
				UI.refresh_modal(true))
			retry.custom_minimum_size.y = 88
			b.add_child(GuildLook.centered(retry))
		else:
			GuildLook.loading(b)
			if not state.pending.has(key):
				_read_page(UI.modal_of(b), state, key)
		return
	if events:
		var rows: Array = data.rows.filter(func(x): return state.filter == "all" or CATEGORIES.get(x.kind) == state.filter)
		if rows.is_empty():
			GuildLook.empty(b, "暂无同盟大事" if state.filter == "all" else "本页暂无此类大事", "i_events")
		else:
			timeline(b, rows, _describe_event)
	elif data.rows.is_empty():
		GuildLook.empty(b, "暂无仓库流水", "i_store")
	else:
		for x in data.rows:
			_entry(b, x, state.book)
	_page_nav(b, state, data)

func _read_page(modal: Control, state: Dictionary, key: String) -> void:
	state.pending[key] = true
	var data = await guild.request("alliance.log", {"book": state.book, "page": state.page}, true)
	state.pending.erase(key)
	if data == null:
		state.failed[key] = true
	else:
		state.cache[key] = data
	if is_instance_valid(modal) and UI.top_modal() == modal and key == "%s/%d" % [state.book, state.page]:
		UI.refresh_modal(true)

func _page_nav(b: Node, state: Dictionary, d: Dictionary) -> void:
	if int(d.pages) <= 1:
		return
	var nav := UI.row(b, 12)
	for step in [-1, 1]:
		var next_page: int = int(d.page) + step
		var button := GuildLook.secondary("上一页" if step < 0 else "下一页", func():
			state.page = next_page
			_redraw_top(b), next_page >= 0 and next_page < int(d.pages))
		button.custom_minimum_size = Vector2(180, 88)
		nav.add_child(button)
		if step < 0:
			nav.add_child(UI.wide(UI.mid(GuildLook.caption("%d / %d" % [int(d.page) + 1, int(d.pages)], 28, GuildLook.MUTED))))

func timeline(parent: Node, rows: Array, describe: Callable) -> void:
	var day := ""
	var group: VBoxContainer
	for i in rows.size():
		var x: Dictionary = rows[i]
		var at := _timestamp(x.at)
		var day_key := "%04d-%02d-%02d" % [at.year, at.month, at.day]
		var first := day_key != day
		if first:
			day = day_key
			var divider := UI.row(parent, 14)
			divider.add_child(GuildLook.caption("%02d-%02d" % [at.month, at.day], 28, GuildLook.GOLD, true))
			divider.add_child(UI.wide(GuildLook.rule()))
			group = UI.col(parent, 0)
		var last := i == rows.size() - 1
		if not last:
			var next := _timestamp(rows[i + 1].at)
			last = at.year != next.year or at.month != next.month or at.day != next.day
		_timeline_row(group, "%02d:%02d" % [at.hour, at.minute], describe.call(x), first, last)

func _timestamp(at: float) -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(int(at / 1000) + int(Time.get_time_zone_from_system().bias) * 60)

func _timeline_row(parent: Node, time: String, event: Dictionary, first: bool, last: bool) -> void:
	var timeline_row := UI.row(parent, 8)
	var at := GuildLook.caption(time, 26, GuildLook.MUTED)
	at.custom_minimum_size.x = 120
	at.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	at.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	timeline_row.add_child(at)
	var marker := Control.new()
	marker.custom_minimum_size.x = 40
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timeline_row.add_child(marker)
	marker.draw.connect(func():
		var center := marker.size / 2
		marker.draw_line(Vector2(center.x, center.y if first else 0.0), Vector2(center.x, center.y if last else marker.size.y), GuildLook.BRONZE, 2)
		marker.draw_circle(center, 9, GuildLook.GROUND)
		marker.draw_arc(center, 8, 0, TAU, 24, GuildLook.BRONZE, 2, true)
		marker.draw_circle(center, 4, GuildLook.GOLD))
	marker.resized.connect(marker.queue_redraw)
	var slot := UI.col(timeline_row, 0)
	var action: Callable = event.get("action", Callable())
	var surface: Control
	if action.is_valid():
		var button := GuildLook.button("", action, "panel", Vector2(0, 120))
		button.tooltip_text = event.text
		slot.add_child(button)
		surface = button
	else:
		var card := GuildLook.card(slot, 0, 0)
		surface = Control.new()
		card.add_child(surface)
	surface.clip_contents = true
	GuildLook.side_art(surface, event.art)
	var inset := GuildLook.inset(surface, 24, 24, 18, 18)
	UI.cover(inset)
	var row := UI.row(inset, 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var copy := UI.col(row, 4)
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if event.get("title", "") != "":
		copy.add_child(GuildLook.trim(GuildLook.caption(event.title, 28, GuildLook.GOLD, true)))
	copy.add_child(GuildLook.note(event.text, 27, GuildLook.IVORY))
	var space := Control.new()
	space.custom_minimum_size.x = 100
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(space)
	if action.is_valid():
		row.add_child(GuildLook.icon("g_next", 40, "›"))
	var fit := func(): surface.custom_minimum_size.y = maxf(120, inset.get_combined_minimum_size().y)
	inset.minimum_size_changed.connect(fit)
	fit.call()
	if not last:
		GuildLook.gap(slot, 8)

func _describe_event(x: Dictionary) -> Dictionary:
	var art: String = {"member": "e_member", "city": "e_city", "war": "e_war", "grow": "e_build"}.get(CATEGORIES.get(x.kind, ""), "e_member")
	if x.kind in ["role", "succeed"]:
		art = "e_role"
	elif x.kind == "built":
		art = "e_build"
	var event := {"title": EVENT_NAMES.get(x.kind, "同盟动态"), "text": _event(x), "art": art}
	if CATEGORIES.get(x.kind) == "city":
		var city := G.find(G.cfg.map.cities, str(x.get("id", "")))
		if not city.is_empty():
			event.action = guild.town.bind(city.id)
			if city.kind == "gate":
				event.art = "e_pass"
	return event

func _entry(parent: Node, x: Dictionary, book: String) -> void:
	var reason: String = REASONS.get(x.kind, "仓库变动")
	var id: String = x.get("id", "")
	if id != "":
		var list: Array = cfg.techs if x.kind in ["research", "study"] else G.cfg.war.structures if x.kind in ["raise", "repair"] else G.cfg.war.engines if x.kind == "engine" else G.cfg.map.cities
		var subject: String = G.find(list, id).get("name", "")
		if subject != "":
			reason += " · " + subject
	var who: String = x.get("who", "")
	var whom: String = x.get("whom", "")
	if who == "" and x.has("by"):
		who = guild.who(x.by)
	if whom == "" and x.has("to"):
		whom = guild.who(x.to)
	if x.kind == "donate" and who != "" and whom == "":
		whom = "同盟仓库"
	if whom != "":
		who = (who if who != "" else "同盟仓库") + " → " + whom
	var card := GuildLook.card(parent, 24, 16, "panel")
	var row := UI.row(card, 14)
	row.add_child(GuildLook.icon(STOCK_ART.get(book, "g_castle"), 44, "◇"))
	var subject_column := UI.col(row, 3)
	subject_column.add_child(GuildLook.trim(GuildLook.caption(reason, 29, GuildLook.IVORY, true)))
	subject_column.add_child(GuildLook.trim(GuildLook.caption(who, 26, GuildLook.MUTED)))
	subject_column.tooltip_text = reason + ("\n" + who if who != "" else "")
	var amounts := PackedStringArray()
	for k in x.get("goods", {}):
		var n := int(x.goods[k])
		amounts.append("%s %s%d" % [UI.nm(k), "+" if n > 0 else "", n])
	var amount := GuildLook.note("  ".join(amounts), 27, GuildLook.BRONZE)
	amount.size_flags_horizontal = Control.SIZE_FILL
	amount.custom_minimum_size.x = 330
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(amount)
	var at := _timestamp(x.at)
	row.add_child(GuildLook.caption("%02d-%02d %02d:%02d" % [at.month, at.day, at.hour, at.minute], 26, GuildLook.MUTED))

func _event(x: Dictionary) -> String:
	var id: String = x.get("id", "")
	var city: String = G.find(G.cfg.map.cities, id).get("name", "据点")
	var foe: String = x.get("foe", "敌盟")
	var work: String = G.find(G.cfg.war.structures, id).get("name", "工事")
	match x.kind:
		"capture": return "攻占了" + city
		"retake": return "夺回了" + city
		"lost": return "%s被%s夺走" % [city, foe]
		"built":
			var part: String = "" if x.part == "level" else G.find(cfg.facilities, x.part).get("name", "")
			return "%s%s升至%d级" % [city, part, int(x.level)]
		"studied": return "「%s」升至%d级" % [G.find(cfg.techs, id).get("name", "同盟科技"), int(x.level)]
		"level": return "同盟升至%d级" % int(x.level)
		"declare": return "向%s宣战" % foe
		"declared": return "%s向本盟宣战" % foe
		"warWon": return "盟战胜利，击败了%s" % foe
		"warLost": return "盟战失利，败给了%s" % foe
		"warDrawn": return "与%s的盟战打成平手" % foe
		"raze": return "拆除了%s的%s" % [foe, work]
		"razed": return "%s被%s拆除" % [work, foe]
		"idle": return "%s欠缴维护费，已停产" % city
		"resume": return "%s已恢复生产" % city
		"join": return "%s加入了同盟" % _name(x, "by")
		"leave": return "%s退出了同盟" % _name(x, "by")
		"kick": return "%s将%s移出同盟" % [_name(x, "by"), _name(x, "to")]
		"role": return "%s将%s的职位改为%s" % [_name(x, "by"), _name(x, "to"), UI.nm(id)] if x.get("by") != x.get("to") else "%s改任%s" % [_name(x, "to"), UI.nm(id)]
		"succeed": return "盟主%s连续%d小时未上线，%s接任盟主，%s改任%s" % [_name(x, "to"), succession_hours(), _name(x, "by"), _name(x, "to"), UI.nm(id)]
	return "同盟动态"

func _name(x: Dictionary, key: String) -> String:
	var name: String = x.get("who" if key == "by" else "whom", "")
	return name if name != "" else guild.who(x.get(key, ""))
