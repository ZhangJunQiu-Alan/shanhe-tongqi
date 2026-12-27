extends "page.gd"

const Look := preload("look.gd")
const TABS := {"advice": "推荐同盟", "power": "战力排行", "all": "全部同盟"}
const FILTERS := {"": "不限", "open": "自由加入", "direct": "达标直接加入", "review": "需申请"}

func open() -> void:
	var s := {"by": "advice", "mode": "", "vacant": false, "fit": false, "page": 1,
		"serial": 0, "loading": false, "more": false, "total": 0, "buttons": {}, "applied": {}}
	var screen := Look.page("寻找同盟", func(): _membership(s), "返回")
	s.modal = screen.modal
	s.modal.remove_meta("alliance")
	var body: VBoxContainer = screen.body
	s.main = UI.col(body, 0)
	s.main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var joined := Look.button("进入同盟", enter, "btn_red", Vector2(402, 92))
	joined.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(joined)
	s.joined = joined
	Look.scene(s.main, "hall_seek", 404)

	var search := UI.row(Look.inset(s.main, 59, 47), 36)
	var e := Look.field("搜索同盟名称或简称", 24, "", 62)
	e.name = "GuildSearch"
	e.custom_minimum_size.y = 76
	search.add_child(e)
	var glass := Look.icon("search", 40, "⌕")
	e.add_child(glass)
	glass.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	glass.position = Vector2(24, -20) + Vector2(0, e.size.y / 2)
	e.resized.connect(func(): glass.position = Vector2(24, (e.size.y - 40) / 2))
	s.search = e
	var filter := Look.button("筛选  ▾", func(): _filters(s), "tab", Vector2(242, 76), 34)
	filter.icon = Look.texture("filter")
	search.add_child(filter)
	s.filter = filter
	var mark := Look.icon("dot", 20, "●")
	filter.add_child(mark)
	mark.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	mark.position = Vector2(-25, 6) + Vector2(filter.size.x, 0)
	filter.resized.connect(func(): mark.position = Vector2(filter.size.x - 25, 6))
	s.mark = mark
	_filter_mark(s)

	Look.gap(s.main, 28)
	s.tabs = Look.tabs(Look.inset(s.main, 42, 32), TABS, func(k):
		if s.by != k:
			s.by = k
			_reset(s))
	Look.select_tab(s.tabs, s.by)
	Look.gap(s.main, 30)
	var list_frame := Look.inset(s.main, 31, 26)
	list_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.list = UI.scroll(list_frame)
	s.modal.set_meta("body", s.list)
	s.list.name = "GuildResults"
	s.list.add_theme_constant_override("separation", 23)
	var scroll: ScrollContainer = s.list.get_parent()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	s.scroll = scroll
	var bar := scroll.get_v_scroll_bar()
	bar.value_changed.connect(func(_value): _next_if_bottom(s))
	scroll.scroll_ended.connect(func(): _next_if_bottom(s))

	var lower := UI.col(s.main, 0)
	var fit_lower := func(): lower.custom_minimum_size.y = 200 - minf(UI.root.safe_top(), 90)
	s.modal.resized.connect(fit_lower)
	fit_lower.call()
	Look.gap(lower, 49)
	var swap := UI.row(Look.inset(lower, 116, 116), 25)
	swap.add_child(UI.wide(Look.rule()))
	var next := Look.button("换一批同盟", func(): await _batch(s), "", Vector2(288, 56), 34)
	next.icon = Look.texture("refresh")
	if next.icon == null:
		next.text = "⟳  换一批同盟"
	swap.add_child(next)
	swap.add_child(UI.wide(Look.rule()))
	s.swap = next
	var footer := UI.col(s.main, 0)
	footer.custom_minimum_size.y = 238
	var make := Look.button("创建同盟", func(): guild.pages.profile.edit(true), "btn_gold", Vector2(538, 104), 49)
	make.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	make.add_to_group("g_found")
	footer.add_child(make)

	var debounce := Timer.new()
	debounce.one_shot = true
	debounce.wait_time = 0.4
	s.modal.add_child(debounce)
	s.timer = debounce
	debounce.timeout.connect(func(): _reset(s))
	e.text_changed.connect(func(_value):
		s.serial += 1
		s.more = false
		debounce.start())
	e.text_submitted.connect(func(_value):
		if not debounce.is_stopped():
			_reset(s)
		e.release_focus())
	e.focus_exited.connect(func():
		if not debounce.is_stopped():
			_reset(s))
	_membership(s)
	await _reset(s)

