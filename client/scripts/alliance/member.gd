extends "page.gd"

func open(target: Dictionary) -> void:
	var id: String = target.id
	var home = target.get("home", G.player.get("home") if id == G.player.id else null)
	var state := {"home": home, "checked": home != null, "loading": false}
	var view := page("成员详情", func(b):
		var m: Dictionary = G.find(guild.info.get("members", []), id)
		if m.is_empty():
			GuildLook.empty(b, "该玩家已离盟")
			return
		_build_profile(b, m, state), true)
	if G.online and not state.checked and id != G.player.id:
		_load_home(view, id, state)

func _build_profile(b: Node, m: Dictionary, state: Dictionary) -> void:
	var card := GuildLook.card(b, 24, 24)
	var top := UI.row(card, 22)
	top.add_child(UI.avatar(m, 160))
	var identity := UI.col(top, 6)
	identity.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_ := GuildLook.trim(GuildLook.caption(m.name, 44, GuildLook.IVORY, true))
	name_.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	identity.add_child(name_)
	var badges := UI.row(identity, 12)
	badges.add_child(GuildLook.status(UI.nm(m.role), {"leader": "red", "champion": "amber", "officer": "blue"}.get(m.role, "gray")))
	if m.has("online"):
		badges.add_child(GuildLook.caption("在线" if m.online else "离线", 27, GuildLook.GREEN if m.online else GuildLook.MUTED))
	if m.get("title", "") != "":
		identity.add_child(UI.title_plate(m, 230))
	if not m.get("online", false) and float(m.get("seen", 0)) > 0:
		identity.add_child(GuildLook.caption("最近登录  " + ago(m.seen), 27, GuildLook.MUTED))

	var details := UI.grid(b, 2, 12)
	for stat in [["power", "战力"], ["total", "累计贡献"], ["season", "本季贡献"],
			["balance", "可用贡献"], ["merit", "功勋"]]:
		if m.get(stat[0]) is float or m.get(stat[0]) is int:
			_stat(details, stat[1], str(a.id) + "/" + m.id + "/" + stat[0], int(m[stat[0]]))
	var feats: Dictionary = m.get("feats", {})
	if feats.has("valor"):
		_stat(details, "武勋", str(a.id) + "/" + m.id + "/valor", int(feats.valor))
	if m.get("keep") != null:
		_field(details, "主城等级", "%d级" % int(m.keep))
	var home = state.home
	_field(details, "主城坐标", G.xy(home.q, home.r) if home != null else "读取中…" if state.loading else "暂无坐标")
	var joined = m.get("joinedAt", m.get("joined", 0))
	if float(joined) > 0:
		_field(details, "入盟时间", ago(joined))
	if float(m.get("created", 0)) > 0:
		_field(details, "角色创建", ago(m.created))
	if _can_manage(m, "entrust") or m.id in a.get("stewards", []) or "grant" in cfg.permissions.get(m.role, []):
		var has_grant: bool = m.id in a.get("stewards", []) or "grant" in cfg.permissions.get(m.role, [])
		_field(details, "资源分配权", "已授予" if has_grant else "未授予")

	var view := UI.modal_of(b)
	var chat := GuildLook.secondary("私聊", func(): await main.panels.letters.open("private", {"id": m.id, "name": m.name}), m.id != G.player.id)
	var profile := GuildLook.secondary("名片", func(): await main.panels.letters.card.open(m.id))
	var visit := GuildLook.secondary("查看主城", _visit.bind(view, m.id, state),
		_map_open() and not state.loading and (state.home != null or not state.checked))
	for button in [chat, profile, visit]:
		button.custom_minimum_size = Vector2(220, 88)
	UI.share(b, [chat, profile, visit], 12)
	if _can_manage(m, "role") or _can_manage(m, "entrust") or _can_manage(m, "kick"):
		var more := GuildLook.secondary("管理", _management.bind(m.id))
		more.custom_minimum_size = Vector2(220, 88)
		more.size_flags_horizontal = Control.SIZE_SHRINK_END
		b.add_child(more)

func _stat(parent: Node, label: String, key: String, value: int) -> void:
	var cell := _field(parent, label, "")
	GuildLook.number(cell, value, key)

