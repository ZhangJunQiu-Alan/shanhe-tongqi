extends GameScreen
## 招贤馆：绝品名将轮番登场，案上发牌，逐张揭晓。
var box: VBoxContainer
var stage: Control
var pool := []
var _at := 0

func setup() -> void:
	stage = Control.new()
	stage.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	stage.clip_contents = true
	add_child(stage)
	move_child(stage, 0)
	pool = G.cfg.heroes.filter(func(h): return h.quality == "绝").map(func(h): return h.id)
	pool.shuffle()
	var t := Timer.new()
	t.wait_time = 5.0
	t.autostart = true
	add_child(t)
	t.timeout.connect(_next)
	_next()
	UI.spacer(body)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.skin("silk", 40))
	body.add_child(p)
	box = UI.col(p)

func _next() -> void:
	var c := G.get_cfg("heroes", pool[_at % pool.size()])
	_at += 1
	var slide := Control.new()
	slide.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	slide.mouse_filter = MOUSE_FILTER_IGNORE
	stage.add_child(slide)
	var pic := UI.picture("res://art/heroes/%s.jpg" % c.id, Vector2.ZERO)
	pic.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	pic.anchor_top = 0.04
	pic.anchor_bottom = 0.8
	pic.material = ShaderMaterial.new()
	pic.material.shader = load("res://shaders/emerge.gdshader")
	slide.add_child(pic)
	var i: Vector2 = main.insets()
	var left := _at % 2 == 0
	var n := UI.vertical(c.name, 104 if c.name.length() < 5 else 66, Color("f3dfae"))
	n.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.85))
	n.add_theme_constant_override("outline_size", 18)
	n.position = Vector2(56 if left else main.size.x - maxf(114, UI.title_font.get_multiline_string_size(n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, n.get_theme_font_size("font_size")).x) - 56, i.x + 140)
	slide.add_child(n)
	var seal := UI.icon("quality", 96)
	seal.get_child(0).text = c.quality
	seal.modulate = UI.QUALITY[c.quality].lightened(0.1)
	seal.position = Vector2(n.position.x + 4, i.x + 34)
	slide.add_child(seal)
	var line := UI.label("%s · %s" % [G.get_cfg("troops", c.troop).name, G.get_cfg("tactics", c.tacticId).name], 34, UI.BRONZE)
	line.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02))
	line.add_theme_constant_override("outline_size", 12)
	line.anchor_top = 0.57
	line.anchor_bottom = 0.57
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

func refresh() -> void:
	if box == null:
		return
	UI.clear(box)
	var ink := Color("2e2118")
	var g: Dictionary = G.cfg.gacha
	var p := G.player
	var h := UI.row(box)
	h.add_child(UI.title("招贤令", 64, ink))
	UI.spacer(h)
	h.add_child(UI.icon("tokens", 56))
	h.add_child(UI.title(str(G.have("tokens")), 52, Color("8a3a26")))
	box.add_child(UI.label("再招 %d 次内必得「绝」，再招 %d 次内必得「优」以上。保底跨赛季保留。" % [int(g.pity["绝"]) - int(p.pity["绝"]), int(g.pity["优"]) - int(p.pity["优"])], 29, Color("5a4632"), true))
	box.add_child(UI.label("概率公示  绝 %d%%  ·  优 %d%%  ·  良 %d%%" % [int(g.rates["绝"]), int(g.rates["优"]), int(g.rates["良"])], 26, Color("7a6448")))
	var r := UI.row(box)
	var one := UI.button("再访一人" if p.freeUsed else "今日免费", func(): await _recruit(1, not p.freeUsed), not p.freeUsed, not p.freeUsed or G.have("tokens") >= int(g.single))
	var ten := UI.button("广招十贤", func(): await _recruit(10, false), true, G.have("tokens") >= int(g.ten))
	for b in [one, ten]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 124
		b.add_theme_font_size_override("font_size", 40)
		r.add_child(b)

func _recruit(n: int, free: bool) -> void:
	var args := {"count": n}
	if free:
		args.free = true
	var d = await G.req("recruit.draw", args)
	if d == null:
		return
	var s = preload("res://scripts/reveal.gd").new()
	s.results = d.results
	main.add_child(s)
