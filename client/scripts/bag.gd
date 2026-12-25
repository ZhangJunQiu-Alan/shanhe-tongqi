extends Node
## 行囊：道具与物料，兼管各处就地用道具、增益小标与迁城预览。
var main
var tab := "all"
var pick := ""
var many := 1
const TABS := [["all", "全部"], ["ward", "守城"], ["move", "迁城"], ["march", "行军"], ["buff", "增益"], ["misc", "杂项"]]
const SORT := {"truce": "ward", "wall": "ward", "move": "move", "march": "march", "supply": "march", "buff": "buff", "misc": "misc"}
const AURA := "res://scripts/aura.gd" ## 迁城演出由它自理；没有时只把镜头移过去

func has(id: String) -> int:
	return int(G.player.get("bag", {}).get(id, 0))

func shield() -> Dictionary:
	var s = G.player.get("shield")
	return s if s != null and float(s.until) > G.now() else {}

## 用一份（或数份）；成则返回所得，败则为 null。
func use(id: String, more := {}, said := ""):
	var d = await G.req("item.use", more.merged({"itemId": id}))
	if d != null:
		if d.get("rewards") != null:
			UI.reward_toast(d.rewards)
		elif said != "-":
			Sfx.play("reward")
			UI.toast(said if said != "" else "%s已用" % Lang.say(UI.nm(id)))
	return d

func open(which := "all", id := "") -> void:
	tab = which
	pick = id
	many = 1
	UI.page("行囊", "p_armory", _body, 0.2)

func _list() -> Array:
	return G.cfg.items.filter(func(x): return has(x.id) > 0 and (tab == "all" or SORT[x.kind] == tab))

func _body(b: Node) -> void:
	UI.tabs(b, TABS, tab, func(k):
		tab = k
		pick = "")
	boons(b)
	var list := _list()
	if list.is_empty() and tab == "misc":
		_goods(b)
		return
	if list.is_empty():
		UI.empty(b, UI.item_art("chest_food"), "囊中空空。签到、活跃、周务、清剿与同盟军需皆有所得")
		return
	if not list.any(func(x): return x.id == pick):
		pick = list[0].id
		many = 1
	_detail(b, G.find(list, pick))
	var g := UI.grid(b, 4)
	for x in list:
		_cell(g, x.id, has(x.id), x.id == pick, func():
			pick = x.id
			many = 1
			UI.refresh_modal(true))
	while g.get_child_count() < 4:
		g.add_child(UI.wide(Control.new()))
	if tab == "misc":
		_goods(b)

## 营造、招募、打造所用之物，各有去处，只在此点数。
func _goods(b: Node) -> void:
	b.add_child(UI.label("物料", 32, UI.BRONZE))
	var g := UI.grid(b, 4)
	for k in G.player.items:
		if int(G.player.items[k]) > 0:
			_cell(g, k, int(G.player.items[k]), false, func(): UI.toast("%s：%s" % [Lang.say(UI.nm(k)), UI.num(G.player.items[k])]))

func _cell(g: Node, id: String, n: int, on: bool, action: Callable) -> void:
	var c := UI.cell(UI.item_art(id), UI.nm(id), Vector2(232, 250), on, "", action)
	var l := UI.title("×%s" % UI.num(n), 32, Color("f3dfae"))
	UI.outline(l, 10)
	l.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	l.offset_right = -16
	l.offset_top = 10
	c.add_child(l)
	g.add_child(c)

## 正在生效的庇护与增益，各列余时。
func boons(b: Node) -> void:
	var on := _active()
	if on.is_empty():
		return
	var v := UI.card(b, UI.BRONZE)
	for x in on:
		var r := UI.row(v, 16)
		r.add_child(UI.icon(x[0], 60))
		r.add_child(UI.countdown(x[1], x[2], "%s · 尚余 " % x[3]))
	var s := shield()
	if s.size() and G.rookie():
		v.add_child(UI.label("其后接续免战 %s" % UI.duration(float(s.until) - float(s.from)), 27, UI.BRONZE))

