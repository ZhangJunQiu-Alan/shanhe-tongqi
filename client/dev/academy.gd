extends "res://dev/tour.gd"
## 书院之树走查：各枝、各态、学成点亮。不打进安装包。

## 催成一卷，直到入册。
func _learn(id: String) -> bool:
	if await G.req("tech.research", {"techId": id}) == null:
		return false
	return await _hurry()

func _hurry() -> bool:
	await wait(0.4)
	for j in G.player.queues:
		if j.kind == "research":
			await G.req("queue.speed", {"queueId": j.id, "items": {"writ8": 60}}, true)
			await G.sync()
	return true

func _ready() -> void:
	numbered = true
	delay = 0.8
	await ready_up(0.0, "city", has("guide"))
	var a = main.panels.academy
	if Sfx.guide:
		await _led()
		return
	await rich(3)
	UI.close_all()
	a.open()
	await shot("open", 1.2)
	var go: Array = get_tree().get_nodes_in_group("g_tech").filter(func(b): return b.is_visible_in_tree())
	print("BUTTON ", go.map(func(b): return [b.text, b.disabled]))
	go[0].pressed.emit()
	await shot("busy", 0.7)
	await _hurry()
	await shot("light", 0.35)
	await shot("lit", 0.2)
	await shot("after", 1.2)
	for i in 14:
		await G.req("dev.skipChapter", {"chapter": 16}, true)
		await G.req("dev.grant", {}, true)
		await G.req("city.upgrade", {"building": "academy"}, true)
		for j in G.player.queues:
			if j.kind == "build":
				await G.req("queue.speed", {"queueId": j.id, "items": {"writ8": 60}}, true)
		await G.sync()
		await wait(0.9)
	print("ACADEMY ", G.player.buildings.academy)
	await wait(3)
	for id in [2, 3, 7, 8, 5, 10, 17, 12, 13, 6, 11]:
		await G.req("dev.grant", {}, true)
		await wait(0.5)
		print(id, " ", await _learn("tech%d" % id))
	await shot("many", 2.5)
	await _learn("tech16")
	for i in 5:
		await shot("flow%d" % i, 0.22)
	await wait(1.6)
	for k in a.BRANCHES:
		a._show(a._first(k[0]))
		await shot("b-" + k[0])
		a.view.scroll_vertical = 99999
		await shot("b-%s-end" % k[0], 0.3)
	for id in ["tech21", "tech48", "tech46", "tech25"]:
		a._show(id)
		await shot("pick-" + id)
	await G.req("tech.research", {"techId": "tech15"})
	a._show("tech4")
	await shot("other")
	a._show("tech15")
	await shot("self")
	await _hurry()
	for i in 12:
		await shot("glow%d" % i, 0.22)
		print("FILL ", a.veins.filter(func(v): return v.to == "tech15").map(func(v): return v.line.material.get_shader_parameter("fill")))
	a._raise()
	await shot("raise")
	get_tree().quit()

## 照新手任务走到「研习」，看军师指在何处。
func _led() -> void:
	await rich(3)
	for k in 40:
		var q := G.quest()
		if q.metric == "research":
			break
		match q.metric:
			"join": await G.req("alliance.create", {"name": "盟%d" % (randi() % 9999)}, true)
			"train": await G.req("troop.train", {"troop": "bow", "count": int(q.target)}, true)
			_:
				if G.player.buildings.has(q.metric):
					await G.req("city.upgrade", {"building": q.metric}, true)
		await wait(1.0)
		for j in G.player.queues:
			await G.req("queue.finish", {"queueId": j.id}, true)
		await G.sync()
		await G.req("quest.claim", {"id": q.id}, true)
	UI.close_all()
	print("QUEST ", G.quest().name)
	await main.goto_quest(G.quest())
	await shot("led", 1.5)
	var g = main.find_children("*", "", true, false).filter(func(x): return x.get_script() != null and x.get_script().resource_path.ends_with("guide.gd"))
	print("TARGET ", g[0].target.text if g.size() and g[0].target != null else "none")
	get_tree().get_nodes_in_group("g_tech").filter(func(b): return b.is_visible_in_tree())[0].pressed.emit()
	await shot("led-busy", 0.8)
	print("TARGET ", g[0].target.text if g[0].target != null else "none")
	await wait(3)
	await shot("led-done")
	print("TARGET ", g[0].target.text if g[0].target != null else "none")
	get_tree().quit()
