extends "page.gd"

var helped := {}
var _helping := false

func is_helped(q: Dictionary) -> bool:
	return helped.has(q.queueId) or q.get("helped", false)

func available(q: Dictionary) -> bool:
	return guild.can("help") and q.playerId != G.player.id and not is_helped(q) and not q.get("full", false) and q.end > G.now()

## 自己这条队列还可以求助：在盟、未求助过、且所余工期不能免费了结。
func askable(j: Dictionary) -> bool:
	return G.player.get("allianceId") != null and j.get("asked", true) == false and j.kind in ["build", "research", "corps"] and not guild.main.panels.haste.due(j)

var _asking := {}

func ask(j: Dictionary) -> bool:
	if _asking.has(j.id):
		return false
	_asking[j.id] = true
	var d = await guild.request("alliance.ask", {"queueId": j.id})
	_asking.erase(j.id)
	if d != null:
		Sfx.play("tap")
		UI.toast("已向盟友求助")
	return d != null

func ready_count() -> int:
	return guild.info.get("requests", []).filter(available).size() if G.player.get("allianceId") != null else 0

## 某位盟友的求助有了变化：只换他的几条。
func receive(d: Dictionary) -> void:
	if guild.info.is_empty():
		return
	var old: Array = guild.info.get("requests", [])
	var known := {}
	for q in old:
		if is_helped(q):
			known[q.queueId] = true
	var rows: Array = old.filter(func(q): return q.playerId != d.playerId)
	for q in d.requests:
		q.helped = known.has(q.queueId) or d.by == G.player.id and d.playerId != d.by
		rows.append(q)
	guild.info.requests = rows

## 一键帮完，不必开页面。返回帮了几项；断线为 -1。
func assist() -> int:
	if _helping:
		return 0
	_helping = true
	var id = G.player.allianceId
	var d = await guild.request("alliance.helpAll")
	_helping = false
	if d == null:
		return -1
	if G.player.get("allianceId") == id and not guild.info.is_empty():
		guild.info.requests = d.requests
	UI.toast("已帮助盟友 %d 项" % int(d.count) if int(d.count) > 0 else "求助已完成或次数已满")
	return int(d.count)

func open() -> void:
	page("同盟互助", build, true)

func build(b: Node) -> void:
	var requests: Array = guild.info.get("requests", []).filter(func(q): return q.end > G.now())
	for id in helped.keys():
		if not requests.any(func(q): return q.queueId == id):
			helped.erase(id)
	var can_help := requests.filter(available)
	var stats := UI.row(GuildLook.card(b, 24, 14), 16)
	stats.add_child(GuildLook.icon("i_help", 96, "助"))
	stats.add_child(UI.wide(GuildLook.number(line("", GuildLook.GOLD, 32), can_help.size(), "guild.help.ready", "可帮助 ")))
	if G.player.get("daily", {}).has("help"):
		stats.add_child(GuildLook.number(GuildLook.caption("", 29, GuildLook.MUTED), int(G.player.daily.help), "guild.help.today", "今日已助 "))
	if not guild.can("help"):
		b.add_child(GuildLook.note("暂无互助权限"))
	var idle: Array = G.player.get("queues", []).filter(askable)
	for j in idle:
		_mine(b, j)
	if requests.is_empty() and idle.is_empty():
		GuildLook.empty(b, "暂无互助请求", "i_help", "建造或研究时可向盟友求助")
	var modal := UI.modal_of(b)
	if can_help.size() > 1 or modal.has_meta("foot"):
		var footer := UI.foot(b, 136)
		footer.get_parent().visible = can_help.size() > 1
		if can_help.size() > 1:
			var all := GuildLook.button("全部帮助", _help.bind(can_help, modal), "btn_red", Vector2(0, 88), 36)
			all.disabled = _helping
			footer.add_child(all)
	for mine in [false, true]:
		for q in requests:
			if (q.playerId == G.player.id) == mine:
				_request(b, q, can_help.size() > 1, modal)

