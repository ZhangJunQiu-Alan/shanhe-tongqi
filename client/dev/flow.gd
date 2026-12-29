extends "res://dev/tour.gd"
## 同盟主要操作逐项真点一遍，核对数字确有变化：--flow，连 dev/league.mjs。不打进安装包。
var bad := 0

func ok(value: bool, name_: String) -> void:
	print("FLOW ", "过 " if value else "败 ", name_)
	if not value:
		bad += 1

func tap(text: String) -> bool:
	var m := UI.top_modal()
	if m == null:
		return false
	for b in m.find_children("*", "Button", true, false):
		if (b.text == text or b.tooltip_text == text) and b.is_visible_in_tree() and not b.disabled:
			b.pressed.emit()
			await wait(0.9)
			return true
	print("FLOW 找不到或不可点：", text)
	return false

func _ready() -> void:
	delay = 0.5
	await ready_up()
	await rich(8, 3)
	await enlist()
	await main.go("world")
	await wait(1.0)
	await G.req("alliance.create", {"name": "山河会"})
	await wait(2.5)
	UI.close_all()
	var g: Node = main.panels.guild
	var mine := func(): return int(g.info.alliance.ledger[G.player.id].balance)
	await g.open("home")
	for k in [["同盟互助", "help"], ["同盟捐献", "donate"], ["同盟任务", "tasks"], ["同盟商店", "shop"], ["同盟狩猎", "hunt"], ["世界BOSS", "boss"]]:
		await tap(k[0])
		ok(UI._modals.size() == 2, "首页 → " + k[0])
		UI.close_modal()
		await wait(0.3)
		ok(UI._modals.size() == 1 and g.tab == "home", k[0] + " → 返回首页")
	var was: int = mine.call()
	await tap("同盟捐献")
	await tap("粮食")
	await tap("增加")
	await tap("捐献")
	await wait(0.8)
	ok(mine.call() > was, "捐献后贡献增加 %d → %d" % [was, mine.call()])
	UI.close_modal()
	await tap("同盟互助")
	await tap("全部帮助")
	await wait(1.0)
	ok(g.info.requests.filter(g.pages.help.available).is_empty(), "全部帮助后无可帮事项")
	UI.close_modal()
	was = mine.call()
	await tap("同盟商店")
	await tap("粮食 ×5000")
	await tap("确认兑换")
	await wait(0.6)
	await g.refresh()
	ok(mine.call() < was, "兑换后贡献减少 %d → %d" % [was, mine.call()])
	UI.close_all()
	await g.open("people")
	await tap("沈砚")
	await tap("管理")
	ok(UI._modals.size() == 3, "成员 → 详情 → 管理")
	UI.close_all()
	await g.open("notice")
	var count: int = g.notices.size()
	await tap("发布公告")
	var box: Array = UI.top_modal().find_children("*", "TextEdit", true, false) + UI.top_modal().find_children("*", "LineEdit", true, false)
	box[0].text = "流程测试公告"
	if box[0] is TextEdit:
		box[0].text_changed.emit()
	else:
		box[0].text_changed.emit(box[0].text)
	await tap("发布")
	await wait(0.6)
	ok(g.notices.size() == count + 1, "发布公告")
	UI.close_all()
	await g.open("tech")
	await tap("分工采运")
	var before: Dictionary = g.info.alliance.study.get("gather", {}).duplicate()
	for b in UI.top_modal().find_children("*", "Button", true, false):
		if b.text.begins_with("捐献 ") and not b.disabled:
			b.pressed.emit()
			break
	await wait(0.9)
	ok(g.info.alliance.study.get("gather", {}) != before, "科技捐献进度增加")
	UI.close_all()
	await g.open("recruit")
	count = g.info.members.size()
	await tap("同意")
	await wait(0.6)
	ok(g.info.members.size() == count + 1, "同意入盟")
	UI.close_all()
	await g.open("resources")
	for t in ["资源分配", "同盟仓库"]:
		ok(await tap(t), "仓库页签 " + t)
	UI.close_all()
	await g.open("season")
	for t in ["天下大势", "天下大事", "历史赛季", "同盟大事记"]:
		await tap(t)
		ok(UI._modals.size() == 2, "赛季 → " + t)
		UI.close_modal()
		await wait(0.2)
	await g.open("cities")
	await tap("下一页")
	ok(int(g.pages.cities.offsets.cities) == 5, "城池翻页")
	await tap("上一页")
	await tap(G.find(G.cfg.map.cities, g.info.alliance.cities[0]).name)
	ok(UI._modals.size() == 2, "城池行 → 详情")
	await tap("前往地图")
	await wait(0.8)
	ok(UI._modals.is_empty() and main.current == "world", "城池 → 前往地图")
	print("FLOW ", "OK" if bad == 0 else "FAILED %d" % bad)
	get_tree().quit()
