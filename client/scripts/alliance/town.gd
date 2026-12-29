extends "page.gd"

var window: Control
var site := {}
var data := {}

func open(id: String) -> void:
	var parent := UI.view_id()
	var alliance = G.player.allianceId
	var d = await guild.request("town.info", {"cityId": id})
	if d == null or UI.view_id() != parent or G.player.get("allianceId") != alliance:
		return
	site = G.find(G.cfg.map.cities, id)
	data = d
	guild.pages.cities.cache[id] = d
	window = page(site.name, build, true)

func reload() -> void:
	if not is_instance_valid(window) or not window.is_inside_tree():
		return
	var id: String = site.id
	var d = await guild.request("town.info", {"cityId": id})
	if d != null and is_instance_valid(window) and site.id == id:
		data = d
		guild.pages.cities.cache[id] = d

func build(b: Node) -> void:
	if data.is_empty() or site.is_empty():
		GuildLook.loading(b)
		return
	var x: Dictionary = data.town
	var own: bool = x.get("allianceId") != null and x.get("allianceId") == G.player.allianceId
	var cities = guild.pages.cities
	var base := GuildLook.panel("card", 2, 2)
	b.add_child(base)
	var art := Control.new()
	art.custom_minimum_size.y = 400
	art.clip_contents = true
	base.add_child(art)
	var pic: Control = cities.picture(site, Vector2.ZERO, x.get("allianceId"))
	art.add_child(pic)
	UI.cover(pic)
	var tone := Color("120d0a")
	var veil := UI.image(UI.wash([Color(tone, 0), Color(tone, 0.1), Color(tone, 0.95)], [0.0, 0.4, 0.85]))
	art.add_child(veil)
	UI.cover(veil)
	GuildLook.rim(art)
	var hero := UI.col(art, 10)
	UI.cover(hero)
	hero.alignment = BoxContainer.ALIGNMENT_END
	hero.offset_left = 28
	hero.offset_right = -28
	hero.offset_bottom = -22
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := UI.row(hero, 12)
	top.add_child(GuildLook.caption(site.name, 48, GuildLook.GOLD, true))
	top.add_child(GuildLook.status(cities.holder_name(x.get("allianceId")), "green" if own else "gray"))
	UI.spacer(top)
	top.add_child(GuildLook.caption(G.xy(site.q, site.r), 28, GuildLook.IVORY))
	var second := UI.row(hero, 12)
	second.add_child(UI.wide(GuildLook.caption("%s   ·   %d档   ·   %d级" % [cities.kind(site), int(site.tier), int(x.level)], 29, GuildLook.IVORY)))
	second.add_child(GuildLook.caption("耐久 %s / %s" % [UI.num(x.hp), UI.num(site.hp)], 28, GuildLook.IVORY))
	hero.add_child(GuildLook.progress(float(x.hp), float(site.hp), 20, "town.detail.hp." + str(site.id)))
	var actions := UI.row(GuildLook.dock(b), 14)
	actions.add_child(GuildLook.glyph("g_share", "分享", func(): await main.panels.letters.share({"kind": "city", "id": site.id}), 96))
	actions.add_child(GuildLook.glyph("g_pin", "前往地图", func(): guild.visit(site), 96))
	if own and x.project != null and x.project.end <= 0 and guild.can("spend"):
		actions.add_child(UI.wide(_fund(x.project)))

	if own and site.kind != "gate":
		_project(b, x)
	GuildLook.section(b, "城池收益")
	cities.effects(GuildLook.card(b, 28, 20), site, data)
	if site.kind != "gate":
		_works(b, x)
	if own and site.kind != "gate":
		_farms(b)
	GuildLook.section(b, "驻军")
	var garrison := GuildLook.card(b, 28, 20)
	if cfg.garrison.capacity == null or cfg.garrison.foodPerThousandDay == null:
		garrison.add_child(GuildLook.caption("驻军容量与消耗   规则待定", 28, GuildLook.MUTED))
	if data.garrison.is_empty():
		garrison.add_child(GuildLook.caption("暂无驻军" if own else "未侦察到驻军", 28, GuildLook.MUTED))
	for m in data.garrison:
		var member_row := UI.row(garrison, 10)
		member_row.add_child(member(m.playerId, m.name))
		member_row.add_child(GuildLook.caption("兵力 %s" % UI.num(m.troops), 29, GuildLook.BRONZE))

func _works(b: Node, x: Dictionary) -> void:
	var opened: Array = cfg.facilities.filter(func(f): return f.open and f.type == site.type)
	if opened.is_empty():
		return
	GuildLook.section(b, "城池设施")
	var card := GuildLook.card(b, 28, 20)
	for f in opened:
		var row := UI.row(card, 16)
		row.add_child(GuildLook.icon("i_build", 88, "设"))
		var v := UI.col(row, 4)
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		v.add_child(GuildLook.caption(f.name, 32, GuildLook.IVORY, true))
		v.add_child(GuildLook.note(f.note, 27))
		row.add_child(GuildLook.status("%d级" % int(x.works.get(f.id, 0)), "amber"))