## 自己未求助的工程，在此也可求助。
func _mine(parent: Node, j: Dictionary) -> void:
	var row := UI.row(GuildLook.card(parent, 24, 18, "card", 8), 16)
	var details := UI.col(row, 6)
	details.add_child(line("我的工程", GuildLook.GOLD, 32))
	details.add_child(line(_request_text(j), GuildLook.IVORY, 30))
	details.add_child(GuildLook.caption("尚未求助", 27, GuildLook.MUTED))
	var modal := UI.modal_of(parent)
	var go := GuildLook.button("求助", func():
		if await ask(j):
			await guild.refresh()
			if is_instance_valid(modal) and UI.top_modal() == modal:
				UI.refresh_modal(true), "btn_dark", Vector2(176, 88), 32)
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(go)

func _request(parent: Node, q: Dictionary, many: bool, modal: Control) -> void:
	var card := GuildLook.card(parent, 24, 18, "card", 8)
	var row := UI.row(card, 16)
	var details := UI.col(row, 6)
	var mine: bool = q.playerId == G.player.id
	details.add_child(line("我的请求" if mine else guild.who(q.playerId), GuildLook.GOLD, 32))
	details.add_child(line(_request_text(q), GuildLook.IVORY, 30))
	var job: Dictionary = G.find(G.player.get("queues", []), q.queueId) if mine else {}
	var start := float(q.get("start", job.get("start", 0)))
	var end := float(q.end)
	var clock := GuildLook.caption("", 27, GuildLook.MUTED)
	details.add_child(clock)
	var progress: ProgressBar
	if start > 0 and end > start:
		progress = GuildLook.sheen(GuildLook.progress(clampf((G.now() - start) / (end - start), 0, 1), 1, 16, "guild.help." + str(q.queueId)))
		details.add_child(progress)
	var tick := func():
		var remaining := end - G.now()
		clock.text = "剩余 " + UI.duration(remaining) if remaining > 0 else "已完成"
		if is_instance_valid(progress):
			progress.value = clampf((G.now() - start) / (end - start), 0, 1)
		return remaining > 0
	clock.text = "剩余 " + UI.duration(end - G.now())
	var timer := Timer.new()
	timer.wait_time = 1
	timer.autostart = true
	card.add_child(timer)
	timer.timeout.connect(func():
		if UI.top_modal() == modal and card.is_visible_in_tree() and not tick.call():
			timer.stop()
			UI.refresh_modal())
	var ready := available(q)
	var status := "我的请求" if mine else "已帮助" if is_helped(q) else "已满" if q.get("full", false) else "帮助" if guild.can("help") else "无权限"
	if mine:
		status = "求助中"
	var help := GuildLook.button(status, _help.bind([q], modal), "btn_red" if ready and not many else "btn_dark", Vector2(176, 88), 32)
	help.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	help.disabled = not ready or _helping
	row.add_child(help)

func _help(requests: Array, modal: Control) -> void:
	if _helping:
		return
	if requests.size() > 1:
		if await assist() < 0 and not G.online:
			UI.toast("网络已断开，请稍后重试")
		await guild.refresh()
		if is_instance_valid(modal) and UI.top_modal() == modal:
			UI.refresh_modal(true)
		return
	_helping = true
	var done := 0
	for q in requests:
		if not is_instance_valid(modal) or UI.top_modal() != modal:
			break
		if not available(q):
			continue
		# 单条被拒（刚好完工或次数已满）不碍其余；断线才停
		if await guild.request("alliance.help", {"playerId": q.playerId, "queueId": q.queueId}, true) != null:
			helped[q.queueId] = true
			done += 1
		elif not G.online:
			break
	if done > 0:
		UI.toast("已帮助 %d 项" % done)
	else:
		UI.toast("求助已完成或次数已满" if G.online else "网络已断开，请稍后重试")
	await guild.refresh()
	_helping = false
	if is_instance_valid(modal) and UI.top_modal() == modal:
		UI.refresh_modal(true)

func _request_text(q: Dictionary) -> String:
	match q.kind:
		"corps":
			return "晋升「%s」" % Corps.unit_name(q.target)
		"train":
			return "训练「%s」" % Corps.unit_name(q.target)
		"research":
			return "研究「%s」" % str(G.get_cfg("techs", q.target).get("name", "科技"))
		_:
			return "建造「%s」" % str(G.get_cfg("buildings", q.target).get("name", "建筑"))
