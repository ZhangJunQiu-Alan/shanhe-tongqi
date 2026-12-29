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
	var b: Array = d.bridge
	_bridge = Rect2(b[0], b[1], b[2], b[3])
	_bridges = d.bridges

## 画出视野内的地貌。taken 问某格是否已有城寨占着，占着便不画。
static func paint(on: CanvasItem, cam: Vector2, zoom: float, view: Vector2, half: Vector2, taken: Callable, plots: Array) -> void:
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
	var near := {}
	for q in plots:
		for i in range(floori((q[0].x - q[1] - 150) / 256), floori((q[0].x + q[1] + 150) / 256) + 1):
			for j in range(floori((q[0].y - q[2] - 40) / 256), floori((q[0].y + q[2] + 320) / 256) + 1):
				near.get_or_add(Vector2i(i, j), []).append(q)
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
					var box := _box[_data[p + 4]]
					if show:
						var foot := Vector2(x - OFF, _data.decode_u16(p + 2) - OFF)
						for q in near.get(Vector2i(floori(foot.x / 256), floori(foot.y / 256)), []):
							if _clash(foot, w, w * box.size.y / box.size.x, q):
								show = false
								break
					if show:
						var tone := _tone[_data[p + 6]]
						if lod & 1:
							tone.a = FAINT
						var s := Vector2(w, w * box.size.y / box.size.x) * zoom
						on.draw_texture_rect_region(_sheet, Rect2(Vector2(x - OFF, _data.decode_u16(p + 2) - OFF) * zoom + from - Vector2(s.x / 2, s.y), s), box, tone)
				p += SIZE

## 画件脚下 foot、宽 w、高 tall，可会嵌进占地 q，或立在它前头遮住它。
static func _clash(foot: Vector2, w: float, tall: float, q: Array) -> bool:
	var dx := maxf(absf(foot.x - q[0].x) - w * 0.36, 0)
	if dx >= q[1]:
		return false
	var edge: float = q[2] * (1 - dx / q[1])
	return foot.y > q[0].y - edge and foot.y - tall * 0.8 < q[0].y + edge

## 各州墙根常见的草丛灌木：自清单里挑当地细碎的小件。
static var _tufts := {}
static func tuft(on: CanvasItem, region: int, pick: int, foot: Vector2, w: float) -> void:
	if _sheet == null:
		return
	if _tufts.is_empty():
		var tiles: Array = G.cfg.map.tiles
		var wide := int(sqrt(tiles.size()))
		for p in range(_base, _data.size(), SIZE * 3):
			var c := _data[p + 8]
			if _data[p + 7] & 1 and _data[p + 5] < 40 and c < wide and _data[p + 9] < wide:
				var got: Array = _tufts.get_or_add(int(tiles[_data[p + 9] * wide + c].region), [])
				if not got.has(_data[p + 4]):
					got.append(_data[p + 4])
	var list: Array = _tufts.get(region, [])
	if list.is_empty():
		return
	var box := _box[list[pick % list.size()]]
	var tall := w * box.size.y / box.size.x
	on.draw_texture_rect_region(_sheet, Rect2(foot - Vector2(w / 2, tall * 0.8), Vector2(w, tall)), box)
