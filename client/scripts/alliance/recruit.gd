extends "page.gd"

func open() -> void:
	_open("pending" if guild.can("approve") else "invite", "招募管理")

func applications() -> void:
	_open("pending", "入盟申请")

func invite() -> void:
	_open("invite", "邀请玩家")

func _open(tab: String, title: String) -> void:
	var s := {"tab": tab, "applications": [], "resolved": {}, "busy": "", "query": "",
		"searched": false, "loading": false, "failed": false, "rows": [], "sent": []}
	page(title, func(b): _build_recruit(b, s), true)

func _build_recruit(b: Node, s: Dictionary) -> void:
	var approve: bool = guild.can("approve")
	var invite_: bool = guild.can("invite")
	var door: bool = guild.can("door")
	if not approve and not invite_ and not door:
		GuildLook.empty(b, "暂无招募权限", "g_lock")
		return
	var recruit: Dictionary = a.get("recruit", {})
	GuildLook.identity(b, a, ["成员 %d/%d" % [guild.info.members.size(), int(a.capacity)], mode_name(recruit)], 214)
	if door:
		GuildLook.link(b, "招募设置", "i_recruit", settings, terms(recruit))
	if not approve and not invite_:
		return
	if s.tab == "pending" and not approve:
		s.tab = "invite"
	elif s.tab == "invite" and not invite_:
		s.tab = "pending"
	var tabs := []
	if approve:
		tabs.append(["pending", "待审批 %d" % guild.info.applicants.size()])
	if invite_:
		tabs.append(["invite", "邀请玩家"])
	if tabs.size() > 1:
		var nav := GuildLook.segments(b, tabs, s.tab, func(k):
			s.tab = k
			b.get_viewport().gui_release_focus()
			UI.refresh_modal(true))
		for button in nav.get_children():
			button.custom_minimum_size.y = 88
	if s.tab == "pending":
		_sync_applications(s)
		_draw_applications(b, s, recruit)
	else:
		_build_invite_body(b, s)

func _sync_applications(s: Dictionary) -> void:
	var pending := {}
	for m in guild.info.applicants:
		pending[_application_key(m)] = m
	var rows := []
	for m in s.applications:
		var key := _application_key(m)
		if pending.has(key):
			rows.append(pending[key])
			pending.erase(key)
		elif key == s.busy or s.resolved.has(key):
			rows.append(m)
	rows.append_array(pending.values())
	s.applications = rows

func _application_key(m: Dictionary) -> String:
	return "%s/%d" % [m.id, int(m.get("at", 0))]

func _draw_applications(host: Node, s: Dictionary, recruit: Dictionary) -> void:
	if s.applications.is_empty():
		GuildLook.empty(host, "暂无入盟申请")
		return
	var room: bool = guild.info.members.size() < int(a.capacity)
	for m in s.applications:
		var card := GuildLook.card(host, 24, 24, "card", 10)
		var top := UI.row(card, 16)
		top.add_child(UI.avatar(m, 100) if m.get("hero", "") or m.get("frame", "") else UI.image_of(UI.nav_art("heroes"), 100))
		var details := UI.col(top, 4)
		details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var profile := GuildLook.button("", func(): await main.panels.letters.card.open(m.id), "panel", Vector2(0, 88))
		profile.tooltip_text = m.name
		details.add_child(profile)
		var inner := GuildLook.inset(profile, 24, 24)
		UI.cover(inner)
		var title := UI.row(inner, 10)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var name_ := GuildLook.trim(GuildLook.caption(m.name, 34, GuildLook.IVORY, true))
		name_.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		title.add_child(UI.wide(name_))
		title.add_child(GuildLook.icon("g_next", 40, "›"))
		var stats := GuildLook.trim(GuildLook.caption("主城 %d级  ·  战力 %s" % [int(m.keep), UI.num(m.power)], 27, GuildLook.DIM))
		details.add_child(stats)
		var right := UI.col(top, 8)
		right.size_flags_horizontal = Control.SIZE_SHRINK_END
		var time := GuildLook.caption(ago(m.at) if float(m.get("at", 0)) > 0 else "", 26, GuildLook.MUTED)
		time.custom_minimum_size.y = 38
		time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right.add_child(time)
		var fit_: bool = m.get("fit", true) or recruit.get("mode") == "open"
		var badge := GuildLook.status("达标" if fit_ else "未达标", "green" if fit_ else "red")
		badge.size_flags_horizontal = Control.SIZE_SHRINK_END
		right.add_child(badge)
		var note: String = str(m.get("note", "")).replace("\n", " ").replace("\r", " ")
		var message := GuildLook.trim(GuildLook.caption(note, 27, GuildLook.IVORY))
		message.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		message.tooltip_text = note
		message.custom_minimum_size.y = 38
		card.add_child(message)
		var key := _application_key(m)
		if s.resolved.has(key):
			var result := GuildLook.status(s.resolved[key], "green" if s.resolved[key] == "已同意" else "gray")
			var slot := UI.slot(card, 88, 0)
			slot.add_child(result)
			result.size_flags_vertical = Control.SIZE_EXPAND_FILL
			continue
		var modal := UI.modal_of(host)
		var reject := GuildLook.secondary("拒绝", _resolve_application.bind(modal, s, m, false))
		var accept := GuildLook.button("同意" if room and fit_ else "已满员" if not room else "未达条件",
			_resolve_application.bind(modal, s, m, true), "btn_red", Vector2(0, 88), 34)
		reject.custom_minimum_size.y = 88
		reject.disabled = s.busy != ""
		accept.disabled = s.busy != "" or not fit_ or not room
		UI.share(card, [reject, accept], 12)

