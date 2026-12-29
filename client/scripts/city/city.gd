extends GameScreen
## 城内：整幅城池可左右拖动，木牌挂在画中对应的建筑下，红牌为当前指引目标。

# 在城池画上的位置（0-1）
const SPOTS := {
	"keep": Vector2(0.555, 0.185), "quarry": Vector2(0.88, 0.165), "mine": Vector2(0.86, 0.222),
	"academy": Vector2(0.31, 0.262), "store": Vector2(0.77, 0.288), "barracks": Vector2(0.29, 0.375),
	"hall": Vector2(0.7, 0.366), "drill": Vector2(0.24, 0.432), "forge": Vector2(0.84, 0.44),
	"houses": Vector2(0.2, 0.545), "clinic": Vector2(0.73, 0.52), "embassy": Vector2(0.78, 0.605),
	"wall": Vector2(0.42, 0.7), "forest": Vector2(0.14, 0.775), "farm": Vector2(0.68, 0.79),
	"stable": Vector2(0.07, 0.42), "range": Vector2(0.16, 0.478), "levy": Vector2(0.4, 0.42), "workshop": Vector2(0.64, 0.47)}
var mat: ShaderMaterial
var tiers := {}
var works := {} ## 正在施工的建筑：id → 队列
var dust := {}
var pan := -1.0
var tilt := 0.0 ## 推近时上下的偏移
var zoom := 1.0
var _aim := "" ## 镜头正推向哪座建筑
var _near_to := 1.0
var _mending := {} ## 正在修复的残损建筑：id → 起讫
var _ruin := [] ## 上回所见的残损
var _ruin_known := false
var _scars := []
var _fumes := {}
signal mended(id: String)
var _goal := 0.0
var _speed := 0.0
var _drag := false
var plates := {}
var queue_box: VBoxContainer
var life: CityLife
var bubbles := {}
var pleas := {} ## 求助气泡：建筑 → 气泡
var _assist: CityLife.Bubble ## 鸿胪寺上的帮助气泡
var collect_all: Button
var collect_fx: Control
var _collecting := {}
var _swipe := {}
var _swiping := false
var _swipe_at := Vector2.ZERO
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
	var scars := _broken()
	life.settle(G.player.buildings.duplicate())
	if now == tiers and scars == _scars:
		return
	if _near.is_empty():
		_survey()
	var old: Dictionary = tiers if tiers.size() else now
	if scars.size() + _scars.size():
		mat.set_shader_parameter("ruin", UI.tex("res://art/opening/city_ruin.jpg"))
	var im := Image.create_empty(FINE.x, FINE.y, false, Image.FORMAT_RGBA8)
	for i in _near.size():
		var n: Array = _near[i]
		im.set_pixel(i % FINE.x, i / FINE.x, Color(_worn(old[n[1]], n[0]), _worn(now[n[1]], n[0]), 1.0 if n[1] in _scars else 0.0, 1.0 if n[1] in scars else 0.0))
	mat.set_shader_parameter("mask", ImageTexture.create_from_image(im))
	if tiers.size():
		mat.set_shader_parameter("t", 0.0)
		create_tween().tween_property(mat, "shader_parameter/t", 1.0, 3.0 if _scars.size() - scars.size() > 3 else 1.6).set_delay(0.1 if scars != _scars else 0.5)
		for id in now:
			if now[id] != tiers[id] and plates.has(id):
				UI.sparks(plates[id].global_position + plates[id].size / 2, Color("e0a552"), 60)
	else:
		mat.set_shader_parameter("t", 1.0)
	tiers = now
	_scars = scars

## 眼下画作残破的建筑。城未重建完时，未点到名的也都是残的；正在修的，修完才翻新。
func _broken() -> Array:
	var left: Array = G.player.get("ruined", [])
	return SPOTS.keys().filter(func(id): return _mending.has(id) or id in left or "city" in left and not id in REBUILD)

const REBUILD := {"keep": 0, "farm": 1, "forest": 2, "store": 4} ## 首章依次用到的建筑：主线做完几件后挂牌

func ruined() -> bool:
	return not G.player.get("ruined", []).is_empty()

func busy() -> bool:
	return not _mending.is_empty()

