extends GameScreen
var box: VBoxContainer
var tabs: HBoxContainer
var stage: Control
var setting: Control
var pool := []
var selected := "normal"
var _at := 0
var _week := -1
var _drawing := false
var _open_now := true

func setup() -> void:
	setting = Control.new()
	UI.cover(setting)
	setting.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(setting)
	move_child(setting, 0)
	stage = Control.new()
	UI.cover(stage)
	stage.clip_contents = true
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(stage)
	move_child(stage, 1)
	_scene()
	var t := Timer.new()
	t.wait_time = 5.0
	t.autostart = true
	add_child(t)
	t.timeout.connect(func():
		var open := _open(_config())
		if _open_now != open:
			refresh()
		_next())
	UI.spacer(body)
	tabs = UI.row(body)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.skin("silk", 40))
	body.add_child(p)
	box = UI.col(p)
	Dragon.warm(stage)

func _config() -> Dictionary:
	return G.find(G.cfg.pools, selected)

func _fated() -> Array:
	var list: Array = _config().fated
	return list[int(G.player.week) % list.size()] if not list.is_empty() else []

func _scene() -> void:
	_week = int(G.player.week)
	var c := _config()
	UI.clear(setting)
	UI.clear(stage)
	if c.scene != "hall":
		var backdrop := UI.picture("res://art/scenes/%s.jpg" % c.scene, Vector2.ZERO)
		UI.cover(backdrop)
		setting.add_child(backdrop)
	if c.scene == "beauty":
		setting.add_child(Beauty.petals())
	pool = c.featured.duplicate()
	if pool.is_empty():
		pool = c.regular.filter(func(id): return G.get_cfg("heroes", id).quality in ["绝", "神"])
		pool.shuffle()
		pool = _fated() + pool
	_at = 0
	_next()

func _next() -> void:
	if pool.is_empty() or not is_visible_in_tree():
		return
	var c := G.get_cfg("heroes", pool[_at % pool.size()])
	_at += 1
	var slide := Control.new()
	UI.cover(slide)
	stage.add_child(slide)
	var left := _at % 2 == 0
	var pic := UI.picture("", Vector2.ZERO)
	pic.texture = UI.portrait(c.id, main.size * Vector2(1, 0.76), 1.0, 0.56 if left else 0.44)
	pic.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# 冠顶须露在顶栏之下
	pic.anchor_top = 0.065
	pic.anchor_bottom = 0.825
	pic.material = UI.shader("emerge")
	pic.material.set_shader_parameter("top", 0.04)
	slide.add_child(pic)
	var i: Vector2 = main.insets()
	var n := UI.vertical(c.name, 104 if c.name.length() < 5 else 66, Color("f3dfae"))
	UI.outline(n, 18, Color(0.05, 0.03, 0.02, 0.85))
	n.position = Vector2(56 if left else main.size.x - maxf(114, UI.title_font.get_multiline_string_size(n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, n.get_theme_font_size("font_size")).x) - 56, i.x + 220)
	slide.add_child(n)
	var seal := UI.icon("quality", 96)
	seal.get_child(0).text = c.quality
	seal.modulate = UI.QUALITY[c.quality].lightened(0.1)
	seal.position = Vector2(n.position.x + 4, i.x + 120)
	slide.add_child(seal)
	var line := UI.label("%s · %s" % ["擅长%s" % Lang.say(Corps.camp_of(c.troop).arm), G.get_cfg("tactics", c.tacticId).name], 34, UI.BRONZE)
	UI.outline(line, 12)
	line.anchor_top = 0.49
	line.anchor_bottom = 0.49
	line.anchor_right = 1
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slide.add_child(line)
	var t := slide.create_tween()
	t.tween_property(slide, "modulate:a", 1.0, 0.8).from(0.0)
	t.parallel().tween_property(n, "position:y", n.position.y, 0.8).from(n.position.y - 60).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if stage.get_child_count() > 1:
		var old := stage.get_child(0)
		var o := old.create_tween()
		o.tween_property(old, "modulate:a", 0.0, 0.8)
		o.tween_callback(old.queue_free)

