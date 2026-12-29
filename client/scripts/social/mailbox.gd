extends Node

var main
const TABS := [["all", "全部"], ["war", "战事"], ["scout", "侦察"], ["system", "系统"]]
const INTEL := ["大致兵力、是否有援军", "更准确的兵力、队伍数、城防和兵种占比", "准确兵力、各队武将和兵种", "武将等级和星级、兵种品阶、阵型及可掠物资", "战法、装备和援军名号"]

func scout_levels(b: Node) -> void:
	var levels: Array = G.cfg.logistics.scout.levels
	var level := int(G.player.buildings.drill)
	var tier := levels.filter(func(n): return level >= int(n)).size()
	b.add_child(UI.label("斥候等级 %d · 当前可见" % level, 31, UI.BRONZE))
	b.add_child(UI.label((", " if Lang.en else "、").join(INTEL.slice(0, tier).map(func(s): return Lang.say(s))), 28, UI.DIM, true))
	if tier < levels.size():
		b.add_child(UI.label("校场 %d 级解锁：%s" % [int(levels[tier]), Lang.say(INTEL[tier])], 28, UI.TEXT, true))
	b.add_child(UI.label("目标城墙高出 %d 级或更多时，侦察降一档。遮烟幕会挡住侦察。" % int(G.cfg.logistics.scout.wallGap), 28, UI.DIM, true))

func open() -> void:
	var s := {"kind": "all", "next": null, "busy": false, "epoch": 0}
	var page := UI.page("邮件", "p_letter", func(b: VBoxContainer):
		s.epoch += 1
		s.next = null
		UI.tabs(b, TABS, s.kind, func(k): s.kind = k)
		UI.share(UI.dock(b), [
			UI.button("删除已读", func(): await _change(b, "mail.deleteRead")),
			UI.button("一键领取", func(): await _change(b, "mail.claimAll"), true)
		])
		var rows := UI.col(b, 6)
		_load(s, rows, true)
		var bar: VScrollBar = b.get_parent().get_v_scroll_bar()
		var bottom := func(_v: float):
			if is_instance_valid(rows) and not rows.is_queued_for_deletion() and s.next != null and not s.busy and bar.value >= bar.max_value - bar.page - 80:
				_load(s, rows, false)
		bar.value_changed.connect(bottom)
		rows.tree_exiting.connect(func(): bar.value_changed.disconnect(bottom)), 0.13)
	var hear := func(kind: String, _data):
		if kind == "mail.new" and UI.top_modal() == page:
			UI.refresh_modal.call_deferred(true)
	G.pushed.connect(hear)
	page.tree_exiting.connect(func(): G.pushed.disconnect(hear))

func _load(s: Dictionary, rows: VBoxContainer, first: bool) -> void:
	var epoch: int = s.epoch
	var args := {"kind": s.kind}
	if not first:
		args.before = s.next
	s.busy = true
	var wait := UI.label("正在加载邮件", 28, UI.DIM)
	rows.add_child(wait)
	var d = await G.req("mail.list", args)
	if not is_instance_valid(rows) or rows.is_queued_for_deletion() or epoch != s.epoch:
		return
	wait.queue_free()
	s.busy = false
	if d == null:
		var retry := UI.button("重试", func(): _load(s, rows, first))
		retry.pressed.connect(retry.queue_free)
		rows.add_child(retry)
		return
	if d.reset:
		UI.refresh_modal(true)
		return
	s.next = d.next
	if first and not d.reserve.is_empty():
		rows.add_child(UI.label("邮箱已满时转存的附件，可用一键领取。", 28, UI.BRONZE, true))
		rows.add_child(UI.amounts(d.reserve))
	if first and d.mails.is_empty():
		UI.empty(rows, "res://art/techs/letter.png", "暂无来信")
	for m in d.mails:
		var entry := UI.button("", func(): await _read(rows, m.id))
		entry.custom_minimum_size.y = 116
		rows.add_child(entry)
		var inset := MarginContainer.new()
		entry.add_child(inset)
		inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for side in ["left", "top", "right", "bottom"]:
			inset.add_theme_constant_override("margin_" + side, 14)
		var h := UI.row(inset, 14)
		var letter := UI.art("res://art/techs/letter.png", 74)
		letter.modulate.a = 0.5 if m.read else 1.0
		h.add_child(letter)
		var v := UI.col(h, 1)
		UI.wide(v)
		v.add_child(UI.label(m.title, 34, UI.TEXT if m.read else UI.BRONZE, true))
		v.add_child(UI.label(main.panels._when(m.at), 27, UI.DIM))
		if m.attachment:
			var tag := "侦察报告" if m.hasReport else "有附件" if m.pending else "已领取"
			h.add_child(UI.label(tag, 27, UI.BRONZE if m.pending or m.hasReport else UI.DIM))
		for node in [inset, h, letter, v]:
			node.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _read(rows: Node, id: String) -> void:
	var parent := UI.top_modal()
	var d = await G.req("mail.read", {"mailId": id})
	if d == null or not is_instance_valid(rows) or rows.is_queued_for_deletion() or UI.top_modal() != parent:
		return
	if d.mail.has("payload"):
		report(d.mail.payload, id)
		return
	var m: Dictionary = d.mail
	UI.page(m.title, "p_letter", func(b: VBoxContainer):
		b.add_child(UI.label(main.panels._when(m.at), 28, UI.BRONZE))
		b.add_child(UI.label(m.text, 34, UI.TEXT, true))
		if m.has("invite"):
			var available: bool = G.player.allianceId == null and G.now() < float(m.invite.until)
			UI.dock(b).add_child(UI.button("接受邀请", func():
				if await G.req("alliance.accept", {"allianceId": m.invite.allianceId}) != null:
					UI.close_all()
					UI.toast("已加入同盟"), true, available))
		if not m.rewards.is_empty() and not m.claimed:
			b.add_child(UI.amounts(m.rewards))
			UI.dock(b).add_child(UI.button("领取附件", func():
				var page := UI.top_modal()
				var got = await G.req("mail.claim", {"mailId": m.id})
				if got != null and UI.top_modal() == page:
					m.merge(got.mail, true)
					_claim_feedback(got)
					UI.refresh_modal(true), true))
		elif m.get("attached", false) or not m.rewards.is_empty():
			b.add_child(UI.label("附件已领取", 28, UI.DIM)), 0.17)

