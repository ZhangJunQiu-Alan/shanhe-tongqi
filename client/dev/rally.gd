extends "res://dev/tour.gd"
## 两个真实客户端：甲建盟并发起集结，乙入盟并加入，合力攻下中立城。全程点界面上的按钮。不打进安装包。
var me := arg("role", "b")

func snap(name_: String) -> void:
	super("%s-%s" % [name_, me])

func _find(n: Node, text: String) -> Button:
	if n == null:
		return null
	for c in n.get_children():
		if c is Button and not c.disabled and c.is_visible_in_tree() and not c.is_queued_for_deletion() and (c.text.begins_with(text) or c.find_children("*", "Label", true, false).any(func(l): return l.text.begins_with(text))):
			return c
		var r := _find(c, text)
		if r != null:
			return r
	return null

func _tap(text: String, seconds := 12.0) -> bool:
	for i in int(seconds / 0.2):
		var b := _find(UI.top_modal() if UI.has_modal() else get_tree().root, text)
		if b != null:
			b.pressed.emit()
			print("TAP ", text)
			await wait(0.7)
			return true
		await wait(0.2)
	print("MISSING ", text)
	return false

func _ready() -> void:
	await ready_up()
	await G.req("dev.grant", {"items": {"rename": 1}})
	await G.req("player.rename", {"name": "甲方" if me == "a" else "乙方"})
	await rich(7)
	await enlist()
	await main.go("world")
	while G.keep() < 9:
		await wait(0.3)
		await G.req("state.get", {}, true)
	UI.close_all()
	var city: Dictionary = G.cfg.map.cities[0]
	if me == "a":
		await G.req("alliance.create", {"name": "长风渡", "mode": "review"})
		await G.req("dev.land", {"q": int(city.q) + 1, "r": int(city.r)})
		for i in 200:
			await main.panels.guild.open("people")
			if main.panels.guild.can("approve"):
				main.panels.guild.pages.recruit.applications()
			if _find(UI.top_modal(), "同意") != null:
				break
			UI.close_all()
			await wait(0.3)
		await _tap("同意")
		snap("1-member")
		UI.close_all()
		while main.screen.arriving: # 初出城门的运镜走完再挪镜头
			await wait(0.2)
		main.screen._center({"q": city.q, "r": city.r})
		main.screen._last_center.x = -999
		for i in 40: # 等城郊的归属送到
			await wait(0.3)
			main.screen._last_center.x = -999
			if main.screen.owners.get(Vector2i(int(city.q) + 1, int(city.r))) == G.player.id:
				break
		main.screen._center({"q": city.q, "r": city.r})
		await wait(0.5)
		main.screen.selected = Vector2i(int(city.q), int(city.r))
		main.screen._tile_panel()
		await wait(0.6)
		snap("2-city")
		await _tap("发起集结")
		snap("2-engine")
		await _tap("00:10")
		await _tap("选用")
		await _tap("第1队\n出征")
		await wait(0.5)
	else:
		for i in 40:
			var d = await G.req("alliance.search", {})
			if d != null and d.alliances.size():
				break
			await wait(0.2)
		await main.panels.alliance()
		await wait(0.4)
		await _tap("申请")
		if UI._modals.size() > 1:
			await _tap("提交申请")
		UI.close_all()
		for i in 60:
			if G.player.allianceId != null:
				var d = await G.req("alliance.info", {}, true)
				if d != null and d.rallies.size():
					break
			await wait(0.3)
		await main.panels.guild.open("war")
		await wait(0.8)
		snap("3-rally")
		await _tap("加入集结")
		await _tap("第1队\n出征")
	UI.close_all()
	main.screen._center({"q": city.q, "r": city.r})
	main.screen._last_center.x = -999
	await wait(1.0)
	snap("4-map")
	var seen := false
	for i in 160:
		await wait(0.25)
		var moving: Array = main.screen.marches.values().filter(func(m): return m.action == "siege" and m.status == "outbound")
		if moving.size() == 2 and not seen and G.now() > moving[0].start + 1500:
			seen = true
			snap("5-siege")
			print("BOTH MARCHING")
		if main.screen.cities.get(Vector2i(int(city.q), int(city.r)), {}).get("allianceId") != null:
			break
	await wait(0.4)
	snap("6-taken")
	print("CITY ", main.screen.cities[Vector2i(int(city.q), int(city.r))].get("allianceId") == G.player.allianceId, " REPORT ", G.player.reports[0].title if G.player.reports.size() else "none")
	await wait(1.0)
	if me == "a":
		await G.req("chat.send", {"channel": "alliance", "text": "白榆已下，诸位辛苦"})
	else:
		await wait(1.0)
		await main.panels.letters.open("alliance")
		await wait(0.6)
		snap("7-chat")
		await _tap("…")
		snap("8-report")
		await _tap("辱骂")
		await _tap("…")
		await _tap("屏蔽该玩家")
		snap("9-blocked")
		print("BLOCKED ", G.player.get("blocked", []).size())
	print("DONE")
	get_tree().quit()
