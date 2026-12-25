extends "res://dev/tour.gd"
## 兵种品阶图鉴：24 张画像一页，图上与战场小卒三档五样对照各一页。不打进安装包。
const TROOPS := ["shield", "spear", "bow", "horse"]
const NAMES := {"shield": "盾", "spear": "枪", "bow": "弓", "horse": "骑"}
const LOOKS := [[1, "", "一至四阶"], [5, "a", "五阶 · 甲支"], [5, "b", "五阶 · 乙支"], [8, "a", "八阶 · 甲支"], [8, "b", "八阶 · 乙支"]]
var page: Control

func fresh(back: Color) -> void:
	if page:
		page.free()
	page = Control.new()
	UI.cover(page)
	var c := ColorRect.new()
	c.color = back
	UI.cover(c)
	page.add_child(c)
	main.add_child(page)

func word(t: String, at: Vector2, size := 30) -> void:
	var l := UI.label(t, size, Color("f3e2bd"))
	l.position = at
	page.add_child(l)

## 与 Host、Army 同法：一张图集一次绘制。list 每项 [格, 落脚处, 高, 颜色, 翻面]；格为 [左, 上, 宽, 高, 宽高比, 落脚横, 落脚纵]。
func batch(tex: Texture2D, mat: Material, list: Array) -> void:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])
	a[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_VERTEX]
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var quad := ArrayMesh.new()
	quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var m := MultiMesh.new()
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = quad
	m.instance_count = list.size()
	for i in list.size():
		var e: Array = list[i]
		var c: Array = e[0]
		var w: float = e[2] * c[4]
		m.set_instance_transform_2d(i, Transform2D(Vector2(w, 0), Vector2(0, e[2]), e[1] - Vector2(w * c[5], e[2] * c[6])))
		m.set_instance_color(i, e[3])
		m.set_instance_custom_data(i, Color(c[0], c[1], c[2], c[3]))
	var n := MultiMeshInstance2D.new()
	n.multimesh = m
	n.texture = tex
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	n.material = mat
	page.add_child(n)

func _ready() -> void:
	numbered = true
	await ready_up(1.0)
	fresh(Color("2b2119"))
	word("兵种品阶画像", Vector2(40, 24), 44)
	var high: float = (page.get_viewport_rect().size.y - 120) / 8
	for i in 24:
		var t: String = TROOPS[i / 6]
		var x: Array = [[1, ""], [3, ""], [5, "a"], [5, "b"], [8, "a"], [8, "b"]][i % 6]
		var p := TextureRect.new()
		p.texture = Crest.portrait(t, x[0], x[1])
		p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		p.position = Vector2(10 + (i % 3) * 355, 100 + (i / 3) * high)
		p.size = Vector2(350, high - 34)
		page.add_child(p)
		word("%s %d%s" % [NAMES[t], x[0], x[1]], p.position + Vector2(8, high - 60), 28)
	await shot("画像", 0.6)
	fresh(Color("7c8a55"))
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://host.json"))
	var cell := func(k: String) -> Array:
		var x: Array = d[k]
		return [x[0] / d.size[0], x[1] / d.size[1], x[2] / d.size[0], x[3] / d.size[1], x[2] / x[3], x[4] / x[2], x[5] / x[3]]
	var list := []
	for i in 5:
		var k: Array = LOOKS[i]
		word("图上 " + k[2], Vector2(30, 40 + i * 372), 32)
		var tone := [Color("d9962a"), Color("4a9450"), Color("c5281c"), Color("d9962a"), Color("c5281c")][i] as Color
		var wave: Array = cell.call(Crest.flag("banner", k[0]))
		wave[3] *= -1
		list.append([wave, Vector2(960, 40 + i * 372 + 300), 230 * Crest.flag_high(k[0]), tone])
		for j in 4:
			for n in 3:
				var o := Vector2(100 + j * 230 + n * 62, 40 + i * 372 + 190 + (n % 2) * 140)
				var kind: String = ["we0", "fs1", "wn0"][n]
				var b := Crest.back(TROOPS[j], k[0], k[1], n)
				var tall: float = 118.0 * d["%s_%s" % [TROOPS[j], kind]][3] / 108.0
				if b != "":
					list.append([cell.call(b), o - Vector2(9, 118 * (0.62 if j == 3 else 0.36)), 94.0, tone])
				list.append([cell.call("%s_%s" % [TROOPS[j], kind]), o, tall, Color(tone, 1 + Crest.mark(TROOPS[j], k[0], k[1]))])
	batch(UI.tex("res://art/map/host.png"), UI.shader("host"), list)
	await shot("图上小卒", 0.6)
	if ResourceLoader.exists("res://scripts/battle/army_sheet.gd"):
		var cells: Dictionary = load("res://scripts/battle/army_sheet.gd").CELLS
		for side in ["mine", "foe"]:
			fresh(Color("8b8a5c"))
			list = []
			for i in 5:
				var k: Array = LOOKS[i]
				word("战场 " + k[2], Vector2(30, 40 + i * 372), 32)
				for j in 4:
					for n in 2:
						var o := Vector2(130 + j * 220 + n * 90, 40 + i * 372 + 190 + n * 160)
						var c: Array = cells["%s_%s_%s" % [side, TROOPS[j], ["stand", "strike"][n]]]
						var b := Crest.back(TROOPS[j], k[0], k[1], n)
						if b != "" and cells.has(b + "_" + side):
							var q: Array = cells[b + "_" + side]
							var e := [[q[0], q[1], q[2], q[3], q[4] / q[5], q[6], q[7]], o - Vector2(0, 70 if j == 3 else 44), q[5] * 1.2, Color.WHITE]
							list.append(e)
						list.append([[c[0], c[1], c[2], c[3], c[4] / c[5], c[6], c[7]], o, c[5] * 1.2, Color(1, 1, 1, 1 + Crest.mark(TROOPS[j], k[0], k[1], side == "foe"))])
				var g: Array = cells.get(Crest.flag("flag_" + side, k[0]), cells["flag_" + side])
				list.append([[g[0], g[1], g[2], g[3], g[4] / g[5], g[6], g[7]], Vector2(960, 40 + i * 372 + 330), g[5] * 1.2, Color.WHITE])
			batch(UI.tex("res://art/battle/army.png"), UI.shader("army"), list)
			await shot("战场小卒-" + side, 0.6)
	print("DONE")
	get_tree().quit()