## 残损少了一处，便让民夫修一阵，再翻新画面。
func _mend() -> void:
	var left: Array = G.player.get("ruined", []).duplicate()
	if _ruin_known:
		for id in _ruin:
			if not id in left and SPOTS.has(id) and "city" in left:
				_mending[id] = {"start": G.now(), "end": G.now() + (2600.0 if id != "store" else 300.0)}
				if id != "store":
					Sfx.play("build")
				get_tree().create_timer(2.6 if id != "store" else 0.3).timeout.connect(func():
					_mending.erase(id)
					refresh()
					Sfx.play("settle")
					UI.sparks(plates[id].global_position + plates[id].size / 2 - Vector2(0, 70), Color("e0a552"), 70)
					mended.emit(id))
	_ruin = left
	_ruin_known = true

## 按手机当地时辰定天光：日出、正午、黄昏（原画）、入夜。
func _light() -> void:
	var c := Time.get_time_dict_from_system()
	var h: float = c.hour + c.minute / 60.0
	if hour >= 0:
		h = hour
	elif ruined():
		h = 8.6 # 序章止于破晓，重建的这一程都是早晨
	var night := maxf(1.0 - smoothstep(4.8, 6.3, h), smoothstep(18.8, 20.3, h))
	mat.set_shader_parameter("night", night)
	mat.set_shader_parameter("dawn", smoothstep(4.8, 6.3, h) * (1.0 - smoothstep(7.5, 9.0, h)))
	mat.set_shader_parameter("noon", smoothstep(7.5, 9.5, h) * (1.0 - smoothstep(15.8, 17.6, h)))
	life.night = night

## 换上所穿的外观：整幅城内画一并更换。
var _skin := "?"
func _wear() -> void:
	var skin: String = str(G.player.get("skin", "")) if not ruined() else ""
	if skin == _skin:
		return
	_skin = skin
	var of := func(name_: String) -> Texture2D:
		return UI.tex("res://art/scenes/city2%s.jpg" % name_)
	var flow: Texture2D = UI.tex("res://art/scenes/city2_%s_mask.png" % skin) if skin != "" else null
	mat.set_shader_parameter("low", of.call("_low"))
	mat.set_shader_parameter("high", of.call("_high"))
	mat.set_shader_parameter("mid", of.call(""))
	mat.set_shader_parameter("skin", 1.0 if flow != null else 0.0)
	if flow != null:
		mat.set_shader_parameter("dress", UI.tex("res://art/scenes/city2_%s.jpg" % skin))
		mat.set_shader_parameter("flow", flow)
	if is_instance_valid(petals):
		petals.queue_free()
		petals = null
	if flow != null:
		petals = _petals()
		add_child(petals)
		move_child(petals, 1)

## 花瓣自右上飘落。
var petals: CPUParticles2D
func _petals() -> CPUParticles2D:
	var c := CPUParticles2D.new()
	c.amount = 46
	c.lifetime = 11.0
	c.preprocess = 11.0
	c.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	c.emission_rect_extents = Vector2(900, 60)
	c.position = Vector2(760, -40)
	c.direction = Vector2(-0.5, 1)
	c.spread = 18
	c.gravity = Vector2(-6, 10)
	c.initial_velocity_min = 110
	c.initial_velocity_max = 210
	c.angular_velocity_min = -140
	c.angular_velocity_max = 140
	c.angle_max = 360
	c.scale_amount_min = 0.5
	c.scale_amount_max = 1.15
	var im := Image.create(28, 20, false, Image.FORMAT_RGBA8)
	for y in 20:
		for x in 28:
			var u := Vector2((x - 13.5) / 13.0, (y - 9.5) / 8.0)
			var a := 1.0 - smoothstep(0.8, 1.0, u.length() + 0.25 * maxf(0, u.x))
			im.set_pixel(x, y, Color(1.0, 0.82 - 0.16 * u.x, 0.88 - 0.1 * u.x, a))
	c.texture = ImageTexture.create_from_image(im)
	return c