func _change(b: Node, type: String) -> void:
	var page := UI.top_modal()
	var d = await G.req(type)
	if d == null or not is_instance_valid(b) or UI.top_modal() != page:
		return
	if type == "mail.claimAll":
		_claim_feedback(d)
	UI.refresh_modal(true)

func _claim_feedback(d: Dictionary) -> void:
	if not d.rewards.is_empty():
		UI.reward_toast(d.rewards)
	if d.left:
		UI.toast("仓库空间不足，剩余物资仍可领取。")
	elif d.rewards.is_empty():
		UI.toast("暂无可领取附件")

func report(r: Dictionary, id := "") -> void:
	var page := UI.page("侦察报告", "p_letter", func(b: VBoxContainer):
		_report_body(b, r, id), 0.12)
	var roll := UI.button("斥候归来 · 点击跳过", func(): pass, true)
	page.add_child(roll)
	roll.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	roll.offset_left = -260
	roll.offset_right = 260
	roll.offset_top = -58
	roll.offset_bottom = 58
	roll.pivot_offset.y = 58
	roll.pressed.connect(roll.queue_free)
	var tween := roll.create_tween()
	tween.tween_property(roll, "scale:y", 1.0, 0.22).from(0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.24)
	tween.tween_property(roll, "modulate:a", 0.0, 0.16)
	tween.tween_callback(roll.queue_free)

