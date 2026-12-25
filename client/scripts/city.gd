extends GameScreen
## 城内：整幅城池可左右拖动，木牌挂在画中对应的建筑下，红牌为当前指引目标。

# 在城池画上的位置（0-1）
const SPOTS := {
	"keep": Vector2(0.555, 0.185), "quarry": Vector2(0.88, 0.165), "mine": Vector2(0.86, 0.222),
	"academy": Vector2(0.31, 0.262), "store": Vector2(0.77, 0.288), "barracks": Vector2(0.29, 0.375),
	"hall": Vector2(0.7, 0.366), "drill": Vector2(0.24, 0.432), "forge": Vector2(0.84, 0.44),
	"houses": Vector2(0.2, 0.545), "clinic": Vector2(0.73, 0.52), "embassy": Vector2(0.78, 0.605),
	"wall": Vector2(0.42, 0.7), "forest": Vector2(0.14, 0.775), "farm": Vector2(0.68, 0.79)}
var mat: ShaderMaterial
var tiers := {}
var works := {}
var pan := -1.0
var _goal := 0.0
var _speed := 0.0
var _drag := false
var plates := {}
var queue_box: VBoxContainer
var side: VBoxContainer
var season_gate: Button
var gift: Button
var life: CityLife
static var hour := -1.0 ## 摆拍时指定时辰

## 建筑年景：0 草创，1 成城，2 鼎盛。一至五级、五至十六级之间，新屋自院心一片片向外铺开。
static func look(level: int) -> float:
	return (level - 1) / 4.0 if level < 5 else minf(1.0 + (level - 5) / 11.0, 2.0)

const FINE := Vector2i(64, 96)
static var _near := [] ## 每格最近的两座建筑及远近，只算一次

static func _survey() -> void:
	var ids := SPOTS.keys()
	for y in FINE.y:
		for x in FINE.x:
			var p := Vector2((x + 0.5) / FINE.x, (y + 0.5) / FINE.y)
			var best := [9.0, 0]
			for i in ids.size():
				# 木牌挂在屋檐下，建筑主体在其上方；疏密不一，让新屋的边缘参差
				var d: float = ((p - SPOTS[ids[i]] + Vector2(0, 0.035)) * Vector2(1, 1.5)).length()
				if d < best[0]:
					best = [d, i]
			_near.append([best[0] + (hash(Vector2i(x / 3, y / 3)) % 100) * 0.0004, ids[best[1]]])

## 某处此刻的新旧：院心先翻新，等级越高铺得越远。
static func _worn(level: float, far: float) -> float:
	# 主屋一次翻新到位，厢房与院落随后逐级跟上
	var base := minf(floorf(level), 1.0)
	var part := level - base
	return (base + (1.0 if part > 0 and far < 0.1 + part * 0.13 else 0.0)) * 0.5

func _look() -> void:
	var now := {}
	for id in SPOTS:
		now[id] = look(int(G.player.buildings[id]))
	life.settle(G.player.buildings.duplicate())
	if now == tiers:
		return
	if _near.is_empty():
		_survey()
	var old: Dictionary = tiers if tiers.size() else now
	var im := Image.create_empty(FINE.x, FINE.y, false, Image.FORMAT_RGB8)
	for i in _near.size():
		var n: Array = _near[i]
		im.set_pixel(i % FINE.x, i / FINE.x, Color(_worn(old[n[1]], n[0]), _worn(now[n[1]], n[0]), 0))
	mat.set_shader_parameter("mask", ImageTexture.create_from_image(im))
	if tiers.size():
		mat.set_shader_parameter("t", 0.0)
		create_tween().tween_property(mat, "shader_parameter/t", 1.0, 1.6).set_delay(0.5)
		for id in now:
			if now[id] != tiers[id] and plates.has(id):
				UI.sparks(plates[id].global_position + plates[id].size / 2, Color("e0a552"), 60)
	else:
		mat.set_shader_parameter("t", 1.0)
	tiers = now

## 按手机当地时辰定天光：日出、正午、黄昏（原画）、入夜。
func _light() -> void:
	var c := Time.get_time_dict_from_system()
	var h: float = c.hour + c.minute / 60.0
	if hour >= 0:
		h = hour
	var night := maxf(1.0 - smoothstep(4.8, 6.3, h), smoothstep(18.8, 20.3, h))
	mat.set_shader_parameter("night", night)
	mat.set_shader_parameter("dawn", smoothstep(4.8, 6.3, h) * (1.0 - smoothstep(7.5, 9.0, h)))
	mat.set_shader_parameter("noon", smoothstep(7.5, 9.5, h) * (1.0 - smoothstep(15.8, 17.6, h)))
	life.night = night

func setup() -> void:
	mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/city.gdshader")
	mat.set_shader_parameter("low", UI.tex("res://art/scenes/city_low.jpg"))
	mat.set_shader_parameter("high", UI.tex("res://art/scenes/city_high.jpg"))
	main.bg.material = mat
	life = CityLife.new()
	add_child(life)
	move_child(life, 0)
	_light()
	mouse_filter = MOUSE_FILTER_PASS
	for id in SPOTS:
		var b := UI.button("", func(): main.panels.building(id))
		b.custom_minimum_size = Vector2(196, 76)
		b.add_theme_font_override("font", UI.title_font)
		b.add_theme_font_size_override("font_size", 31)
		add_child(b)
		move_child(b, 1)
		plates[id] = b
		var w := UI.picture("res://art/map/scaffold.png", Vector2(230, 200))
		w.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		w.modulate = Color(0.86, 0.68, 0.56)
		w.visible = false
		add_child(w)
		move_child(w, 1)
		works[id] = w
	queue_box = UI.col(body, 6)
	queue_box.size_flags_horizontal = SIZE_SHRINK_BEGIN
	queue_box.custom_minimum_size.x = 470
	# 右上角：时令与在线礼
	side = UI.col(self, 10)
	side.anchor_left = 1.0
	side.anchor_right = 1.0
	side.offset_left = -172
	side.offset_right = -22
	side.offset_top = main.insets().x + 24
	season_gate = UI.act("daily", "时令", func(): main.panels.fest.open())
	gift = UI.act("hour", "在线礼", func(): main.panels.haste.gifts())
	for k in [season_gate, gift]:
		k.custom_minimum_size = Vector2(150, 150)
		side.add_child(k)
	var t := Timer.new()
	t.wait_time = 1.0
	t.autostart = true
	add_child(t)
	t.timeout.connect(_gift)
	t.timeout.connect(_light)
	gui_input.connect(_on_input)