func _resolve_application(modal: Control, s: Dictionary, m: Dictionary, accept: bool) -> void:
	if s.busy != "" or not guild.can("approve"):
		return
	var key := _application_key(m)
	s.busy = key
	UI.refresh_modal()
	var ok: bool = await guild.act("alliance.approve" if accept else "alliance.reject", {"playerId": m.id})
	if ok:
		s.resolved[key] = "已同意" if accept else "已拒绝"
	s.busy = ""
	if is_instance_valid(modal) and UI.top_modal() == modal:
		UI.refresh_modal()

func _build_invite_body(b: Node, s: Dictionary) -> void:
	var row := UI.row(b, 12)
	var search := GuildLook.field("搜索玩家", 16, s.query, 50)
	search.name = "InviteSearch"
	search.custom_minimum_size.y = 88
	row.add_child(search)
	var glass := GuildLook.icon("search", 42, "⌕")
	search.add_child(glass)
	glass.position = Vector2(20, 23)
	var results := UI.col(b, 12)
	results.name = "InviteResults"
	var modal := UI.modal_of(b)
	var find := GuildLook.glyph("search", "搜索", _find.bind(modal, s))
	find.name = "FindPlayer"
	find.custom_minimum_size = Vector2(170, 88)
	row.add_child(find)
	search.text_changed.connect(func(t):
		s.query = t
		find.disabled = t.strip_edges() == "" or s.loading)
	search.text_submitted.connect(func(_t): _find(modal, s))
	find.disabled = s.query.strip_edges() == "" or s.loading
	_draw_invites(modal, results, s)

func _draw_invites(modal: Control, results: Control, s: Dictionary) -> void:
	UI.clear(results)
	if s.loading:
		GuildLook.loading(results)
	elif s.failed:
		GuildLook.retry(results, _find.bind(modal, s))
	elif s.searched and s.rows.is_empty():
		GuildLook.empty(results, "没有找到该玩家")
	elif s.searched:
		for x in s.rows:
			var item := GuildLook.card(results, 24, 24)
			var h := UI.row(item, 12)
			var profile := GuildLook.link(h, x.name, "g_person", func(): await main.panels.letters.card.open(x.id),
				"战力 %s" % UI.num(x.power) if x.get("power") != null else "")
			profile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var content: HBoxContainer = profile.get_child(0).get_child(0)
			var title: Label = content.get_child(1)
			GuildLook.trim(title)
			title.custom_minimum_size.x = 180
			title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			var sent: bool = x.id in s.sent
			var full: bool = guild.info.members.size() >= int(a.capacity)
			var label := "已有同盟" if x.get("alliance") != null else "已邀请" if sent else "已满员" if full else "邀请入盟"
			var button := GuildLook.secondary(label, func():
				if not guild.can("invite") or x.id in s.sent:
					return
				if await guild.request("alliance.invite", {"playerId": x.id}) != null:
					s.sent.append(x.id)
					UI.toast("入盟邀请已发送")
					if is_instance_valid(results) and results.is_inside_tree() and UI.top_modal() == modal:
						_draw_invites(modal, results, s))
			button.custom_minimum_size = Vector2(184, 88)
			button.disabled = x.get("alliance") != null or sent or full
			h.add_child(button)

