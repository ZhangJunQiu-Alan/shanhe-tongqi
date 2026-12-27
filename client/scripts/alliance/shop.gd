extends "page.gd"
## 同盟商店：只收同盟贡献，每周整店换新，不限购。

var window: Control
var data := {}
var cat := "all"
var _loading := false
var _buying := false
var _load_failed := false

func open() -> void:
	cat = "all"
	window = await load_page("同盟商店", build, _fetch)

func _fetch() -> bool:
	if _loading:
		return false
	_loading = true
	var alliance = G.player.allianceId
	var d = await guild.request("alliance.shop")
	_loading = false
	if d == null or G.player.allianceId != alliance:
		return false
	data = d
	return true

func reload() -> bool:
	if _loading:
		return false
	_load_failed = not await _fetch()
	if is_instance_valid(window) and UI.top_modal() == window:
		UI.refresh_modal(true)
	return not _load_failed

func build(b: Node) -> void:
	_header(b)
	var goods: Array = data.get("goods", [])
	var categories := [["all", "全部"]]
	for x in cfg.shop.categories:
		if goods.any(func(item): return item.cat == x.id):
			categories.append([x.id, x.name])
	if not categories.any(func(x): return x[0] == cat):
		cat = "all"
	var filters := ScrollContainer.new()
	filters.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	filters.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	filters.custom_minimum_size.y = 88
	b.add_child(filters)
	var segments := GuildLook.segments(filters, categories, cat, _select.bind(b))
	UI.wide(segments)
	for button in segments.get_children():
		button.custom_minimum_size = Vector2(112, 88)
		button.add_theme_font_size_override("font_size", 30)
	if _load_failed:
		var retry := GuildLook.button("读取失败，重试", reload, "btn_dark", Vector2(0, 88), 32)
		b.add_child(retry)
	var items := goods.filter(func(x): return cat == "all" or x.cat == cat)
	if items.is_empty():
		GuildLook.empty(b, "暂无商品", "i_shop")
		return
	var grid := UI.grid(b, 3, 14)
	for x in items:
		grid.add_child(UI.wide(_ware(x)))
	while grid.get_child_count() % 3:
		grid.add_child(UI.wide(Control.new()))

func _select(key: String, body: Control) -> void:
	if key == cat:
		return
	cat = key
	UI.refresh_modal(true)
	body.modulate.a = 0.65
	body.create_tween().tween_property(body, "modulate:a", 1.0, 0.16)

func _header(parent: Node) -> void:
	var h := UI.row(GuildLook.card(parent, 24, 18), 18)
	h.add_child(GuildLook.icon("i_points", 112, "贡"))
	var v := UI.col(h, 2)
	v.add_child(GuildLook.caption("可用贡献", 28, GuildLook.MUTED))
	v.add_child(GuildLook.number(line("", GuildLook.GOLD, 46), int(data.get("balance", 0)), "guild.shop.balance.%s" % G.player.allianceId))
	var right := UI.col(h, 4)
	right.size_flags_horizontal = Control.SIZE_SHRINK_END
	var flow := GuildLook.button("贡献流水", guild.pages.purse.open, "", Vector2(146, 88), 28)
	flow.size_flags_horizontal = Control.SIZE_SHRINK_END
	right.add_child(flow)
	var end := float(data.get("next", 0))
	var remaining := GuildLook.caption("", 27, GuildLook.IVORY)
	remaining.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(remaining)
	var tick := func():
		var left := end - G.now()
		remaining.text = "下次刷新 " + UI.duration(left) if left > 0 else "等待刷新" if _load_failed else "商品刷新中"
		return left > 0
	var active: bool = tick.call()
	if active or not _load_failed:
		var timer := Timer.new()
		timer.wait_time = 1
		timer.autostart = true
		remaining.add_child(timer)
		var modal := UI.modal_of(parent)
		timer.timeout.connect(func():
			if UI.top_modal() == modal and remaining.is_visible_in_tree() and not tick.call():
				timer.stop()
				await reload())

func title_of(x: Dictionary) -> String:
	if x.get("tactic", "") != "":
		return "战法书「%s」" % G.find(G.cfg.tactics, x.tactic).get("name", "")
	if x.get("skin", "") != "":
		return "外观「%s」" % G.find(G.cfg.skins, x.skin).get("name", UI.cosmetic(x.skin).get("name", x.skin))
	if x.get("frame", "") != "":
		return "头像框「%s」" % UI.cosmetic(x.frame).get("name", x.frame)
	if x.get("title", "") != "":
		return "称号「%s」" % UI.cosmetic(x.title).get("name", x.title)
	var k: String = x.gives.keys()[0] if x.gives.size() else ""
	return "%s ×%s" % [UI.nm(k), UI.num(x.gives[k])] if k != "" else "商品"

func _icon(x: Dictionary) -> Control:
	if x.get("tactic", "") != "":
		return GuildLook.icon("i_tech", 120, "技")
	if x.get("skin", "") != "" or x.get("title", "") != "" or x.get("frame", "") != "":
		return GuildLook.icon("i_role", 120, "饰")
	var k: String = x.gives.keys()[0] if x.gives.size() else ""
	if k in ["food", "wood", "stone", "iron", "coin"]:
		return GuildLook.icon("i_" + k, 120, "◇")
	return UI.icon(k, 120) if k != "" else GuildLook.icon("i_chest", 120, "◇")