## 建筑上的铜圈图标：圈内是用途，下缘是名称，右下菱牌是等级。
const PINS := {"keep": "nav/city", "academy": "icons/book", "store": "icons/box", "barracks": "nav/drill", "hall": "nav/recruit", "drill": "icons/war", "forge": "icons/whet", "houses": "icons/coin", "clinic": "icons/elixir", "embassy": "nav/alliance", "wall": "icons/shield", "forest": "icons/wood", "farm": "icons/food", "quarry": "icons/stone", "mine": "icons/iron", "stable": "icons/horse", "range": "icons/bow", "levy": "nav/heroes", "workshop": "map/catapult"}
func _pin(id: String) -> Button:
	var b := Hud.medal(id, G.get_cfg("buildings", id).name, func(): _tap(id), UI.tex("res://art/%s.png" % PINS[id]))
	b.size = b.custom_minimum_size
	b.pivot_offset = b.size / 2
	b.draw.connect(func():
		var c := Vector2(100, 84)
		var next: bool = b.get_meta("next", false)
		var target: bool = b.get_meta("target", false)
		if works.has(id):
			# 施工：一圈进度绕着圆牌走，与底下的画面无关，换任何外观都合用
			var j: Dictionary = works[id]
			var done := clampf((G.now() - float(j.start)) / maxf(float(j.end) - float(j.start), 1), 0, 1)
			b.draw_arc(Vector2(61, 54), 56, 0, TAU, 64, Color(0.05, 0.035, 0.025, 0.85), 13.0, true)
			b.draw_arc(Vector2(61, 54), 56, -PI / 2, -PI / 2 + TAU * maxf(done, 0.02), 64, Color("ffcf6a"), 8.0, true)
		elif target:
			b.draw_arc(Vector2(61, 54), 55, 0, TAU, 48, Color("ffcf6a"), 5.0, true)
		if b.get_meta("open", true):
			for r in [[23.0, Color(0.06, 0.04, 0.03, 0.9)], [20.0, Color("d9bd84")], [17.0, Color("4d6b35") if next else Color("5a2f1f")]]:
				b.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r[0]), c + Vector2(r[0], 0), c + Vector2(0, r[0]), c + Vector2(-r[0], 0)]), r[1]))
	var l := UI.title("", 24, Color("fff3d6"))
	l.name = "level"
	l.position = Vector2(70, 66)
	l.size = Vector2(60, 36)
	UI.center(l)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UI.outline(l, 5)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(l)
	var left := UI.label("", 26, Color("ffe2a0"))
	left.name = "left"
	left.position = Vector2(-39, -44)
	left.size = Vector2(200, 36)
	UI.center(left)
	UI.outline(left, 9)
	left.hide()
	b.add_child(left)
	var h := Hammer.new()
	h.name = "hammer"
	h.position = Vector2(24, 26)
	h.hide()
	b.add_child(h)
	return b

## 点四座兵营先出三枚圆牌：详情、升级、训练；其余建筑直接开面板。
var _ring: Control
func _tap(id: String) -> void:
	var camp: bool = G.find(G.cfg.camps, id).size() > 0
	if not camp or G.keep() < int(G.get_cfg("buildings", id).unlock):
		_unring()
		main.panels.building(id)
		return
	var again: bool = is_instance_valid(_ring) and _ring.get_meta("id") == id
	_unring()
	if again:
		return
	_ring = Control.new()
	_ring.set_meta("id", id)
	_ring.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_ring)
	var i := 0
	for x in [["详情", "icons/book", func(): main.panels.corps.about(id)], ["升级", "map/scaffold", func(): main.panels.building(id)], ["训练", "nav/drill", func(): main.panels.barracks(id)]]:
		var b := Hud.medal(id + str(i), x[0], func():
			_unring()
			x[2].call(), UI.tex("res://art/%s.png" % x[1]), true)
		b.size = b.custom_minimum_size
		b.pivot_offset = b.size / 2
		b.position = Vector2(-61 + (i - 1) * 136, 74)
		_ring.add_child(b)
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.22).from(Vector2.ONE * 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		i += 1

func _unring() -> void:
	if is_instance_valid(_ring):
		_ring.queue_free()
	_ring = null


## 一起一落的小锤，画在圆牌左上。
class Hammer extends Control:
	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
	func _process(_d: float) -> void:
		if is_visible_in_tree():
			var t := fposmod(Time.get_ticks_msec() / 1000.0 * 1.5, 1.0)
			rotation = lerpf(-0.9, 0.35, ease(t / 0.35, 3.0)) if t < 0.35 else lerpf(0.35, -0.9, smoothstep(0.45, 1.0, t))
	func _draw() -> void:
		for k in [[4.0, Color(0.05, 0.03, 0.02, 0.9)], [0.0, Color.WHITE]]:
			var g: float = k[0]
			var wood: Color = Color("a9713c") if g == 0 else k[1]
			var iron: Color = Color("d6d2c8") if g == 0 else k[1]
			draw_rect(Rect2(-4, -30, 8, 40).grow(g), wood)
			draw_rect(Rect2(-18, -42, 36, 18).grow(g), iron)

## 工地扬尘：自屋脚漫起，柔和一团，不挡画面。
func _dust() -> CPUParticles2D:
	var c := CPUParticles2D.new()
	c.amount = 14
	c.lifetime = 2.4
	c.preprocess = 2.4
	c.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	c.emission_rect_extents = Vector2(78, 10)
	c.direction = Vector2(0, -1)
	c.spread = 40
	c.gravity = Vector2(8, -6)
	c.initial_velocity_min = 10
	c.initial_velocity_max = 30
	c.scale_amount_min = 0.7
	c.scale_amount_max = 1.7
	var ramp := Gradient.new()
	ramp.colors = [Color(0.9, 0.8, 0.62, 0), Color(0.9, 0.8, 0.62, 0.34), Color(0.9, 0.8, 0.62, 0)]
	ramp.offsets = [0.0, 0.35, 1.0]
	c.color_ramp = ramp
	var g := GradientTexture2D.new()
	g.width = 64
	g.height = 64
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1, 0.5)
	var soft := Gradient.new()
	soft.colors = [Color.WHITE, Color(1, 1, 1, 0)]
	g.gradient = soft
	c.texture = g
	return c

