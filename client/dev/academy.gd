extends Node
## 书院之树走查：各枝、各态、学成点亮。不打进安装包。
var main
var out := ""
var n := 0

func _shot(name_: String, wait := 0.8) -> void:
	await get_tree().create_timer(wait).timeout
	RenderingServer.force_draw(false)
	n += 1
	get_viewport().get_texture().get_image().save_png("%s/%02d-%s.png" % [out, n, name_])
	print("SHOT ", name_)

## 催成一卷，直到入册。
func _learn(id: String) -> bool:
	if await G.req("tech.research", {"techId": id}) == null:
		return false
	return await _hurry()

func _hurry() -> bool:
	await get_tree().create_timer(0.4).timeout
	for j in G.player.queues:
		if j.kind == "research":
			await G.req("queue.speed", {"queueId": j.id, "items": {"writ8": 60}}, true)
			await G.sync()
	return true

func _ready() -> void:
	Sfx.guide = "--guide" in OS.get_cmdline_user_args()
	while not G.online or main.current != "city":
		await get_tree().create_timer(0.2).timeout
	var a = main.panels.academy
	if Sfx.guide:
		await _led()
		return
	await G.req("dev.skipChapter", {"chapter": 3})
	await G.req("dev.grant")
	UI.close_all()
	a.open()
	await _shot("open", 1.2)
	var go: Array = get_tree().get_nodes_in_group("g_tech").filter(func(b): return b.is_visible_in_tree())
	print("BUTTON ", go.map(func(b): return [b.text, b.disabled]))
	go[0].pressed.emit()
	await _shot("busy", 0.7)
	await _hurry()
	await _shot("light", 0.35)
	await _shot("lit", 0.2)
	await _shot("after", 1.2)
	for i in 14:
		await G.req("dev.skipChapter", {"chapter": 16}, true)
		await G.req("dev.grant", {}, true)
		await G.req("city.upgrade", {"building": "academy"}, true)
		for j in G.player.queues:
			if j.kind == "build":
				await G.req("queue.speed", {"queueId": j.id, "items": {"writ8": 60}}, true)
		await G.sync()
		await get_tree().create_timer(0.9).timeout
	print("ACADEMY ", G.player.buildings.academy)
	await get_tree().create_timer(3).timeout
	for id in [2, 3, 7, 8, 5, 10, 17, 12, 13, 6, 11]:
		await G.req("dev.grant", {}, true)
		await get_tree().create_timer(0.5).timeout
		print(id, " ", await _learn("tech%d" % id))
	await _shot("many", 2.5)
	await _learn("tech16")
	for i in 5:
		await _shot("flow%d" % i, 0.22)
	await get_tree().create_timer(1.6).timeout
	for k in a.BRANCHES:
		a._show(a._first(k[0]))
		await _shot("b-" + k[0])
		a.view.scroll_vertical = 99999
		await _shot("b-%s-end" % k[0], 0.3)
	for id in ["tech21", "tech48", "tech46", "tech25"]:
		a._show(id)
		await _shot("pick-" + id)
	await G.req("tech.research", {"techId": "tech15"})
	a._show("tech4")
	await _shot("other")
	a._show("tech15")
	await _shot("self")
	await _hurry()
	for i in 12:
		await _shot("glow%d" % i, 0.22)
		print("FILL ", a.veins.filter(func(v): return v.to == "tech15").map(func(v): return v.line.material.get_shader_parameter("fill")))
	a._raise()
	await _shot("raise")
	get_tree().quit()

## 照新手任务走到「研习」，看军师指在何处。
func _led() -> void:
	await G.req("dev.skipChapter", {"chapter": 3})
	await G.req("dev.grant")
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
		await get_tree().create_timer(1.0).timeout
		for j in G.player.queues:
			await G.req("queue.finish", {"queueId": j.id}, true)
		await G.sync()
		await G.req("quest.claim", {"id": q.id}, true)
	UI.close_all()
	print("QUEST ", G.quest().name)
	await main.goto_quest(G.quest())
	await _shot("led", 1.5)
	var g = main.find_children("*", "", true, false).filter(func(x): return x.get_script() != null and x.get_script().resource_path.ends_with("guide.gd"))
	print("TARGET ", g[0].target.text if g.size() and g[0].target != null else "none")
	get_tree().get_nodes_in_group("g_tech").filter(func(b): return b.is_visible_in_tree())[0].pressed.emit()
	await _shot("led-busy", 0.8)
	print("TARGET ", g[0].target.text if g[0].target != null else "none")
	await get_tree().create_timer(3).timeout
	await _shot("led-done")
	print("TARGET ", g[0].target.text if g[0].target != null else "none")
	get_tree().quit()
