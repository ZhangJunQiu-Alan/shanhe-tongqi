extends "res://dev/tour.gd"
## 登录、收取驻守、招募池、红颜揭晓、武将页、邮件与侦察报告，依次截图。不打进安装包。--only=login|city|recruit|hero|mail

func _login() -> void:
	var l: Node = main.get_children().filter(func(c): return c.has_method("_create_role"))[0]
	await shot("login-title", 0.35)
	l._view("form")
	await shot("login-form", 0.6)
	l._tab = "auth.register"
	l._view("form")
	await shot("login-register", 0.4)
	await l._auth("auth.register", {"username": "tour_%d" % randi_range(1000, 99999999), "password": "tour password"})
	await shot("login-realm", 0.4)
	l._choose()
	await shot("login-choose", 1.0)
	UI.close_all()
	l._name_role()
	await shot("login-name", 0.6)
	l._create_role(l.random_name())
	for i in 5:
		await shot("login-enter%d" % i, 0.35)
	await wait(4)
	await shot("login-arrived")

func _ready() -> void:
	var only := arg("only")
	if get_tree().root.has_meta("novel"):
		await wait(0.3)
		await _login()
		get_tree().quit()
		return
	await ready_up(1.0)
	if only != "city":
		await rich(7, 3)
	# 等升级的横幅与章节卷轴都过去
	await wait(9.0)
	UI.close_all()
	if only in ["", "city"]:
		main.go("city")
		await wait(1.0)
		await shot("city-bubbles", 14.0)
		var heroes := G.sorted_heroes()
		await G.req("city.station", {"building": "farm", "heroId": heroes.filter(func(h): return G.hero_team(h) == "")[0]})
		main.panels.building("farm")
		await shot("city-farm", 0.8)
		UI.close_all()
		await wait(1.0)
		main.screen.collect()
		for i in 4:
			await shot("city-fly%d" % i, 0.15)
	if only in ["", "recruit"]:
		await main.go("recruit")
		await shot("recruit-normal", 1.6)
		main.screen.tabs.get_child(1).pressed.emit()
		await shot("recruit-beauty", 1.6)
		main.screen._odds(main.screen._config())
		await shot("recruit-odds", 0.6)
		UI.close_all()
		for id in ["h101", "h13", "h102", "h103", "h104", "h106", "h79"]:
			var p := Poster.new()
			p.hero = id
			p.beauty = true
			p.z_index = 60
			main.add_child(p)
			p.run()
			for i in (9 if id == "h101" else 3):
				await shot("dance-%s-%d" % [id, i], 0.5)
			await shot("dance-%s-end" % id, 1.2)
			p.queue_free()
	if only in ["", "hero"]:
		await main.go("heroes")
		await shot("hero-list", 1.0)
		for id in ["h10", "h26"]:
			main.panels.hero(id)
			for i in 4:
				await shot("hero-%s-%d" % [id, i], 0.5)
				var tabs: Array = UI._modals.back().find_children("*", "Button", true, false).filter(func(b): return b.text in ["培养", "战法", "装备", "生平"])
				if i < 3:
					tabs[i + 1].pressed.emit()
			UI.close_all()
		main.panels._talents("h10", true)
		await shot("hero-talent", 0.6)
		UI.close_all()
	if only in ["", "mail"]:
		main.panels.mail()
		await shot("mail-list", 1.2)
		UI.close_all()
		var unit := {"heroId": "h10", "troop": "spear", "troops": 1240, "level": 32, "stars": 2, "rank": 4, "skills": [{"id": "skill10", "level": 4}], "gear": [null, null, null, null]}
		var base := {"q": 30, "r": 40, "at": G.now(), "by": "测试", "target": "青山的主城", "owner": "青山", "kind": "home"}
		for tier in [1, 3, 5]:
			var r: Dictionary = base.duplicate(true)
			r.merge({"tier": tier, "strength": [2600, 4900] if tier < 3 else 3720, "reinforced": true})
			if tier >= 2:
				r.merge({"teamCount": 1, "composition": {"spear": 100}, "wall": {"hp": 2300, "max": 4000, "defense": 20}, "odds": [{"teamId": "1", "power": 5200, "verdict": G.cfg.power.verdicts[1].id}]})
			if tier >= 3:
				var u := unit.duplicate(true)
				if tier == 3:
					u = {"heroId": "h10", "troop": "spear", "troops": 1240}
				r.teams = [{"units": [u, u, u]}]
			if tier >= 4:
				r.teams[0].merge({"formation": "wedge", "owner": "白石"})
				r.loot = {"food": 1200, "wood": 900}
			main.panels.mailbox.report(r)
			await shot("scout-%d" % tier, 1.2)
			UI.close_all()
	print("DONE")
	if only in ["", "login"]:
		get_tree().root.set_meta("novel", true)
		G.switch_account()
	else:
		get_tree().quit()