func _report_body(b: Node, r: Dictionary, id: String) -> void:
	b.add_child(UI.title(r.target, 50, UI.BRONZE))
	b.add_child(UI.label("地点 %s  %s" % [G.xy(r.q, r.r), main.panels._when(r.at)], 28, UI.DIM))
	b.add_child(UI.label("归属：%s" % (r.owner if r.owner != null else "无归属"), 30, UI.TEXT, true))
	var acts := [UI.button("前往", func(): await main.visit(r, false), false, G.map_open()),
		UI.button("出征", func(): await main.visit(r), true, G.map_open())]
	if id != "":
		acts.push_front(UI.button("分享给同盟", func():
			if await G.req("chat.send", {"channel": "alliance", "text": "查看侦察报告", "link": {"kind": "scout", "id": id}}) != null:
				UI.toast("已发送"), false, G.player.allianceId != null))
	UI.share(UI.dock(b), acts, 8)
	if r.has("blocked"):
		b.add_child(UI.label("目标开启了遮烟幕，本次没有获得情报。" if r.blocked == "veil" else "目标开启了免战牌，本次没有获得情报。", 32, UI.DIM, true))
		return
	var tier := int(r.tier)
	var hidden: bool = r.kind in ["home", "hold"] or r.owner != null
	if hidden:
		b.add_child(UI.title("守军一览", 38))
		if r.has("strength"):
			var count = r.strength
			b.add_child(UI.label("兵力 %s" % ("%s–%s" % [UI.num(count[0]), UI.num(count[1])] if count is Array else UI.num(count)), 32))
			b.add_child(UI.label("有援军" if r.reinforced else "无援军", 28, UI.DIM))
		else:
			b.add_child(UI.label("目标城墙过高，本次没有获得驻军情报。", 28, UI.DIM, true))
		if r.has("teamCount"):
			b.add_child(UI.label("守军 %d 队" % int(r.teamCount), 30))
			var parts := UI.row(b, 12)
			for troop in G.cfg.troops.filter(func(x): return int(r.composition.get(x.id, 0)) > 0):
				var h := UI.row(parts, 4)
				h.add_child(UI.icon(troop.id, 36))
				h.add_child(UI.label("%d%%" % int(r.composition.get(troop.id, 0)), 28))
		else:
			_locked(b, "队伍数、兵种占比", 2)
		if r.has("teams"):
			for i in r.teams.size():
				_team(b, r.teams[i], i)
		else:
			_locked(b, "武将、兵种、准确兵力", 3)
		if tier < 4:
			_locked(b, "武将等级、星级、兵种等级、阵型", 4)
		if tier < 5:
			_locked(b, "战法、装备和援军名号", 5)
	if r.has("wall"):
		b.add_child(UI.label("城防 %s / %s" % [UI.num(r.wall.hp), UI.num(r.wall.max)], 32, UI.BRONZE))
		b.add_child(UI.bar(float(r.wall.hp), float(r.wall.max)))
		if r.wall.has("defense"):
			b.add_child(UI.label("城防加成 %d%%" % int(r.wall.defense), 28, UI.DIM))
	elif r.kind in ["home", "hold"]:
		_locked(b, "城防", 2)
	if r.has("loot"):
		b.add_child(UI.label("可掠物资", 32, UI.BRONZE))
		b.add_child(UI.amounts(r.loot))
	elif r.kind == "home":
		_locked(b, "可掠物资", 4)
	if r.has("publicTeams"):
		b.add_child(UI.title("公开守军", 38))
		for i in r.publicTeams.size():
			_team(b, r.publicTeams[i], i)
	elif not hidden:
		b.add_child(UI.label("暂无守军", 30, UI.DIM))
	if not r.has("odds"):
		_locked(b, "胜算估计", 2)
	elif not r.odds.is_empty():
		b.add_child(UI.title("各队胜算", 38))
		b.add_child(UI.label("与最强守军相比 · %s的侦察" % r.by, 28, UI.DIM, true))
		for x in r.odds:
			var h := UI.row(b)
			h.add_child(UI.label("第%s队" % x.teamId, 30))
			h.add_child(Power.chip(x.power, 30))
			if x.verdict != null:
				h.add_child(Power.stamp(x.verdict, 30))
			else:
				h.add_child(UI.label("兵力不足", 30, UI.DIM))

func _locked(b: Node, label_: String, tier: int) -> void:
	b.add_child(UI.label("%s ？ · 校场 %d 级可见" % [Lang.say(label_), int(G.cfg.logistics.scout.levels[tier - 1])], 28, UI.DIM, true))

func _team(b: Node, team: Dictionary, i: int) -> void:
	var head := UI.row(b)
	head.add_child(UI.label("第%d队" % (i + 1), 32, UI.BRONZE))
	if team.has("owner"):
		head.add_child(UI.label("援军：%s" % team.owner, 28, UI.DIM))
	if team.has("formation"):
		head.add_child(UI.label(G.get_cfg("formations", team.formation).name, 28, UI.DIM))
	for u in team.units:
		var row := UI.row(b, 14)
		row.add_child(UI.face(u.heroId, Vector2(94, 104)))
		var v := UI.col(row, 2)
		UI.wide(v)
		var h := UI.row(v, 8)
		h.add_child(UI.icon(u.troop, 38))
		h.add_child(UI.label("%s  ·  %s  ·  %s" % [G.get_cfg("heroes", u.heroId).name, G.get_cfg("troops", u.troop).name, UI.num(u.troops)], 30, UI.TEXT, true))
		if u.has("rank"):
			v.add_child(UI.label("%d 级  ·  %d 星  ·  %s" % [int(u.level), int(u.stars), Corps.title(u.troop, int(u.rank))], 28, UI.DIM))
		if u.has("skills"):
			var names: Array = u.skills.map(func(x): return Lang.say("%s %d 级" % [G.get_cfg("tactics", x.id).name, int(x.level)]))
			v.add_child(UI.label("战法：%s" % " · ".join(names), 28, UI.DIM, true))
			var gear: Array = u.gear.filter(func(x): return x != null).map(func(x): return "%s +%d" % [Lang.say(G.get_cfg("equipment", x.recipeId).name), int(x.level)])
			v.add_child(UI.label("装备：%s" % (" · ".join(gear) if not gear.is_empty() else Lang.say("无")), 28, UI.DIM, true))
