extends Node
## 铁匠铺：锻造、兵库、强化洗练与套装。
var main
var tab := "make"
var slot := 0
var pick := ""

func open(which := "make") -> void:
	if G.keep() < 5:
		UI.toast("铁匠铺需主城 5 级")
		return
	tab = which
	UI.page("铁匠铺", "p_armory", func(b):
		b.add_child(UI.amounts({"ore": G.have("ore"), "steel": G.have("steel"), "whet": G.have("whet"), "coin": G.have("coin")}))
		UI.tabs(b, [["make", "锻造"], ["store", "兵库"], ["sets", "套装"]], tab, func(k): tab = k)
		if tab != "sets":
			var list := []
			for i in 4:
				list.append([str(i), G.cfg.gear.slots[i]])
			UI.tabs(b, list, str(slot), func(k):
				slot = int(k)
				pick = "")
		match tab:
			"make": _make(b)
			"store": _store(b)
			"sets": _sets(b)
		pass, 0.2)

func set_of(r: Dictionary) -> Dictionary:
	return G.find(G.cfg.gear.sets, r.set)

func mods(d: Dictionary) -> String:
	var out := PackedStringArray()
	for k in d:
		out.append("%s +%d%%" % [UI.nm(k), int(d[k])])
	return "、".join(out)

func _make(b: Node) -> void:
	var level := int(G.player.buildings.forge)
	var list: Array = G.cfg.equipment.filter(func(x): return int(x.slot) == slot)
	if pick == "":
		pick = list[0].id
	var r := G.get_cfg("equipment", pick)
	var ok: bool = level >= int(r.level)
	var cost: Dictionary = r.cost.duplicate()
	var cut := int(G.player.get("city", {}).get("bonuses", {}).get("forge", 0))
	for k in cost:
		var discount := cut + (int(G.effect("forge").forgeBonus) if k == "coin" else 0)
		cost[k] = ceili(float(cost[k]) * (100 - discount) / 100.0)
	var v0 := UI.foot(b, 380)
	var h := UI.row(v0, 24)
	h.add_child(UI.art("res://art/gear/%s.png" % r.id, 210))
	var v := UI.col(h, 8)
	v.add_child(UI.title(r.name, 44, UI.QUALITY[r.grade].lightened(0.3)))
	v.add_child(UI.label("%s   %s +%d   词条 %d" % [G.cfg.gear.slots[int(r.slot)], UI.nm(r.stat), int(r.bonus), int(G.cfg.gear.rules.affixSlots[r.grade])], 30, UI.BRONZE))
	v.add_child(UI.amounts(cost, true))
	if r.set != "":
		var s := set_of(r)
		v0.add_child(UI.label("套装「%s」 两件：%s；四件：%s" % [s.name, mods(s.two), mods(s.four)], 26, UI.GREEN, true))
	h.add_child(UI.button("锻造" if ok else "%d级" % int(r.level), func():
		var d = await G.req("equip.forge", {"recipeId": r.id})
		if d != null:
			UI.sparks(UI.root.size * Vector2(0.18, 0.88), Color("ff9a4a"), 60)
			UI.banner(r.name, "、".join(d.item.affixes.map(affix)), "level"), true, ok and UI.affordable(cost)))
	var g := UI.grid(b, 4)
	for x in list:
		var n: int = G.player.equipment.filter(func(y): return y.recipeId == x.id).size()
		var c := UI.cell("res://art/gear/%s.png" % x.id, x.name, Vector2(0, 224), x.id == pick, "locked" if level < int(x.level) else "×%d" % n if n else "", func():
			pick = x.id
			UI.refresh_modal(true))
		_grade(c, x.grade)
		g.add_child(c)

func _grade(c: Control, grade: String) -> void:
	var bar := ColorRect.new()
	bar.color = UI.QUALITY[grade]
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -8
	bar.offset_left = 24
	bar.offset_right = -24
	bar.offset_bottom = -3
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bar)

func affix(a: Dictionary) -> String:
	var flat: bool = G.find(G.cfg.gear.affixes, a.id).get("flat", false)
	return "%s +%d%s" % [UI.nm(a.id), int(a.value), "" if flat else "%"]