func _membership(s: Dictionary) -> void:
	if not s.has("joined"):
		return
	var joined: bool = G.player.allianceId != null
	s.main.visible = not joined
	s.joined.visible = joined

func _filter_mark(s: Dictionary) -> void:
	var active: bool = s.mode != "" or s.vacant or s.fit
	s.mark.visible = active
	Look.button_style(s.filter, "tab_on" if active else "tab")

func _filters(s: Dictionary) -> void:
	var layer := Control.new()
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.20)
	layer.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			UI.close_if(layer))
	var p := Look.panel("panel", 20, 16)
	p.custom_minimum_size.x = 340
	layer.add_child(p)
	var at: Rect2 = s.filter.get_global_rect()
	p.position = Vector2(at.end.x - 340, at.end.y + 8)
	var v := UI.col(p, 4)
	for key in FILTERS:
		_option(v, FILTERS[key], func():
			s.mode = key
			_filter_mark(s)
			UI.close_if(layer)
			_reset(s), s.mode == key)
	v.add_child(Look.rule())
	for pair in [["vacant", "只看未满员"], ["fit", "只看我达标的"]]:
		var key: String = pair[0]
		var toggle := _option(v, pair[1], func():
			s[key] = not s[key]
			_filter_mark(s)
			_reset(s), s[key], true)
		toggle.pressed.connect(func(): _set_check(toggle, s[key], true))
	UI.mount_modal(layer, func(): pass)

func _option(parent: Node, message: String, action: Callable, checked: bool, toggle := false) -> Button:
	var b := Look.button(message, action, "", Vector2(0, 61), 31)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_constant_override("h_separation", 16)
	parent.add_child(b)
	_set_check(b, checked, toggle)
	return b

func _set_check(b: Button, checked: bool, toggle: bool) -> void:
	var label_: String = b.get_meta("label", b.text)
	b.set_meta("label", label_)
	if toggle:
		b.text = ("☑  " if checked else "□  ") + label_
		return
	b.icon = Look.texture("radio_on" if checked else "radio")
	b.text = label_ if b.icon != null else ("◉  " if checked else "○  ") + label_

func _reset(s: Dictionary) -> void:
	if not is_instance_valid(s.modal) or UI.modal_of(s.modal) == null:
		return
	s.timer.stop()
	s.serial += 1
	s.more = false
	s.page = 1
	s.total = 0
	s.swap.get_parent().visible = s.by == "advice"
	s.swap.disabled = true
	Look.select_tab(s.tabs, s.by)
	await _load(s, 1, true)

func _batch(s: Dictionary) -> void:
	if not s.loading and s.total > 0:
		await _load(s, s.page % ceili(s.total / 3.0) + 1, true)

func _next_if_bottom(s: Dictionary) -> void:
	if s.by == "advice" or s.loading or not s.more:
		return
	var bar: VScrollBar = s.scroll.get_v_scroll_bar()
	if bar.max_value - bar.page > 0 and bar.value >= bar.max_value - bar.page - 80:
		await _load(s, s.page + 1, false)

func _load(s: Dictionary, page: int, replace: bool) -> void:
	s.loading = true
	var serial: int = s.serial
	var query: String = s.search.text.strip_edges()
	var args := {"query": query, "by": s.by, "vacant": s.vacant, "fit": s.fit, "page": page}
	if s.mode != "":
		args.mode = s.mode
	if replace:
		UI.clear(s.list)
		s.buttons.clear()
		_empty(s.list, "正在查找同盟…")
	var result = await guild.request("alliance.search", args, true)
	if not is_instance_valid(s.modal) or UI.modal_of(s.modal) == null or s.serial != serial:
		return
	s.loading = false
	if replace:
		UI.clear(s.list)
		s.scroll.scroll_vertical = 0
	if result == null:
		s.more = false
		var retry := Look.button("重新查找", func():
			if not replace:
				s.list.get_child(-1).queue_free()
			await _load(s, page, replace), "tab", Vector2(245, 70), 32)
		retry.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		s.list.add_child(retry)
		return
	s.page = page
	s.total = int(result.total)
	s.swap.disabled = s.total == 0
	if s.by == "advice" and result.alliances.is_empty() and page > 1:
		await _load(s, 1, true)
		return
	if replace and result.alliances.is_empty():
		var empty := "暂无符合条件的同盟"
		if query != "":
			empty = "没有找到同盟，换个名字试试"
		elif not result.hasAlliances:
			empty = "本区暂无同盟，创建第一个同盟吧"
		elif s.by == "advice" and not s.mark.visible:
			empty = "暂无可推荐的同盟，可查看全部同盟"
		_empty(s.list, empty)
	for x in result.alliances:
		_card(s, x)
	s.more = not result.alliances.is_empty() and page * 6 < s.total

