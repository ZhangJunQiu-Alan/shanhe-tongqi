extends "page.gd"

var selected := ""
var times := 1
var submitting := false

func open() -> void:
	page("同盟捐献", build, true)

func build(b: Node) -> void:
	var me: Dictionary = a.ledger.get(G.player.id, {})
	var left := donations_left()
	var base := GuildLook.panel("card", 2, 2)
	b.add_child(base)
	var art := Control.new()
	art.custom_minimum_size.y = 220
	art.clip_contents = true
	base.add_child(art)
	GuildLook.backdrop_of(art, "s_hall", 0.92, 6)
	GuildLook.rim(art)
	var h0 := UI.row(art, 24)
	UI.cover(h0)
	h0.offset_left = 32
	h0.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h0.add_child(GuildLook.icon("i_points", 132, "贡"))
	var copy := UI.col(h0, 6)
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copy.add_child(GuildLook.caption("可用贡献", 28, GuildLook.MUTED))
	copy.add_child(GuildLook.number(GuildLook.caption("", 50, GuildLook.GOLD, true), int(me.get("balance", 0)), "guild.points"))
	copy.add_child(GuildLook.caption("今日还可捐献 %d 次" % left if left > 0 else "今日次数已用完，明日再来", 28, GuildLook.IVORY if left > 0 else GuildLook.MUTED))
	for k in cfg.donate:
		var d: Dictionary = cfg.donate[k]
		if selected == "" and G.have(k) >= int(d.amount) and left > 0:
			selected = k
	for k in cfg.donate:
		var d: Dictionary = cfg.donate[k]
		var card := GuildLook.button("", _choose.bind(k), "row_on" if selected == k else "panel", Vector2(0, 132))
		card.set_meta("donate_kind", k)
		card.tooltip_text = UI.nm(k)
		b.add_child(card)
		var inner := GuildLook.inset(card, 22, 28)
		UI.cover(inner)
		var h := UI.row(inner, 20)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(GuildLook.icon(k, 104, "物"))
		var detail := UI.col(h, 6)
		detail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		detail.add_child(GuildLook.caption("%s  ×%s" % [UI.nm(k), UI.num(d.amount)], 34, GuildLook.IVORY, true))
		detail.add_child(GuildLook.caption("持有 %s" % UI.num(G.have(k)), 27, GuildLook.MUTED if G.have(k) >= int(d.amount) else GuildLook.RED))
		h.add_child(GuildLook.icon("i_points", 48, "贡"))
		h.add_child(GuildLook.caption("+%s" % UI.num(d.points), 34, GuildLook.GREEN, true))
	GuildLook.link(b, "科技捐献", "i_tech", guild.open.bind("tech"), "去科技树挑一项出力")

	var d: Dictionary = cfg.donate.get(selected, {})
	var able: int = mini(left, int(G.have(selected) / maxi(1, int(d.amount)))) if not d.is_empty() else 0
	times = clampi(times, 1, maxi(1, able))
	var foot := UI.foot(b, 252)
	var line_ := UI.row(foot, 16)
	line_.custom_minimum_size.y = 80
	var total := GuildLook.caption("", 28, GuildLook.IVORY)
	total.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_.add_child(total)
	var say := func(n: int):
		times = n
		total.text = "捐出 %s %s，预计得贡献 %s" % [UI.nm(selected), UI.num(int(d.amount) * n), UI.num(int(d.points) * n)] if not d.is_empty() else "没有可捐的资源"
	say.call(times)
	var step := GuildLook.stepper(line_, times, 1, maxi(1, able), say)
	step.size_flags_horizontal = Control.SIZE_SHRINK_END
	var submit := GuildLook.button("捐献", _submit, "btn_red", Vector2(0, 104), 44)
	submit.add_to_group("g_donate")
	submit.disabled = submitting or able <= 0
	foot.add_child(submit)

func _choose(kind: String) -> void:
	if submitting:
		return
	selected = kind
	times = 1
	UI.refresh_modal(true)

func _submit() -> void:
	if submitting or selected == "":
		return
	var kind := selected
	var d: Dictionary = cfg.donate.get(kind, {})
	var amount := int(d.get("amount", 0))
	if amount <= 0:
		return
	var allowed := mini(times, donations_left())
	if allowed <= 0 or G.have(selected) < amount:
		UI.toast("捐献次数或资源不足")
		return
	submitting = true
	var modal := UI.top_modal()
	var home = G.player.get("allianceId")
	var success := 0
	var gained := 0
	var reason := ""
	for i in allowed:
		if i > 0 and (UI.top_modal() != modal or G.player.get("allianceId") != home):
			reason = "已停止"
			break
		var result = await guild.request("alliance.donate", {"kind": kind})
		if result == null:
			reason = "服务器未接受本次捐献"
			break
		success += 1
		gained += int(result.get("points", 0))
		if i + 1 < allowed and G.have(kind) < amount:
			reason = "资源不足"
			break
	await guild.refresh()
	submitting = false
	if is_instance_valid(modal) and UI.top_modal() == modal:
		UI.refresh_modal(true)
	if success == allowed:
		UI.toast("已捐献 %d 次，共获得贡献 %s" % [success, UI.num(gained)])
	else:
		UI.toast("已成功 %d 次，%s" % [success, reason if reason != "" else "请稍后重试"])
