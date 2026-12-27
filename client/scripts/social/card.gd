extends Node

var main
var _opening := 0
var _last_lines := {}

func open(player_id: String) -> void:
	await _open(player_id, _last_lines.get(player_id, {}))

func open_message(message: Dictionary) -> void:
	await _open(message.playerId, message)

func remember(message: Dictionary) -> void:
	_last_lines[message.playerId] = message
	if _last_lines.size() > 200:
		_last_lines.erase(_last_lines.keys()[0])

func name_button(player_id: String, text: String) -> Button:
	var b := UI.button(text, func(): await open(player_id))
	b.custom_minimum_size = Vector2(0, 68)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return b

func _open(player_id: String, message: Dictionary) -> void:
	_opening += 1
	var serial := _opening
	var parent := UI.view_id()
	var d = await G.req("player.card", {"playerId": player_id})
	if d != null and serial == _opening and UI.view_id() == parent:
		show_card(d, message)

func show_card(d: Dictionary, message := {}) -> void:
	var me: bool = d.id == G.player.id
	var page := UI.modal("玩家名片", func(b):
		var head := UI.row(b, 20)
		var look := d.duplicate()
		look.hero = d.heroes[0].id if not d.heroes.is_empty() else ""
		head.add_child(UI.avatar(look, 168))
		var profile := UI.col(head, 8)
		var name_label := UI.title(d.name, 48)
		name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		profile.add_child(name_label)
		profile.add_child(UI.title_plate(d, 270))
		if d.alliance == null:
			profile.add_child(UI.label("未入盟", 30, UI.DIM))
		else:
			var a := UI.row(profile, 9)
			var alliance_name := UI.label(d.alliance.name, 30, UI.DIM)
			alliance_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			a.add_child(alliance_name)
			a.add_child(UI.label("·"))
			a.add_child(UI.label(UI.nm(d.alliance.role), 30, UI.DIM))
		profile.add_child(UI.label("在线" if d.online else "离线", 30, UI.GREEN if d.online else UI.DIM))
		var stats := UI.row(b, 22)
		for entry in [["主城等级", d.keep], ["战力", d.power], ["功勋", d.merit]]:
			var stat := UI.col(stats, 4)
			stat.add_child(UI.mid(UI.label(entry[0], 28, UI.DIM)))
			stat.add_child(UI.mid(UI.title(UI.num(entry[1]), 38, UI.BRONZE)))
		var lineup := UI.row(b, 14)
		lineup.alignment = BoxContainer.ALIGNMENT_CENTER
		for hero in d.heroes:
			var v := UI.col(lineup, 6)
			v.size_flags_horizontal = 0
			v.add_child(UI.image_of(UI.portrait(hero.id, Vector2(126, 112), 0.58), 126))
			v.add_child(UI.mid(UI.label("Lv.%d  ★%d" % [int(hero.level), int(hero.stars)], 27, UI.BRONZE)))
		var actions := UI.row(b, 7)
		if not me:
			actions.add_child(_action("chat", "私信", func(): await main.panels.letters.open("private", {"id": d.id, "name": d.name})))
			actions.add_child(_action("heroes", "删除好友" if d.friend else "加好友", func():
				if await G.req("friend.remove" if d.friend else "friend.add", {"playerId": d.id}) != null:
					d.friend = not d.friend
					UI.toast("已添加好友" if d.friend else "已删除好友")
					UI.refresh_modal(true)))
			actions.add_child(_action("alliance", "邀请入盟", func():
				if await G.req("alliance.invite", {"playerId": d.id}) != null:
					d.canInvite = false
					UI.toast("入盟邀请已发送")
					UI.refresh_modal(true), d.canInvite))
		actions.add_child(_action("compass", "查看位置", func(): main.visit(d.home), d.home != null and G.map_open()))
		if not me:
			actions.add_child(_action("more", "更多", func(): _more(d, message))), 0.55)
	page.color.a = 0.3
	var panel: Control = page.get_child(0)
	panel.anchor_left = 0.065
	panel.anchor_right = 0.935

func _action(icon: String, title: String, press: Callable, enabled := true) -> Button:
	var b := UI.act(icon, title, press, false, enabled)
	b.custom_minimum_size.y = 126
	return b

func _more(d: Dictionary, x: Dictionary) -> void:
	UI.modal("更多", func(b):
		b.add_child(UI.button("分享名片", func():
			UI.close_modal()
			await main.panels.letters.share({"kind": "player", "id": d.id})))
		b.add_child(UI.button("解除屏蔽" if d.blocked else "屏蔽", func():
			var modal := UI.top_modal()
			if await G.req("player.unblock" if d.blocked else "player.block", {"playerId": d.id}) != null:
				d.blocked = not d.blocked
				d.canInvite = false
				UI.close_if(modal)
				main.panels.letters.blocked_changed()))
		b.add_child(UI.button("举报", func():
			if x.is_empty():
				UI.toast("请在聊天中选择要举报的消息")
			else:
				_report(x))), 0.38)

func _report(x: Dictionary) -> void:
	UI.modal("举报原因", func(b):
		var sample := UI.label(x.text, 30, UI.DIM, true)
		sample.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.add_child(sample)
		var g := UI.grid(b, 3)
		for reason in ["辱骂", "广告", "诈骗", "色情", "其他"]:
			g.add_child(UI.button(reason, func():
				var args := {"channel": x.channel, "messageId": x.id, "reason": reason}
				if x.channel == "private":
					args.to = x.playerId
				var modal := UI.top_modal()
				if await G.req("chat.report", args) != null:
					UI.close_if(modal)
					UI.toast("已收到举报，管理员会复核"))), 0.5)