## 残损的院落冒着余烟。
func _smoulder() -> void:
	for id in ["keep", "store", "barracks", "houses", "forge", "farm", "forest"]:
		var on: bool = id in _scars
		if on and not _fumes.has(id):
			var c := _dust()
			c.amount = 10
			c.lifetime = 5.0
			c.preprocess = 5.0
			c.emission_rect_extents = Vector2(46, 8)
			c.spread = 12
			c.gravity = Vector2(10, -14)
			c.initial_velocity_min = 24
			c.initial_velocity_max = 48
			c.scale_amount_min = 1.0
			c.scale_amount_max = 2.6
			c.color_ramp.colors = [Color(0.16, 0.14, 0.13, 0), Color(0.2, 0.18, 0.17, 0.42), Color(0.3, 0.28, 0.27, 0)]
			add_child(c)
			move_child(c, 1)
			_fumes[id] = c
		elif not on and _fumes.has(id):
			var gone: CPUParticles2D = _fumes[id]
			_fumes.erase(id)
			gone.emitting = false
			get_tree().create_timer(5.0).timeout.connect(gone.queue_free)

func setup() -> void:
	mat = UI.shader("city")
	_wear()
	main.bg.material = mat
	life = CityLife.new()
	add_child(life)
	move_child(life, 0)
	_light()
	mouse_filter = MOUSE_FILTER_PASS
	for id in SPOTS:
		var b := _pin(id)
		add_child(b)
		move_child(b, 1)
		plates[id] = b
	queue_box = UI.col(body, 6)
	queue_box.size_flags_horizontal = SIZE_SHRINK_BEGIN
	queue_box.custom_minimum_size.x = 470
	collect_all = UI.button("全部收取", func(): collect(), true)
	collect_all.hide()
	add_child(collect_all)
	collect_all.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	collect_all.offset_left = 28
	collect_all.offset_right = 268
	collect_all.offset_top = -main.insets().y - 104
	collect_all.offset_bottom = -main.insets().y - 16
	collect_fx = Control.new()
	collect_fx.mouse_filter = MOUSE_FILTER_IGNORE
	collect_fx.z_index = 12
	add_child(collect_fx)
	for b in G.cfg.rules.get("station", {}).get("buildings", []):
		var bubble := CityLife.Bubble.new()
		bubble.build(b.resource)
		bubble.hide()
		bubble.mouse_filter = MOUSE_FILTER_STOP
		bubble.gui_input.connect(_start_collect.bind(b.id))
		add_child(bubble)
		move_child(bubble, collect_all.get_index())
		var badge := UI.picture("", Vector2(50, 56))
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		badge.hide()
		add_child(badge)
		move_child(badge, collect_all.get_index())
		bubbles[b.id] = {"resource": b.resource, "view": bubble, "badge": badge, "hero": "", "phase": randf() * TAU, "pop_until": 0.0}
	for id in SPOTS:
		pleas[id] = _plea("求助", func(): _ask(id))
	_assist = _plea("帮助", _lend)
	if G.player.get("allianceId") != null:
		main.panels.guild.changed()
	var t := Timer.new()
	t.wait_time = 1.0
	t.autostart = true
	add_child(t)
	t.timeout.connect(_light)
	gui_input.connect(_on_input)