func sorted(which: int) -> Array:
	var list: Array = G.player.equipment.filter(func(g): return int(G.get_cfg("equipment", g.recipeId).slot) == which)
	var worth := func(g): return G.gear_bonus(g) + g.affixes.size() * 6
	list.sort_custom(func(a, b): return worth.call(a) > worth.call(b))
	return list

func _store(b: Node) -> void:
	var list := sorted(slot)
	var junk: Array = list.filter(func(g): return G.wearer(g.id) == "" and not g.get("locked", false) and int(g.level) == 0 and G.get_cfg("equipment", g.recipeId).grade in ["凡", "良"])
	var h := UI.row(b)
	h.add_child(UI.label("共 %d 件" % list.size(), 28, UI.DIM))
	if junk.size():
		UI.dock(b).add_child(UI.button("熔炼凡良闲置（%d）" % junk.size(), func(): await _melt(junk)))
	if list.is_empty():
		UI.empty(b, "res://art/gear/%s.png" % ["gear1", "gear3", "gear17", "gear27"][slot], "暂无此类装备，可在锻造处打造。")
	var g := UI.grid(b, 4)
	for x in list:
		g.add_child(tile(x, func(): item(x.id)))

func _melt(list: Array) -> bool:
	var d = await G.req("equip.salvage", {"itemIds": list.slice(0, 50).map(func(x): return x.id)})
	if d != null:
		UI.reward_toast(d.rewards)
	return d != null

func tile(x: Dictionary, act: Callable, on := false) -> Button:
	var r := G.get_cfg("equipment", x.recipeId)
	var c := UI.cell("res://art/gear/%s.png" % r.id, r.name, Vector2(0, 224), on, "+%d" % int(x.level) if int(x.level) else "", act)
	_grade(c, r.grade)
	var who := G.wearer(x.id)
	if who != "":
		var f := UI.face(who, Vector2(58, 64))
		f.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		f.position += Vector2(-66, 8)
		c.add_child(f)
	elif x.get("locked", false):
		var k := UI.art("res://art/orn/lock.png", 38)
		k.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		k.position += Vector2(-48, 10)
		c.add_child(k)
	return c

## 单件详情：强化、洗练、上锁、熔炼。
func item(id: String) -> void:
	UI.modal("装备", func(b):
		var x := G.gear(id)
		if x.is_empty():
			b.add_child(UI.label("此物已熔。", 30, UI.DIM))
			return
		var r := G.get_cfg("equipment", x.recipeId)
		var rules: Dictionary = G.cfg.gear.rules
		var h := UI.row(b, 24)
		h.add_child(UI.art("res://art/gear/%s.png" % r.id, 260))
		var v := UI.col(h, 8)
		v.add_child(UI.title("%s +%d" % [r.name, int(x.level)] if int(x.level) else r.name, 46, UI.QUALITY[r.grade].lightened(0.3)))
		v.add_child(UI.label("%s   %s +%d" % [G.cfg.gear.slots[int(r.slot)], UI.nm(r.stat), G.gear_bonus(x)], 32, UI.BRONZE))
		for a in x.affixes:
			v.add_child(UI.label(affix(a), 30, UI.GREEN))
		var who := G.wearer(id)
		if who != "":
			v.add_child(UI.label("由%s佩戴" % G.get_cfg("heroes", who).name, 26, UI.DIM))
		if r.set != "":
			_suit(b, set_of(r), who)
		var up := UI.row(UI.card(b))
		var uv := UI.col(up, 4)
		var lv := int(x.level)
		uv.add_child(UI.label("强化 %d / %d   每级 +%d%%" % [lv, int(rules.maxLevel), int(rules.perLevel)], 32))
		var cost := {"ore": int(rules.enhance.ore) * (lv + 1), "coin": int(rules.enhance.coin) * (lv + 1)}
		var cap := mini(int(rules.maxLevel), int(G.player.buildings.forge))
		if lv < cap:
			uv.add_child(UI.amounts(cost, true))
		else:
			uv.add_child(UI.label("强化等级不能超过铁匠铺等级" if lv < int(rules.maxLevel) else "已至极境", 26, UI.DIM, true))
		var hone := UI.button("强化", func():
			if await G.req("equip.enhance", {"itemId": id}) != null:
				Sfx.play("hit_shield", 0.05)
				UI.sparks(UI.root.size * Vector2(0.24, 0.36), Color("ff9a4a"), 40), true, lv < cap and UI.affordable(cost))
		var re := UI.row(UI.card(b))
		var rv := UI.col(re, 4)
		rv.add_child(UI.label("洗练：重铸全部词条", 32))
		rv.add_child(UI.amounts(rules.reforge, true))
		var recast := UI.button("洗练", func():
			if await G.req("equip.reforge", {"itemId": id}) != null:
				Sfx.play("build")
				UI.sparks(UI.root.size * Vector2(0.24, 0.36), Color("8fb0c4"), 40), false, UI.affordable(rules.reforge))
		var acts := UI.row(UI.dock(b))
		var kept: bool = x.get("locked", false)
		acts.add_child(UI.glyph("g_lock" if kept else "g_unlock", "点此解锁" if kept else "点此上锁", func(): await G.req("equip.lock", {"itemId": id})))
		for k in [UI.button("熔炼", func():
			var modal := UI.top_modal()
			if await _melt([x]):
				UI.close_if(modal), false, who == "" and not kept), recast, hone]:
			acts.add_child(UI.wide(k)), 0.8)