## [图, 起, 止, 名]
func _active() -> Array:
	var out := []
	var p := G.player
	var s := shield()
	if G.rookie():
		var end := float(s.from) if s.size() else float(p.protectedUntil)
		out.append(["truce8", end - G.ms(G.cfg.map.protectionHours * 3600), end, "新手保护"])
	elif s.size():
		out.append(["truce24", float(s.from), float(s.until), "免战"])
	for k in ["yield", "drill", "veil"]:
		var t := float(p.get("buffs", {}).get(k, 0))
		if t > G.now():
			out.append([k, t - maxf(t - G.now(), G.ms(float(G.get_cfg("items", k).hours) * 3600)), t, UI.nm(k)])
	return out

## 顶栏上的小标：一图一余时，点按见详情。
func badges(row: Node) -> void:
	UI.clear(row)
	var on := _active()
	for x in on:
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(104 if on.size() < 3 else 46, 44)
		b.tooltip_text = x[3]
		var h := UI.row(b, 2)
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(UI.icon(x[0], 44))
		var left: float = (float(x[2]) - G.now()) / 60000.0
		if on.size() < 3:
			h.add_child(UI.label("%d时" % ceili(left / 60) if left >= 60 else "%d分" % ceili(left), 23, Color("f0ddb2")))
		b.pressed.connect(func(): open("buff" if x[0] in ["yield", "drill", "veil"] else "ward"))
		row.add_child(b)

func _detail(b: Node, x: Dictionary) -> void:
	var v := UI.card(b, UI.BRONZE)
	var r := UI.row(v, 22)
	r.add_child(UI.art(UI.item_art(x.id), 176))
	var c := UI.col(r, 6)
	c.add_child(UI.title(x.name, 42, Color("f3dfae")))
	c.add_child(UI.label("现有 %d" % has(x.id), 27, UI.BRONZE))
	c.add_child(UI.label(x.desc, 28, UI.TEXT, true))
	if x.has("resource"):
		c.add_child(UI.label("每箱 %s" % UI.num(int(x.value) * (G.keep() + 1)), 27, UI.DIM))
	match x.kind:
		"truce":
			var t: Dictionary = G.cfg.war.truce
			v.add_child(UI.label("可续挂，连续至多 %d 小时；止息后歇 %d 小时。方与人交战须待 %d 小时，失城后须待 %d 小时。两盟交战期内只护主城。" % [int(t.cap), int(t.rest), int(t.feud), int(t.fall)], 26, UI.DIM, true))
			var wait := float(G.player.get("truceAt", 0))
			if wait > G.now():
				v.add_child(UI.countdown(wait - G.ms(float(t.fall) * 3600), wait, "再挂尚余 "))
			_go(v, "挂起免战牌", func(): await use(x.id, {}, "免战牌已高悬"), wait <= G.now())
		"move":
			_go(v, "舆图择址" if x.id == "move_any" else "看看去处", func(): _travel(x.id))
		"march": _marches(v, x.id)
		"supply" when x.id == "vigor": _teams(v)
		"misc" when x.id == "rename": _name(v)
		_:
			var most := _most(x)
			many = clampi(many, 1, maxi(most, 1))
			if x.get("batch", false) and most > 1:
				var h := UI.row(v, 14)
				for d in [-1, 0, 1]:
					if d == 0:
						var n := UI.title("%d" % many, 44, Color("f3dfae"))
						n.custom_minimum_size.x = 110
						UI.center(n)
						h.add_child(n)
						continue
					h.add_child(UI.wide(UI.button("＋" if d > 0 else "－", func():
						many += d
						UI.refresh_modal(true), false, many + d >= 1 and many + d <= most)))
				h.add_child(UI.wide(UI.button("最多", func():
					many = most
					UI.refresh_modal(true), false, many < most)))
			_go(v, "使用" if many == 1 else "使用 %d 份" % many, func():
				var n := many
				many = 1
				await use(x.id, {"count": n}), most > 0)
			if most == 0:
				v.add_child(UI.label({"stamina": "体力已满", "mortar": "城防完好", "chest": "仓库已满"}.get(x.id.get_slice("_", 0), "所积已足"), 27, UI.DIM))

