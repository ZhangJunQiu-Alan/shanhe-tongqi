extends "page.gd"

func build(b: Node) -> void:
	var level := int(a.level)
	var current: Dictionary = cfg.levels[level - 1]
	var maxed: bool = int(current.exp) == 0
	var card := GuildLook.panel("card", 2, 2)
	b.add_child(card)
	var art := Control.new()
	art.custom_minimum_size.y = 214
	art.clip_contents = true
	card.add_child(art)
	GuildLook.backdrop_of(art, "s_hall", 0.92, 6)
	GuildLook.rim(art)
	var h := UI.row(art, 24)
	UI.cover(h)
	h.offset_left = 34
	h.offset_right = -34
	var v := UI.col(h, 10)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(GuildLook.caption("同盟 %d级" % level, 44, GuildLook.IVORY, true))
	v.add_child(GuildLook.progress(1 if maxed else a.exp, 1 if maxed else current.exp, 22, "guild.exp"))
	var line_ := UI.row(v, 10)
	line_.add_child(UI.wide(GuildLook.caption("已满级" if maxed else "经验 %s / %s" % [UI.num(a.exp), UI.num(current.exp)], 27, GuildLook.MUTED)))
	line_.add_child(GuildLook.icon("i_coin", 40, "钱"))
	line_.add_child(GuildLook.number(GuildLook.caption("", 28, GuildLook.GOLD), int(a.funds), "guild.funds"))
	if guild.can("upgrade") and not maxed:
		var ready: bool = int(a.exp) >= int(current.exp) and stocked(current.cost)
		var side := UI.col(h, 6)
		side.size_flags_horizontal = Control.SIZE_SHRINK_END
		side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var upgrade := GuildLook.button("升级", _upgrade, "btn_red", Vector2(224, 92), 38)
		upgrade.disabled = not ready
		side.add_child(upgrade)
		side.add_child(UI.mid(GuildLook.caption("经验不足" if int(a.exp) < int(current.exp) else "资源不足" if not ready else "可升级", 26, GuildLook.GREEN if ready else GuildLook.MUTED)))
	var tools := UI.row(b, 14)
	for x in [["资源仓库", "i_store", "resources"], ["同盟捐献", "i_donate", "donate"], ["贡献流水", "i_purse", "purse"]]:
		var k := GuildLook.button("", guild.pages[x[2]].open, "card", Vector2(0, 196))
		k.tooltip_text = x[0]
		tools.add_child(UI.wide(k))
		var cell := UI.col(k, 4)
		UI.cover(cell)
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(GuildLook.centered(GuildLook.icon(x[1], 104, "物")))
		cell.add_child(UI.mid(GuildLook.caption(x[0], 32, GuildLook.IVORY, true)))
	GuildLook.heading(b, "同盟科技")
	guild.pages.tech.build(b)

func _upgrade() -> void:
	if await guild.act("alliance.upgrade") and not guild.info.is_empty():
		UI.banner("同盟升至%d级" % int(a.level), "成员上限 %d" % int(a.capacity), "level")
