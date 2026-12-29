extends "page.gd"
## 公告与通知：全员公告、管理公告、战争通知；发布、置顶与撤下。

var window: Control
var tab := "all"
var _reading := {}

func tabs() -> Array:
	var list := [["all", "全员公告"]]
	if guild.can("staff"):
		list.append(["staff", "管理公告"])
	list.append(["war", "战争通知"])
	return list

func of(key: String) -> Array:
	return guild.notices.filter(func(x): return x.kind == "war" if key == "war" else x.kind == "notice" and x.scope == key)

func unread(key: String) -> int:
	return of(key).filter(func(x): return not x.read).size()

func pins() -> int:
	return guild.notices.filter(func(x): return x.pin).size()

## 置顶上限由服务器配置 pinMax 给出；未给时不在界面限制，由服务器裁决。
func pin_max() -> int:
	return int(cfg.get("pinMax", 0))

func pin_room() -> bool:
	return pin_max() <= 0 or pins() < pin_max()

func open(which := "all") -> void:
	tab = which
	window = page("同盟消息", build, true)

func build(b: Node) -> void:
	var entries := tabs()
	if not entries.any(func(t): return t[0] == tab):
		tab = "all"
	var top := UI.row(b, 8)
	var tab_row := GuildLook.segments(top, entries, tab, _select.bind(b))
	UI.wide(tab_row)
	for i in entries.size():
		var button := tab_row.get_child(i) as Button
		button.custom_minimum_size.y = 88
		GuildLook.red_dot(button, unread(entries[i][0]))
	if guild.can("notice"):
		top.add_child(GuildLook.button("更多", _more, "btn_dark", Vector2(116, 88), 28))
		var footer := UI.foot(b, 136)
		footer.get_parent().visible = tab != "war"
		if tab != "war":
			footer.add_child(GuildLook.button("发布公告", post.bind(tab == "staff"), "btn_red", Vector2(0, 88), 36))
	else:
		var modal := UI.modal_of(b)
		if modal.has_meta("foot"):
			modal.get_meta("foot").get_parent().hide()

	var list := of(tab)
	list.sort_custom(func(x, y): return x.pin if x.pin != y.pin else x.at > y.at)
	if list.is_empty():
		GuildLook.empty(b, "暂无战争通知" if tab == "war" else "暂无公告", "i_events")
	for x in list:
		_card(b, x)

func _select(key: String, body: Control) -> void:
	if key == tab:
		return
	tab = key
	UI.refresh_modal(true)
	body.modulate.a = 0.65
	body.create_tween().tween_property(body, "modulate:a", 1.0, 0.16)

