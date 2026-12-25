class_name Power extends Node
## 战力：格式、胜算、增幅动效与构成页。数值全由服务器给出，此处只管显示。
var main
var _badge: Button
var _num: Label
var _seen := {} ## 上次所见的各项构成
var _who := ""
var _shown := 0.0
var _gain := 0
var _due := 0.0
var _pop: Control
var _pop_num: Label
var _pop_gain: Label
var _pop_left := 0.0
var _roll: Tween
var _tips := []
var _tips_at := -1
const PARTS := [["heroes", "武将", "xp"], ["troops", "兵力", "spear"], ["buildings", "建筑", "wood"], ["techs", "科技", "book"], ["gear", "装备", "ore"]]
const TONES := {"sure": Color("8fc06a"), "ahead": Color("b9c46a"), "even": Color("e0b45a"), "hard": Color("e08a4a"), "dire": Color("f0705a")}
const GOLD := Color("f3d58e")

static func total() -> int:
	return int(G.player.get("power", {}).get("total", 0))

## 我方与敌方战力之比所对应的胜算。
static func verdict(mine: float, foe: float) -> Dictionary:
	for v in G.cfg.power.verdicts:
		if mine >= foe * float(v.ratio):
			return v
	return G.cfg.power.verdicts.back()

static func mark(size: int) -> TextureRect:
	return UI.art("res://art/nav/campaign.png", size)

## 图与数的一小条；width 大于零则缩字以不出格。
static func chip(n, size := 32, tone := GOLD, width := 0.0) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(mark(int(size * 1.3)))
	var l := UI.title(UI.num(n), size, tone)
	if width > 0:
		UI.fit(l, width - size * 1.3 - 6)
	h.add_child(l)
	return h

static func seal(mine: float, foe: float, size := 34) -> Label:
	return stamp(verdict(mine, foe).id, size)

static func stamp(id: String, size := 34) -> Label:
	var v := G.find(G.cfg.power.verdicts, id)
	var l := UI.title(v.name, size, TONES[id])
	UI.outline(l, 5)
	return l

## 两军对看：我方几何、敌方几何、胜算如何。
static func versus(parent: Node, mine: int, foe: int, who := "我军") -> void:
	var r := UI.row(parent, 14)
	r.add_child(UI.label(who, 27, UI.DIM))
	r.add_child(chip(mine, 32))
	UI.spacer(r)
	r.add_child(seal(mine, foe, 38))
	UI.spacer(r)
	r.add_child(UI.label("敌军", 27, UI.DIM))
	r.add_child(chip(foe, 32, Color("d99a86")))

## 以最强的一队相较；full 为演武，按满编计。
static func best(full := false) -> Dictionary:
	var top := {}
	for t in G.player.teams.values():
		if top.is_empty() or int(t.get("full" if full else "ready", 0)) > int(top.n):
			top = {"n": int(t.get("full" if full else "ready", 0)), "id": t.teamId}
	return top

static func facing(parent: Node, foe: int, full := false, rank := 0) -> void:
	if foe <= 0:
		return
	var b := best(full)
	if b.is_empty():
		parent.add_child(UI.label("敌军战力 %s" % UI.num(foe), 30, UI.BRONZE))
	else:
		versus(parent, b.n, foe, "第%s队" % b.id)
		hint(parent, G.player.teams[b.id], b.n, foe, rank)

