extends "res://dev/tour.gd"
## 同盟巡览：五个导航及军事分段、城池详情、领土与援助。须连 dev/league.mjs 起的布景服。不打进安装包。

func down() -> void:
	var s: Node = UI._modals.back().get_meta("body")
	while s != null and not s is ScrollContainer:
		s = s.get_parent()
	if s != null:
		s.scroll_vertical = 100000

func both(name_: String) -> void:
	await shot(name_)
	if UI._modals.size():
		down()
		await shot(name_ + "-下", 0.3)
	UI.close_all()

func _ready() -> void:
	numbered = true
	delay = 0.7
	await ready_up()
	await rich(8, 3)
	await enlist()
	await main.go("world")
	await wait(1.5)
	UI.close_all()
	var g: Node = main.panels.guild
	await main.panels.alliance()
	await shot("寻找同盟")
	await _press("创建同盟")
	await shot("创建同盟")
	UI.close_all()
	await G.req("alliance.create", {"name": "山河会"})
	await wait(2.0)
	if has("more"):
		await _more(g)
		print("DONE")
		get_tree().quit()
		return
	for k in ["home", "people", "grow", "resources", "land", "cities", "war", "season"]:
		await g.open(k)
		await both(k)
	await _v12(g)
	await _new_pages(g)
	for c in g.info.alliance.cities.slice(0, 2):
		await g.town(c)
		await both("城池-" + str(c))
	var w: Node = main.screen
	var h := Vector2i(int(G.player.home.q), int(G.player.home.r))
	w._last_center.x = -999
	w._center(G.player.home)
	await shot("领土", 2.0)
	for b in g.war.builds:
		if b.kind in ["hq", "flag"]:
			await w.focus(Vector2i(int(b.q), int(b.r)))
			await both("工事-" + b.kind)
	for kind in ["city", "gate"]:
		var c: Dictionary = G.cfg.map.cities.filter(func(x): return x.kind == kind and (x.id in g.info.alliance.cities) == (kind == "city"))[0]
		w._center(c)
		await wait(1.0)
		await w.focus(Vector2i(int(c.q), int(c.r)))
		await both(kind + "面板")
	w._center(G.player.home)
	await wait(1.0)
	await w._raise({"q": h.x + 1, "r": h.y})
	await both("建造")
	w._command({"q": h.x, "r": h.y})[0][2].call()
	await both("发布任务")
	await w._atlas()
	await wait(0.5)
	UI._modals.back().get_meta("body").get_child(0).get_child(1).pressed.emit()
	await both("势力")
	print("DONE")
	get_tree().quit()

func _new_pages(g: Node) -> void:
	await g.open("resources")
	await _press("资源记录")
	for title in ["收支", "分配", "维护", "科技捐献"]:
		await _press(title)
		await shot("流水-" + title)
	UI.close_all()
	await g.open("resources")
	await _press("资源分配")
	await shot("分配")
	await _press("选择成员", true)
	await shot("分配-成员")
	await _press(g.info.members[0].name, true)
	await wait(0.4)
	var sliders := UI.top_modal().find_children("*", "HSlider", true, false)
	if sliders.size():
		sliders[0].value = int(sliders[0].max_value / 4)
	await both("分配-数量")
	await g.open("home")
	await g.pages.tasks.open()
	await shot("任务-个人每日")
	await _press("每周")
	await shot("任务-个人每周")
	await _press("赛季")
	await shot("任务-个人赛季")
	await _press("同盟任务")
	await shot("任务-全盟赛季")
	await _press("每日")
	await both("任务-全盟每日")
	await g.open("home")
	g.pages.logs.open("event")
	await both("大事记")
	await g.open("people")
	await _press("更多")
	await _press("战功榜")
	await shot("战功-累计")
	await _press("本季战功")
	await both("战功-本季")
	await g.open("tech")
	for t in G.cfg.alliance.techs:
		if g.pages.tech.state(t) == "open" and g.info.alliance.study.has(t.id):
			g.pages.tech.open(t.id)
			break
	await both("科技-可捐献")
	await g.open("tech")
	g.pages.tech.open("siege")
	await shot("科技-未解锁")
	var w: Node = main.screen
	for id in g.info.alliance.cities:
		var d = await G.req("town.info", {"cityId": id})
		if d != null and d.town.get("idle", false):
			await g.town(id)
			await both("停产城池详情")
			var c := G.find(G.cfg.map.cities, id)
			await w.focus(Vector2i(c.q, c.r))
			await w._tile_panel()
			await both("停产城池驻守")
			break
	for f in g.war.builds:
		if f.kind == "farm" and not f.end:
			await w.focus(Vector2i(f.q, f.r))
			await shot("农田地图")
			await w._tile_panel()
			await both("农田面板")
			break
	await _farm_site(g, w)