func _go(v: Node, text: String, action: Callable, on := true) -> void:
	v.add_child(UI.button(text, action, true, on))

## 眼下至多用得着几份，与服务器同一算法。
func _most(x: Dictionary) -> int:
	var lack := 0.0
	var p := G.player
	match x.kind:
		"supply": lack = (float(G.cfg.rules.staminaCap) - float(p.stamina)) / float(x.value)
		"wall": lack = (1.0 - wall()) / (float(x.percent) / 100.0)
		"misc": lack = (float(p.get("caps", {}).get("store", G.effect("store").capacity)) - float(p.resources[x.resource])) / (float(x.value) * (G.keep() + 1))
		"buff": return mini(has(x.id), floori((G.ms(G.cfg.war.buffCap * 3600) - maxf(0, float(p.buffs.get(x.id, 0)) - G.now())) / G.ms(float(x.hours) * 3600)))
	return clampi(ceili(lack - 0.0001), 0, mini(has(x.id), 99))

## 城防尚存几成
func wall() -> float:
	var w: Dictionary = G.player.wall
	var c: Dictionary = G.cfg.war.home
	var top := float(c.base) + int(G.player.buildings.wall) * float(c.perLevel)
	return 1.0 if float(w.hp) < 0 else minf(1.0, float(w.hp) / top + (G.now() - float(w.at)) / G.ms(3600) * float(c.regen) / 100.0)

func _marches(v: Node, id: String) -> void:
	var world: Node = main.screen if main.current == "world" else null
	var on: Array = [] if world == null else world.marches.values().filter(func(m): return can(id, m))
	if world == null:
		_go(v, "前往天下", func():
			UI.close_all()
			main.go("world"))
		return
	if on.is_empty():
		v.add_child(UI.label("眼下没有用得上此令的队伍。", 27, UI.DIM, true))
	for m in on:
		var r := UI.row(v, 14)
		if m.status in ["outbound", "returning"]:
			r.add_child(UI.countdown(m.start, m.end, "%s队 %s " % [m.teamId, "返程" if m.status == "returning" else "行军"]))
		else:
			r.add_child(UI.wide(UI.label("%s队 驻于（%d，%d）" % [m.teamId, int(m.to.q), int(m.to.r)], 28)))
		var b := UI.button("急行" if id == "haste" else "回营", func(): await order(id, m), true)
		b.custom_minimum_size.x = 190
		r.add_child(b)

## 这支队伍能否听此令
func can(id: String, m: Dictionary) -> bool:
	if m.playerId != G.player.id or m.get("rallyId") != null or m.get("hush", false) or has(id) < 1:
		return false
	return m.status in ["outbound", "returning"] and int(m.get("hurry", 0)) < int(G.cfg.war.hurry) and float(m.end) > G.now() if id == "haste" else m.status in ["outbound", "returning", "stationed", "working"]

func order(id: String, m: Dictionary) -> void:
	var d = await use(id, {"marchId": m.id}, "-" if id == "haste" else "%s队已回营" % m.teamId)
	if d != null and main.current == "world":
		main.screen._on_push("march.update", d.march)

func _teams(v: Node) -> void:
	if G.player.teams.is_empty():
		v.add_child(UI.label("尚未编成队伍。", 27, UI.DIM))
	for t in G.player.teams.values():
		var r := UI.row(v, 14)
		for h in t.heroIds:
			var c := UI.col(r, 0)
			c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			c.add_child(UI.face(h, Vector2(104, 112)))
			var n := UI.label("%d" % G.vigor(h), 24, UI.DIM)
			UI.center(n)
			c.add_child(n)
		UI.spacer(r)
		var b := UI.button("敬第%s队" % t.teamId, func(): await toast_to(t.teamId), true, tired(t))
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size.x = 230
		r.add_child(b)

func tired(t: Dictionary) -> bool:
	return G.team_vigor(t) < int(G.cfg.rules.vigor.cap)

func toast_to(id: String) -> bool:
	return await use("vigor", {"teamId": id}, "酒过一巡，第%s队精神复振" % id) != null

