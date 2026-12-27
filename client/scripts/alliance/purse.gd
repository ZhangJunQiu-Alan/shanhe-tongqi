extends "page.gd"

const KINDS := {"donate": "捐献", "build": "城池建设", "rally": "集结作战", "capture": "占领据点", "mission": "作战任务", "raze": "拆除敌方工事", "relieve": "解围", "war": "盟战", "task": "同盟任务", "aid": "援助盟友", "boss": "世界BOSS", "hunt": "同盟狩猎", "buy": "商店兑换", "clear": "离盟清零", "convert": "旧存档折算"}
const ICONS := {"donate": "i_donate", "rally": "i_flag", "task": "i_tasks", "boss": "i_boss", "hunt": "i_hunt", "buy": "i_shop", "build": "i_build", "capture": "i_keep", "aid": "i_help"}
const PAGE_SIZE := 10

func open() -> void:
	var state := {"filter": "all", "page": 0, "rows": [], "next": 0, "pages": 1, "loading": false, "failed": false, "stamp": []}
	page("贡献流水", func(b): _build(b, state), true)

func _build(b: Control, state: Dictionary) -> void:
	var me: Dictionary = a.ledger.get(G.player.id, {})
	var balance := int(me.get("balance", 0))
	var total := int(me.get("total", 0))
	var summary := GuildLook.card(b, 24, 24)
	var metrics := UI.row(summary, 20)
	var available := UI.col(metrics, 2)
	available.add_child(GuildLook.caption("可用贡献", 28, GuildLook.MUTED))
	var value := GuildLook.caption("", 54, GuildLook.GOLD, true)
	available.add_child(value)
	GuildLook.number(value, balance, "%s.%s.purse" % [a.id, G.player.id])
	var cumulative := GuildLook.caption("", 29, GuildLook.MUTED)
	cumulative.size_flags_vertical = Control.SIZE_SHRINK_END
	metrics.add_child(cumulative)
	GuildLook.number(cumulative, total, "%s.%s.purse.total" % [a.id, G.player.id], "累计 ")

	var tabs := GuildLook.segments(b, [["all", "全部"], ["gain", "获得"], ["spend", "消耗"]], state.filter, func(key):
		if key != state.filter:
			state.filter = key
			state.page = 0
			_refresh(b, true))
	for tab in tabs.get_children():
		tab.custom_minimum_size.y = 88
	var stamp := [a.id, G.player.id, balance, total]
	if stamp != state.stamp:
		state.stamp = stamp
		state.next = 0
		state.pages = 1
		state.failed = false
	if state.next < state.pages and not state.loading and not state.failed:
		state.loading = true
		_load.call_deferred(UI.modal_of(b), state, stamp)
	if state.rows.is_empty() and state.loading:
		GuildLook.loading(b)
		return
	if state.rows.is_empty() and state.failed:
		_retry(b, state)
		return

	var rows: Array = state.rows.filter(func(x): return _matches(x, state.filter))
	var pages := maxi(1, ceili(float(rows.size()) / PAGE_SIZE))
	state.page = clampi(int(state.page), 0, pages - 1)
	for entry in rows.slice(state.page * PAGE_SIZE, (state.page + 1) * PAGE_SIZE):
		_entry(b, entry)
	if rows.is_empty() and not state.failed:
		GuildLook.empty(b, "暂无此类记录" if state.filter != "all" else "暂无贡献记录", "i_purse")
	if pages > 1:
		_page_nav(b, state, pages)
	if state.failed:
		_retry(b, state)

func _page_nav(b: Control, state: Dictionary, pages: int) -> void:
	var nav := UI.row(b, 12)
	nav.add_child(UI.wide(GuildLook.caption("第%d / %d页" % [state.page + 1, pages], 28, GuildLook.MUTED)))
	for step in [-1, 1]:
		var target: int = state.page + step
		var button := GuildLook.secondary("上一页" if step < 0 else "下一页", func():
			state.page = target
			_refresh(b, true), target >= 0 and target < pages)
		button.custom_minimum_size = Vector2(160, 88)
		nav.add_child(button)

func _matches(entry: Dictionary, filter: String) -> bool:
	var points := int(entry.get("n", 0))
	return filter == "all" or (points > 0 if filter == "gain" else points < 0)

func _entry(b: Control, entry: Dictionary) -> void:
	var row := UI.row(GuildLook.card(b, 24, 24, "panel"), 18)
	var kind: String = entry.get("kind", "")
	row.add_child(GuildLook.icon(ICONS.get(kind, "i_purse"), 96, "贡"))
	var copy := UI.col(row, 4)
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title: String = KINDS.get(kind, "其他")
	var id: String = entry.get("id", "")
	if kind == "buy" and id != "":
		var ware := G.find(cfg.shop.pool, id)
		if not ware.is_empty():
			title += " · " + guild.pages.shop.title_of(ware)
	elif kind == "donate" and id != "":
		var tech := G.find(cfg.techs, id)
		if not tech.is_empty():
			title = "科技捐献 · " + str(tech.name)
	var name_label := GuildLook.trim(GuildLook.caption(title, 30, GuildLook.IVORY, true))
	name_label.tooltip_text = title
	copy.add_child(name_label)
	copy.add_child(GuildLook.caption(_short_date(float(entry.get("at", 0))), 26, GuildLook.MUTED))
	var points := int(entry.get("n", 0))
	var sign := "+" if points > 0 else "−" if points < 0 else ""
	var color := GuildLook.GREEN if points > 0 else GuildLook.RED if points < 0 else GuildLook.MUTED
	var amount := GuildLook.caption(sign + UI.num(absi(points)), 32, color, true)
	amount.custom_minimum_size.x = 158
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(amount)
	var balance := GuildLook.caption("余额 " + UI.num(entry.get("balance", 0)), 26, GuildLook.MUTED)
	balance.custom_minimum_size.x = 182
	balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(balance)

func _short_date(at: float) -> String:
	var t := Time.get_datetime_dict_from_unix_time(int(at / 1000) + int(Time.get_time_zone_from_system().bias) * 60)
	return "%02d-%02d %02d:%02d" % [t.month, t.day, t.hour, t.minute]

func _retry(b: Control, state: Dictionary) -> void:
	var retry := GuildLook.secondary("读取失败，重试", func():
		state.failed = false
		_refresh(b))
	retry.custom_minimum_size.y = 88
	b.add_child(GuildLook.centered(retry))

func _refresh(b: Control, from_top := false) -> void:
	if from_top:
		var scroll := b.get_parent() as ScrollContainer
		scroll.scroll_vertical = 0
	UI.refresh_modal(true)

func _load(modal: Control, state: Dictionary, stamp: Array) -> void:
	while is_instance_valid(modal) and modal in UI._modals and state.stamp == stamp and state.next < state.pages:
		var d = await guild.request("alliance.purse", {"page": state.next}, true)
		if not is_instance_valid(modal) or modal not in UI._modals or state.stamp != stamp:
			break
		if d == null:
			state.failed = true
			break
		if state.next == 0:
			state.rows = d.rows.duplicate()
		else:
			state.rows.append_array(d.rows)
		state.next += 1
		state.pages = int(d.pages)
	state.loading = false
	if is_instance_valid(modal) and UI.top_modal() == modal:
		UI.refresh_modal(true)