## V1.2 新增各页：公告、商店、招募、任免、聊天分享。
func _v12(g: Node) -> void:
	var n = g.pages.notice
	for k in ["all", "staff", "war"]:
		n.open(k)
		await both("公告-" + k)
	n.open("all")
	n.post()
	await shot("发布公告")
	UI.close_all()
	n.open("all")
	g.pages.mail.open()
	await shot("全员邮件")
	UI.close_all()
	await g.pages.shop.open()
	await shot("商店")
	down()
	await shot("商店-下", 0.3)
	for title in ["稀有", "道具"]:
		await _press(title)
		await shot("商店-" + title)
	await _press("全部")
	g.pages.shop._buy(g.pages.shop.data.goods[0])
	await shot("商店-兑换")
	await _press("+10")
	await shot("商店-兑换十")
	UI.close_all()
	g.pages.purse.open()
	await shot("贡献流水", 1.0)
	UI.close_all()
	await g.open("people")
	down()
	await shot("people-下", 0.3)
	await g.open("people")
	g.pages.recruit.settings()
	await shot("招募设置")
	UI.close_all()
	await g.open("people")
	var champ: Array = g.info.members.filter(func(x): return x.role == "officer")
	if champ.size():
		g.pages.member.open(champ[0])
		await shot("任免")
	UI.close_all()
	await g.open("people")
	g.pages.recruit.applications()
	await shot("入盟申请")
	UI.close_all()
	await g.open("people")
	g.pages.about.open()
	await _press("退出同盟")
	await shot("退盟确认")
	UI.close_all()
	await main.panels.letters.open("war")
	await shot("聊天-战争", 1.2)
	await main.panels.letters.open("alliance")
	await shot("聊天-同盟", 1.2)
	await main.panels.letters.look({"kind": "city", "id": g.info.alliance.cities[0]})
	await shot("分享-城池")
	UI.close_modal()
	await main.panels.letters.look({"kind": "build", "id": "gone"})
	await shot("分享-已消失")
	UI.close_all()
	await g.open("home")
	g.pages.logs.open("event")
	await shot("大事记-新", 1.0)
	UI.close_all()

func _farm_site(g: Node, w: Node) -> void:
	for id in g.info.alliance.cities:
		var city := G.find(G.cfg.map.cities, id)
		if city.kind == "gate":
			continue
		await w.focus(Vector2i(city.q, city.r))
		w._drop_menu()
		for h in w._owners:
			if not w._ours(w._owners[h]) or w._something(h) or w.tile(h).terrain in ["mountain", "river"]:
				continue
			if g.pages.town.farms_open() and w._farm_limit(h) != "":
				continue
			await w._raise({"q": h.x, "r": h.y})
			await both("建造农田")
			return
	print("MISSING 建造农田空地")

## 各处弹窗与分页。
func _more(g: Node) -> void:
	var w: Node = main.screen
	for k in ["orders", "groups", "wars", "battles"]:
		await g.open("war")
		g.pages.war.section = k
		UI.refresh_modal(true)
		await both("战-" + k)
	await g.open("about")
	g.pages.profile.edit()
	await both("保存资料")
	await g.open("season")
	g.pages.season._rewards()
	await both("奖励")
	await g.open("people")
	await _press("详情")
	await both("管理")
	await g.open("people")
	await _press("入盟申请")
	await both("申请")
	var gate: Dictionary = G.cfg.map.cities.filter(func(x): return x.kind == "gate" and x.id not in g.info.alliance.cities)[0]
	w._center(gate)
	await wait(1.0)
	w.selected = Vector2i(int(gate.q), int(gate.r))
	w._tile_panel()
	await both("关隘详情")
	w._engine({"q": gate.q, "r": gate.r}, gate.name)
	await both("集结")
	w._center(G.player.home)
	await wait(1.0)
	w._command(G.player.home)[0][2].call()
	await _press("指派成员")
	await both("指派")
	var mate: Dictionary = g.info.members.filter(func(x): return x.role == "deputy")[0]
	for h in w.names:
		if w.names[h] == mate.name:
			w.focus(h)
			await shot("盟友菜单")
			w._aid({"q": h.x, "r": h.y}, mate.name)
			await both("援助")
			print("AID ", await G.req("march.start", {"teamId": "1", "action": "aid", "q": h.x, "r": h.y, "goods": {"wood": 500}}) != null)
			await shot("援助行军", 1.5)
	await g.town(g.info.alliance.cities[2])
	await both("待建城池")

func _press(text: String, match_tooltip := false) -> void:
	await wait(0.3)
	for x in UI._modals.back().find_children("*", "Button", true, false):
		if (x.tooltip_text == text if match_tooltip else x.text.begins_with(text)) and not x.disabled:
			x.pressed.emit()
			return
	print("MISSING ", text)
