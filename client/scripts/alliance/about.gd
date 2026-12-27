extends "page.gd"

var leaving := false

func open() -> void:
	page("同盟资料", build, true)

func build(b: Node) -> void:
	GuildLook.identity(b, a, ["%d级   ·   成员 %d/%d" % [int(a.level), guild.info.members.size(), int(a.capacity)],
		"创建于 " + date(a.created)], 300)
	var intro := GuildLook.panel("card", 30, 24)
	b.add_child(intro)
	var v := UI.col(intro, 10)
	var top := UI.row(v, 12)
	top.add_child(UI.wide(GuildLook.caption("同盟宣言", 34, GuildLook.GOLD, true)))
	if guild.can("profile"):
		var edit := GuildLook.secondary("编辑资料", guild.pages.profile.edit)
		edit.custom_minimum_size = Vector2(210, 88)
		edit.icon = GuildLook.texture("g_edit")
		top.add_child(edit)
	var text := UI.label(a.intro if a.intro != "" else "暂无宣言", 30, GuildLook.IVORY if a.intro != "" else GuildLook.MUTED, true)
	text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	text.custom_minimum_size.y = 96
	v.add_child(text)
	# 有权者点进去即是招募设置，不另设入口
	GuildLook.link(b, "招募方式", "g_group", guild.pages.recruit.settings if guild.can("door") else guild.pages.recruit.open, mode_name(a.get("recruit")))
	GuildLook.link(b, "同盟大事记", "g_clock", guild.pages.logs.open.bind("event"))
	GuildLook.gap(b, 120)
	var leave := GuildLook.secondary("退出同盟", _leave)
	leave.custom_minimum_size = Vector2(360, 88)
	leave.disabled = guild.rank() == 0 and guild.info.members.size() > 1
	b.add_child(GuildLook.centered(leave))
	b.add_child(UI.mid(GuildLook.caption("盟主须先转让职位，才能退出" if leave.disabled else "退出后，你的同盟贡献将清零", 27, GuildLook.MUTED)))

func _leave() -> void:
	if leaving or guild.rank() == 0 and guild.info.members.size() > 1:
		return
	var mine: Dictionary = a.ledger.get(G.player.id, {})
	var text := "退出后，当前可用同盟贡献（%s）及本次入盟期间的累计贡献（%s）将清零。确定退出「%s」？" % [
		UI.num(mine.get("balance", 0)), UI.num(mine.get("total", 0)), a.name]
	if guild.info.members.size() == 1:
		text += "\n你是最后一名成员，退出后同盟将解散。"
	confirm("退出同盟", text, func():
		if leaving:
			return
		leaving = true
		var d = await guild.request("alliance.leave")
		if d != null:
			if G.player.allianceId != null:
				await G.sync()
			UI.toast("已退出同盟")
		leaving = false)
