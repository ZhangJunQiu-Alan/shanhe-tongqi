extends "page.gd"

var submission := false

func open() -> void:
	var s := {"title": "", "text": "", "failed": false}
	if not guild.can("notice"):
		page("全员邮件", func(b): GuildLook.empty(b, "没有群发权限", "g_lock", "仅盟主、副盟主或战神可发送"))
		return
	var shell := GuildLook.screen("全员邮件", func(b): _build_mail(b, s))
	# 有未发内容时先问一声再走
	var back: Button = shell.modal.find_child("GuildBack", true, false)
	for c in back.pressed.get_connections():
		back.pressed.disconnect(c.callable)
	UI._press_once(back, func(): _back(shell.modal, s))
	shell.modal.set_meta("guild_live", true)

func _build_mail(b: Node, s: Dictionary) -> void:
	var desk := Control.new()
	desk.custom_minimum_size.y = 224
	desk.clip_contents = true
	b.add_child(desk)
	GuildLook.backdrop_of(desk, "f_desk", 0.72, 5)
	var receiver := GuildLook.card(b, 24, 18)
	var receiver_row := UI.row(receiver, 14)
	receiver_row.add_child(GuildLook.icon("i_mail", 54, "✉"))
	receiver_row.add_child(GuildLook.caption("收件人", 31, GuildLook.GOLD, true))
	var recipients := GuildLook.trim(GuildLook.caption("本盟全体成员（%d人）" % guild.info.members.size(), 29, GuildLook.IVORY))
	recipients.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	receiver_row.add_child(UI.wide(recipients))
	var title := GuildLook.field("邮件标题，最多%d字" % int(cfg.mailTitle), int(cfg.mailTitle), s.title)
	title.name = "MailTitle"
	title.custom_minimum_size.y = 88
	title.editable = not submission
	b.add_child(title)
	var body_title := UI.row(b, 8)
	body_title.add_child(GuildLook.icon("g_edit", 42, "✎"))
	body_title.add_child(GuildLook.caption("正文", 31, GuildLook.GOLD, true))
	var max_text := maxi(1, int(cfg.mailText))
	var editor := TextEdit.new()
	editor.name = "MailBody"
	editor.placeholder_text = "邮件正文，最多%d字" % max_text
	editor.text = s.text
	editor.editable = not submission
	editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	editor.custom_minimum_size.y = 520
	editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	GuildLook.edit_style(editor)
	b.add_child(editor)
	var count := GuildLook.caption("", 26, GuildLook.MUTED)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.add_child(count)
	var modal := UI.modal_of(b)
	var foot := UI.foot(b, 208)
	var status := UI.mid(GuildLook.caption("", 27, GuildLook.MUTED))
	status.custom_minimum_size.y = 40
	foot.add_child(status)
	var send := GuildLook.button("发送邮件", _send_mail.bind(modal, s), "btn_red", Vector2(0, 100), 40)
	foot.add_child(send)
	var update := func():
		var missing := _missing(s)
		send.disabled = submission or missing != "" or not guild.can("notice")
		status.text = "发送中…" if submission else "没有群发权限" if not guild.can("notice") else missing
		if status.text == "" and s.failed:
			status.text = "发送失败，请重试"
	title.text_changed.connect(func(t):
		s.title = t
		s.failed = false
		update.call())
	var tally := func():
		if editor.text.length() > max_text:
			var line_ := editor.get_caret_line()
			var column := editor.get_caret_column()
			editor.text = editor.text.left(max_text)
			editor.set_caret_line(mini(line_, editor.get_line_count() - 1))
			editor.set_caret_column(mini(column, editor.get_line(editor.get_caret_line()).length()))
		s.text = editor.text
		count.text = "%d / %d    每日至多发送%d封" % [editor.text.length(), max_text, int(cfg.mailDaily)]
	editor.text_changed.connect(func():
		tally.call()
		s.failed = false
		update.call())
	tally.call()
	update.call()

func _missing(s: Dictionary) -> String:
	if s.title.strip_edges() == "":
		return "请填写标题和正文" if s.text.strip_edges() == "" else "请填写标题"
	return "请填写正文" if s.text.strip_edges() == "" else ""

func _back(modal: Control, s: Dictionary) -> void:
	if submission or not is_instance_valid(modal) or UI.top_modal() != modal:
		return
	if s.title != "" or s.text != "":
		confirm("放弃编辑", "确定放弃这封邮件？", func(): UI.close_if(modal))
	else:
		UI.close_modal()

func _send_mail(modal: Control, s: Dictionary) -> void:
	if submission or not is_instance_valid(modal) or UI.top_modal() != modal:
		return
	if _missing(s) != "":
		return
	confirm("发送全员邮件", "确定将邮件发送给同盟全体成员？", func():
		if submission or not guild.can("notice"):
			return
		submission = true
		modal.get_viewport().gui_release_focus()
		UI.refresh_modal()
		var d = await guild.request("alliance.mail", {"title": s.title.strip_edges(), "text": s.text.strip_edges()})
		submission = false
		s.failed = d == null
		if d != null:
			UI.close_if(modal)
			UI.toast("同盟邮件已发送，今日还可发送%d封" % int(d.get("left", 0)))
		elif UI.top_modal() == modal:
			UI.refresh_modal())