## 敌强而多半强在品阶，且尚有一系够得着下一阶：指一条路，点了便去兵营。
static func hint(parent: Node, team: Dictionary, mine: int, foe: int, rank: int) -> void:
	if rank < 2 or mine <= 0 or float(mine) / foe >= float(G.find(G.cfg.power.verdicts, "even").ratio) or G.keep() < 4:
		return
	var lag := 0.0
	var way := false
	for h in team.heroIds:
		var c := Corps.of(G.get_cfg("heroes", h).troop)
		var step := float(G.cfg.corps.step) / 100
		lag += log((1 + step * (rank - 1)) / (1 + step * (int(c.rank) - 1))) / team.heroIds.size()
		var next: Array = Corps.tree(G.get_cfg("heroes", h).troop).steps
		way = way or int(c.rank) < rank and G.keep() >= int(next[mini(int(c.rank), 7)].keep)
	# 武、谋、统同升，折成战力之差；占去一半以上方算主因
	var due := lag * float(G.cfg.power.exponent) * (float(G.cfg.power.stats.main) + float(G.cfg.power.stats.guard))
	if not way or due < log(float(foe) / mine) / 2:
		return
	var b := UI.button("敌军%s，进阶兵种可应对" % Corps.step_of(rank), func():
		UI.close_all()
		await UI.root.goto_quest({"metric": "corps"}))
	b.add_theme_font_size_override("font_size", 28)
	b.icon = Crest.portrait(G.get_cfg("heroes", team.heroIds[0]).troop, rank)
	b.add_theme_constant_override("icon_max_width", 48)
	parent.add_child(b)

## 地块上现有的守军；view 为该格的 map.view。有主之地与主城不知其内，返回空。
static func guard(view: Dictionary, field: Dictionary) -> Dictionary:
	var q := int(field.at.q)
	var r := int(field.at.r)
	for c in view.get("cities", []):
		var waves: Array = G.find(G.cfg.map.cities, c.id).get("waves", [])
		return waves[int(c.broken)] if c.get("allianceId") == null and int(c.broken) < waves.size() else {}
	for c in view.get("camps", []):
		if field.action == "raid":
			return G.cfg.map.guards[int(c.level) - 1].enemy
	var here: Dictionary = view.tiles[0] if view.get("tiles", []).size() else {}
	if here.is_empty() or here.home != null or not (field.action == "sweep" or field.action == "occupy" and here.owner == null):
		return {}
	for t in G.cfg.map.tiles:
		if int(t.q) == q and int(t.r) == r:
			if int(t.level) < 1:
				return {}
			var foes: Array = G.cfg.map.guards[int(t.level) - 1].foes
			return foes[absi(q * 7 + r * 13) % foes.size()]
	return {}

# ---- 顶栏与增幅 ----
func badge() -> Button:
	_badge = Button.new()
	_badge.custom_minimum_size = Vector2(230, 52)
	for k in ["normal", "hover", "pressed", "focus"]:
		_badge.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	UI.juice(_badge)
	_badge.pressed.connect(open)
	var h := chip(0, 36)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.alignment = BoxContainer.ALIGNMENT_END
	_badge.add_child(h)
	_num = h.get_child(1)
	G.player_changed.connect(_look)
	_look()
	return _badge

func _look() -> void:
	var p: Dictionary = G.player.get("power", {})
	if p.is_empty():
		return
	var parts: Dictionary = p.parts
	if _seen.is_empty() or _who != G.player.id:
		_who = G.player.id
		_shown = p.total
		_num.text = UI.num(p.total)
	else:
		# 只看涨了的几项：损兵的同时落成一屋，也照样报喜
		var up := 0
		for k in parts:
			up += maxi(0, int(parts[k]) - int(_seen[k]))
		if up > 0:
			_gain += up
			_due = 0.4
		elif int(p.total) != int(_shown) and _gain == 0:
			_shown = p.total
			_num.text = UI.num(p.total)
	_seen = parts.duplicate()

func _process(d: float) -> void:
	if _pop != null:
		_pop_left -= d
		if _pop_left <= 0:
			_fly()
	if _gain == 0:
		return
	# 战斗、剧情与招贤揭晓之中先记着，免得搅扰或泄了底，回来一并报
	if main.get_children().any(func(c): return not c.is_queued_for_deletion() and (c is Story or c is Show or c.get("skipping") != null or c.get("results") != null)):
		return
	_due -= d
	if _due <= 0:
		_raise()