func _project(parent: Node, x: Dictionary) -> void:
	GuildLook.section(parent, "建设工程")
	var card := GuildLook.card(parent, 28, 20)
	var v := UI.col(card, 12)
	var p = x.project
	if p == null:
		_plan(v, "level", data.next.level, int(x.level))
		for k in data.next.facilities:
			_plan(v, k, data.next.facilities[k], int(x.works.get(k, 0)))
		return
	var name_: String = guild.pages.cities.target(p.target)
	if p.end > 0:
		v.add_child(GuildLook.caption(name_ + "   施工中", 32, GuildLook.GOLD, true))
		var total := maxf(float(p.end - p.start), 1.0)
		var elapsed := clampf(float(G.now() - p.start), 0.0, total)
		var progress := GuildLook.progress(elapsed, total, 18, "town.project." + site.id)
		GuildLook.sheen(progress)
		v.add_child(progress)
		v.add_child(GuildLook.clock(float(p.end), "剩余 ", guild.changed))
		return
	var head := UI.row(v, 12)
	var copy := UI.col(head, 4)
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copy.add_child(GuildLook.caption(name_ + "   筹备物资", 32, GuildLook.GOLD, true))
	copy.add_child(GuildLook.caption("今日还可捐献 %d 次" % int(data.left), 27, GuildLook.MUTED))
	if guild.can("plan"):
		var cancel := GuildLook.secondary("撤销工程", func():
			confirm("撤销工程", "确定撤销%s？已筹集的物资将转入同盟仓库。" % name_, func(): await guild.act("town.cancel", {"cityId": site.id})))
		cancel.custom_minimum_size = Vector2(236, 88)
		head.add_child(cancel)
	for k in p.need:
		var h := UI.row(v, 8)
		h.add_child(GuildLook.icon(k, 64, UI.nm(k)))
		var amounts := UI.col(h, 4)
		var have := int(p.have.get(k, 0))
		var amount := mini(int(p.need[k]) - have, int(cfg.donate[k].amount))
		amounts.add_child(GuildLook.caption("%s   %d / %d" % [UI.nm(k), have, int(p.need[k])], 28, GuildLook.TEXT))
		amounts.add_child(GuildLook.progress(have, p.need[k], 14, "town.need." + site.id + "." + str(k)))
		var give := GuildLook.button("捐献 %d" % amount if amount else "已筹齐", func(): await guild.act("town.donate", {"cityId": site.id, "kind": k}), "btn_dark", Vector2(236, 88), 30)
		give.disabled = not (guild.can("donate") and data.left > 0 and amount > 0 and G.have(k) >= amount)
		h.add_child(give)

## 筹备中的工程，仓库补齐所缺；动用的是全盟物资，先问一句。
func _fund(p: Dictionary) -> Button:
	var cost := {}
	for k in p.need:
		cost[k] = int(p.need[k]) - int(p.have.get(k, 0))
	var fund := GuildLook.button("仓库补足" if stocked(cost) else "仓库不足", func():
		confirm("仓库补足", "动用同盟仓库补齐「%s」所缺物资并开工？" % guild.pages.cities.target(p.target), func(): await guild.act("town.fund", {"cityId": site.id})), "btn_red", Vector2(0, 96), 36)
	fund.disabled = not stocked(cost)
	return fund

func _plan(parent: Node, key: String, price, lv: int) -> void:
	var locked: bool = key != "level" and lv >= data.town.level
	var row := UI.row(parent, 16)
	var copy := UI.col(row, 6)
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copy.add_child(GuildLook.caption("%s   %s" % [guild.pages.cities.target(key), "已满级" if price == null else "%d级 → %d级" % [lv, lv + 1]], 32, GuildLook.IVORY, true))
	if price == null:
		return
	copy.add_child(UI.amounts(price.cost))
	copy.add_child(GuildLook.caption("工期 " + UI.duration(G.ms(price.seconds)), 27, GuildLook.MUTED))
	if guild.can("plan"):
		var k := GuildLook.secondary("先升城池" if locked else "设为目标", func(): await guild.act("town.plan", {"cityId": site.id, "target": key}), not locked)
		k.custom_minimum_size = Vector2(210, 88)
		k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(k)

func farms_open() -> bool:
	var f: Dictionary = cfg.farm
	return f.limit and f.range and f.from and f.levels != null and not f.levels.is_empty()

func _farms(parent: Node) -> void:
	GuildLook.section(parent, "周边农田")
	var card := GuildLook.card(parent, 24, 18)
	if not farms_open():
		card.add_child(GuildLook.caption("规则待定", 28, GuildLook.MUTED))
		return
	card.add_child(GuildLook.caption("已建 %d / %d，城池周边 %d 格内可建" % [data.farms.size(), int(cfg.farm.limit), int(cfg.farm.range)], 28, GuildLook.MUTED))
	for f in data.farms:
		var row := GuildLook.link(parent, "农田  %d级" % int(f.level), "i_farm", func(): guild.visit(f), "%s   %s" % [G.xy(f.q, f.r), "" if f.end else "日产粮食 %s" % UI.num(cfg.farm.levels[int(f.level) - 1].daily) if f.level > 0 else ""])
		if f.end:
			var left := GuildLook.clock(float(f.end), "施工中 ", guild.changed)
			var h: Node = row.find_children("*", "HBoxContainer", true, false)[0]
			h.add_child(left)
			h.move_child(left, h.get_child_count() - 2)
