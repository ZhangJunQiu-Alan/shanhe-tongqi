extends Control
## 舆图画面：由地图数据生成一张小图，叠加城池、领地与视野位置。
var world
static var _paper: ImageTexture
const RAMP := ["55603d", "66693f", "7d7443", "957b43", "a87742", "b0683a", "ab5332", "a13e2b"]

func _ready() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(func(): custom_minimum_size.y = size.x * 0.866; queue_redraw())
	if _paper == null:
		# 奇数行错开半格，故横向取两倍精度
		var im := Image.create(201, 100, false, Image.FORMAT_RGB8)
		im.fill(Color("2b2622"))
		var i := 0
		for t in G.cfg.map.tiles:
			var c := Color("39322d")
			match t.terrain:
				"river": c = Color("4c6e78")
				"mountain": pass
				_: c = Color(RAMP[maxi(int(t.level), 1) - 1])
			if t.terrain == "forest":
				c = c.darkened(0.2)
			elif t.terrain == "pass" and t.cityId == null:
				c = Color("e0c481")
			var y := i / 100
			var x := (i % 100) * 2 + (y & 1)
			im.set_pixel(x, y, c)
			im.set_pixel(x + 1, y, c)
			i += 1
		# 放大后柔化，像绢本设色而非色块
		im.resize(1005, 870, Image.INTERPOLATE_CUBIC)
		_paper = ImageTexture.create_from_image(im)

func _at(q: float, r: float) -> Vector2:
	return Vector2((q + r / 2.0 + 0.5) / 100.5, (r + 0.5) / 100.0) * size

func _draw() -> void:
	draw_texture_rect(_paper, Rect2(Vector2.ZERO, size), false)
	for g in G.cfg.map.regions:
		var i := int(g.id) - 1
		var o: Vector2 = Vector2([16, 44, 80, 14, 40, 82, 15, 48, 82][i], [33, 33, 33, 66, 63, 63, 87, 87, 87][i]) / 100.0 * size
		var name_ := Lang.say(g.name)
		var w := UI.title_font.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
		draw_string_outline(UI.title_font, o - Vector2(w / 2, 0), name_, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, 10, Color(0.08, 0.05, 0.03, 0.75))
		draw_string(UI.title_font, o - Vector2(w / 2, 0), name_, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color("f0e2c0"))
	for c in G.cfg.map.cities:
		var o := _at(c.q, c.r)
		var s := 6.0 + 4.0 * int(c.tier)
		draw_rect(Rect2(o - Vector2(s, s), Vector2(s, s) * 2), Color("1b120c"))
		draw_rect(Rect2(o - Vector2(s, s) * 0.68, Vector2(s, s) * 1.36), Color("d8c49a"))
	for p in G.player.lands:
		draw_circle(_at(p.q, p.r), 6, Color("ffd37a"))
	if G.player.home != null:
		var o := _at(G.player.home.q, G.player.home.r)
		draw_circle(o, 15, Color("1b120c"))
		draw_circle(o, 11, Color("d2452f"))
		draw_string_outline(UI.title_font, o + Vector2(18, 10), Lang.say("主城"), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 8, Color(0.08, 0.05, 0.03, 0.9))
		draw_string(UI.title_font, o + Vector2(18, 10), Lang.say("主城"), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("ffe6b0"))
	var h: Vector2i = world.at(world.cam)
	var span: Vector2 = world.size / world.zoom / Vector2(world.S * sqrt(3.0) * 100.5, world.S * 150.0) * size
	draw_rect(Rect2(_at(h.x, h.y) - span / 2, span), Color("f2e3bd"), false, 4)

var _down := Vector2.ZERO
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_down = e.position
		elif e.position.distance_to(_down) < 20:
			var r := clampi(int(e.position.y / size.y * 100), 0, 99)
			var x := clampf(e.position.x / size.x * 100.5 - 0.5 - (r & 1) * 0.5, 0, 99)
			UI.close_all()
			world._center({"q": roundi(x) - floori(r / 2.0), "r": r})
