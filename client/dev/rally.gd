extends Node
## 两个真实客户端：甲建盟并发起集结，乙入盟并加入，合力攻下中立城。全程点界面上的按钮。不打进安装包。
var main
var out := ""
var me := "a" if "--role=a" in OS.get_cmdline_user_args() else "b"

func _shot(n: String) -> void:
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("%s/%s-%s.png" % [out, n, me])
	print("SHOT ", n)

func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _find(n: Node, text: String) -> Button:
	for c in n.get_children():
		if c is Button and not c.disabled and c.is_visible_in_tree() and not c.is_queued_for_deletion() and c.text.begins_with(text):
			return c
		var r := _find(c, text)
		if r != null:
			return r
	return null

func _tap(text: String, seconds := 12.0) -> bool:
	for i in int(seconds / 0.2):
		var b := _find(get_tree().root, text)
		if b != null:
			b.pressed.emit()
			print("TAP ", text)
			await _wait(0.7)
			return true
		await _wait(0.2)
	print("MISSING ", text)
	return false

func _ready() -> void:
	Sfx.guide = false
	while not G.online or main.current == "":
		await _wait(0.2)
	await G.req("player.rename", {"name": "甲" if me == "a" else "乙"})
	await G.req("dev.skipChapter", {"chapter": 7})
	await G.req("dev.grant")
	await G.save_team("1", main.panels._best("1", int(G.effect("drill").command)), "wedge")
	await main.go("world")
	while G.keep() < 9:
		await _wait(0.3)
		await G.req("state.get", {}, true)
	UI.close_all()
	var city: Dictionary = G.cfg.map.cities[0]
	if me == "a":
		await G.req("alliance.create", {"name": "长风渡"})
		await G.req("dev.land", {"q": int(city.q) + 1, "r": int(city.r)})
		for i in 40:
			await main.panels.alliance()
			if _find(get_tree().root, "准许") != null:
				break
			UI.close_all()
			await _wait(0.3)
		await _tap("准许")
		_shot("1-member")
		UI.close_all()
		main.screen._center({"q": city.q, "r": city.r})
		main.screen._last_center.x = -999
		await _wait(1.0)
		main.screen.selected = Vector2i(int(city.q), int(city.r))
		main.screen._tile_panel()
		await _wait(0.6)
		_shot("2-city")
		await _tap("发起集结")
		_shot("2-engine")
		await _tap("00:10")
		await _tap("选用")
		await _tap("第1队\n出征")
		await _wait(0.5)
	else:
		for i in 40:
			var d = await G.req("alliance.search", {})
			if d != null and d.alliances.size():
				break
			await _wait(0.2)
		await main.panels.alliance()
		await _wait(0.4)
		await _tap("申请")
		UI.close_all()
		for i in 60:
			if G.player.allianceId != null:
				var d = await G.req("alliance.info", {}, true)
				if d != null and d.rallies.size():
					break
			await _wait(0.3)
		await main.panels.alliance()
		await _wait(0.8)
		_shot("3-rally")
		await _tap("加入集结")
		await _tap("第1队\n出征")
	UI.close_all()
	main.screen._center({"q": city.q, "r": city.r})
	main.screen._last_center.x = -999
	await _wait(1.0)
	_shot("4-map")
	var seen := false
	for i in 160:
		await _wait(0.25)
		var moving: Array = main.screen.marches.values().filter(func(m): return m.action == "siege" and m.status == "outbound")
		if moving.size() == 2 and not seen and G.now() > moving[0].start + 1500:
			seen = true
			_shot("5-siege")
			print("BOTH MARCHING")
		if main.screen.cities.get(Vector2i(int(city.q), int(city.r)), {}).get("allianceId") != null:
			break
	await _wait(0.4)
	_shot("6-taken")
	print("CITY ", main.screen.cities[Vector2i(int(city.q), int(city.r))].get("allianceId") == G.player.allianceId, " REPORT ", G.player.reports[0].title if G.player.reports.size() else "none")
	await _wait(1.0)
	if me == "a":
		await G.req("chat.send", {"channel": "alliance", "text": "白榆已下，诸位辛苦"})
	else:
		await _wait(1.0)
		await main.panels.letters.open("alliance")
		await _wait(0.6)
		_shot("7-chat")
		await _tap("…")
		_shot("8-report")
		await _tap("辱骂")
		await _tap("…")
		await _tap("屏蔽此人")
		_shot("9-blocked")
		print("BLOCKED ", G.player.get("blocked", []).size())
	print("DONE")
	get_tree().quit()