func _suit(b: Node, s: Dictionary, who := "") -> void:
	var n := 0
	if who != "":
		for e in G.player.heroes[who].equipment:
			if e != null and G.get_cfg("equipment", G.gear(e).recipeId).set == s.id:
				n += 1
	var v := UI.card(b)
	v.add_child(UI.label("套装「%s」" % s.name, 32, UI.BRONZE))
	v.add_child(UI.label(s.note, 26, UI.DIM, true))
	for k in [[2, "两件", s.two], [4, "四件", s.four]]:
		v.add_child(UI.label("%s：%s" % [k[1], mods(k[2])], 28, UI.GREEN if n >= k[0] else UI.TEXT, true))

func _sets(b: Node) -> void:
	for s in G.cfg.gear.sets:
		_suit(b, s)
		var g := UI.grid(b, 4)
		for r in G.cfg.equipment:
			if r.set == s.id:
				var n: int = G.player.equipment.filter(func(y): return y.recipeId == r.id).size()
				var c := UI.cell("res://art/gear/%s.png" % r.id, r.name, Vector2(0, 200), false, "×%d" % n if n else "", func():
					tab = "make"
					slot = int(r.slot)
					pick = r.id
					UI.refresh_modal(true))
				_grade(c, r.grade)
				g.add_child(c)

## 武将页上换装。
func equip(hero: String, at: int) -> void:
	UI.modal("更换%s" % G.cfg.gear.slots[at], func(b):
		var now = G.player.heroes[hero].equipment[at]
		if now != null:
			UI.share(UI.dock(b), [UI.button("卸下", func():
				var modal := UI.top_modal()
				if await G.req("hero.equip", {"heroId": hero, "slot": at, "itemId": null}) != null:
					UI.close_if(modal)), UI.button("详情", func(): item(now))])
		var list := sorted(at).filter(func(x): return x.id != now)
		if list.is_empty():
			b.add_child(UI.label("暂无此类装备，可去铁匠铺锻造。", 30, UI.DIM, true))
			UI.dock(b).add_child(UI.button("前往铁匠铺", func():
				UI.close_all()
				slot = at
				open("make"), true))
		for x in list:
			var r := G.get_cfg("equipment", x.recipeId)
			var row := UI.row(UI.card(b), 18)
			row.add_child(UI.art("res://art/gear/%s.png" % r.id, 120))
			var v := UI.col(row, 2)
			v.add_child(UI.label("%s +%d" % [r.name, int(x.level)] if int(x.level) else r.name, 32, UI.QUALITY[r.grade].lightened(0.3)))
			v.add_child(UI.label("%s +%d" % [UI.nm(r.stat), G.gear_bonus(x)], 28, UI.BRONZE))
			v.add_child(UI.label("、".join(x.affixes.map(affix)), 25, UI.DIM, true))
			var who := G.wearer(x.id)
			if who != "":
				v.add_child(UI.label("由%s佩戴" % G.get_cfg("heroes", who).name, 25, UI.DIM))
			row.add_child(UI.button("佩戴", func():
				var modal := UI.top_modal()
				if await G.req("hero.equip", {"heroId": hero, "slot": at, "itemId": x.id}) != null:
					UI.close_if(modal), true)), 0.8)
