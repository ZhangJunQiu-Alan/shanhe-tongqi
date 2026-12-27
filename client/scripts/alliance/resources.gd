extends "page.gd"

const GOODS := ["coin", "food", "wood", "stone", "iron"]
const CITY_ROW := 144
var window: Control
var sending := false

func open() -> void:
	_open("warehouse")

func grant() -> void:
	_open("grant")

func _open(section: String) -> void:
	var form := {"id": "", "goods": {}}
	var cities := {"data": {}, "failed": {}, "loading": false, "revisions": {}}
	var view := {"section": section}
	window = page("资源仓库" if section == "warehouse" else "资源分配", func(b):
		_build(b, view, form, cities), true)
	var modal := window
	var on_city_push := func(kind: String, data):
		if kind != "map.update" or not data is Dictionary or not guild.info.has("alliance"):
			return
		var id: String = data.get("cityId", "")
		if id not in a.cities:
			return
		cities.revisions[id] = cities.revisions.get(id, 0) + 1
		cities.data.erase(id)
		cities.failed.erase(id)
		if UI.top_modal() == modal and view.section == "warehouse":
			UI.refresh_modal(true)
	G.pushed.connect(on_city_push)
	modal.tree_exiting.connect(func(): G.pushed.disconnect(on_city_push), CONNECT_ONE_SHOT)

func _build(b: Control, view: Dictionary, form: Dictionary, cities: Dictionary) -> void:
	var allowed: bool = guild.can("grant")
	var entries := [["warehouse", "同盟仓库"], ["records", "资源记录"]]
	if allowed:
		entries.insert(1, ["grant", "资源分配"])
	var tabs := GuildLook.segments(b, entries, view.section, func(key):
		if key == "records":
			guild.pages.logs.open("stock")
			return
		if key == view.section:
			return
		view.section = key
		var scroll := b.get_parent() as ScrollContainer
		scroll.scroll_vertical = 0
		UI.refresh_modal(true))
	for tab in tabs.get_children():
		tab.custom_minimum_size.y = 88
	var modal := UI.modal_of(b)
	modal.set_meta("warehouse_in_view", view.section == "warehouse")
	var show_grant: bool = view.section == "grant" and allowed
	if modal.has_meta("foot"):
		modal.get_meta("foot").get_parent().get_parent().visible = show_grant
	if show_grant:
		_grant_form(b, form)
	elif view.section == "grant":
		GuildLook.empty(b, "暂无分配权限", "i_store")
	else:
		_warehouse(b, cities, modal)

func _warehouse(b: Node, cities: Dictionary, modal: Control) -> void:
	var stock := GuildLook.card(b, 24, 24)
	var stocks := UI.row(stock, 12)
	for k in GOODS:
		var cell := UI.col(stocks, 2)
		cell.add_child(GuildLook.centered(GuildLook.icon("i_" + k, 88, UI.nm(k).left(1))))
		var amount := GuildLook.caption("", 32, GuildLook.IVORY, true)
		cell.add_child(UI.mid(amount))
		GuildLook.number(amount, _stock(k), "%s.stock.%s" % [a.id, k])
		cell.add_child(UI.mid(GuildLook.caption(UI.nm(k), 26, GuildLook.MUTED)))

	GuildLook.heading(b, "城池收支")
	if a.cities.is_empty():
		GuildLook.empty(b, "暂无同盟城池", "i_keep")
		return
	var ids: Array = a.cities
	var data: Dictionary = cities.data
	var daily := {}
	var upkeep := 0
	var fees := false
	var loaded := 0
	for id in ids:
		if not data.has(id):
			continue
		loaded += 1
		for k in data[id].daily:
			daily[k] = daily.get(k, 0) + data[id].daily[k]
		if data[id].upkeep != null:
			upkeep += int(data[id].upkeep.food)
			fees = true
	var total := GuildLook.card(b, 24, 24, "card")
	total.get_parent().custom_minimum_size.y = CITY_ROW
	var labels := UI.row(total, 12)
	var coverage := "" if loaded == ids.size() else "已读取 %d/%d" % [loaded, ids.size()]
	var maintenance := _maintenance(upkeep if fees else null) if loaded == ids.size() or fees else "—"
	if loaded == ids.size() and not fees and ids.all(func(id): return G.find(G.cfg.map.cities, id).get("kind") == "gate"):
		maintenance = "无需维护"
	_city_cells(labels, "合计", coverage, daily, maintenance,
		"—" if daily.is_empty() and loaded != ids.size() else "")
	labels.add_child(_arrow_space())

	for id in ids:
		_city_row(b, id, data.get(id, {}), cities.failed.has(id), modal, cities)
	if not cities.loading and ids.any(func(id): return not data.has(id) and not cities.failed.has(id)):
		cities.loading = true
		_load_cities.call_deferred(modal, cities, ids.duplicate())