func _field(parent: Node, label: String, value: String) -> Label:
	var cell := GuildLook.card(parent, 24, 14, "panel", 4)
	cell.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_child(GuildLook.caption(label, 27, GuildLook.MUTED))
	var text := GuildLook.trim(GuildLook.caption(value, 34, GuildLook.IVORY, true))
	cell.add_child(text)
	return text

func _load_home(view: Control, id: String, state: Dictionary, quiet := true) -> void:
	state.loading = true
	if UI.top_modal() == view:
		UI.refresh_modal()
	var profile = await guild.request("player.card", {"playerId": id}, quiet)
	state.loading = false
	if profile != null:
		state.home = profile.get("home")
		state.checked = true
	if is_instance_valid(view) and UI.top_modal() == view:
		UI.refresh_modal()

func _visit(view: Control, id: String, state: Dictionary) -> void:
	if not _map_open() or state.loading:
		return
	if not state.checked:
		await _load_home(view, id, state, false)
	if is_instance_valid(view) and UI.top_modal() == view and state.home != null:
		await guild.visit(state.home)

func _map_open() -> bool:
	return G.player.has("quests") and G.map_open()

func _can_manage(m: Dictionary, permission: String) -> bool:
	return not m.is_empty() and m.id != G.player.id and guild.can(permission) and guild.rank() < G.rank_of(m.role) and (
		permission != "entrust" or m.role not in ["member", "elite"])

func _management(id: String) -> void:
	var popup := GuildLook.popup("成员管理", func(b):
		var m: Dictionary = G.find(guild.info.get("members", []), id)
		if _can_manage(m, "role"):
			GuildLook.link(b, "调整职位", "i_role", _roles.bind(id))
			GuildLook.link(b, "转让盟主", "g_group", _role_confirm.bind(id, "leader"))
		if _can_manage(m, "entrust"):
			var on: bool = id in a.get("stewards", [])
			GuildLook.link(b, "收回资源分配权" if on else "授予资源分配权", "g_shield",
				_manage.bind(id, "entrust", "alliance.entrust", {"playerId": id, "on": not on}))
		if _can_manage(m, "kick"):
			GuildLook.link(b, "移出同盟", "i_expel", func():
				confirm("移出同盟", "确定将%s移出同盟？其同盟贡献将清零。" % m.name,
					_manage.bind(id, "kick", "alliance.kick", {"playerId": id})))
		if b.get_child_count() == 0:
			GuildLook.empty(b, "暂无管理权限", "g_lock")
	)
	popup.set_meta("guild_live", true)

func _roles(id: String) -> void:
	var popup := GuildLook.popup("调整职位", func(b):
		var m: Dictionary = G.find(guild.info.get("members", []), id)
		if not _can_manage(m, "role"):
			GuildLook.empty(b, "暂无任命权限", "g_lock")
			return
		for role in ["deputy", "champion", "officer", "elite", "member"]:
			var q: Dictionary = guild.pages.people.quota(role)
			var label := UI.nm(role)
			var full: bool = q.max != null and int(q.used) >= int(q.max)
			var detail := "现任" if role == m.role else "名额已满" if full else ""
			if q.max != null:
				detail += "  %d/%d" % [int(q.used), int(q.max)]
			var choice := GuildLook.link(b, label, "", _role_confirm.bind(id, role), detail)
			choice.disabled = role == m.role or full
		b.add_child(GuildLook.note("战神与副盟主同权，独立占一席。", 26))
	)
	popup.set_meta("guild_live", true)

func _role_confirm(id: String, role: String) -> void:
	var m: Dictionary = G.find(guild.info.get("members", []), id)
	if not _can_manage(m, "role"):
		return
	var label := "转让盟主" if role == "leader" else "任命%s" % UI.nm(role)
	var ask := "确定将%s设为%s？" % [m.name, UI.nm(role)]
	if role == "leader":
		ask = "确定将盟主转让给%s？你将改任副盟主。若副盟主已满，你将接任对方原职。" % m.name
	confirm(label, ask, _manage.bind(id, "role", "alliance.setRole", {"playerId": id, "role": role}))

func _manage(id: String, permission: String, request: String, args: Dictionary) -> void:
	var m: Dictionary = G.find(guild.info.get("members", []), id)
	if _can_manage(m, permission):
		await guild.act(request, args)