## 屏上一道墨痕，总数滚动，旁注所增；尚未收去又有新增，便在原处接着滚。
func _raise() -> void:
	var fresh := _pop == null
	var more := _gain
	_gain = 0
	if fresh:
		_pop = Control.new()
		UI.cover(_pop)
		_pop.z_index = 72
		main.add_child(_pop)
		var w: float = main.size.x
		var y: float = main.size.y * 0.22
		var ink := UI.image(load("res://art/ui/ink.png"))
		ink.size = Vector2(w * 0.86, 176)
		ink.position = Vector2(w * 0.07, y)
		ink.pivot_offset = ink.size / 2
		_pop.add_child(ink)
		# 叠一层反向的墨，亮底上字才压得住
		var under := UI.image(ink.texture)
		under.size = ink.size
		under.flip_h = true
		ink.add_child(under)
		ink.create_tween().tween_property(ink, "scale:x", 1.0, 0.24).from(0.2).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.position = Vector2(0, y + 38)
		row.size = Vector2(w, 100)
		_pop.add_child(row)
		row.add_child(mark(84))
		row.add_child(UI.title("战力", 38, UI.BRONZE))
		_pop_num = UI.title("", 62, GOLD)
		row.add_child(_pop_num)
		_pop_gain = UI.title("", 46, Color("a9d67c"))
		row.add_child(_pop_gain)
		for l in [_pop_num, _pop_gain]:
			UI.outline(l, 12)
		_pop.set_meta("sum", 0)
		_pop.modulate.a = 0
		_pop.create_tween().tween_property(_pop, "modulate:a", 1.0, 0.14)
		Sfx.play("star", 0.03, -3.0)
		Sfx.buzz(18)
	else:
		Sfx.play("tab", 0.05, -4.0)
	var sum: int = _pop.get_meta("sum") + more
	_pop.set_meta("sum", sum)
	_pop_gain.text = "+%s" % UI.num(sum)
	_pop_gain.pivot_offset = _pop_gain.size / 2
	_pop_gain.create_tween().tween_property(_pop_gain, "scale", Vector2.ONE, 0.3).from(Vector2.ONE * 1.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _roll != null:
		_roll.kill()
	_roll = create_tween()
	_roll.tween_method(func(v: float):
		_shown = v
		_num.text = UI.num(v)
		if _pop_num != null:
			_pop_num.text = UI.num(v), _shown, float(total()), 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_pop_left = 1.5

func _fly() -> void:
	var p := _pop
	_pop = null
	_pop_num = null
	_pop_gain = null
	var t := p.create_tween().set_parallel()
	t.tween_property(p, "position:y", -70.0, 0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(p, "modulate:a", 0.0, 0.28)
	t.chain().tween_callback(p.queue_free)
	if _badge.is_visible_in_tree():
		_badge.pivot_offset = _badge.size / 2
		_badge.create_tween().tween_property(_badge, "scale", Vector2.ONE, 0.4).from(Vector2.ONE * 1.18).set_delay(0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ---- 构成与建言 ----
func open() -> void:
	_tips_at = -1
	UI.page("战力", "p_rank", _page, 0.2)

func _ask() -> void:
	_tips_at = total()
	var d = await G.req("power.detail", {}, true)
	if d != null:
		_tips = d.advice
		var m := UI.top_modal()
		if m != null and m.get_meta("builder").get_method() == "_page":
			UI.refresh_modal(true)

func _page(b: Node) -> void:
	if _tips_at != total():
		_ask()
	var p: Dictionary = G.player.power
	var top := UI.card(b, UI.BRONZE)
	var n := chip(p.total, 84)
	n.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(n)
	for x in PARTS:
		var v := int(p.parts[x[0]])
		var r := UI.row(top, 14)
		r.add_child(UI.icon(x[2], 48))
		var name_ := UI.label(x[1], 30)
		name_.custom_minimum_size.x = 150 if Lang.en else 84
		r.add_child(name_)
		var bar := UI.bar(v, maxf(p.total, 1), 16)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(bar)
		var num_ := UI.title(UI.num(v), 32, GOLD if v else UI.DIM)
		num_.custom_minimum_size.x = 170
		num_.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(num_)
	top.add_child(UI.label("武将与装备仅统计最强的 %d 位，其他玩家仅可见总战力。" % int(G.cfg.power.heroes), 26, UI.DIM, true))
	b.add_child(UI.title("推荐提升", 40))
	if _tips.is_empty():
		b.add_child(UI.label("暂无可提升项，请先积攒资源。", 30, UI.DIM))
	for x in _tips:
		_tip(b, x)
	b.add_child(UI.title("战力对比", 40))
	var key := UI.card(b)
	var row := UI.row(key, 8)
	for v in G.cfg.power.verdicts:
		var c := UI.col(row, 0)
		c.add_child(UI.mid(UI.title(v.name, 34, TONES[v.id])))
		c.add_child(UI.mid(UI.label("%d%%↑" % roundi(100 * float(v.ratio)) if float(v.ratio) > 0 else "更低", 26, UI.DIM)))
	key.add_child(UI.label("敌我战力比值。战力持平时胜率约50%，高出20%时约80%。实际胜负受兵种克制、地形与战法影响。", 26, UI.DIM, true))

func _tip(b: Node, x: Dictionary) -> void:
	var say := ""
	var art: Control
	var go: Callable
	var hero: String = x.get("hero", x.id)
	match x.kind:
		"level", "star", "cultivate", "talent":
			say = {"level": "%s升级", "star": "%s升星", "cultivate": "%s提升修为", "talent": "%s升级天赋"}[x.kind] % G.get_cfg("heroes", hero).name
			go = func(): await _leave("heroes"); main.panels.hero(hero)
		"skill":
			say = "升级战法「%s」" % G.get_cfg("tactics", x.id).name
			go = func(): await _leave("heroes"); main.panels.hero(hero)
		"enhance":
			say = "强化「%s」" % G.get_cfg("equipment", G.gear(x.id).get("recipeId", "")).get("name", "")
			go = func(): await _leave("heroes"); main.panels.armory.item(x.id)
		"wear":
			say = "%s佩戴「%s」" % [G.get_cfg("heroes", hero).name, G.get_cfg("equipment", G.gear(x.id).get("recipeId", "")).get("name", "")]
			go = func(): await _leave("heroes"); main.panels.armory.equip(hero, int(x.slot))
		"build":
			say = "建造%s" % G.get_cfg("buildings", x.id).name
			art = UI.icon("wood", 96)
			go = func(): await _leave("city"); main.panels.building(x.id)
		"tech":
			say = "研究「%s」" % G.get_cfg("techs", x.id).name
			art = UI.icon("book", 96)
			go = func(): await _leave("city"); main.panels.academy.open(x.id)
		"corps":
			say = "%s进阶" % G.get_cfg("troops", x.id).name
			art = UI.icon(x.id, 96)
			go = func(): await _leave("city"); main.panels.corps.open(true)
		"train":
			say = "训练%s" % G.get_cfg("troops", x.id).name
			art = UI.icon(x.id, 96)
			go = func(): await _leave("city"); main.panels.barracks()
	if art == null:
		art = UI.face(hero, Vector2(104, 118))
	var r := UI.row(UI.card(b, UI.BRONZE if x.ok else UI.EDGE), 18)
	r.add_child(art)
	var v := UI.col(r, 4)
	v.add_child(UI.label(say, 33, UI.TEXT, true))
	var h := UI.row(v, 14)
	h.add_child(UI.title("+%s" % UI.num(x.gain), 34, Color("a9d67c")))
	h.add_child(UI.label("可立即提升" if x.ok else "资源或队列不足", 26, UI.DIM))
	r.add_child(UI.button("前往", go, x.ok))

func _leave(tab: String) -> void:
	UI.close_all()
	await main.go(tab)