func _empty(parent: Node, message: String) -> void:
	var v := UI.col(parent, 12)
	Look.gap(v, 90)
	var t := UI.art("res://art/map/b_banner.png", 154)
	t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(t)
	v.add_child(UI.mid(Look.caption(message, 34, Look.DIM, true)))

func _card(s: Dictionary, x: Dictionary) -> void:
	var plate := Look.panel("card", 23, 12)
	plate.custom_minimum_size.y = 248
	s.list.add_child(plate)
	var h := UI.row(plate, 14)
	h.add_child(guild.pages.profile.flag(x, 204))
	var content := Control.new()
	h.add_child(UI.wide(content))
	var detail := UI.col(content, 8)
	UI.cover(detail)
	detail.offset_right = -222
	detail.offset_top = 6
	detail.add_child(Look.trim(Look.caption("【%s】 %s" % [x.tag, x.name], 39, Look.TEXT, true)))
	var stats := UI.row(detail, 10)
	stats.add_child(Look.chip(int(x.level)))
	stats.add_child(Look.caption("│ 战力", 29, Look.DIM))
	stats.add_child(Look.caption(UI.num(x.power), 32, Look.AMBER, true))
	stats.add_child(Look.caption("│ 成员", 29, Look.DIM))
	stats.add_child(Look.caption("%d/%d" % [int(x.count), int(x.capacity)], 32, Look.AMBER, true))
	var r: Dictionary = x.recruit
	var review: bool = r.mode == "review"
	var ok: bool = x.fit
	var condition := "需申请加入" if review else mode_name(r)
	if r.mode != "open":
		var short := "盟主审核" if review else ""
		var limits := terms(r)
		if limits != "不设条件":
			short = limits.replace("   ", "，") + ("，" + short if short != "" else "")
		if short != "":
			condition += "（%s）" % short
	detail.add_child(Look.trim(Look.caption(condition, 26, Look.RED if not ok else Look.AMBER if review else Look.GREEN)))
	var intro := Look.trim(Look.caption(x.intro if x.intro != "" else "暂无宣言", 28, Look.TEXT))
	detail.add_child(intro)
	var full: bool = x.count >= x.capacity
	var sent: bool = x.applied or s.applied.has(x.id)
	var enabled: bool = not full and not sent and ok
	var message := "已满员" if full else "已申请" if sent else "未达条件" if not ok else "申请加入" if review else "立即加入"
	var join := Look.button(message, func(): await _join(x, s), "btn_amber" if review else "btn_red", Vector2(212, 88), 37)
	join.disabled = not enabled
	if not review:
		join.add_to_group("g_enlist")
	content.add_child(join)
	join.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	join.offset_left = -212
	join.offset_right = 0
	join.offset_top = -50
	join.offset_bottom = 38
	s.buttons[x.id] = join

func _join(x: Dictionary, s: Dictionary) -> void:
	if x.recruit.mode == "review":
		_apply(x, s)
	elif await guild.request("alliance.apply", {"allianceId": x.id}) != null:
		await enter()

func _apply(x: Dictionary, s: Dictionary) -> void:
	var form := {"note": ""}
	UI.modal("申请加入", func(b):
		b.add_child(title_line("【%s】%s" % [x.tag, x.name], 860))
		b.add_child(UI.label("可附上留言（选填，最多%d字）" % int(cfg.join.note), 28, UI.DIM))
		guild.pages.profile.field(b, form, "note", "例如：每晚在线，愿意参加集结", int(cfg.join.note))
		b.add_child(UI.button("提交申请", func():
			var modal := UI.top_modal()
			var args := {"allianceId": x.id}
			if form.note.strip_edges() != "":
				args.note = form.note.strip_edges()
			if await guild.request("alliance.apply", args) != null:
				UI.close_if(modal)
				if G.player.allianceId != null:
					await enter()
					return
				s.applied[x.id] = true
				var b_: Button = s.buttons.get(x.id)
				if is_instance_valid(b_):
					b_.text = "已申请"
					b_.disabled = true
				UI.toast("申请已提交，等待审批"), true)), 0.5)

func enter() -> void:
	if G.player.allianceId == null:
		await G.sync()
	if G.player.allianceId != null:
		UI.close_all()
		await guild.open("home")
