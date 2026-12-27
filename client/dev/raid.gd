extends "res://dev/league.gd"
## 世界BOSS与同盟狩猎巡览：地图标记、总览、详情两榜、奖励、出战与模拟战报、狩猎三档、集结与舆图。须连 dev/raid.mjs 起的布景服。不打进安装包。

func _ready() -> void:
	numbered = true
	delay = 0.7
	await ready_up()
	await rich(8, 3)
	await enlist()
	await main.go("world")
	await wait(1.5)
	UI.close_all()
	await G.req("alliance.create", {"name": "山河会"})
	await wait(2.0)
	await G.sync()
	var g: Node = main.panels.guild
	await g._load()
	var boss = g.pages.boss
	var hunt = g.pages.hunt
	main.panels.mall.open("cosmetics")
	await both("佩戴页-称号与头像框")
	var mate_card: Dictionary = g.info.members.filter(func(m): return m.role == "deputy")[0]
	await main.panels.letters.card.open(mate_card.id)
	await both("名片-称号与头像框")
	await main.panels.letters.open("world")
	await both("聊天-称号与头像框")
	await g.open("people")
	await both("成员列表-称号与头像框")
	await boss.open()
	await both("BOSS总览")
	var list: Array = boss.info.list
	var center: Dictionary = list.filter(func(x): return x.spot == "center")[0]
	var dead: Array = list.filter(func(x): return x.status == "killed")
	# 真打一次：扣次数、出模拟战报
	var d = await G.req("boss.attack", {"bossId": center.id, "teamId": "1"})
	print("ATTACK ", d != null)
	await once()
	if d != null:
		await boss._load()
		boss._result(d, center.name)
		await shot("讨伐结果")
		UI.close_all()
		main.panels.play(d.report)
		await shot("模拟回放", 4.0)
		for c in main.get_children():
			if c.get("skipping") != null:
				c.skipping = true
		await shot("模拟战果", 6.0)
		for c in main.get_children():
			if c.get("skipping") != null and c.has_method("queue_free"):
				c.finish.call()
				c.queue_free()
		await wait(0.5)
	await boss.view(center.id)
	await both("BOSS详情-全服-称号与头像框")
	await boss.view(center.id)
	boss.ranking = "guild"
	UI.refresh_modal(true)
	await both("BOSS详情-同盟-称号与头像框")
	await boss.view(center.id)
	boss._rewards()
	await both("奖励档位")
	UI.close_all()
	if not dead.is_empty():
		await boss.view(dead[0].id)
		await both("已击杀详情")
	main.panels.reports()
	await shot("战报列表")
	UI.close_all()
	var w: Node = main.screen
	await w.focus(Vector2i(int(center.q), int(center.r)))
	await shot("地图-中心BOSS", 1.2)
	w._drop_menu()
	if not dead.is_empty():
		w._center(dead[0])
		await wait(1.5)
		await shot("地图-已击杀")
	await hunt._load()
	var near := func(x): return w._hexdist(Vector2i(int(x.q), int(x.r)), Vector2i(int(G.player.home.q), int(G.player.home.r)))
	for tier in ["normal", "elite", "chief"]:
		var some: Array = hunt.data.list.filter(func(x): return x.tier == tier)
		some.sort_custom(func(x, y): return near.call(x) < near.call(y))
		if some.is_empty():
			print("MISSING 狩猎-", tier)
			continue
		await w.focus(Vector2i(int(some[0].q), int(some[0].r)))
		await shot("地图-狩猎-" + tier, 1.2)
		w._drop_menu()
		await shot("地图-狩猎名牌-" + tier, 0.5)
	# 自己发起一支（看「解散」），再撤掉、加入盟友的那支（看「退出」）
	var mate: Dictionary = hunt.data.rallies[0] if not hunt.data.rallies.is_empty() else {}
	var normal: Array = hunt.data.list.filter(func(x): return x.tier == "normal")
	normal.sort_custom(func(x, y): return near.call(x) < near.call(y))
	w._drop_menu()
	w.hunt_rally(normal[0])
	await both("狩猎集结窗")
	var made: Dictionary = await G._rpc("rally.create", {"q": int(normal[0].q), "r": int(normal[0].r), "teamId": "1", "wait": int(G.cfg.map.rallyWaits[0])})
	print("CREATE ", made.ok, " ", made.get("error", ""))
	await wait(1.0)
	for k in ["normal", "elite", "chief", "rally"]:
		hunt.tier = k
		await hunt.open()
		await both("狩猎-" + k)
	await g.open("arms")
	g.military("war")
	await both("同盟集结-发起者")
	if made.ok:
		print("DISBAND ", await G.req("rally.disband", {"rallyId": made.data.rally.id}) != null)
	if not mate.is_empty():
		print("JOIN ", await G.req("rally.join", {"rallyId": mate.id, "teamId": "1"}) != null)
	await wait(1.0)
	await hunt._load()
	await hunt.detail(hunt.data.list.filter(func(x): return x.id == mate.get("huntId", ""))[0] if not mate.is_empty() else hunt.data.list[0])
	await both("狩猎详情")
	await g.open("arms")
	g.military("war")
	await both("同盟集结")
	await w._atlas()
	await both("舆图")
	await w._atlas()
	await _press("狩猎")
	await both("舆图-狩猎")
	print("DONE")
	get_tree().quit()

## 操作号联调：同号重发只算一回；发出即断线，重连后也只算一回。
func once() -> void:
	var left := func() -> int: return int(G.player.daily.get("donate", 0))
	var n: int = left.call()
	var r1: Dictionary = await G._rpc("alliance.donate", {"kind": "coin"}, 12.0, "tour-op-1")
	var r2: Dictionary = await G._rpc("alliance.donate", {"kind": "coin"}, 12.0, "tour-op-1")
	await G.sync()
	print("ONCE 重发 ", r1.ok, r2.ok, " 次数 ", left.call() - n, " 应为 1")
	n = left.call()
	var done := [false, null]
	var go := func():
		done[1] = await G.req("alliance.donate", {"kind": "coin"})
		done[0] = true
	go.call()
	await wait(0.02)
	G._ws.close()
	for i in 200:
		if i > 1 and done[0] and G.online: # 回包可能赶在断开之前到，仍须等重连
			break
		await wait(0.2)
	await G.sync()
	print("ONCE 断线 ", done[1] != null, " 次数 ", left.call() - n, " 应为 1")
	var shop = await G.req("alliance.shop")
	if shop == null:
		print("SHOP 失败 ", (await G._rpc("alliance.shop", {}, 12.0)).get("error"))
		return
	var ware: Dictionary = shop.goods.filter(func(x): return x.cat == "goods")[0]
	var got = await G.req("alliance.buy", {"week": shop.week, "id": ware.id, "count": 1}, true)
	print("BUY 余额 ", shop.balance, " 价 ", ware.price, " 成交 ", got != null)
	var tech: Dictionary = G.cfg.alliance.techs[0]
	print("STUDY ", await G.req("alliance.study", {"techId": tech.id, "kind": tech.cost.keys()[0]}, true) != null)
