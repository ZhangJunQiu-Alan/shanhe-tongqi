extends "res://dev/tour.gd"
## 兵种进阶走查：谱系树、进阶、另开一支、编队选支、出战与战报。不打进安装包。
var c

## 服务器每秒只收十余条，走查时放慢些。
func ask(type: String, d := {}):
	await wait(0.09)
	return await G.req(type, d, true)

func _hurry(kind: String) -> void:
	for j in G.player.queues.duplicate():
		if j.kind == kind:
			await ask("queue.speed", {"queueId": j.id, "items": {"writ8": 60}})
	await G.sync()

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
		await _hurry("build")

func _learn(id: String) -> void:
	if id in G.player.techs:
		return
	for x in G.get_cfg("techs", id).needs:
		await _learn(x)
	for i in 3:
		await ask("dev.grant", {})
	await ask("tech.research", {"techId": id})
	await _hurry("research")

func _up(troop: String, to: int, branch := "a") -> void:
	while int(Corps.of(troop).rank) < to:
		for i in 6:
			await ask("dev.grant", {})
		var d := {"troop": troop}
		if int(Corps.of(troop).rank) == 4:
			d.branch = branch
		if await G.req("corps.promote", d) == null:
			print("STUCK ", troop, " ", Corps.of(troop))
			return
		await _hurry("corps")

func _ready() -> void:
	numbered = true
	delay = 0.8
	await ready_up(0.0, "city")
	c = main.panels.corps
	await rich(5)
	UI.close_all()
	await main.go("city")
	main.panels.barracks()
	await shot("初开", 1.4)
	_press("征 100")
	await shot("征兵中")
	await _hurry("train")
	c.nodes["shield2"].pressed.emit()
	await shot("欠门槛")
	await _raise("barracks", 6)
	await main.goto_quest({"metric": "corps"})
	await shot("可进", 1.4)
	_press("进阶")
	for b in c.dock.find_children("*", "Button", true, false):
		if b.text == Lang.say("进阶") and b.custom_minimum_size.x > 200:
			b.pressed.emit()
	await shot("操练中", 1.0)
	await _hurry("corps")
	await shot("既成", 0.5)
	UI.close_all()
	await rich(16)
	for x in ["store", "wall", "academy", "barracks", "drill"]:
		await _raise(x, 16)
	for l in G.cfg.corps.lines:
		for s in l.steps:
			if s.tech != null:
				await _learn(s.tech)
	print("TECHS ", G.player.techs.size(), " ", G.player.buildings)
	await _up("shield", 8, "a")
	await _up("horse", 6, "b")
	await _up("spear", 4)
	await _up("bow", 2)
	c.line = "horse"
	c.open()
	await shot("四系", 1.4)
	c.nodes["horse5a"].pressed.emit()
	c._reach()
	await shot("另开", 1.0)
	_press("解锁该分支")
	await shot("另开中", 1.0)
	await _hurry("corps")
	await shot("两支俱开", 0.6)
	await wait(2.0)
	c.nodes["spear5b"].pressed.emit()
	c._reach()
	await shot("择支", 1.0)
	c.nodes["bow8b"].pressed.emit()
	c._reach()
	await shot("未到", 1.0)
	await _up("shield", 8)
	for i in 6:
		await ask("dev.grant")
	await ask("corps.promote", {"troop": "shield", "branch": "b"})
	await _hurry("corps")
	UI.close_all()
	# 编队：一名骑将改带另一支
	for k in ["shield", "spear", "bow", "horse"]:
		await ask("troop.train", {"troop": k, "count": 3000})
		await _hurry("train")
	var ids := []
	for t in ["horse", "shield", "bow"]:
		for h in G.sorted_heroes():
			if G.get_cfg("heroes", h).troop == t:
				ids.append(h)
				break
	for h in G.sorted_heroes():
		if ids.size() < 3 and not h in ids:
			ids.append(h)
	print("TEAM ", ids)
	for h in ids:
		for i in 40:
			if await ask("hero.levelup", {"heroId": h}) == null:
				break
	await G.save_team("1", ids, "wedge")
	main.panels.team("1")
	await shot("编队", 1.0)
	for b in get_tree().root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.ends_with("⇄"):
			b.pressed.emit()
			print("SWAP ", b.text)
			break
	await shot("换支")
	_press("保存编队")
	await wait(0.8)
	print("BRANCHES ", G.player.teams["1"].get("branches"))
	UI.close_all()
	await main.go("heroes")
	main.screen.show_teams()
	await shot("队伍")
	main.panels.hero(ids[0])
	await shot("武将", 1.2)
	UI.close_all()
	for i in 3:
		var d = await G.req("campaign.fight", {"teamId": "1", "stageId": "stage%d" % (i + 1)})
		if d != null:
			print("SIDES ", d.report.sides.map(func(s): return s.map(func(u): return [u.troop, u.rank, u.get("branch")])), d.report.result)
	main.panels.reports()
	await shot("战报", 1.2)
	UI.close_all()
	# 旧档补来的六阶，尚未择支；再看强敌当前的指路
	UI.close_all()
	await ask("dev.corps", {"rank": 6})
	await G.sync()
	c.line = "bow"
	c.open(true)
	await shot("待择支", 1.2)
	_press("选择该分支")
	await shot("择定", 0.6)
	UI.close_all()
	print("CHOSEN ", G.player.corps)
	await ask("dev.corps", {"rank": 1})
	await G.sync()
	main.panels.pick_team("点将", func(_t): pass, {}, int(Power.best().n * 1.3), false, 4)
	await shot("指路", 1.2)
	_press("敌军")
	await shot("指路既至", 1.6)
	UI.close_all()
	if G.player.teams["1"].troops.min() > 0:
		main.panels.play((await G.req("report.get", {"reportId": G.player.reports[0].id})).report)
		await shot("回放", 4.0)
	print("DONE")
	get_tree().quit()