func _on_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_drag = e.pressed
		if e.pressed:
			_speed = 0
			_unring()
	elif e is InputEventMouseMotion and _drag:
		_aim = ""
		_near_to = 1.0
		_goal -= e.relative.x
		_speed = -e.velocity.x * 0.5

func _start_collect(e: InputEvent, id: String) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		_swiping = true
		_swipe = {id: true}
		_swipe_at = bubbles[id].view.get_global_transform() * e.position
		_drag = false
		_goal = pan
		_speed = 0
		get_viewport().set_input_as_handled()
		collect(id)

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or UI.top_modal() != null:
		_swiping = false
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed and is_instance_valid(collect_fx):
			UI.clear(collect_fx)
		elif _swiping:
			_swiping = false
			get_viewport().set_input_as_handled()
	elif _swiping and e is InputEventMouseMotion:
		var at: Vector2 = get_canvas_transform().affine_inverse() * e.position
		for id in bubbles:
			var view: Control = bubbles[id].view
			if not view.visible or _swipe.has(id):
				continue
			var center := view.get_global_transform() * view.pivot_offset
			if Geometry2D.get_closest_point_to_segment(center, _swipe_at, at).distance_to(center) <= 49 * view.scale.x:
				_swipe[id] = true
				collect(id)
		_swipe_at = at
		get_viewport().set_input_as_handled()

func _plea(text: String, act: Callable) -> CityLife.Bubble:
	var v := CityLife.Bubble.new()
	v.plea(text)
	v.mouse_filter = MOUSE_FILTER_STOP
	v.hide()
	v.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			get_viewport().set_input_as_handled()
			_drag = false
			act.call())
	add_child(v)
	move_child(v, body.get_parent().get_index()) # 在左上队列条之下，不挡「加速」
	return v

## 队列在哪座建筑里做。
static func _site(j: Dictionary) -> String:
	return j.target if j.kind == "build" else "academy" if j.kind == "research" else j.get("camp", "")

func _ask(id: String) -> void:
	var help: RefCounted = main.panels.guild.pages.help
	for j in G.player.queues.filter(func(j): return _site(j) == id and help.askable(j)):
		await help.ask(j)

func _lend() -> void:
	if await main.panels.guild.pages.help.assist() > 0 and is_visible_in_tree():
		Sfx.play("coin")
		UI.sparks(_assist.global_position + _assist.pivot_offset, Color("ffd98a"), 36)

## 自己可求助的工程、盟友待帮的事，各在建筑上浮起一枚气泡。
func _float_pleas() -> void:
	var help: RefCounted = main.panels.guild.pages.help
	var want := {}
	if not ruined():
		for j in G.player.queues:
			if help.askable(j):
				want[_site(j)] = true
	var beat := sin(Time.get_ticks_msec() / 380.0)
	for id in pleas:
		_hover(pleas[id], want.has(id), id, _berth(id), beat)
	var n: int = help.ready_count() if plates.embassy.visible and plates.embassy.get_meta("open", false) else 0
	_hover(_assist, n > 0, "embassy", _berth("assist"), -beat)
	if _assist.get_meta("n", 0) != n:
		_assist.set_meta("n", n)
		UI.badge(_assist, n)

const BERTHS := [Vector2(0, -122), Vector2(126, -14), Vector2(-126, -14), Vector2(116, -92), Vector2(-116, -92)]
var _berths := {}
## 气泡停在建筑四周最空的一处，不盖住邻近的木牌与收取气泡；画幅定后只算一次。
func _berth(key: String) -> Vector2:
	if _berths.get("size") != main.bg.size:
		_berths = {"size": main.bg.size}
		var taken := []
		for id in SPOTS:
			taken.append(SPOTS[id] * main.bg.size)
			if bubbles.has(id):
				taken.append(SPOTS[id] * main.bg.size + Vector2(-70.0 if id == "quarry" else -20.0 if id == "mine" else 0.0, -103))
		for k in ["assist"] + SPOTS.keys():
			var home: Vector2 = SPOTS["embassy" if k == "assist" else k] * main.bg.size
			var room := -1.0
			for off in BERTHS:
				var gap := 220.0
				for x in taken:
					gap = minf(gap, x.distance_to(home + off))
				if gap > room + 4:
					room = gap
					_berths[k] = off
			if k == "assist":
				taken.append(home + _berths[k])
	return _berths[key]

