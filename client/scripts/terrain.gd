class_name Terrain
## 地貌画件：山、林、田、矿由 art/build_map.py 逐件排好（脚下位置、大小、色调），同在一张合图上，一批画完。
const OFF := 3200.0
const ROW := 37.0
const COL := 1200.0
const SIZE := 14
## 细碎草木的浓淡由着色随缩放而定，此处只以半透明作记号
const FAINT := 0.5
static var _sheet: Texture2D
static var _data := PackedByteArray()
static var _base := 0
static var _rows := 0
static var _cols := 0
static var _box: Array[Rect2] = []
static var _yards := {}
static var _tone: Array[Color] = []
static var _bridge: Rect2
static var _bridges := []

static func _open() -> void:
	_sheet = UI.tex("res://art/terrain/land.png")
	_data = FileAccess.get_file_as_bytes("res://art/terrain/land.bin")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/terrain/land.json"))
	_rows = int(d.rows)
	_cols = int(d.cols)
	_base = (_rows * _cols + 1) * 4
	for b in d.art:
		_box.append(Rect2(b[0], b[1], b[2], b[3]))
	for t in d.tone:
		_tone.append(Color8(int(t[0]), int(t[1]), int(t[2])))
	_yards = d.yards
	var b: Array = d.bridge
	_bridge = Rect2(b[0], b[1], b[2], b[3])
	_bridges = d.bridges

## 画出视野内的地貌。taken 问某格是否已有城寨占着，占着便不画。
static func paint(on: CanvasItem, cam: Vector2, zoom: float, view: Vector2, half: Vector2, taken: Callable) -> void:
	if _sheet == null:
		_open()
	var from := view / 2 - cam * zoom
	for b in _bridges:
		var o := Vector2(b[0], b[1])
		if absf(o.x - cam.x) < half.x + b[3] and absf(o.y - cam.y) < half.y + b[3]:
			on.draw_set_transform(o * zoom + from, b[2], Vector2.ONE * zoom)
			on.draw_texture_rect_region(_sheet, Rect2(-b[3] / 2, -28, b[3], 56), _bridge)
	on.draw_set_transform(Vector2.ZERO)
	# 脚下在视野外、身子仍露出来的也要画：下方多取一座山高
	var r0 := maxi(0, floori((cam.y - half.y + OFF) / ROW))
	var r1 := mini(_rows - 1, floori((cam.y + half.y + 300 + OFF) / ROW))
	var c0 := maxi(0, floori((cam.x - half.x - 160 + OFF) / COL))
	var c1 := mini(_cols - 1, floori((cam.x + half.x + 160 + OFF) / COL))
	var left := cam.x - half.x + OFF
	var right := cam.x + half.x + OFF
	var held := {}
	var whole := {}
	for r in range(r0, r1 + 1):
		for c in range(c0, c1 + 1):
			var k := (r * _cols + c) * 4
			var p := _base + _data.decode_u32(k) * SIZE
			var end := _base + _data.decode_u32(k + 4) * SIZE
			while p < end:
				var x := float(_data.decode_u16(p))
				var w := _data[p + 5] * 2.0
				if x + w / 2 > left and x - w / 2 < right:
					var cell := Vector2i(_data[p + 8], _data[p + 9])
					var lod := _data[p + 7]
					if not held.has(cell):
						held[cell] = cell.x < 255 and taken.call(cell)
					var show: bool = not held[cell]
					if lod & 12: # 大庄：各格皆空才画整座，否则画各自的小样
						var g := Vector3i(_data[p + 11], _data[p + 12], _data[p + 10])
						if not whole.has(g):
							whole[g] = not yard(g).any(taken)
						show = whole[g] if lod & 4 else show and not whole[g]
					if show:
						var box := _box[_data[p + 4]]
						var tone := _tone[_data[p + 6]]
						if lod & 1:
							tone.a = FAINT
						var s := Vector2(w, w * box.size.y / box.size.x) * zoom
						on.draw_texture_rect_region(_sheet, Rect2(Vector2(x - OFF, _data.decode_u16(p + 2) - OFF) * zoom + from - Vector2(s.x / 2, s.y), s), box, tone)
				p += SIZE

## 一座大庄所占的格子（列、行）；第三位是形状：上二下一、上一下二、横连、右斜、左斜。
static func yard(g: Vector3i) -> Array:
	var a := Vector2i(g.x, g.y)
	var d := g.y & 1
	var e := a + Vector2i(1, 0)
	var se := a + Vector2i(d, 1)
	var sw := a + Vector2i(d - 1, 1)
	return [[a], [a, e, se], [a, se, sw], [a, e], [a, se], [a, sw]][g.z]

## 某物产某级的小样，供面板陈列。
static func sample(kind: String, level: int, size: float) -> TextureRect:
	if _sheet == null:
		_open()
	var a := AtlasTexture.new()
	a.atlas = _sheet
	a.region = _box[int(_yards.get("%sL%d" % [kind, level], 0))]
	var t := TextureRect.new()
	t.texture = a
	t.custom_minimum_size = Vector2(size, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t
