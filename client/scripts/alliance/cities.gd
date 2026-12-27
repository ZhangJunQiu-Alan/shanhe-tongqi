extends "page.gd"

const PAGE := 5
const TIER_TINT := [Color.WHITE, Color("e7e2cc"), Color("c9dcea"), Color("efd1a7"), Color("dcd0ec"), Color("ffdea4")]
var offsets := {"cities": 0, "land": 0}
var cache := {}
var pending := {}
var revision := 0

func reset() -> void:
	revision += 1
	cache.clear()
	pending.clear()

func reload() -> void:
	await guild.pages.town.reload()
	if guild._window not in UI._modals or guild.tab != "arms":
		return
	if guild.pages.arms.section == "land":
		guild.pages.land.refresh_map()
		return
	if guild.pages.arms.section != "cities":
		return
	var key: String = offsets.get("filter", "cities")
	var ids := _ids(key)
	var start := _offset(key, ids)
	var version := revision
	for id in ids.slice(start, start + PAGE):
		if not cache.has(id) or pending.has(id):
			continue
		pending[id] = true
		var d = await guild.request("town.info", {"cityId": id}, true)
		if revision != version:
			return
		pending.erase(id)
		if d is Dictionary:
			cache[id] = d

func build(b: Node) -> void:
	var own := _ids("cities")
	var others := _ids("land")
	var key: String = offsets.get("filter", "cities")
	var tabs := GuildLook.segments(b, [["cities", "本盟 %d" % own.size()], ["land", "其他 %d" % others.size()]], key, func(k):
		offsets["filter"] = k
		UI.refresh_modal(true))
	for button in tabs.get_children():
		button.custom_minimum_size.y = 88
	var ids := own if key == "cities" else others
	if ids.is_empty():
		GuildLook.empty(b, "尚未占领城池" if key == "cities" else "暂无其他城池", "i_keep")
		return
	var start := _offset(key, ids)
	for id in ids.slice(start, start + PAGE):
		_card(b, str(id), key)
	if ids.size() > PAGE:
		var pager := UI.row(b, 12)
		pager.alignment = BoxContainer.ALIGNMENT_CENTER
		var pages := ceili(float(ids.size()) / PAGE)
		for step in [-PAGE, PAGE]:
			if step > 0:
				pager.add_child(UI.mid(GuildLook.caption("%d / %d" % [start / PAGE + 1, pages], 28, GuildLook.BRONZE)))
			var button := GuildLook.secondary("上一页" if step < 0 else "下一页", func():
				offsets[key] = start + step
				UI.refresh_modal(true), start + step >= 0 and start + step < ids.size())
			button.custom_minimum_size = Vector2(188, 88)
			pager.add_child(button)

func _offset(key: String, ids: Array) -> int:
	return clampi(int(offsets[key]), 0, maxi(0, (ids.size() - 1) / PAGE * PAGE))

func _ids(key: String) -> Array:
	if key == "cities":
		return a.cities.duplicate()
	var sites: Array = G.cfg.map.cities.filter(func(x): return x.id not in a.cities)
	var home = G.player.get("home")
	if home is Dictionary:
		sites.sort_custom(func(x, y): return _distance(x, home) < _distance(y, home))
	return sites.map(func(x): return x.id)

func _distance(site: Dictionary, home: Dictionary) -> int:
	var q := int(site.q - home.q)
	var r := int(site.r - home.r)
	return maxi(absi(q), maxi(absi(r), absi(q + r)))

func _card(parent: Node, id: String, group: String) -> void:
	var site := G.find(G.cfg.map.cities, id)
	if site.is_empty():
		return
	var data: Dictionary = cache.get(id, {})
	var x: Dictionary = data.get("town", {})
	var holder = x.get("allianceId", a.id if group == "cities" else null)
	var row: HBoxContainer = guild.pages.arms.detail_row(parent, site.name, guild.town.bind(id), 188)
	row.add_child(picture(site, Vector2(200, 130), holder))
	var content := UI.col(row, 4)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var head := UI.row(content, 10)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(UI.wide(GuildLook.trim(GuildLook.caption(site.name, 34, GuildLook.GOLD, true))))
	for chip in [GuildLook.status("%d档" % int(site.tier)), GuildLook.status("%d级" % int(x.level) if x.has("level") else "—")]:
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(chip)
	var project = x.get("project")
	if project != null and project.end > G.now():
		var work := GuildLook.status("施工中", "blue")
		work.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(work)
	var detail := G.xy(site.q, site.r) + "   " + holder_name(holder)
	if x.is_empty():
		detail += "   读取失败，点此重试" if cache.has(id) else "   读取中…"
	content.add_child(GuildLook.trim(GuildLook.caption(detail, 27, GuildLook.MUTED)))
	var hp_slot := UI.slot(content, 33, 0)
	hp_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hp_line := UI.row(hp_slot, 10)
	hp_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not x.is_empty():
		var full: bool = x.hp >= site.hp
		var bar := GuildLook.progress(x.hp, site.hp, 6 if full else 13, "town.list.hp." + id)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.modulate = Color(0.62, 0.61, 0.59) if full else Color.WHITE
		hp_line.add_child(UI.wide(bar))
		hp_line.add_child(GuildLook.caption("%s / %s" % [UI.num(x.hp), UI.num(site.hp)], 26, GuildLook.MUTED))
	elif not cache.has(id) and not pending.has(id):
		pending[id] = true
		_fetch.call_deferred(id, revision)
	row.add_child(GuildLook.icon("g_next", 40, "›"))