func _hover(v: Control, on: bool, id: String, off: Vector2, beat: float) -> void:
	if on and not v.visible:
		v.scale = Vector2.ONE * 0.4
	v.visible = on
	if on:
		v.scale = v.scale.lerp(Vector2.ONE * (0.92 + beat * 0.03), 0.2)
		v.position = SPOTS[id] * main.bg.size - Vector2(pan, tilt) - global_position + off + Vector2(0, beat * 5) - v.size / 2

func _float_bubbles(delta: float) -> void:
	if bubbles.is_empty() or not G.player.has("updatedAt"):
		return
	var city: Dictionary = G.player.get("city", {})
	var rates: Dictionary = city.get("rates", {})
	var cap := float(G.player.get("caps", {}).get("store", 1))
	var scale_ := float(G.season.get("timeScale", 1))
	var limits: Dictionary = G.cfg.rules.station.bubble
	var t := G.now()
	var until := float(city.get("rateUntil", 0))
	var hours := maxf(0, (minf(t, until) if until > 0 else t) - float(G.player.updatedAt)) * scale_ / 3600000.0
	var count := 0
	for id in bubbles:
		var b: Dictionary = bubbles[id]
		var view: CityLife.Bubble = b.view
		var rate := float(rates.get(id, 0))
		var stored := float(G.player.get("pending", {}).get(id, 0))
		var amount := minf(cap, stored + rate * hours)
		var moving: bool = _collecting.has(id) or _collecting.has("")
		var threshold := maxf(1, rate * minf(limits.realSeconds * scale_, limits.gameSeconds) / 3600.0)
		var was_visible := view.visible
		view.visible = amount >= minf(cap, threshold) and t >= b.pop_until and not (ruined() and (not REBUILD.has(id) or id in _scars))
		var at: Vector2 = SPOTS[id] * main.bg.size - Vector2(pan, tilt) - global_position
		b.badge.position = at + Vector2(84, -62)
		if not view.visible:
			continue
		count += 1
		var ratio := clampf(amount / cap, 0, 1)
		var full: bool = ratio >= limits.nearFull
		b.phase = fmod(b.phase + delta * (6.0 if full else 2.5), TAU)
		var need := lerpf(0.68, 1.16, sqrt(ratio))
		view.scale = view.scale.lerp(Vector2.ONE * need, minf(delta * 12, 1)) if was_visible else Vector2.ONE * 0.42
		var x := -70.0 if id == "quarry" else -20.0 if id == "mine" else 0.0
		view.position = at + Vector2(x + sin(b.phase) * (6 if full else 3), -103 + cos(b.phase) * 5) - view.size / 2
		view.modulate.a = 0.55 if moving else 1.0
		view.fill(amount, full)
	collect_all.visible = count >= int(limits.collectAll) and not ruined()
	collect_all.disabled = not _collecting.is_empty()

func collect(id := "") -> void:
	if _collecting.has("") or _collecting.has(id) or (id == "" and not _collecting.is_empty()):
		return
	_collecting[id] = true
	var d = await G.req("city.collect", {} if id == "" else {"building": id})
	_collecting.erase(id)
	if d == null or not is_visible_in_tree() or main.current != "city":
		return
	var taken: Dictionary = d.get("collected", {})
	if taken.is_empty():
		var cap := int(G.player.get("caps", {}).get("store", G.effect("store").capacity))
		for k in bubbles:
			if (id == "" or id == k) and int(G.player.get("pending", {}).get(k, 0)) > 0 and G.have(bubbles[k].resource) >= cap:
				UI.toast("仓库已满")
				return
		if id == "":
			UI.toast("暂无物资可收取")
		return
	Sfx.play("coin")
	Sfx.buzz()
	main.refresh_stock()
	for k in taken:
		var b: Dictionary = bubbles[k]
		var bubble: Control = b.view
		var at := bubble.get_global_transform() * bubble.pivot_offset
		if not bubble.visible or not get_viewport_rect().has_point(at):
			at = collect_all.global_position + collect_all.size / 2 if collect_all.visible else Vector2(size.x * 0.5, main.insets().x + 80)
		b.pop_until = G.now() + 160
		_collect_effect(b.resource, at - global_position, int(taken[k]))