func _city_row(b: Node, id: String, data: Dictionary, failed: bool, modal: Control, cities: Dictionary) -> void:
	var site := G.find(G.cfg.map.cities, id)
	var city_name: String = site.get("name", "城池")
	var action: Callable = _retry_city.bind(modal, cities, id) if failed else guild.town.bind(id)
	var button := GuildLook.button("", action, "panel", Vector2(0, CITY_ROW))
	button.tooltip_text = "重试 " + city_name if failed else city_name
	b.add_child(button)
	var inset := GuildLook.inset(button, 24, 24, 24, 24)
	UI.cover(inset)
	var row := UI.row(inset, 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if data.is_empty():
		_city_cells(row, city_name, "", {}, "", "读取失败 · 点此重试" if failed else "读取中…")
	else:
		var fee = data.upkeep.food if data.upkeep != null else null
		var maintenance := "无需维护" if site.get("kind") == "gate" else _maintenance(fee)
		_city_cells(row, city_name, "%d级" % int(data.level), data.daily, maintenance, "已停产" if data.idle else "")
	row.add_child(GuildLook.icon("g_next", 40, "›"))

func _arrow_space() -> Control:
	var space := Control.new()
	space.custom_minimum_size.x = 40
	return space

func _city_cells(row: HBoxContainer, title: String, level: String, daily: Dictionary, maintenance: String, status: String) -> void:
	var identity := UI.col(row, 2)
	identity.size_flags_horizontal = Control.SIZE_FILL
	identity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	identity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	identity.custom_minimum_size.x = 164
	identity.add_child(GuildLook.trim(GuildLook.caption(title, 32, GuildLook.GOLD, true)))
	identity.add_child(GuildLook.caption(level, 26, GuildLook.MUTED))
	var income := UI.col(row, 0)
	income.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	income.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if status != "" or daily.is_empty():
		income.add_child(GuildLook.caption(status if status != "" else "暂无产出", 27, GuildLook.MUTED))
	else:
		var grid := UI.grid(income, 3, 8)
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for k in GOODS:
			var amount := int(daily.get(k, 0))
			if amount <= 0:
				continue
			var item := UI.row(grid, 4)
			item.mouse_filter = Control.MOUSE_FILTER_IGNORE
			item.add_child(GuildLook.icon("i_" + k, 40, UI.nm(k).left(1)))
			item.add_child(GuildLook.caption("+" + UI.num(amount), 26, GuildLook.IVORY))
	var fee := GuildLook.trim(GuildLook.caption(maintenance, 26, GuildLook.MUTED))
	fee.custom_minimum_size.x = 204
	fee.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(fee)

func _maintenance(food) -> String:
	if food != null:
		return "粮食 −%s/%d时" % [UI.num(food), int(cfg.upkeep.hours)] if cfg.upkeep.hours != null else "粮食 −%s" % UI.num(food)
	return "维护规则待定"

func _load_cities(modal: Control, cities: Dictionary, ids: Array) -> void:
	for id in ids:
		if not is_instance_valid(modal) or modal not in UI._modals:
			return
		if cities.data.has(id) or cities.failed.has(id):
			continue
		var version: int = cities.revisions.get(id, 0)
		var result = await guild.request("town.info", {"cityId": id}, true)
		if not is_instance_valid(modal) or modal not in UI._modals:
			return
		if version != cities.revisions.get(id, 0):
			continue
		if result == null or not result.has("town"):
			cities.failed[id] = true
		elif result.town.get("allianceId") == a.id:
			var site := G.find(G.cfg.map.cities, id)
			var tribute: Array = G.cfg.war.tributeHour
			var tier := int(site.get("tier", 0))
			var daily: Dictionary = {}
			var idle: bool = result.town.get("idle", false)
			if not idle:
				daily = result.effect.daily.duplicate()
				if tier < tribute.size() and int(tribute[tier]) > 0:
					daily.coin = int(tribute[tier]) * 24
			cities.data[id] = {"level": result.town.level, "daily": daily, "upkeep": result.get("upkeep"), "idle": idle}
		else:
			cities.failed[id] = true
		if UI.top_modal() == modal and modal.get_meta("warehouse_in_view", false):
			UI.refresh_modal(true)
	cities.loading = false
	if UI.top_modal() == modal and modal.get_meta("warehouse_in_view", false):
		UI.refresh_modal(true)

func _retry_city(modal: Control, cities: Dictionary, id: String) -> void:
	cities.failed.erase(id)
	if UI.top_modal() == modal:
		UI.refresh_modal(true)

func _stock(kind: String) -> int:
	return int(a.funds if kind == "coin" else a.stores.get(kind, 0))

func _grant_form(b: Control, form: Dictionary) -> void:
	var chosen: bool = a.roles.has(form.id)
	var picker := GuildLook.button("", _choose.bind(form), "panel", Vector2(0, 96))
	picker.tooltip_text = "选择成员"
	b.add_child(picker)
	var inset := GuildLook.inset(picker, 24, 24, 24, 24)
	UI.cover(inset)
	var row := UI.row(inset, 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(GuildLook.icon("g_person", 44, "人"))
	row.add_child(GuildLook.caption("分给" if chosen else "选择成员", 31, GuildLook.GOLD, true))
	row.add_child(UI.wide(GuildLook.trim(GuildLook.caption(guild.who(form.id) if chosen else "", 30))))
	row.add_child(GuildLook.icon("g_next", 40, "›"))

	var foot := UI.foot(b, 144)
	var send := GuildLook.button("确认分配", _confirm_grant.bind(form), "btn_red", Vector2(0, 88), 34)
	foot.add_child(send)
	send.disabled = sending or not chosen or form.goods.is_empty() or not stocked(form.goods)
	for k in GOODS:
		var stock := _stock(k)
		var card := GuildLook.card(b, 24, 24, "panel")
		var h := UI.row(card, 16)
		h.add_child(GuildLook.icon("i_" + k, 96, UI.nm(k).left(1)))
		var title := GuildLook.caption(UI.nm(k), 30, GuildLook.IVORY, true)
		title.custom_minimum_size.x = 92
		h.add_child(title)
		var slider := UI.slider()
		# 库存被别人用掉时保留原填数，标红并禁用确认，由玩家自己改
		slider.max_value = mini(maxi(stock, int(form.goods.get(k, 0))), 1000000000)
		slider.editable = slider.max_value > 0 and not sending
		slider.value = form.goods.get(k, 0)
		h.add_child(slider)
		var numbers := UI.col(h, 2)
		numbers.size_flags_horizontal = Control.SIZE_FILL
		numbers.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		numbers.custom_minimum_size.x = 210
		var amount := GuildLook.caption("", 30, GuildLook.GOLD)
		var remaining := GuildLook.caption("", 26, GuildLook.MUTED)
		for label in [amount, remaining]:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			numbers.add_child(label)
		var update := func(value: float):
			if value > 0:
				form.goods[k] = int(value)
			else:
				form.goods.erase(k)
			amount.text = UI.num(value)
			var short := int(value) > stock
			remaining.text = "库存仅 " + UI.num(stock) if short else "剩余 " + UI.num(stock - int(value))
			remaining.add_theme_color_override("font_color", GuildLook.RED if short else GuildLook.MUTED)
			send.disabled = sending or not chosen or form.goods.is_empty() or not stocked(form.goods)
		slider.value_changed.connect(update)
		update.call(slider.value)

func _choose(form: Dictionary) -> void:
	if sending:
		return
	page("选择成员", func(b):
		for m in guild.info.members:
			var selected: bool = m.id == form.id
			var button := GuildLook.button("", func():
				form.id = m.id
				UI.close_modal(), "row_on" if selected else "panel", Vector2(0, 92))
			button.tooltip_text = m.name
			b.add_child(button)
			var inset := GuildLook.inset(button, 24, 24, 24, 24)
			UI.cover(inset)
			var row := UI.row(inset, 14)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(GuildLook.icon("g_person", 44, "人"))
			row.add_child(UI.wide(GuildLook.trim(GuildLook.caption(m.name, 31, GuildLook.IVORY, true))))
			row.add_child(GuildLook.caption("已选" if selected else UI.nm(m.role), 27, GuildLook.MUTED))
			row.add_child(GuildLook.icon("g_next", 40, "›")))

func _confirm_grant(form: Dictionary) -> void:
	if sending or not _valid_grant(form.id, form.goods):
		return
	var id: String = form.id
	var goods: Dictionary = form.goods.duplicate()
	var amounts := PackedStringArray()
	for k in GOODS:
		if goods.has(k):
			amounts.append("%s %d" % [UI.nm(k), int(goods[k])])
	GuildLook.popup("确认分配", func(b):
		b.add_child(GuildLook.note("分给 %s\n%s" % [guild.who(id), "、".join(amounts)], 32, GuildLook.IVORY))
		b.add_child(GuildLook.note("装不下的物资将通过邮件发放", 27))
		var cancel := GuildLook.secondary("取消", UI.close_modal)
		cancel.custom_minimum_size.y = 88
		var send := GuildLook.button("确认分配", func():
			UI.close_modal()
			await _send(form, id, goods), "btn_red", Vector2(0, 88), 34)
		UI.share(b, [cancel, send]), 0.45)

func _valid_grant(id: String, goods: Dictionary) -> bool:
	return guild.can("grant") and a.roles.has(id) and not goods.is_empty() and stocked(goods)

func _send(form: Dictionary, id: String, goods: Dictionary) -> void:
	if sending:
		return
	if not _valid_grant(id, goods):
		UI.toast("成员或库存已变动，请重新选择")
		return
	sending = true
	var source := UI.top_modal()
	var done: bool = await guild.act("alliance.grant", {"playerId": id, "goods": goods})
	sending = false
	if done:
		form.goods.clear()
		UI.toast("资源已分配")
	if UI.top_modal() == source:
		UI.refresh_modal(true)
