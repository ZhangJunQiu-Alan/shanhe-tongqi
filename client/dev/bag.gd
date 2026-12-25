extends "res://dev/tour.gd"
## 行囊巡览：在真实服务器上走通免战、三种迁城、急行、回营与各处就地用道具。不打进安装包。
var w: Node

func _press(text: String) -> bool:
	for b in get_tree().root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and not b.is_queued_for_deletion() and (b.text.begins_with(text) or b.tooltip_text == text):
			b.pressed.emit()
			print("TAP ", text)
			return true
	print("MISSING ", text)
	return false

func _home() -> Vector2i:
	return Vector2i(int(G.player.home.q), int(G.player.home.r))

func _tap(id: String, text: String, shot_ := "") -> void:
	main.panels.bag.open("all", id)
	if shot_ != "":
		await shot(shot_, 1.0)
	else:
		await wait(0.4)
	_press(text)
	await wait(0.8)

func _ready() -> void:
	numbered = true
	delay = 0.8
	await ready_up()
	await rich(7, 2)
	for id in G.sorted_heroes().slice(0, 6):
		for i in 10:
			await G.req("hero.levelup", {"heroId": id}, true)
	await enlist()
	main.panels.more()
	await shot("更多", 1.0)
	_press("行囊")
	await shot("行囊", 1.2)
	UI.close_all()
	await _tap("yield", "＋")
	await shot("数份")
	_press("使用")
	await wait(0.6)
	UI.close_all()
	await main.go("world")
	await wait(5.0)
	UI.close_all()
	w = main.screen
	# 免战
	await _tap("truce24", "开启免战", "免战牌")
	await shot("已挂")
	UI.close_all()
	print("SHIELD ", G.player.get("shield"))
	w.focus(_home())
	await shot("主城面板", 1.2)
	UI.close_all()
	await shot("大地图护罩", 1.0)
	# 挂着牌去侦察旁人，点将时应有提醒
	for h in w.homes:
		if w.homes[h] != null and w._rel(h) == "enemy":
			w._center({"q": h.x, "r": h.y})
			w.focus(h)
			await shot("他人主城", 1.2)
			_press("侦察")
			await shot("落牌提醒", 1.2)
			UI.close_all()
			w._center(G.player.home)
			break
	# 急行与回营
	var far = null
	for h in w.owners:
		if w.owners[h] == null and w.homes.get(h) == null and w.tile(h).get("terrain", "") == "plain" and w.tile(h).get("suburb") == null and int(w.tile(h).get("level", 0)) > 0 and w._hexdist(h, _home()) in range(9, 13):
			far = h
			break
	var d = await G.req("march.start", {"teamId": "1", "action": "scout", "q": far.x, "r": far.y})
	if d != null:
		w._on_push("march.update", d.march)
		await shot("行军条", 0.4)
		var before: float = d.march.end - G.now()
		_press("行军加速")
		await wait(0.4)
		var m: Dictionary = w.marches.get(d.march.id, {})
		print("HASTE ", before, " -> ", float(m.get("end", 0)) - G.now(), " hurry ", m.get("hurry"))
		await shot("急行后", 0.2)
		_press("召回")
		await wait(0.3)
		await shot("返程", 0.1)
		_press("立即回城")
		await wait(0.6)
		print("BACK ", not w.marches.has(d.march.id))
	await _tap("haste", "什么也不按", "急行令")
	UI.close_all()
	# 寻野
	var was := _home()
	await _tap("move_wild", "查看位置", "寻野令")
	await shot("寻野预览")
	_press("确认迁城")
	await shot("寻野途中", 0.7)
	await shot("寻野落城", 5.0)
	print("WILD ", was, " -> ", _home())
	# 定址
	was = _home()
	for h in w.owners:
		if main.panels.bag.fits(w, h) and w._hexdist(h, was) in range(4, 9):
			var p = await G.req("item.plan", {"itemId": "move_any", "q": h.x, "r": h.y}, true)
			if p != null and p.why == null:
				w.focus(h)
				await shot("定址地块", 1.2)
				_press("迁城至此")
				await shot("定址预览", 1.0)
				_press("确认迁城")
				await shot("定址落城", 5.0)
				break
	print("ANY ", was, " -> ", _home())
	# 依盟：同服另有假人开着「巡盟」便投奔他；没有则看婉拒之辞
	was = _home()
	var found = await G.req("alliance.search", {"query": "巡盟"}, true)
	if found != null and found.alliances.size():
		await G.req("alliance.apply", {"allianceId": found.alliances[0].id})
		await main.panels.guild._load()
	await _tap("move_ally", "查看位置")
	await shot("依盟预览")
	_press("确认迁城")
	await shot("依盟落城", 5.0)
	print("ALLY ", was, " -> ", _home())
	UI.close_all()
	# 体力不足，就地敬酒
	for i in 5:
		var x = await G.req("march.start", {"teamId": "1", "action": "farm", "times": 5, "q": G.player.lands[0].q, "r": G.player.lands[0].r}, true) if G.player.lands.size() else null
		if x == null:
			break
		await G.req("item.use", {"itemId": "recall", "marchId": x.march.id}, true)
	print("VIGOR ", G.team_vigor(G.player.teams["1"]))
	w._march({"q": far.x, "r": far.y}, "sweep")
	await shot("体力不足", 1.4)
	_press("敬壮行酒")
	await shot("敬酒后", 1.0)
	UI.close_all()
	await _tap("vigor", "什么也不按", "壮行酒")
	UI.close_all()
	main.panels.bag.open("misc", "chest_food")
	await shot("资源", 1.0)
	UI.close_all()
	main.go("city")
	for k in ["drill", "veil"]:
		await G.req("item.use", {"itemId": k})
	await shot("城中小标", 2.0)
	print("DONE")
	get_tree().quit()