func _on_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_drag = e.pressed
		if e.pressed:
			_speed = 0
	elif e is InputEventMouseMotion and _drag:
		_goal -= e.relative.x
		_speed = -e.velocity.x * 0.5

## 镜头移到某座建筑，指引与换页时使用。
func focus(id: String) -> void:
	_speed = 0
	_goal = SPOTS[id].x * main.bg.size.x - main.size.x / 2

func step(delta: float) -> void:
	var room: float = maxf(main.bg.size.x - main.size.x, 0)
	if pan < 0:
		focus(_guide() if _guide() != "" else "keep")
		pan = clampf(_goal, 0, room)
	if not _drag:
		_goal += _speed * delta
		_speed = lerpf(_speed, 0, minf(delta * 5, 1))
	_goal = clampf(_goal, 0, room)
	pan = lerpf(pan, _goal, minf(delta * 14, 1))
	life.size = main.bg.size
	life.position = Vector2(-pan, 0) - global_position
	mat.set_shader_parameter("clock", Time.get_ticks_msec() / 1000.0)
	for id in plates:
		var b: Button = plates[id]
		var spot: Vector2 = SPOTS[id] * main.bg.size - Vector2(pan, 0) - global_position
		works[id].position = spot - Vector2(115, 225)
		b.position = SPOTS[id] * main.bg.size - Vector2(pan, 0) - global_position - b.size / 2
		# 出画的木牌渐隐，不在屏边留半截字
		var out: float = maxf(-b.position.x, b.position.x + b.size.x - size.x)
		b.self_modulate.a = 1.0 - clampf(out / 70.0, 0, 1)
		if Lang.en and spot.x > 0 and spot.x < size.x:
			b.position.x = clampf(b.position.x, 6, size.x - b.size.x - 6)

func _guide() -> String:
	var q := G.quest()
	return q.metric if SPOTS.has(q.get("metric", "")) else ""

func refresh() -> void:
	if not is_instance_valid(queue_box):
		return
	UI.clear(queue_box)
	var working := {}
	for j in G.player.queues:
		if j.kind == "build":
			working[j.target] = true
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UI.skin("tab", 16))
		p.mouse_filter = MOUSE_FILTER_IGNORE
		main.panels.haste.line(p, j, main.panels.haste.title_of(j) + "  ")
		queue_box.add_child(p)
	season_gate.visible = G.keep() >= int(G.cfg.fest.unlock)
	season_gate.modulate = Color(1.2, 1.12, 1.0) if main.panels.fest.ready() else Color.WHITE
	_gift()
	_look()
	for id in plates:
		works[id].visible = working.has(id)
		var c := G.get_cfg("buildings", id)
		var lv := int(G.player.buildings[id])
		var b: Button = plates[id]
		var open: bool = G.keep() >= int(c.unlock)
		b.text = "%s %d" % [c.name, lv] if open else "%s 未开" % c.name
		b.modulate.a = 1.0 if open else 0.78
		# 远未开放的不挂牌，免得满城都是「未开」
		b.visible = open or G.keep() + 1 >= int(c.unlock)
		var next: bool = open and lv < c.levels.size() and (lv < G.keep() if id != "keep" else lv + 1 < int(G.cfg.rules.wallFrom) or int(G.player.buildings.wall) >= lv) and not working.has(id) and UI.affordable(c.levels[lv].cost)
		var target: bool = G.quest().get("metric", "") == id and G.quest_value(G.quest()) < int(G.quest().target)
		b.add_theme_color_override("font_color", UI.BRONZE if working.has(id) else UI.TEXT)
		for k in ["normal", "hover"]:
			b.add_theme_stylebox_override(k, UI.skin("red" if target else "slab_hot" if next else "tab", 14))
		if target and not b.has_meta("pulse"):
			b.set_meta("pulse", b.create_tween().set_loops())
			b.get_meta("pulse").tween_property(b, "modulate", Color(1.35, 1.25, 1.1), 0.7).set_trans(Tween.TRANS_SINE)
			b.get_meta("pulse").tween_property(b, "modulate", Color.WHITE, 0.7).set_trans(Tween.TRANS_SINE)
		elif not target and b.has_meta("pulse"):
			b.get_meta("pulse").kill()
			b.remove_meta("pulse")
			b.modulate = Color.WHITE

## 在线礼：未到时辰显示余时，到时描金。
func _gift() -> void:
	var x: Dictionary = main.panels.haste.gift()
	gift.visible = not x.is_empty() and G.player.quests.size() > 2
	if x.is_empty():
		return
	var wait: float = main.panels.haste.gift_left()
	var l: Label = gift.get_child(1)
	l.text = "可领取" if wait <= 0 else UI.duration(wait)
	for k in ["normal", "hover"]:
		gift.add_theme_stylebox_override(k, UI.skin("red" if wait <= 0 else "slab", 8))
