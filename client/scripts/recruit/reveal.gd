extends Control
## 招贤揭晓：引弓问天 → 逐位登场（初见展海报，重逢即升星）→ 合列。点「跳过」则一概不演，直接合列。
const ORDER := ["良", "优", "绝", "天", "神"]
var results: Array = []
var scene := "hall"
var _skip := false
var _tapped := false
var _omen: Omen
var _dragon: Dragon
var _back: Control
var _button: Button

func _ready() -> void:
	z_index = 50
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# 与引弓同一片夜天，压暗以托出名将
	var back := Control.new()
	UI.cover(back)
	back.modulate = Color(0.62, 0.62, 0.66)
	add_child(back)
	_back = back
	back.visible = false # 天象盖着时不必画
	if scene == "beauty":
		var pavilion := UI.picture("res://art/scenes/beauty.jpg", Vector2.ZERO)
		UI.cover(pavilion)
		back.add_child(pavilion)
		back.add_child(Beauty.petals())
	else:
		var dusk: Array = Omen.SKY.plain.duplicate()
		dusk[4] = Color("143c49")
		dusk[5] = Color("8f9c8c")
		back.add_child(Dragon.heaven(dusk, size))
		for x in [["peak4", 0.2, 0.7, 0.44, 0.55], ["peak2", 0.84, 0.74, 0.56, 0.45], ["cloud1", 0.4, 0.74, 1.1, 0.5], ["cloud3", 0.8, 0.84, 1.0, 0.3], ["cloud1", 0.1, 0.92, 1.2, 0.2], ["cloud4", 0.95, 1.03, 0.9, 0.0], ["cloud2", 0.04, 1.03, 0.95, 0.0]]:
			var it := Dragon.scenery(x, Omen.SKY.plain, size)
			back.add_child(it[0])
			var drift: float = (30.0 if back.get_child_count() % 2 else -30.0) * it[2]
			if x[0].begins_with("cloud"):
				var t: Tween = it[0].create_tween().set_loops()
				t.tween_property(it[0], "position:x", it[1].x + drift, 5.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				t.tween_property(it[0], "position:x", it[1].x - drift, 5.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_run()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		_tapped = true

func _rest(t: float) -> void:
	var left := t
	while left > 0 and not _skip and not _tapped and is_inside_tree():
		await get_tree().process_frame
		left -= get_process_delta_time()

func _rank(r: Dictionary) -> int:
	return ORDER.find(r.quality)

func _run() -> void:
	var top: Dictionary = results.reduce(func(a, b): return b if _rank(b) > _rank(a) else a)
	_omen = Omen.new()
	_omen.best = top.quality
	_omen.fresh = results.any(func(r): return not r.duplicate)
	add_child(_omen)
	_button = UI.button("跳过", func():
		_skip = true
		if is_instance_valid(_omen):
			_omen.rush = true
		if is_instance_valid(_dragon):
			_dragon.rush = true)
	_button.custom_minimum_size = Vector2(150, 76)
	_button.position = Vector2(size.x - 186, get_parent().insets().x + 30 if get_parent().has_method("insets") else 60.0)
	_button.z_index = 30
	add_child(_button)
	await _play(_omen)
	if not is_inside_tree():
		return
	if not _skip and scene == "hall" and Dragon.LOOK.has(top.quality):
		_dragon = Dragon.new()
		_dragon.quality = top.quality
		add_child(_dragon)
		# 金天铺满之后，底下的夜天便不再画
		get_tree().create_timer(0.75).timeout.connect(func():
			if is_instance_valid(_omen):
				_omen.visible = false)
		await _play(_dragon)
		if not is_inside_tree():
			return
		# 龙化云气，来者在其后现身
		_back.visible = true
		var mist := _dragon
		mist.z_index = 4
		mist.mouse_filter = MOUSE_FILTER_IGNORE
		_omen.visible = false
		var fade := mist.create_tween()
		fade.tween_property(mist, "modulate:a", 0.0, 0.2).set_delay(0.0 if _skip else 0.6)
		fade.tween_callback(mist.queue_free)
	_back.visible = true
	var veil := _omen
	veil.create_tween().tween_property(veil, "modulate:a", 0.0, 0.25)
	get_tree().create_timer(0.3).timeout.connect(func():
		if is_instance_valid(veil):
			veil.queue_free())
	for i in results.size():
		var r: Dictionary = results[i]
		if _skip:
			break
		if not is_inside_tree():
			return
		_tapped = false
		var special: bool = scene == "beauty" and r.get("featured", false)
		if r.duplicate and not special:
			await _rise(r)
		else:
			var p := Poster.new()
			p.hero = r.heroId
			p.beauty = special
			p.result = r
			p.auto = 1.2 if results.size() > 1 and (r.duplicate or _rank(r) < 2) else 0.0
			p.bare = true
			add_child(p)
			await _play(p)
			if _skip and is_instance_valid(p):
				p.queue_free()
	if is_inside_tree():
		_button.visible = false
		_all()

## 演一段，演完或玩家点了跳过便回来。
func _play(x: Node) -> void:
	var done := [false]
	(func():
		await x.run()
		done[0] = true).call()
	while not done[0] and not _skip and is_inside_tree() and is_instance_valid(x):
		await get_tree().process_frame

## 重逢：旧将现身，新星落印。
func _rise(r: Dictionary) -> void:
	_tapped = false
	var rank := _rank(r)
	var tone: Color = UI.QUALITY[r.quality]
	var v := Control.new()
	UI.cover(v)
	add_child(v)
	move_child(v, _button.get_index())
	var mid := Vector2(size.x / 2, size.y * 0.42)
	if rank >= 2:
		_glow(v, mid, tone.lightened(0.2), size.x * (1.5 + rank * 0.25))
	var cs := Vector2(560, 820)
	var c := UI.hero_card(r.heroId, cs)
	c.size = cs
	c.pivot_offset = cs / 2
	c.position = mid - cs / 2
	v.add_child(c)
	c.create_tween().tween_property(c, "scale", Vector2.ONE, 0.26).from(Vector2(0.0, 1.06)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play("reveal", 0.03, -2.0)
	var full := int(r.shards) > 0
	var stars := int(r.stars)
	var cap := int(G.cfg.rules.starCap)
	var gap := 108.0
	var row := Vector2(size.x / 2 - (cap - 1) * gap / 2, mid.y + cs.y / 2 + 100)
	var last: TextureRect
	for i in cap:
		var s := UI.picture("res://art/orn/%s.png" % ("star" if i < stars - (0 if full else 1) else "star_off"), Vector2.ZERO)
		s.size = Vector2(92, 92)
		s.pivot_offset = s.size / 2
		s.position = row + Vector2(i * gap, 0) - s.size / 2
		v.add_child(s)
	await _rest(0.34)
	if not is_inside_tree():
		return
	if not full:
		last = UI.picture("res://art/orn/star.png", Vector2.ZERO)
		last.size = Vector2(92, 92)
		last.pivot_offset = last.size / 2
		var at := row + Vector2((stars - 1) * gap, 0)
		last.position = at - last.size / 2
		v.add_child(last)
		var t := last.create_tween().set_parallel()
		t.tween_property(last, "scale", Vector2.ONE * 1.12, 0.2).from(Vector2.ONE * 5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_property(last, "rotation", 0.0, 0.2).from(-1.6)
		t.tween_property(last, "modulate:a", 1.0, 0.1).from(0.0)
		t.chain().tween_property(last, "scale", Vector2.ONE, 0.16)
		Sfx.play("star", 0.03)
		await _rest(0.2)
		if not is_inside_tree():
			return
		UI.sparks(at, tone.lightened(0.3), 22 + rank * 14)
		Sfx.buzz(20 + rank * 15)
		c.create_tween().tween_property(c, "modulate", Color.WHITE, 0.35).from(Color(1.9, 1.75, 1.5))
	else:
		Sfx.play("coin", 0.03)
	var l := UI.title("已满星 · 转为将魂 +%d" % int(r.shards) if full else "升星  %d → %d" % [stars - 1, stars], 50, Color("f3dfae"))
	l.size = Vector2(size.x, 70)
	l.position = Vector2(0, row.y + 80)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	l.create_tween().tween_property(l, "modulate:a", 1.0, 0.2).from(0.0)
	_tapped = false
	await _rest([0.55, 0.65, 1.3, 1.7, 2.0][rank])
	if is_inside_tree():
		var t := v.create_tween()
		t.tween_property(v, "modulate:a", 0.0, 0.12)
		t.tween_callback(v.queue_free)
		await t.finished

func _glow(on: Control, at: Vector2, color: Color, w: float) -> void:
	var g := UI.image(load("res://art/ui/rays.png"))
	g.size = Vector2(w, w)
	g.pivot_offset = g.size / 2
	g.position = at - g.size / 2
	g.modulate = Color(color, 0)
	on.add_child(g)
	g.create_tween().tween_property(g, "modulate:a", 0.8, 0.3)
	g.create_tween().set_loops().tween_property(g, "rotation", TAU, 40).from(0.0)

## 合列：此番所得，一览无余。
func _all() -> void:
	var n := results.size()
	var cs := Vector2(520, 760) if n == 1 else Vector2(262, 372)
	var cols := 1 if n == 1 else 3
	var rows := ceili(float(n) / cols)
	var gap := Vector2(cs.x + 26, cs.y + 22)
	var top := size.y * 0.47 - gap.y * (rows - 1) / 2.0
	for i in n:
		var r: Dictionary = results[i]
		var row := i / cols
		var inrow := mini(cols, n - row * cols)
		var at := Vector2(size.x / 2 + (i % cols - (inrow - 1) / 2.0) * gap.x, top + row * gap.y)
		if _rank(r) >= 2:
			_glow(self, at, UI.QUALITY[r.quality], cs.x * 1.9)
		var c := UI.hero_card(r.heroId, cs, "新获得" if not r.duplicate else "将魂 +%d" % int(r.shards) if int(r.shards) else "★".repeat(int(r.stars)))
		c.size = cs
		c.pivot_offset = cs / 2
		c.position = at - cs / 2
		add_child(c)
		var t := c.create_tween().set_parallel()
		c.modulate.a = 0
		t.tween_property(c, "modulate:a", 1.0, 0.16).set_delay(i * 0.045)
		t.tween_property(c, "scale", Vector2.ONE, 0.26).from(Vector2.ONE * 1.25).set_delay(i * 0.045).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play("draw", 0.0, -5.0)
	var done := UI.button("确认收下", func():
		var t := create_tween()
		t.tween_property(self, "modulate:a", 0.0, 0.2)
		t.tween_callback(queue_free), true)
	done.custom_minimum_size = Vector2(360, 116)
	done.position = Vector2(size.x / 2 - 180, size.y - 210)
	add_child(done)
