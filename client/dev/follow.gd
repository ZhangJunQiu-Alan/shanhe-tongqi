extends Node
## 只按军师指引点按，从新号一路走下去；卡住即报告。不打进安装包。
var main
var out := ""
var n := 0

func _ready() -> void:
	while not G.online or main.current == "":
		await get_tree().create_timer(0.2).timeout
	var guide
	for c in main.get_children():
		if c.get("LINES") != null:
			guide = c
	if "--from5" in OS.get_cmdline_user_args():
		await G.req("dev.skipChapter", {"chapter": 4})
		await G.req("dev.grant")
		main.panels.team("1")
		await G.save_team("1", main.panels._best("1", int(G.effect("drill").command)), "wedge")
		UI.close_all()
	var stuck := 0
	var last := ""
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < 100000:
		await get_tree().create_timer(0.35).timeout
		var q := G.quest()
		if not guide.LINES.has(q.get("id", "")):
			# 无引导的任务：直接推进，继续验证后面的
			if q.is_empty() or int(q.chapter) > 5:
				break
			UI.close_all()
			if G.player.buildings.has(q.metric):
				await G.req("dev.grant", {}, true)
				if G.player.queues.filter(func(j): return j.kind == "build").is_empty() and G.quest_value(q) < int(q.target):
					await G.req("city.upgrade", {"building": q.metric}, true)
			if G.quest_value(q) >= int(q.target):
				await G.req("quest.claim", {"questId": q.id}, true)
			continue
		if guide.speaking and guide.target != null:
			await get_tree().create_timer(0.5).timeout
			RenderingServer.force_draw(false)
			n += 1
			get_viewport().get_texture().get_image().save_png("%s/%02d-%s.png" % [out, n, q.id])
			guide._hush()
			stuck = 0
		if main.current == "world" and main.screen.get("marches") != null and main.screen.marches.size() and not UI.has_modal():
			RenderingServer.force_draw(false)
			get_viewport().get_texture().get_image().save_png("%s/90-march%d.png" % [out, Time.get_ticks_msec() % 4])
		var b = guide.target
		if guide.said != q.id and is_instance_valid(b) and not UI.has_modal():
			continue
		if not is_instance_valid(b):
			stuck += 1
			for c in main.get_children():
				if c is Story:
					c._end()
				if c.get("skipping") != null:
					c.skipping = true
				if c.get("results") != null:
					c._skip = true
			if stuck > 24:
				print("STUCK ", q.id, " screen=", main.current, " modal=", UI.has_modal())
				RenderingServer.force_draw(false)
				get_viewport().get_texture().get_image().save_png("%s/99-stuck.png" % out)
				break
			continue
		var what: String = q.id + " " + (b.text.replace("\n", "/") if b is Button else str(b))
		if what != last:
			print("SHOT ", what)
			stuck = 0
		else:
			stuck += 1
			if stuck > 12:
				print("STUCK-LOOP ", what)
				RenderingServer.force_draw(false)
				get_viewport().get_texture().get_image().save_png("%s/99-stuck.png" % out)
				break
		last = what
		b.pressed.emit()
	print("DONE ", G.quest().get("id", "-"))
	get_tree().quit()