func _name(v: Node) -> void:
	var r := UI.row(v)
	var e := UI.field("新名号", 16, 88, "", true)
	r.add_child(e)
	r.add_child(UI.button("改名", func():
		var n := e.text.strip_edges()
		e.release_focus()
		if n != "":
			await use("rename", {"name": n}, "名号已更改"), true))

## 体力不足处的就地补给；没有干粮则无此按钮。
func ration(parent: Node, need: int) -> void:
	if int(G.player.stamina) < need and has("stamina") > 0:
		parent.add_child(UI.button("体力不足，用一份干粮（余 %d）" % has("stamina"), func(): await use("stamina")))

# ---- 迁城 ----
func _travel(id: String) -> void:
	if id == "move_any":
		UI.close_all()
		if main.current != "world":
			await main.go("world")
		UI.toast("点一处三级以下的平野空地，选「迁城至此」")
		return
	await preview(id)

## 客户端先粗筛一遍，合适的地块才给出「迁城至此」；准信仍以服务器为凭。
func fits(world: Node, h: Vector2i) -> bool:
	var t: Dictionary = world.tile(h)
	var free: bool = world.owners.get(h) == null and world.homes.get(h) == null and not world.builds.has(h) and not world.holds.has(h)
	return has("move_any") > 0 and free and t.get("cityId") == null and t.get("suburb") == null and t.get("terrain", "") == "plain" and int(t.get("level", 0)) in range(1, int(G.cfg.war.relocate.level) + 1)

func preview(id: String, at := {}) -> void:
	if G.player.home == null:
		UI.toast("请先迁入出生州")
		return
	var d = await G.req("item.plan", at.merged({"itemId": id}))
	if d == null:
		return
	var to = d.get("to")
	var bar = d.stuck if d.stuck != null else d.why
	UI.sheet(UI.nm(id), func(b):
		var r := UI.row(b, 20)
		r.add_child(UI.art("res://art/map/home2.png", 190))
		var c := UI.col(r, 8)
		if to == null:
			c.add_child(UI.label("在本州随处寻一块平野落城，落处动身后方知。" if id == "move_wild" else "尚无去处", 32, UI.TEXT, true))
		else:
			var h := Vector2i(int(to.q), int(to.r))
			var t: Dictionary = _spot(h)
			c.add_child(UI.label("落城于（%d，%d）" % [h.x, h.y], 36, Color("f3dfae")))
			c.add_child(UI.label("%s州 · %d 级%s地" % [G.find(G.cfg.map.regions, t.region).get("name", ""), int(t.level), UI.nm(t.resource)], 28, UI.DIM))
			var old := Vector2i(int(G.player.home.q), int(G.player.home.r)) - h
			c.add_child(UI.label("距旧城 %d 格" % maxi(maxi(absi(old.x), absi(old.y)), absi(old.x + old.y)), 28, UI.DIM))
		b.add_child(UI.label("城中建筑、兵马与库存一并随行；原有领地、分城与营寨仍归你，旧址留作领地，领地已满则弃去。免战与增益照旧。", 27, UI.DIM, true))
		if bar != null:
			b.add_child(UI.label(bar, 31, Color("e08a72"), true))
		b.add_child(UI.button("启程", func(): await _leave(id, at), true, bar == null)), 0.5)

func _spot(h: Vector2i) -> Dictionary:
	return G.cfg.map.tiles[h.y * int(G.cfg.map.width) + h.x + floori(h.y / 2.0)]

func _leave(id: String, at: Dictionary) -> void:
	# 先到大地图，再动身，好看着旧城起、新城落
	UI.close_all()
	if main.current != "world":
		await main.go("world")
	var d = await use(id, at, "-")
	if d == null or main.current != "world":
		return
	var w: Node = main.screen
	w.selected = Vector2i(-999, 0)
	if not ResourceLoader.exists(AURA):
		w._center(G.player.home)
	w._last_center.x = -999
	# 等新城落定再报喜
	await get_tree().create_timer(0.3).timeout
	while is_instance_valid(w) and w.get("aura") != null and w.aura._trip.size():
		await get_tree().process_frame
	UI.toast("新城已立")