func _find(modal: Control, s: Dictionary) -> void:
	var query: String = s.query.strip_edges()
	if s.loading or query == "" or not guild.can("invite"):
		return
	s.loading = true
	_refresh_invites(modal, s)
	var found = await guild.request("player.find", {"name": query})
	s.loading = false
	s.searched = true
	s.failed = found == null
	if found != null:
		s.rows = found.get("rows", [])
	_refresh_invites(modal, s)

func _refresh_invites(modal: Control, s: Dictionary) -> void:
	if not is_instance_valid(modal) or UI.top_modal() != modal:
		return
	var results := modal.find_child("InviteResults", true, false) as Control
	if results != null:
		var button := modal.find_child("FindPlayer", true, false) as Button
		if button != null:
			button.disabled = s.loading or s.query.strip_edges() == ""
		_draw_invites(modal, results, s)

func settings() -> void:
	var recruit: Dictionary = a.get("recruit", {})
	var s := {"mode": recruit.get("mode", "review"), "saving": false}
	for key in ["power", "keep"]:
		var amount := int(recruit.get(key, 0))
		s[key] = str(amount) if amount > 0 else ""
		s[key + "_on"] = amount > 0
	var popup := GuildLook.popup("招募设置", func(b):
		if not guild.can("door"):
			GuildLook.empty(b, "暂无设置权限", "g_lock")
			return
		_build_settings(b, s), 0.61)
	popup.set_meta("scroll", popup.get_meta("body").get_parent())

func _build_settings(b: Node, s: Dictionary) -> void:
	var form := GuildLook.card(b, 24, 24, "card", 14)
	var modes := UI.row(form, 8)
	for key in MODES:
		var selected: bool = s.mode == key
		var pick := GuildLook.button(("● " if selected else "○ ") + MODES[key], func():
			s.mode = key
			b.get_viewport().gui_release_focus()
			UI.refresh_modal(true), "btn_amber" if selected else "btn_dark", Vector2(0, 88), 28)
		modes.add_child(UI.wide(pick))
	_condition(form, s, "power", "最低战力", 1000000000000)
	_condition(form, s, "keep", "主城等级", 99)
	var save := GuildLook.button("保存设置", _save.bind(s), "btn_red", Vector2(0, 96), 38)
	save.disabled = s.saving
	b.add_child(save)

func _condition(parent: Node, s: Dictionary, key: String, label: String, maximum: int) -> void:
	var row := UI.row(parent, 8)
	var title := GuildLook.caption(label, 28, GuildLook.IVORY)
	title.custom_minimum_size.x = 114
	row.add_child(title)
	var flag := key + "_on"
	var enabled: bool = s[flag] and s.mode != "open"
	var toggle := GuildLook.secondary("已启用" if enabled else "不限制", func():
		s[flag] = not s[flag]
		row.get_viewport().gui_release_focus()
		UI.refresh_modal(true), s.mode != "open")
	toggle.custom_minimum_size = Vector2(134, 88)
	row.add_child(toggle)
	var input := GuildLook.field("0", str(maximum).length(), s[key])
	input.custom_minimum_size.y = 88
	input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	input.editable = enabled
	var adjust := func(delta: int):
		var next := clampi(int(input.text) + delta, 0, maximum)
		input.text = str(next)
		input.text_changed.emit(input.text)
	var down := GuildLook.button("−", adjust.bind(-1), "btn_dark", Vector2(88, 88), 34)
	var up := GuildLook.button("+", adjust.bind(1), "btn_dark", Vector2(88, 88), 34)
	row.add_child(down)
	row.add_child(input)
	row.add_child(up)
	var update := func(text: String):
		var digits := ""
		for ch in text:
			if ch >= "0" and ch <= "9":
				digits += ch
		if int(digits) > maximum:
			digits = str(maximum)
		if digits != text:
			input.text = digits
			input.caret_column = digits.length()
		s[key] = digits
		down.disabled = not enabled or int(digits) == 0
		up.disabled = not enabled or int(digits) >= maximum
	input.text_changed.connect(update)
	update.call(input.text)

func _save(s: Dictionary) -> void:
	if s.saving or not guild.can("door"):
		return
	var modal := UI.top_modal()
	s.saving = true
	var ok: bool = await guild.act("alliance.recruit", {"mode": s.mode, "power": int(s.power) if s.power_on else 0,
		"keep": int(s.keep) if s.keep_on else 0})
	s.saving = false
	if ok:
		UI.close_if(modal)
		UI.toast("招募设置已保存")