func _ware(x: Dictionary) -> Control:
	var owned: bool = x.get("owned", false)
	var affordable := int(data.get("balance", 0)) >= int(x.price)
	var cell := GuildLook.button("", _buy.bind(x), "card", Vector2(0, 304))
	cell.tooltip_text = title_of(x)
	cell.disabled = owned
	var inset := GuildLook.inset(cell, 24, 24, 18, 18)
	UI.cover(inset)
	var v := UI.col(inset, 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(GuildLook.centered(_icon(x)))
	var name_ := GuildLook.trim(GuildLook.note(title_of(x), 29, GuildLook.IVORY))
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_.max_lines_visible = 2
	name_.custom_minimum_size.y = 78
	v.add_child(name_)
	v.add_child(GuildLook.rule(GuildLook.BRONZE))
	var price := UI.row(v, 8)
	price.alignment = BoxContainer.ALIGNMENT_CENTER
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	price.add_child(GuildLook.icon("i_points", 42, "贡"))
	price.add_child(GuildLook.caption(str(int(x.price)), 30, GuildLook.AMBER if affordable else GuildLook.RED))
	if owned:
		v.modulate = Color(0.65, 0.62, 0.58)
		var stamp := GuildLook.status("已拥有", "green")
		stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(stamp)
		stamp.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		stamp.offset_left = -66
		stamp.offset_right = 66
		stamp.offset_top = -34
	elif not affordable:
		v.get_child(0).modulate = Color(0.57, 0.53, 0.49)
		name_.modulate = Color(0.78, 0.74, 0.69)
		cell.self_modulate = Color(0.85, 0.81, 0.76)
	return cell

func _unique(x: Dictionary) -> bool:
	return x.get("tactic", "") != "" or x.get("skin", "") != "" or x.get("title", "") != "" or x.get("frame", "") != ""

func _buy(x: Dictionary) -> void:
	if _buying:
		return
	if _loading or float(data.get("next", 0)) <= G.now():
		await _renew()
		return
	var most := 1 if _unique(x) else clampi(int(data.get("balance", 0)) / maxi(1, int(x.price)), 1, 999)
	var state := {"n": 1, "week": int(data.week)}
	GuildLook.popup("兑换", func(b): _sheet(b, x, state, most), 0.5)

func _sheet(b: Node, x: Dictionary, state: Dictionary, most: int) -> void:
	var card := GuildLook.card(b, 24, 18)
	var h := UI.row(card, 16)
	h.add_child(_icon(x))
	var c := UI.col(h, 6)
	c.add_child(GuildLook.note(title_of(x), 32, GuildLook.GOLD))
	c.add_child(line("单价 %s 贡献" % UI.num(x.price), GuildLook.BRONZE, 28))
	var amount := UI.mid(GuildLook.caption("", 32, GuildLook.IVORY))
	var select_amount := func(n: int):
		state.n = clampi(n, 1, most)
		UI.refresh_modal(true)
	if not _unique(x):
		var r := UI.row(card, 8)
		for step in [-10, -1]:
			var btn := GuildLook.button(str(step), func(): select_amount.call(int(state.n) + step), "btn_dark", Vector2(88, 88), 28)
			btn.disabled = int(state.n) <= 1
			r.add_child(btn)
		amount.text = str(state.n)
		r.add_child(UI.wide(amount))
		for step in [1, 10]:
			var btn := GuildLook.button("+%d" % step, func(): select_amount.call(int(state.n) + step), "btn_dark", Vector2(88, 88), 28)
			btn.disabled = int(state.n) >= most
			r.add_child(btn)
		r.add_child(GuildLook.button("最多", select_amount.bind(most), "btn_dark", Vector2(92, 88), 28))
	var cost: int = int(x.price) * state.n
	var balance := int(data.get("balance", 0))
	card.add_child(line("合计 %s 贡献" % UI.num(cost), GuildLook.GOLD, 30))
	card.add_child(line("兑换后余额 %s" % UI.num(balance - cost) if balance >= cost else "贡献不足", GuildLook.MUTED if balance >= cost else GuildLook.RED, 28))
	if x.gives.size():
		var total := {}
		for k in x.gives:
			total[k] = int(x.gives[k]) * state.n
		card.add_child(UI.amounts(total))
	var ok := GuildLook.button("确认兑换", _confirm.bind(x, state), "btn_red", Vector2(0, 88), 34)
	ok.disabled = cost > balance or _buying
	UI.share(b, [GuildLook.button("取消", UI.close_modal, "btn_dark", Vector2(0, 88), 34), ok])

func _renew() -> void:
	if _loading:
		UI.toast("商品刷新中")
	elif await reload():
		UI.toast("商品已刷新，请重新选择")
	else:
		UI.toast("商品刷新失败，请重试")

func _confirm(x: Dictionary, state: Dictionary) -> void:
	if _buying:
		return
	var modal := UI.top_modal()
	if int(state.week) != int(data.week) or float(data.next) <= G.now() or _loading:
		UI.close_if(modal)
		await _renew()
		return
	var n := int(state.n)
	if int(data.balance) < int(x.price) * n:
		UI.toast("贡献不足")
		return
	_buying = true
	var d = await guild.request("alliance.buy", {"week": state.week, "id": x.id, "count": n})
	if d != null:
		data.balance = d.balance
		UI.close_if(modal)
		if not d.rewards.is_empty():
			UI.reward_toast(d.rewards)
		else:
			UI.toast("已获得%s" % title_of(x))
		await reload()
	elif float(data.next) <= G.now():
		UI.close_if(modal)
		await _renew()
	_buying = false
