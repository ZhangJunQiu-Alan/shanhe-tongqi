extends Node
## 加速令：营造、训练、疗伤、研习通用；余工不足五分钟者免费完工。
var main

func left(j: Dictionary) -> float:
	return maxf(float(j.end) - G.now(), 0)

func due(j: Dictionary) -> bool:
	return left(j) <= G.ms(G.cfg.rules.freeSeconds)

func title_of(j: Dictionary) -> String:
	match j.kind:
		"build": return "%s扩建" % G.get_cfg("buildings", j.target).name
		"train": return "训练 · %s ×%s" % [Corps.unit_name(j.target), UI.num(j.count)]
		"heal": return "治疗伤兵 ×%s" % UI.num(j.count)
		"corps": return "晋升 · %s ×%s" % [Corps.unit_name(j.target), UI.num(j.count)]
	return "研究 · %s" % G.get_cfg("techs", j.target).name

## 一行进度，右侧随余时长短换作「加速」或「完工」。
func line(parent: Node, j: Dictionary, prefix: String) -> Control:
	var r := UI.row(parent, 12)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(UI.countdown(j.start, j.end, prefix))
	var b := UI.button("加速", func():
		if left(j) <= 0:
			await G.sync()
		elif due(j):
			await G.req("queue.finish", {"queueId": j.id})
		else:
			open(j.id))
	b.custom_minimum_size = Vector2(124, 68)
	b.add_theme_font_size_override("font_size", 28)
	b.set_meta("job", j)
	b.add_to_group("g_finish")
	r.add_child(b)
	var t := Timer.new()
	t.wait_time = 0.5
	t.autostart = true
	b.add_child(t)
	var look := func():
		var now := due(j)
		b.text = "完工" if now else "加速"
		for k in ["normal", "hover"]:
			b.add_theme_stylebox_override(k, UI.skin("red" if now else "btn", 10))
	t.timeout.connect(look)
	look.call()
	return r

func open(id: String) -> void:
	var s := {}
	UI.modal("加速", func(b):
		var j := G.find(G.player.queues, id)
		if j.is_empty():
			UI.close_if.call_deferred(UI.top_modal())
			return
		b.add_child(UI.label(title_of(j), 36, UI.BRONZE))
		b.add_child(UI.countdown(j.start, j.end, "剩余 "))
		var writs: Array = G.cfg.rules.writs
		var sum := 0.0
		for w in writs:
			s[w.id] = clampi(int(s.get(w.id, 0)), 0, G.have(w.id))
			sum += s[w.id] * float(w.seconds)
		for w in writs:
			var r := UI.row(UI.card(b, UI.BRONZE if s[w.id] else UI.EDGE), 16)
			r.add_child(UI.icon(w.id, 92))
			var v := UI.col(r, 2)
			v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			v.add_child(UI.label(UI.nm(w.id), 32))
			v.add_child(UI.label("拥有 %d" % G.have(w.id), 28, UI.DIM))
			for d in [-1, 0, 1]:
				if d == 0:
					var n := UI.title(str(s[w.id]), 42, Color("f3dfae"))
					n.custom_minimum_size.x = 84
					n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					r.add_child(n)
					continue
				var k := UI.button("＋" if d > 0 else "－", func():
					s[w.id] += d
					UI.refresh_modal(true), false, s[w.id] + d >= 0 and s[w.id] + d <= G.have(w.id))
				k.custom_minimum_size.x = 92
				r.add_child(k)
		var rest := left(j) - G.ms(sum)
		UI.slot(UI.dock(b), 42).add_child(UI.label("共减 %s，%s" % [UI.duration(G.ms(sum)), "立即完成" if rest <= 0 else "剩余时间可免费完成" if rest <= G.ms(G.cfg.rules.freeSeconds) else "剩余 %s" % UI.duration(rest)], 30, UI.GREEN.lightened(0.2) if rest <= G.ms(G.cfg.rules.freeSeconds) else UI.TEXT, true))
		UI.share(UI.dock(b), [UI.button("一键选择", func():
			s.merge(plan(left(j)), true)
			UI.refresh_modal(true)), UI.button("使用", func():
			var modal := UI.top_modal()
			if modal.has_meta("speeding"):
				return
			modal.set_meta("speeding", true)
			var items := {}
			for w in writs:
				if s[w.id]:
					items[w.id] = int(s[w.id])
			var result = await G.req("queue.speed", {"queueId": id, "items": items})
			if is_instance_valid(modal):
				modal.remove_meta("speeding")
			if result == null:
				return
			for w in writs:
				s[w.id] = 0
			Sfx.play("build")
			var now := G.find(G.player.queues, id)
			if not now.is_empty() and due(now):
				if await G.req("queue.finish", {"queueId": id}) == null:
					return
			if is_instance_valid(modal) and UI.top_modal() == modal and G.find(G.player.queues, id).is_empty():
				UI.close_modal(), true, sum > 0)])
		b.add_child(UI.label("加速令可通过在线奖励、每日活跃、战役、外传及限时活动获取，赛季末清零。", 26, UI.DIM, true)), 0.72)

## 由大到小配齐，留给免费完工的五分钟不算在内；大令不够时以小令补足。
func plan(ms: float) -> Dictionary:
	var need := ms / G.ms(1) - float(G.cfg.rules.freeSeconds)
	var out := {}
	var list: Array = G.cfg.rules.writs.duplicate()
	list.reverse()
	for w in list:
		out[w.id] = clampi(floori(need / float(w.seconds)), 0, G.have(w.id))
		need -= out[w.id] * float(w.seconds)
	if need > 0:
		list.reverse()
		for w in list:
			if G.have(w.id) > out[w.id] and need <= float(w.seconds) * (G.have(w.id) - out[w.id]):
				out[w.id] += ceili(need / float(w.seconds))
				break
	return out

# ---- 在线礼 ----
func gift() -> Dictionary:
	var list: Array = G.cfg.daily.online
	var n := int(G.player.daily.get("gifts", 0))
	return list[n] if n < list.size() else {}

func gift_left() -> float:
	var x := gift()
	if x.is_empty():
		return 0
	var seen := float(G.player.get("seen", G.now()))
	return maxf((float(x.minutes) * 60 - float(G.player.daily.get("online", 0))) * 1000.0 - (G.now() - seen), 0)

func gifts() -> void:
	UI.modal("在线奖励", func(b):
		b.add_child(UI.label("每日在线达标即可领取，次日重置。", 30, UI.DIM, true))
		var n := int(G.player.daily.get("gifts", 0))
		var g := UI.grid(b, 3, 10)
		for i in G.cfg.daily.online.size():
			var x: Dictionary = G.cfg.daily.online[i]
			var c := UI.card(g, UI.BRONZE if i == n else UI.EDGE)
			c.add_child(UI.label("%d 分钟" % int(x.minutes), 32, UI.DIM if i < n else UI.BRONZE))
			c.add_child(UI.gains(x.rewards))
			if i < n:
				c.add_child(UI.label("已领", 28, UI.GREEN))
		if gift().is_empty():
			b.add_child(UI.label("今日已领完，明日再来。", 32, UI.BRONZE))
			return
		var wait := gift_left()
		if wait > 0:
			b.add_child(UI.countdown(G.now() - 1, G.now() + wait, "下一档 "))
		UI.dock(b).add_child(UI.button("领取", claim, true, wait <= 0)), 0.7)

func claim() -> void:
	var d = await G.req("online.claim")
	if d != null:
		UI.reward_toast(d.rewards)
