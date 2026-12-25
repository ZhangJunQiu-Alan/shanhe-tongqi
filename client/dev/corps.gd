extends "res://dev/tour.gd"
## 四营走查：城中圆牌、训练、晋升、队列、伤兵、委任、编队选兵种、战报。不打进安装包。
func ask(type: String, d := {}):
	await wait(0.09)
	return await G.req(type, d, true)

func _press(text: String) -> bool:
	for b in get_tree().root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and not b.is_queued_for_deletion() and b.text.begins_with(Lang.say(text)):
			b.pressed.emit()
			print("TAP ", text)
			return true
	print("MISSING ", text)
	return false

func _raise(id: String, to: int) -> void:
	while int(G.player.buildings[id]) < to:
		for i in 5:
			await ask("dev.grant", {})
		if await ask("city.upgrade", {"building": id}) == null:
			print("STUCK ", id, " ", G.player.buildings[id])
			return
		for j in G.player.queues.duplicate():
			if j.kind == "build":
				await ask("queue.speed", {"queueId": j.id, "items": {"writ8": 60}})
		await G.sync()

func _ready() -> void:
	numbered = true
	delay = 0.8
	await ready_up(0.0, "city")
	var p: Node = main.panels
	await rich(5)
	UI.close_all()
	await main.go("city")
	if arg("part") == "b":
		await _second(p)
		return
	main.screen._tap("barracks")
	await shot("圆牌", 1.0)
	p.barracks()
	await shot("初开", 1.2)
	_press("训练\n")
	await shot("训练中", 1.0)
	p.barracks("", "queue")
	await shot("初期队列")
	UI.close_all()
	await rich(12, 6)
	UI.close_all()
	for x in ["barracks", "stable", "range", "workshop", "levy", "clinic"]:
		await _raise(x, 10)
	await ask("dev.troops", {"tier": 1, "count": 400})
	await ask("dev.troops", {"tier": 2, "count": 100})
	await G.sync()
	main.screen._tap("stable")
	await shot("城景", 1.0)
	p.barracks("horse")
	await shot("骑兵营", 1.0)
	p.barracks("catapult")
	await shot("战车工坊", 1.0)
	p.barracks("horse", "promote")
	await shot("晋升", 1.0)
	_press("晋升\n")
	await shot("晋升中", 1.0)
	for x in ["shield2", "bow2", "ram2"]:
		await ask("troop.train", {"unit": x, "count": 300})
	p.barracks("", "queue")
	await shot("队列", 1.0)
	UI.close_all()
	p.corps.about("stable")
	await shot("详情", 1.0)
	UI.close_all()
	p.build.post("range")
	await shot("委任", 1.0)
	_press("一键委任")
	await wait(0.8)
	UI.close_all()
	p.barracks("bow")
	await shot("已委任", 1.0)
	_press("立即完成")
	await shot("立即完成", 0.6)
	UI.close_all()
	p.building("levy")
	await shot("征兵处", 0.8)
	UI.close_all()
	p.building("range")
	await shot("弓兵营", 0.8)
	UI.close_all()
	p.academy.open("tech49")
	await shot("练兵科技", 1.2)
	UI.close_all()
	print("DONE")
	get_tree().quit()

## 编队、战报、伤兵与回放
func _second(p: Node) -> void:
	await rich(12, 6)
	UI.close_all()
	await _raise("clinic", 5)
	for t in [1, 3]:
		await ask("dev.troops", {"tier": t, "count": 5000})
	for i in 3:
		await G.req("recruit.draw", {"count": 10}, true)
	await G.sync()
	var ids := G.sorted_heroes().filter(func(h): return h not in G.player.stations.values()).slice(0, 12)
	ids = main.panels.squads._best("1", int(G.effect("drill").command))
	await G.save_team("1", ids, "wedge", ["horse", "crossbow", "catapult"])
	print("TEAM ", G.player.teams["1"].arms, G.player.teams["1"].mix)
	p.team("1")
	await shot("编队", 1.0)
	p.squads._choose_arm("1", {"ids": ids, "a": {}}, 0)
	await shot("选兵种", 1.0)
	UI.close_all()
	await main.go("heroes")
	main.screen.show_teams()
	await shot("队伍")
	UI.close_all()
	p.hero(ids[0])
	await shot("武将", 1.0)
	UI.close_all()
	for i in 3:
		var d = await G.req("campaign.fight", {"teamId": "1", "stageId": "stage%d" % (i + 1)})
		if d != null:
			print("SIDES ", d.report.sides.map(func(s): return s.map(func(u): return [u.troop, u.rank])), d.report.result)
	p.reports()
	await shot("战报", 1.0)
	UI.close_all()
	p.barracks("", "heal")
	await shot("伤兵", 1.0)
	UI.close_all()
	p.pick_team("点将", func(_t): pass, {}, int(Power.best().n * 2.5), false, 6)
	await shot("指路", 1.0)
	UI.close_all()
	p.play((await G.req("report.get", {"reportId": G.player.reports[0].id})).report)
	await shot("回放", 3.0)
	await shot("回放二", 2.5)
	print("DONE")
	get_tree().quit()
