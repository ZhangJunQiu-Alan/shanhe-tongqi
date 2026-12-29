extends "res://dev/tour.gd"
## 单看几页：--look --pages=home,about,people… 连 dev/league.mjs；截图分辨率用 --resolution 指定。不打进安装包。
func _ready() -> void:
	delay = 1.2
	await ready_up()
	if G.player.allianceId == null:
		await rich(8, 3)
		await enlist()
		await main.go("world")
		await wait(1.0)
		await G.req("alliance.create", {"name": "山河会"})
		await wait(2.5)
	UI.close_all()
	var g: Node = main.panels.guild
	await g.open("home")
	UI.close_all()
	for k in arg("pages").split(","):
		await _show(g, k)
		await shot(k)
		var s: Node = UI._modals.back().get_meta("body") if UI._modals.size() else null
		while s != null and not s is ScrollContainer:
			s = s.get_parent()
		if s != null and s.get_v_scroll_bar().max_value > s.size.y + 40:
			s.scroll_vertical = 100000
			await shot(k + "-下", 0.4)
		UI.close_all()
	print("DONE")
	get_tree().quit()

## 一级、二级页直接按名开；带 @ 的是更深一层的详情与弹窗。
func _show(g: Node, k: String) -> void:
	var p: Dictionary = g.pages
	match k:
		"@town": await p.town.open(g.info.alliance.cities[0])
		"@town2": await p.town.open(g.info.alliance.cities[1])
		"@other": await p.town.open(p.cities._ids("land")[0])
		"@member": await p.member.open(g.info.members[1])
		"@settings": await p.recruit.settings()
		"@invite": await p.recruit.invite()
		"@grant": await p.resources.grant()
		"@stock": await p.logs.open("stock")
		"@tech": await p.tech.open("harvest")
		"@busy": await p.tech.open("force")
		"@past": await p.history._detail(1)
		"@feats": await p.people.feats()
		"@score": p.season._scores()
		"@prize": p.season._rewards()
		"@bossprize":
			await p.boss.open()
			p.boss._rewards()
		"@ware":
			await p.shop.open()
			p.shop._buy(p.shop.data.goods[0])
		"@wars", "@battles", "@orders":
			await g.open("war")
			p.war.section = k.substr(1)
			UI.refresh_modal(true)
		"@muster": p.war._muster()
		"@group": p.war._group({})
		"@notice": p.notice.post(false)
		"@read":
			await g.open("notice")
			p.notice._open(g.notices[0])
		"@prey":
			await p.hunt._load()
			await p.hunt.detail(p.hunt.data.list[0])
		"@tech3": await p.tech.open("capacity")
		_: await g.open(k)
