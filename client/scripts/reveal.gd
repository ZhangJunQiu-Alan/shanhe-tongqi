extends Control
## 揭牌仪式：牌背落案，逐张翻开；绝品暂停节奏，全屏展示。
var results: Array = []
var _skip := false
var _tapped := false

func _ready() -> void:
	z_index = 50
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.022, 0.016, 0)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)
	create_tween().tween_property(shade, "color:a", 0.86, 0.3)
	gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			_tapped = true)
	await get_tree().process_frame
	_run()

func _rest(t: float) -> void:
	var left := t
	while left > 0 and not _skip and is_inside_tree():
		await get_tree().process_frame
		left -= get_process_delta_time()

func _run() -> void:
	Sfx.play("draw", 0)
	var n := results.size()
	var cs := Vector2(520, 760) if n == 1 else Vector2(300, 408)
	var cols := 1 if n == 1 else 3
	var rows := ceili(float(n) / cols)
	if n > 9:
		cs = Vector2(262, 372)
	var gap := Vector2(cs.x + 26, cs.y + 22)
	var top := size.y * 0.47 - gap.y * (rows - 1) / 2.0
	var cards := []
	for i in n:
		var r := i / cols
		var inrow := mini(cols, n - r * cols)
		var at := Vector2(size.x / 2 + (i % cols - (inrow - 1) / 2.0) * gap.x, top + r * gap.y)
		var c := Control.new()
		c.size = cs
		c.pivot_offset = cs / 2
		c.position = Vector2(size.x / 2, size.y + cs.y) - cs / 2
		c.rotation = randf_range(-0.5, 0.5)
		var back := Panel.new()
		back.add_theme_stylebox_override("panel", UI.skin("red", 0))
		back.size = cs
		c.add_child(back)
		var mark := UI.title("贤", int(cs.x * 0.42), Color("d8b06a"))
		mark.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		mark.size = cs
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		back.add_child(mark)
		add_child(c)
		cards.append(c)
		var t := c.create_tween().set_parallel()
		t.tween_property(c, "position", at - cs / 2, 0.42).set_delay(i * 0.05).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(c, "rotation", 0.0, 0.42).set_delay(i * 0.05)
	var b := UI.button("全部揭开", func(): _skip = true)
	b.position = Vector2(size.x / 2 - 130, size.y - 190)
	b.custom_minimum_size = Vector2(260, 96)
	add_child(b)
	b.visible = n > 1
	await _rest(0.6 + n * 0.05)
	for i in n:
		await _flip(cards[i], results[i], cs)
		await _rest(0.14)
	b.visible = false
	var done := UI.button("收入麾下", func():
		var t := create_tween()
		t.tween_property(self, "modulate:a", 0.0, 0.2)
		t.tween_callback(queue_free), true)
	done.custom_minimum_size = Vector2(360, 116)
	done.position = Vector2(size.x / 2 - 180, size.y - 210)
	add_child(done)

func _flip(c: Control, r: Dictionary, cs: Vector2) -> void:
	if not is_inside_tree():
		return
	var top: bool = r.quality == "绝"
	var centre := c.position + cs / 2
	if top and not _skip:
		# 绝品：先蓄势
		var g := _glow(centre, UI.QUALITY["绝"], cs.x * 3.2)
		c.create_tween().tween_property(c, "scale", Vector2.ONE * 1.1, 0.45)
		await _rest(0.5)
		g.create_tween().tween_property(g, "modulate:a", 0.35, 0.6)
	if not _skip:
		var t := c.create_tween()
		t.tween_property(c, "scale:x", 0.0, 0.1).set_ease(Tween.EASE_IN)
		await t.finished
	UI.clear(c)
	c.add_child(UI.hero_card(r.heroId, cs, "将印 +1" if r.duplicate else "新结识"))
	Sfx.play("legend" if top else "reveal", 0.02)
	Sfx.buzz(60 if top else 15)
	c.scale = Vector2(0.0, 1.0)
	c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if r.quality != "良":
		UI.sparks(centre, UI.QUALITY[r.quality].lightened(0.3), 46 if top else 18)
	if top:
		await _show(r)

func _glow(at: Vector2, color: Color, w: float) -> TextureRect:
	var g := TextureRect.new()
	g.texture = load("res://art/ui/rays.png")
	g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	g.size = Vector2(w, w)
	g.pivot_offset = g.size / 2
	g.position = at - g.size / 2
	g.modulate = Color(color, 0)
	g.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(g)
	move_child(g, 1)
	g.create_tween().tween_property(g, "modulate:a", 0.8, 0.4)
	g.create_tween().set_loops().tween_property(g, "rotation", TAU, 40).from(0.0)
	return g

func _show(r: Dictionary) -> void:
	var c := G.get_cfg("heroes", r.heroId)
	var v := Control.new()
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(v)
	var dark := ColorRect.new()
	dark.color = Color(0.04, 0.028, 0.02)
	dark.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dark.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(dark)
	var pic := UI.picture("res://art/heroes/%s.jpg" % r.heroId, Vector2.ZERO)
	pic.size = size
	pic.pivot_offset = size / 2
	v.add_child(pic)
	pic.create_tween().tween_property(pic, "scale", Vector2.ONE, 1.4).from(Vector2.ONE * 1.18).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	var ink := UI.picture("res://art/ui/ink.png", Vector2.ZERO)
	ink.stretch_mode = TextureRect.STRETCH_SCALE
	ink.size = Vector2(size.x * 1.1, 420)
	ink.position = Vector2(-size.x * 1.2, size.y * 0.68)
	v.add_child(ink)
	ink.create_tween().tween_property(ink, "position:x", -30.0, 0.4).set_delay(0.2).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	var nm := UI.title(c.name, 128 if c.name.length() < 4 else 96, Color("f3dfae"))
	nm.position = Vector2(70, size.y * 0.68 + 90)
	v.add_child(nm)
	var tactic := UI.label("绝  ·  专属战法「%s」" % G.get_cfg("tactics", c.tacticId).name, 38, UI.QUALITY["绝"])
	tactic.position = Vector2(76, size.y * 0.68 + 262)
	v.add_child(tactic)
	for x in [nm, tactic]:
		x.create_tween().tween_property(x, "modulate:a", 1.0, 0.35).from(0.0).set_delay(0.5)
	UI.motes(v, Color(1, 0.75, 0.4, 0.8), 40, 130)
	_tapped = false
	var left := 2.6
	await get_tree().create_timer(0.8).timeout
	while left > 0 and not _tapped and is_inside_tree():
		await get_tree().process_frame
		left -= get_process_delta_time()
	var t := v.create_tween()
	t.tween_property(v, "modulate:a", 0.0, 0.25)
	t.tween_callback(v.queue_free)
	await t.finished