func _fetch(id: String, version: int) -> void:
	if revision != version:
		return
	var d = await guild.request("town.info", {"cityId": id}, true)
	if revision != version:
		return
	pending.erase(id)
	if d is Dictionary or not cache.has(id):
		cache[id] = d if d is Dictionary else {}
	if UI.top_modal() == guild._window:
		UI.refresh_modal(true)

func holder_name(id) -> String:
	if id == a.id:
		return "本盟"
	if id == null:
		return "无主"
	return G.find(guild.war.get("alliances", []), id).get("name", "其他同盟")

func picture(site: Dictionary, size_: Vector2, holder) -> Control:
	var asset := "c_pass" if site.kind == "gate" else "c_own" if holder == a.id else "c_other"
	var mask := Panel.new()
	var corners := UI.box(Color.WHITE, Color.TRANSPARENT, 0, 12)
	mask.add_theme_stylebox_override("panel", corners)
	mask.custom_minimum_size = size_
	mask.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pic := UI.image(GuildLook.texture(asset, "jpg"), TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	pic.modulate = TIER_TINT[clampi(int(site.tier), 0, TIER_TINT.size() - 1)]
	if holder == null:
		pic.modulate *= Color("b2b1a4")
	elif holder != a.id:
		pic.modulate *= Color("e4c7b7")
	mask.add_child(pic)
	UI.cover(pic)
	return mask

func target(key: String) -> String:
	return "城池升级" if key == "level" else G.find(cfg.facilities, key).get("name", key)

func kind(site: Dictionary) -> String:
	return G.find(cfg.cityTypes, site.get("type")).get("name", "关隘")

func effects(parent: Node, site: Dictionary, data: Dictionary) -> void:
	var x: Dictionary = data.town
	var idle: bool = x.get("idle", false)
	if idle:
		var warning := UI.row(parent)
		warning.add_child(line("欠缴维护，已停产，不可驻守", GuildLook.RED, 30))
		if data.upkeep != null and cfg.upkeep.resume == "manual" and guild.can("spend") and x.allianceId == G.player.allianceId:
			var restore := GuildLook.secondary("补缴恢复", func(): await guild.act("town.restore", {"cityId": site.id}), a.stores.get("food", 0) >= data.upkeep.food)
			restore.custom_minimum_size.y = 88
			warning.add_child(restore)
	var daily: Dictionary = data.effect.daily.duplicate()
	daily.coin = int(G.cfg.war.tributeHour[int(site.tier)]) * 24
	var goods := UI.amounts(daily)
	_fact(parent, "每日入仓", GuildLook.caption("已停产", 28, GuildLook.RED) if idle else goods)
	var buffs := PackedStringArray()
	for k in data.effect.stats:
		buffs.append("%s +%s%%" % [stat(k), str(data.effect.stats[k])])
	if site.get("perk", {}).get("stat", "") != "":
		var key: String = site.perk.stat
		var boost := snappedf(site.perk.value * (1.0 + cfg.city.grow * (x.level - 1) / 100.0), 0.1)
		buffs.append("%s +%s%%" % [stat(key) + ("产出" if key in cfg.donate else ""), str(boost)])
	_fact(parent, "成员加成", GuildLook.note("、".join(buffs) if buffs.size() else "无", 28, GuildLook.GREEN if buffs.size() else GuildLook.MUTED))
	if data.effect.reach:
		_fact(parent, "领土范围", GuildLook.caption("+%d 格" % int(data.effect.reach), 28, GuildLook.IVORY))
	if site.kind == "gate" or data.upkeep == null:
		_fact(parent, "维护", GuildLook.caption("关隘无需维护" if site.kind == "gate" else "暂无", 28, GuildLook.MUTED))
	else:
		var due: Dictionary = data.upkeep
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 24)
		box.add_child(GuildLook.caption("粮食 %s / %d小时" % [UI.num(due.food), int(cfg.upkeep.hours)], 28, GuildLook.IVORY))
		if float(due.next) > G.now():
			box.add_child(GuildLook.clock(due.next, "下次 ", guild.changed))
		_fact(parent, "维护", box)

func _fact(parent: Node, name_: String, value: Control) -> void:
	var row := UI.row(parent, 16)
	row.custom_minimum_size.y = 52
	var label := GuildLook.caption(name_, 28, GuildLook.MUTED)
	label.custom_minimum_size.x = 150
	row.add_child(label)
	row.add_child(UI.wide(value))