func _collect_effect(resource: String, at: Vector2, count: int) -> void:
	var chip := CityLife.Bubble.new()
	chip.build(resource, false)
	collect_fx.add_child(chip)
	chip.position = at - chip.size / 2
	var pop := chip.create_tween().set_parallel()
	pop.tween_property(chip, "scale", Vector2.ONE * 1.4, 0.16).set_ease(Tween.EASE_OUT)
	pop.tween_property(chip, "modulate:a", 0.0, 0.16)
	pop.chain().tween_callback(chip.queue_free)
	var label := UI.label("+%s" % UI.num(count), 36, Color("f4db92"))
	UI.outline(label, 5, Color("2b1b10"))
	collect_fx.add_child(label)
	label.position = at - Vector2(label.size.x / 2, 22)
	var rise := label.create_tween().set_parallel()
	rise.tween_property(label, "position:y", label.position.y - 72, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	rise.tween_property(label, "modulate:a", 0.0, 0.25).set_delay(0.30)
	rise.chain().tween_callback(label.queue_free)
	var target: Control = main.hud.res_labels[resource].get_parent().get_child(0)
	var end := target.global_position + target.size / 2 - global_position
	for i in 4:
		var icon := UI.icon(resource, 34)
		collect_fx.add_child(icon)
		var start := at + Vector2((i - 1.5) * 15, -absf(i - 1.5) * 9)
		var bend := (start + end) / 2 + Vector2((i - 1.5) * 45, -110)
		icon.position = start - Vector2(17, 17)
		var fly := icon.create_tween()
		fly.tween_method(func(f: float):
			icon.position = start.lerp(bend, f).lerp(bend.lerp(end, f), f) - Vector2(17, 17)
			icon.scale = Vector2.ONE * lerpf(1.0, 0.55, f)
			icon.modulate.a = 1.0 - smoothstep(0.85, 1.0, f), 0.0, 1.0, 0.36 + 0.025 * i).set_delay(0.045 * i)
		fly.tween_callback(icon.queue_free)

## 镜头推近某座建筑，指引时使用；空串为退回全景。
func aim(id: String, near := 1.34) -> void:
	if id != "" and not ruined() and _near_to == 1.0:
		focus(id)
		return
	_aim = id
	_near_to = near if id != "" else 1.0
	_speed = 0

## 给指引所指的建筑描金。
func glow(id: String) -> void:
	var on: bool = id != ""
	if on:
		mat.set_shader_parameter("halo", Vector4(SPOTS[id].x, SPOTS[id].y - 0.032, 0, 1))
	elif mat.get_shader_parameter("halo") != null:
		mat.set_shader_parameter("halo", Vector4.ZERO)

## 建筑在屏上的大致范围，连同木牌。
func extent(id: String) -> Rect2:
	var at: Vector2 = SPOTS[id] * main.bg.size - Vector2(pan, tilt)
	var s: Vector2 = main.bg.size * Vector2(0.24, 0.088)
	return Rect2(at - Vector2(s.x / 2, s.y * 0.8), s).merge(plates[id].get_global_rect())

## 镜头移到某座建筑，指引与换页时使用。
func focus(id: String) -> void:
	_speed = 0
	_goal = SPOTS[id].x * main.bg.size.x - main.size.x / 2

func step(delta: float) -> void:
	var room: float = maxf(main.bg.size.x - main.size.x, 0)
	if pan < 0:
		focus(_guide() if _guide() != "" else "keep")
		pan = clampf(_goal, 0, room)
	zoom = lerpf(zoom, _near_to, minf(delta * 4, 1))
	if absf(zoom - _near_to) < 0.002:
		zoom = _near_to
	var rise := 0.0
	if _aim != "":
		_goal = SPOTS[_aim].x * main.bg.size.x - main.size.x / 2
		rise = (SPOTS[_aim].y - 0.03) * main.bg.size.y - main.size.y * 0.44
	if not _drag:
		_goal += _speed * delta
		_speed = lerpf(_speed, 0, minf(delta * 5, 1))
	_goal = clampf(_goal, 0, room)
	pan = lerpf(pan, _goal, minf(delta * (14.0 if _near_to == 1.0 and zoom == 1.0 else 5.0), 1))
	tilt = lerpf(tilt, clampf(rise, 0, maxf(main.bg.size.y - main.size.y, 0)), minf(delta * 5, 1))
	tilt = minf(tilt, maxf(main.bg.size.y - main.size.y, 0))
	pan = minf(pan, room)
	life.size = main.bg.size
	life.position = Vector2(-pan, -tilt) - global_position
	for id in _fumes:
		_fumes[id].position = SPOTS[id] * main.bg.size - Vector2(pan, tilt) - global_position - Vector2(0, 60)
	mat.set_shader_parameter("clock", Time.get_ticks_msec() / 1000.0)
	for id in plates:
		var b: Button = plates[id]
		var spot: Vector2 = SPOTS[id] * main.bg.size - Vector2(pan, tilt) - global_position
		if works.has(id):
			b.queue_redraw()
			b.get_node("left").text = UI.duration(maxf(float(works[id].end) - G.now(), 0))
			dust[id].position = spot + Vector2(0, -34)
		b.position = SPOTS[id] * main.bg.size - Vector2(pan, tilt) - global_position - b.size / 2
		# 出画的木牌渐隐，不在屏边留半截字
		var out: float = maxf(-b.position.x, b.position.x + b.size.x - size.x)
		b.modulate.a = (0.3 if is_instance_valid(_ring) else 1.0 if b.get_meta("open", true) else 0.6) * (1.0 - clampf(out / 70.0, 0, 1))
		if Lang.en and spot.x > 0 and spot.x < size.x:
			b.position.x = clampf(b.position.x, 6, size.x - b.size.x - 6)
	if is_instance_valid(_ring):
		var o: Vector2 = SPOTS[_ring.get_meta("id")] * main.bg.size - Vector2(pan, tilt) - global_position
		_ring.position = Vector2(clampf(o.x, 206, size.x - 206), o.y)
	_float_bubbles(delta)
	_float_pleas()

func _guide() -> String:
	var q := G.quest()
	return G.first_step(q.metric) if SPOTS.has(q.get("metric", "")) else ""

func refresh() -> void:
	if not is_instance_valid(queue_box):
		return
	UI.clear(queue_box)
	var working := {}
	for j in G.player.queues:
		if j.kind == "build":
			working[j.target] = j
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UI.skin("tab", 16))
		p.mouse_filter = MOUSE_FILTER_IGNORE
		main.panels.haste.line(p, j, main.panels.haste.title_of(j) + "  ")
		queue_box.add_child(p)
	_mend()
	working.merge(_mending)
	works = working
	for id in plates:
		var on: bool = working.has(id)
		plates[id].get_node("left").visible = on
		plates[id].get_node("hammer").visible = on
		if on and not dust.has(id):
			dust[id] = _dust()
			add_child(dust[id])
			move_child(dust[id], 1)
		elif not on and dust.has(id):
			dust[id].queue_free()
			dust.erase(id)
	_wear()
	_look()
	for id in bubbles:
		var b: Dictionary = bubbles[id]
		var hero: String = G.player.get("stations", {}).get(id, "")
		if hero != b.hero:
			b.hero = hero
			b.badge.visible = hero != ""
			if hero != "":
				b.badge.texture = UI.portrait(hero, Vector2(50, 56), 0.55)
	_smoulder()
	for id in plates:
		var c := G.get_cfg("buildings", id)
		var lv := int(G.player.buildings[id])
		var b: Button = plates[id]
		var open: bool = G.keep() >= int(c.unlock)
		b.set_meta("open", open)
		b.get_node("level").text = "!" if id in _scars and REBUILD.has(id) else str(lv) if open else ""
		# 远未开放的不挂牌，免得满城都是「未开」
		b.visible = (open or G.keep() + 1 >= int(c.unlock)) if not ruined() else REBUILD.has(id) and G.player.quests.size() >= REBUILD[id]
		var next: bool = open and lv < c.levels.size() and G.lacking(id).is_empty() and not working.has(id) and UI.affordable(c.levels[lv].cost)
		var target: bool = _guide() == id and G.quest_value(G.quest()) < int(G.quest().target)
		b.set_meta("next", next)
		b.set_meta("target", target)
		b.queue_redraw()
		if target and not b.has_meta("pulse"):
			b.set_meta("pulse", b.create_tween().set_loops())
			b.get_meta("pulse").tween_property(b, "scale", Vector2.ONE * 1.1, 0.7).set_trans(Tween.TRANS_SINE)
			b.get_meta("pulse").tween_property(b, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_SINE)
		elif not target and b.has_meta("pulse"):
			b.get_meta("pulse").kill()
			b.remove_meta("pulse")
			b.scale = Vector2.ONE