func _open(c: Dictionary) -> bool:
	return c.window == null or (G.now() >= float(c.window.start) and G.now() < float(c.window.end))

static func _odds(c: Dictionary) -> void:
	UI.modal("概率", func(b):
		var pity: Dictionary = G.player.pity if c.id == "normal" else G.player.poolPity.get(c.id, {})
		b.add_child(UI.label("以下为基础概率。达到保底时，品质只会提高。", 28, UI.DIM, true))
		for q in G.cfg.gacha.ranks.map(func(x): return x.id):
			b.add_child(UI.title("%s %s%%" % [G.rank(q), String.num(float(c.rates[q]))], 36, UI.BRONZE))
			var featured: Array = c.featured.filter(func(id): return G.get_cfg("heroes", id).quality == q)
			if not featured.is_empty():
				b.add_child(UI.label("同品质重点武将：%s%%" % String.num(float(c.featuredRate)), 28, UI.DIM, true))
				b.add_child(UI.label(_names(featured), 28, UI.TEXT, true))
			if q == "天" and not c.fated.is_empty():
				b.add_child(UI.label("本周天命：%s" % _names(c.fated[int(G.player.week) % c.fated.size()]), 28, UI.BRONZE, true))
			if c.pity.has(q):
				b.add_child(UI.label("保底进度 %d / %d" % [int(pity.get(q, 0)), int(c.pity[q])], 28, UI.DIM))
				b.add_child(UI.bar(pity.get(q, 0), c.pity[q], 12))
		b.add_child(UI.label("各池独立累计保底，跨赛季保留。", 28, UI.DIM, true)))

static func _names(ids: Array) -> String:
	return (", " if Lang.en else "、").join(ids.map(func(id): return Lang.say(G.get_cfg("heroes", id).name)))

func refresh() -> void:
	if box == null:
		return
	if _week != int(G.player.week):
		_scene()
	UI.clear(tabs)
	for p in G.cfg.pools:
		var tab := UI.wide(UI.button(p.name, func():
			selected = p.id
			_scene()
			refresh(), selected == p.id, not _drawing))
		tab.custom_minimum_size.y = 90
		tabs.add_child(tab)
	UI.clear(box)
	var ink := Color("2e2118")
	var c := _config()
	_open_now = _open(c)
	var h := UI.row(box)
	h.add_child(UI.title("求贤令", 58, ink))
	UI.spacer(h)
	h.add_child(UI.icon("tokens", 56))
	h.add_child(UI.title(str(G.have("tokens")), 52, Color("8a3a26")))
	var line := UI.row(box)
	var summary: String = "本周天命：%s" % _names(_fated()) if not c.fated.is_empty() else c.desc
	var label := UI.label(summary if _open_now else "该招募池暂未开放", 29, Color("5a4632"))
	label.clip_text = true
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(label)
	line.add_child(UI.button("概率", func(): _odds(c)))
	var free: bool = int(c.dailyFree) > 0 and not G.player.freeUsed
	var ready: bool = _open_now and not _drawing
	var r := UI.row(box)
	var one := UI.button("今日免费" if free else "招募一次", func(): await _recruit(1, free), free, ready and (free or G.have("tokens") >= int(c.single)))
	var ten := UI.button("招募十次", func(): await _recruit(10, false), true, ready and G.have("tokens") >= int(c.ten))
	for b in [one, ten]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 124
		b.add_theme_font_size_override("font_size", 36)
		r.add_child(b)
	var price := UI.row(box)
	for value in [0 if free else int(c.single), int(c.ten)]:
		var cost := UI.label("%d 张求贤令" % value, 25, ink)
		cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cost.size_flags_horizontal = SIZE_EXPAND_FILL
		price.add_child(cost)

func _recruit(n: int, free: bool) -> void:
	if _drawing:
		return
	_drawing = true
	refresh()
	var d = await G.req("recruit.draw", {"count": n, "pool": selected, "free": free})
	if not is_inside_tree():
		return
	_drawing = false
	refresh()
	if d == null:
		return
	var s = preload("res://scripts/recruit/reveal.gd").new()
	s.results = d.results
	s.scene = G.find(G.cfg.pools, d.pool).scene
	main.add_child(s)