func _card(parent: Node, x: Dictionary) -> void:
	var hit := GuildLook.button("", _open.bind(x), "panel", Vector2(0, 206))
	hit.tooltip_text = "消息详情"
	parent.add_child(hit)
	if x.pin:
		var ribbon := ColorRect.new()
		ribbon.color = Color("9a3a28")
		ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hit.add_child(ribbon)
		ribbon.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		ribbon.offset_left = 8
		ribbon.offset_top = 18
		ribbon.offset_right = 15
		ribbon.offset_bottom = -18
	var inset := GuildLook.inset(hit, 28, 24, 20, 20)
	UI.cover(inset)
	var row := UI.row(inset, 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := UI.col(row, 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := UI.row(v, 10)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var marker := GuildLook.icon("g_pin" if x.pin else "g_horn", 40, "◇")
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(marker)
	head.add_child(line("系统" if x.by == "" else guild.who(x.by), GuildLook.BRONZE, 28))
	head.add_child(GuildLook.caption(ago(x.at), 26, GuildLook.MUTED))
	var preview := GuildLook.trim(GuildLook.note(str(x.text).replace("\n", " "), 31, GuildLook.IVORY))
	preview.max_lines_visible = 2
	preview.custom_minimum_size.y = 74
	preview.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(preview)
	var foot := UI.row(v, 8)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var state := line("未读" if not x.read else "", GuildLook.RED, 26)
	foot.add_child(state)
	foot.add_child(GuildLook.caption("已读 %d/%d" % [int(x.seen), int(x.total)], 26, GuildLook.MUTED))
	var next := GuildLook.icon("g_next", 40, "›")
	next.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(next)

func _open(x: Dictionary) -> void:
	var parent := UI.top_modal()
	var detail_window := page("消息详情", func(body): _detail(body, x), true)
	await _read_one(x)
	if is_instance_valid(detail_window) and UI.top_modal() == detail_window:
		UI.refresh_modal()
	elif is_instance_valid(parent) and UI.top_modal() == parent:
		UI.refresh_modal()

func _detail(b: Node, x: Dictionary) -> void:
	var current: Dictionary = G.find(guild.notices, x.id)
	if current.is_empty() or (x.scope == "staff" and not guild.can("staff")):
		GuildLook.empty(b, "消息已撤下" if current.is_empty() else "暂无查看权限", "i_events")
		return
	x = current
	var v := GuildLook.card(b, 28, 24, "card", 12)
	var h := UI.row(v, 8)
	if x.pin:
		h.add_child(GuildLook.status("置顶", "amber"))
	h.add_child(UI.wide(line("战争通知" if x.kind == "war" else "同盟公告", GuildLook.GOLD, 32)))
	h.add_child(GuildLook.caption(ago(x.at), 26, GuildLook.MUTED))
	v.add_child(line("发布者　" + ("系统" if x.by == "" else guild.who(x.by)), GuildLook.MUTED, 28))
	var text := GuildLook.note(x.text, 32, GuildLook.IVORY)
	text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(text)
	if x.get("pos") != null:
		var go := GuildLook.button("前往地图", func():
			if G.map_open():
				guild.visit(x.pos)
			else:
				UI.toast("尚未出城，不能前往"), "btn_red", Vector2(0, 96), 38)
		GuildLook.dock(b).add_child(go)
	if guild.can("notice"):
		var manage := UI.row(GuildLook.dock(b), 12)
		if x.kind == "notice":
			var room := pin_room()
			var pin := GuildLook.secondary("取消置顶" if x.pin else "置顶" if room else "置顶已满", func():
				var modal := UI.top_modal()
				if await guild.act("alliance.pin", {"id": x.id, "on": not x.pin}):
					UI.close_if(modal))
			pin.disabled = not x.pin and not room
			pin.custom_minimum_size.y = 88
			manage.add_child(UI.wide(pin))
		var remove := GuildLook.secondary("撤下", func():
				confirm("撤下公告", "撤下后全体成员都不再看到这条%s，确定撤下？" % ("通知" if x.kind == "war" else "公告"), func():
					var modal := UI.top_modal()
					if await guild.act("alliance.unpost", {"id": x.id}):
						UI.close_if(modal)))
		remove.custom_minimum_size.y = 88
		manage.add_child(UI.wide(remove))

func _read_one(x: Dictionary) -> void:
	if x.read or _reading.has(x.id):
		return
	_reading[x.id] = true
	var d = await guild.request("alliance.read", {"ids": [x.id]}, true)
	_reading.erase(x.id)
	if d == null or not d.has("unread"):
		return
	var current: Dictionary = G.find(guild.notices, x.id)
	if not current.is_empty() and not current.read:
		current.read = true
		current.seen = int(current.seen) + 1
	guild.info.unread = d.unread
	guild.info.pinned = d.pinned

func _more() -> void:
	GuildLook.popup("更多", func(b):
		b.add_child(GuildLook.secondary("全员邮件", guild.pages.mail.open))
		b.add_child(GuildLook.secondary("重新读取消息", func():
			var modal := UI.top_modal()
			await guild.refresh()
			UI.close_if(modal))))

func post(staff := false) -> void:
	if not guild.can("notice"):
		UI.toast("暂无发布权限")
		return
	var s := {"text": "", "pin": false, "staff": staff}
	GuildLook.popup("发布公告", func(b):
		var e := GuildLook.field("公告内容，最多%d字" % int(cfg.notice), int(cfg.notice), s.text)
		e.custom_minimum_size.y = 88
		e.text_changed.connect(func(t): s.text = t)
		b.add_child(e)
		var opts := UI.row(b, 8)
		var room := pin_room()
		var pin := GuildLook.secondary("已选置顶" if s.pin else "不置顶" if room else "置顶已满", _toggle_post.bind(s, "pin"))
		pin.disabled = not room and not s.pin
		pin.custom_minimum_size.y = 88
		opts.add_child(UI.wide(pin))
		if guild.can("staff"):
			var staff_button := GuildLook.secondary("仅管理可见" if s.staff else "全员可见", _toggle_post.bind(s, "staff"))
			staff_button.custom_minimum_size.y = 88
			opts.add_child(UI.wide(staff_button))
		var note := "置顶公告会显示在同盟首页。"
		if pin_max() > 0:
			note = "置顶公告会显示在同盟首页，最多%d条。" % pin_max()
		b.add_child(GuildLook.note(note, 27, GuildLook.MUTED))
		b.add_child(GuildLook.button("发布", _submit_post.bind(s), "btn_red", Vector2(0, 88), 36)))

func _toggle_post(s: Dictionary, key: String) -> void:
	s[key] = not s[key]
	UI.refresh_modal(true)

func _submit_post(s: Dictionary) -> void:
	if not guild.can("notice") or s.staff and not guild.can("staff"):
		UI.toast("暂无发布权限")
		return
	var modal := UI.top_modal()
	var text: String = s.text.strip_edges()
	if text == "":
		UI.toast("请填写公告内容")
		return
	if await guild.act("alliance.post", {"text": text, "pin": s.pin, "staff": s.staff}):
		tab = "staff" if s.staff else "all"
		UI.close_if(modal)
		UI.toast("公告已发布")
