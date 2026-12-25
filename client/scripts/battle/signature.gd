class_name Signature extends Control
## 名将专属战法的战场演出。特写过后在阵前铺开，演到落招的一刻便交还战局，余韵自行散去。
## 大件一律用 art/fx 的画，光效叠加在上层；各招皆先蓄后发，落招处一闪一震。

const BEAT := {"skill1": 1.0, "skill4": 0.66, "skill6": 0.9, "skill7": 0.95, "skill8": 0.95, "skill14": 0.58, "skill25": 0.95, "skill26": 0.85, "skill27": 1.0, "skill28": 0.95, "skill30": 1.0, "skill53": 0.95, "skill89": 1.1,
	"skill2": 1.0, "skill5": 0.8, "skill12": 0.9, "skill15": 1.0, "skill17": 0.85, "skill18": 1.0, "skill29": 1.05, "skill31": 1.0, "skill32": 1.1, "skill54": 0.95, "skill96": 1.05}
## 一层里兼画实物与叠加光：透明度为负即是光。另起子节点画光，连续播放时会整层丢失。
const BLEND := "shader_type canvas_item;
render_mode blend_premul_alpha;
void fragment() {
	COLOR = vec4(COLOR.rgb * abs(COLOR.a), max(COLOR.a, 0.0));
}"
const TAIL := 0.55
const NIGHT := Color(0.03, 0.025, 0.03)
var tactic := ""
var from := Vector2.ZERO
var foes: Array[Vector2] = []
var allies: Array[Vector2] = [] ## 得救治、得护盾的友军
var top := false ## 出手一方在上
var speed := 1.0
var shake := Callable()
var _t := 0.0
var _mid := Vector2.ZERO
var _up := -1.0
var _seeds := PackedFloat32Array()
var _done := {}
var _lights := [] ## 叠加的光，攒到最后一并画在上面

static func has(id: String) -> bool:
	return BEAT.has(id)

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	size = get_parent().size
	texture_repeat = TEXTURE_REPEAT_ENABLED
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if allies.is_empty():
		allies.append(from)
	# 救治之术没有敌军可落，便以友军为中心
	var aim := foes if foes.size() else allies
	for p in aim:
		_mid += p / aim.size()
	# 环阵铺满全宽，须居中方不出画
	if tactic in ["skill7", "skill30", "skill89"]:
		_mid.x = size.x / 2
	_up = 1.0 if top else -1.0
	for i in 200:
		_seeds.append(randf())
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = BLEND
	material = m

func run() -> void:
	while is_inside_tree() and _t < BEAT[tactic]:
		await get_tree().process_frame

func _process(d: float) -> void:
	step(d * speed)

func step(d: float) -> void:
	_t += d
	if _t > BEAT[tactic] + TAIL:
		queue_free()
	queue_redraw()

func _draw() -> void:
	_lights.clear()
	draw_set_transform(Vector2.ZERO)
	var out := clampf((_t - BEAT[tactic]) / TAIL, 0, 1)
	modulate.a = 1.0 - out * out * (3 - 2 * out)
	call("_" + tactic)
	_light_up()

func _light_up() -> void:
	for x in _lights:
		draw_set_transform(x[1], x[4], x[5])
		draw_texture_rect(x[0], Rect2(-x[2] / 2, x[2]), false, Color(x[3], -x[3].a))
	draw_set_transform(Vector2.ZERO)

# ---- 节拍 ----
func _k(a: float, b: float) -> float:
	return clampf((_t - a) / (b - a), 0, 1)

## 缓出、缓入、两头缓、冲过头再回。
func _o(a: float, b: float) -> float:
	return 1 - pow(1 - _k(a, b), 3)

func _i(a: float, b: float) -> float:
	return pow(_k(a, b), 3)

func _io(a: float, b: float) -> float:
	return smoothstep(0, 1, _k(a, b))

func _over(a: float, b: float) -> float:
	var k := _k(a, b) - 1
	return 1 + 2.7 * k * k * k + 1.7 * k * k

## 起落一回：a 起、b 收，中间最盛。
func _hump(a: float, b: float) -> float:
	return sin(_k(a, b) * PI)

## 落定后的余颤，渐弱。
func _quiver(at: float, long: float, fast := 38.0) -> float:
	return sin((_t - at) * fast) * pow(1 - _k(at, at + long), 2) if _t > at else 0.0

func _s(i: int) -> float:
	return _seeds[i % 200]

func _once(key: String, at: float, what: Callable) -> void:
	if _t >= at and not _done.has(key):
		_done[key] = true
		what.call()

func _boom(key: String, at: float, sound: String, amount := 0.03, where := Vector2.INF) -> void:
	_once(key, at, func():
		Sfx.play(sound, 0.08, -3.0)
		if shake.is_valid() and amount > 0:
			shake.call(_mid if where == Vector2.INF else where, amount))

# ---- 画具 ----
func _shade(c: Color, a: float) -> void:
	draw_rect(Rect2(-60, -60, size.x + 120, size.y + 120), Color(c, a))

func _art(id: String) -> Texture2D:
	return UI.tex("res://art/%s.png" % id)

func _puff(at: Vector2, r: float, c: Color) -> void:
	draw_texture_rect(_art("ui/glow"), Rect2(at - Vector2(r, r) * 1.7, Vector2(r, r) * 3.4), false, c)

## 接地的影子，柔边。
func _shadow(at: Vector2, wide: float, a: float) -> void:
	draw_texture_rect(_art("ui/glow"), Rect2(at - Vector2(wide * 0.8, wide * 0.2), Vector2(wide * 1.6, wide * 0.4)), false, Color(0.02, 0.012, 0.01, a))

## 居中贴一张特效画。
func _fx(art: String, at: Vector2, wide: float, c: Color, spin := 0.0, form := Vector2.ONE) -> void:
	var t := _art("fx/" + art)
	var s := Vector2(wide, wide * t.get_height() / t.get_width())
	draw_set_transform(at, spin, form)
	draw_texture_rect(t, Rect2(-s / 2, s), false, c)
	draw_set_transform(Vector2.ZERO)

## 同上，改为叠加发光。
func _glow(art: String, at: Vector2, wide: float, c: Color, spin := 0.0, form := Vector2.ONE) -> void:
	if c.a <= 0.004 or wide < 1:
		return
	var t := _art(art)
	_lights.append([t, at, Vector2(wide, wide * t.get_height() / t.get_width()), c, spin, form])

func _shine(at: Vector2, r: float, c: Color) -> void:
	_glow("ui/glow", at, r * 3.4, c)

## 立在地上的画：at 为脚下中心，带影。
func _prop(art: String, at: Vector2, tall: float, tint := Color.WHITE, flip := false, spin := 0.0, form := Vector2.ONE, dark := 0.6) -> void:
	var t := _art(art)
	var w := tall * t.get_width() / t.get_height()
	if dark > 0:
		_shadow(at - Vector2(0, tall * 0.02), w * form.x * 0.9, dark * tint.a)
	draw_set_transform(at, spin, Vector2(-form.x if flip else form.x, form.y))
	draw_texture_rect(t, Rect2(-w / 2, -tall, w, tall), false, tint)
	draw_set_transform(Vector2.ZERO)

## 破土而出：k 为升起几成，未出土的一截不画。
func _rise(art: String, at: Vector2, tall: float, k: float, tint: Color, lean := 0.0) -> void:
	if k <= 0.01:
		return
	var t := _art(art)
	var w := tall * t.get_width() / t.get_height()
	var shown := minf(k, 1.0)
	_shadow(at, w * 0.95, 0.7 * shown * tint.a)
	draw_set_transform(at, lean, Vector2(1, maxf(k, 1.0)))
	draw_texture_rect_region(t, Rect2(-w / 2, -tall * shown, w, tall * shown), Rect2(0, 0, t.get_width(), t.get_height() * shown), tint)
	draw_set_transform(Vector2.ZERO)

## 旗：把画织成网格，浪从旗杆向外传。pole 为旗杆所在的横向比例；hang 为横杆垂挂之旗。
func _flag(art: String, foot: Vector2, tall: float, amp: float, tint := Color.WHITE, pole := 0.06, hang := false, spin := 0.0, phase := 0.0) -> void:
	const NX := 12
	const NY := 7
	var t := _art("fx/" + art)
	var w := tall * t.get_width() / t.get_height()
	var pts := PackedVector2Array()
	var tints := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for y in NY + 1:
		for x in NX + 1:
			var u := float(x) / NX
			var v := float(y) / NY
			var free := smoothstep(pole + 0.05, 1.0, u) if not hang else smoothstep(0.26, 0.5, u) * smoothstep(0.12, 1.0, v)
			var a := _t * 9.5 + phase - (u * 6.2 if not hang else v * 4.5 + u * 1.5) + v * 0.8
			var move := Vector2(cos(a * 0.7) * amp * 0.3, sin(a) * amp) if not hang else Vector2(sin(a) * amp, cos(a) * amp * 0.25)
			pts.append(Vector2((u - pole) * w, (v - 1) * tall) + move * free)
			var lit := 1 + 0.26 * cos(a) * free
			tints.append(Color(tint.r * lit, tint.g * lit, tint.b * lit, tint.a))
			uvs.append(Vector2(u, v))
			if x < NX and y < NY:
				var o := y * (NX + 1) + x
				idx.append_array([o, o + 1, o + NX + 1, o + 1, o + NX + 2, o + NX + 1])
	draw_set_transform(foot, spin)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, tints, uvs, PackedInt32Array(), PackedFloat32Array(), t.get_rid())
	draw_set_transform(Vector2.ZERO)

## 尘环贴地荡开。
## 四缘羽化地贴一幅画，掩去裁切的直边。
func _soft(art: String, foot: Vector2, tall: float, tint: Color, flip := false, spin := 0.0, form := Vector2.ONE, edge := 0.2) -> void:
	var t := _art(art)
	var w := tall * t.get_width() / t.get_height()
	var us := [0.0, edge, 1 - edge, 1.0]
	var vs := [0.0, 0.5, 1 - edge * 1.4, 1.0]
	var pts := PackedVector2Array()
	var tints := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for y in 4:
		for x in 4:
			pts.append(Vector2((us[x] - 0.5) * w, (vs[y] - 1) * tall))
			tints.append(Color(tint, 0.0 if x in [0, 3] or y == 3 else tint.a))
			uvs.append(Vector2(us[x], vs[y]))
			if x < 3 and y < 3:
				var o := y * 4 + x
				idx.append_array([o, o + 1, o + 4, o + 1, o + 5, o + 4])
	draw_set_transform(foot, spin, Vector2(-form.x if flip else form.x, form.y))
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, tints, uvs, PackedInt32Array(), PackedFloat32Array(), t.get_rid())
	draw_set_transform(Vector2.ZERO)

func _dust(at: Vector2, wide: float, k: float, c := Color(0.86, 0.8, 0.72)) -> void:
	if k <= 0 or k >= 1:
		return
	var e := 1 - pow(1 - k, 3)
	var a := minf(k * 9, 1) * pow(1 - k, 1.4) * c.a
	_fx("dustring", at, wide * (0.3 + 0.7 * e), Color(c, a), 0, Vector2(1, 1.1 - 0.2 * e))
	_glow("fx/dustring", at, wide * (0.3 + 0.7 * e), Color(c, a * 0.12), 0, Vector2(1, 1.1 - 0.2 * e))

## 落招的一瞬：白闪两帧、尘环、碎屑四溅。
func _hit(at: Vector2, when: float, wide: float, c := Color(1, 0.9, 0.7), seed_ := 0) -> void:
	var f := _k(when, when + 0.09)
	if f > 0 and f < 1:
		_shine(at, wide * 0.55, Color(c.lightened(0.4), 1 - f))
		_glow("fx/burst", at, wide * 1.5, Color(c.lightened(0.3), 1 - f), _s(seed_) * 6)
	_dust(at, wide * 1.5, _k(when, when + 0.55))
	var z := _k(when, when + 0.5)
	if z > 0 and z < 1:
		for i in 10:
			var a := -PI * (0.08 + 0.84 * _s(seed_ + i))
			var far := wide * (0.35 + 0.55 * _s(seed_ + i + 20))
			var p := at + Vector2(cos(a) * far * z, sin(a) * far * 1.3 * z + z * z * wide * 0.75)
			draw_circle(p, (3 + 6 * _s(seed_ + i + 40)) * (1 - z * 0.5), Color(0.24, 0.19, 0.15, 1 - z * z), true, -1, true)

## 水柱：猛然拔起，再垮下。
func _spray(at: Vector2, tall: float, k: float, a := 1.0, lean := 0.0) -> void:
	if k <= 0 or k >= 1:
		return
	var h := pow(sin(pow(k, 0.6) * PI), 0.8)
	var t := _art("fx/spray")
	draw_set_transform(at, lean, Vector2(0.75 + 0.5 * k, h))
	draw_texture_rect(t, Rect2(-tall / 2, -tall * 0.93, tall, tall), false, Color(0.86, 0.95, 1, a * (1 - k * k)))
	draw_set_transform(Vector2.ZERO)
	_glow("fx/spray", at - Vector2(0, tall * 0.43 * h).rotated(lean), tall, Color(0.7, 0.85, 1, 0.35 * a * (1 - k)), lean, Vector2(0.75 + 0.5 * k, h))

## 一道锐光，自 a 掠向 b。
func _thrust(a: Vector2, b: Vector2, c: Color, thick := 1.0) -> void:
	_glow("fx/thrust", (a + b) / 2, a.distance_to(b) * 1.08, c, (b - a).angle(), Vector2(1, thick))

func _blast(at: Vector2, k: float, r: float, seed_ := 0) -> void:
	if k <= 0 or k >= 1:
		return
	var e := 1 - pow(1 - k, 3)
	var spin := _s(seed_) * TAU
	_dust(at + Vector2(0, r * 0.2), r * 4, k)
	for i in 3:
		var a := _s(seed_ + i) * TAU
		_puff(at + Vector2(cos(a), sin(a) * 0.5) * r * 0.6 * e - Vector2(0, e * r * 0.8), r * (0.4 + e * 0.5), Color(0.13, 0.11, 0.1, 0.6 * (1 - k)))
	_fx("boom", at - Vector2(0, r * 0.3 * e), r * (1.4 + 1.7 * e), Color(1, 1, 1, pow(1 - k, 0.9)), spin + k * 0.3)
	_glow("fx/boom", at - Vector2(0, r * 0.3 * e), r * (1.4 + 1.7 * e), Color(1, 0.9, 0.75, pow(1 - k, 2.2)), spin + k * 0.3)
	_shine(at, r * 0.9, Color(1, 0.75, 0.4, pow(1 - k, 4)))

## 炮口焰：朝出手方向喷吐，烟随后滚开。
func _muzzle(at: Vector2, wide: float, k: float, seed_ := 0) -> void:
	if k <= 0 or k >= 1:
		return
	var spin := (0.0 if _up < 0 else PI) + (_s(seed_) - 0.5) * 0.24
	var f := Vector2(0, _up)
	_puff(at + f * wide * (0.3 + 0.8 * k) + Vector2(k * 40, 0), wide * (0.24 + 0.4 * k), Color(0.72, 0.7, 0.67, 0.42 * (1 - k)))
	if k < 0.5:
		var z := k * 2
		var form := Vector2(0.7 + 0.5 * z, 0.75 + 0.4 * minf(z * 4, 1))
		_fx("muzzle", at + f * wide * 0.36, wide, Color(1, 1, 1, 1 - z * z), spin, form)
		_glow("fx/muzzle", at + f * wide * 0.36, wide, Color(1, 0.8, 0.55, 0.6 * pow(1 - z, 3)), spin, form)

func _man(troop: String, at: Vector2, tall: float, tint := Color.WHITE, act := true, face := 0.0, spin := 0.0) -> void:
	# face：朝上为 -1，朝下为 1，缺省随出手方向
	var side := "front" if (face if face != 0.0 else _up) > 0 else "back"
	_prop("battle/%s_%s%s" % [troop, side, "_act" if act else ""], at + Vector2(0, tall * 0.08), tall, tint, false, spin, Vector2.ONE, 0.5)

## 单独一骑或一卒：取方阵图前排居中一人。
func _solo(troop: String, at: Vector2, tall: float, tint := Color.WHITE, face := 0.0) -> void:
	var t := _art("battle/%s_%s" % [troop, "front" if (face if face != 0.0 else _up) > 0 else "back"])
	var part := Rect2(t.get_width() * 0.335, t.get_height() * 0.26, t.get_width() * 0.33, t.get_height() * 0.74)
	var w := tall * part.size.x / part.size.y
	_shadow(at, w * 1.1, 0.6 * tint.a)
	draw_texture_rect_region(t, Rect2(at - Vector2(w / 2, tall * 0.95), Vector2(w, tall)), part, tint)

## 百姓：有画用画，无画则以单个步卒代之。
func _folk(at: Vector2, h: float, i: int, tint: Color, face := 0.0) -> void:
	var f := face if face != 0.0 else -_up
	var p := "map/folk%d" % (i % 8 + (9 if f < 0 else 1))
	if _art(p) != null:
		_prop(p, at, h * 1.15, tint, false, sin(_t * 11 + i) * 0.04)
	else:
		_solo(["spear", "bow"][i % 2], at, h * 1.2, tint, f)

## 蹄后、风里的扬尘。
func _trail(at: Vector2, dir: Vector2, i: int, c: Color, n := 2) -> void:
	for j in n:
		var z := fmod(_t * 2.3 + _s(i * 5 + j) + j / float(n), 1.0)
		_puff(at - dir * (24 + z * 110) + Vector2((_s(i + j * 7) - 0.5) * 50, -z * 26), 26 + z * 54, Color(c, c.a * (1 - z) * minf(z * 5, 1)))

## 横贯战场的一带水土：贴质地，两缘起伏渐隐。
func _band(y: float, half: float, art: String, c: Color, shift := Vector2.ZERO, soft := 0.35, wave := 10.0) -> void:
	var rows := [-1.0, soft - 1.0, 1.0 - soft, 1.0]
	wave = minf(wave, half * soft * 0.4) # 初起时极窄，浪高随之收小，免得上下缘相交
	for r in 3:
		var pts := PackedVector2Array()
		var tint := PackedColorArray()
		var uv := PackedVector2Array()
		for i in 44:
			var row := r if i < 22 else r + 1
			var x := lerpf(-60, size.x + 60, (i if i < 22 else 43 - i) / 21.0)
			var p := Vector2(x, y + rows[row] * half + sin(x * 0.011 + row * 2 + _t * 2.4) * wave)
			pts.append(p)
			tint.append(Color(c, 0.0 if row in [0, 3] else c.a))
			uv.append(p / 520 + shift)
		draw_polygon(pts, tint, uv, UI.tex(art))

## 一条河：泥沙打底，水色半透其上，两岸渐隐入地。
func _river(y: float, half: float, mud: Color, a: float, flow: float, wave := 10.0) -> void:
	_band(y, half, "res://art/terrain/sand.jpg", Color(mud, a), Vector2(flow * 0.6, 0), 0.4, wave)
	_band(y, half * 0.94, "res://art/terrain/water.jpg", Color(0.75, 0.68, 0.7, 0.3 * a), Vector2(flow, 0), 0.45, wave)
	for i in 14:
		var x := fposmod(_s(i) * size.x - flow * 520, size.x + 120) - 60
		_puff(Vector2(x, y + (_s(i + 30) - 0.5) * half * 1.3), 13 + 10 * _s(i + 7), Color(1, 0.95, 0.86, 0.14 * a))

## 一排浪：两三朵画浪错落起伏，随 drift 横移。
func _surf(y: float, tall: float, row: int, drift: float, a: float, tint: Color) -> void:
	var span := size.x + tall * 1.6
	for i in 5:
		var x := fposmod((i + row * 0.37) * span / 5 + drift, span) - tall * 0.8
		var a_ := _t * 3.4 + i * 1.7 + row * 2.1
		_soft("fx/wave%d" % (1 + row % 2), Vector2(x + cos(a_) * 20, y + sin(a_) * tall * 0.07), tall * (0.9 + 0.25 * _s(i + row * 5)), Color(tint, a), row > 1, sin(a_) * 0.05, Vector2(1.3 - 0.05 * sin(a_), 0.92 + 0.12 * sin(a_ + 0.6)), 0.14)

## 光点自阵中升起。
func _motes(at: Vector2, k: float, c: Color, seed_: int, n := 14) -> void:
	for i in n:
		var z := clampf(k * 1.5 - _s(seed_ + i) * 0.5, 0, 1)
		if z > 0 and z < 1:
			var p := at + Vector2((_s(seed_ + i + 30) - 0.5) * 330 + sin(z * 6 + i) * 16, (_s(seed_ + i + 60) - 0.3) * 130 - (1 - pow(1 - z, 2)) * 260)
			_shine(p, 9 + 9 * _s(seed_ + i + 9), Color(c, sin(z * PI)))

func _embers(k: float, y: float, n: int, c := Color(1, 0.6, 0.22)) -> void:
	for i in n:
		var z := fmod(_t * (0.7 + _s(i) * 0.6) + _s(i + 9), 1.0)
		_shine(Vector2(size.x * _s(i + 70) + sin(z * 7 + i) * 46, y - z * 560), 4 + 5 * _s(i + 11), Color(c, k * sin(z * PI)))

func _fire(at: Vector2, tall: float, a: float) -> void:
	var t := _art("map/fire")
	var h := tall * (1.0 + sin(_t * 21 + at.x) * 0.08)
	var w := h * t.get_width() / t.get_height()
	draw_set_transform(at, sin(_t * 13 + at.x) * 0.05)
	draw_texture_rect(t, Rect2(-w / 2, -h * 0.88, w, h), false, Color(1.15, 1.05, 1, a))
	draw_set_transform(Vector2.ZERO)

func _smoke(at: Vector2, tall: float, c: Color, i := 0) -> void:
	var z := fmod(_t * 0.7 + _s(i), 1.0)
	var t := _art("map/smoke")
	var h := tall * (0.6 + 0.7 * z)
	draw_set_transform(at - Vector2(-z * 60, z * tall * 0.4), 0.12 * sin(_t * 2 + i))
	draw_texture_rect(t, Rect2(-h * 0.42, -h, h * 0.85, h), false, Color(c, c.a * sin(z * PI)))
	draw_set_transform(Vector2.ZERO)

## 地裂：由粗到细，裂口底下透光。
func _crack(at: Vector2, dir: Vector2, length: float, k: float, c: Color, seed_: int) -> void:
	var p := at
	var n := 9
	for i in n:
		if float(i) / n > k:
			break
		var q := p + dir * length / n + dir.orthogonal() * (_s(seed_ + i) - 0.5) * length * 0.16
		var w := 15.0 * (1 - i / float(n)) + 3
		draw_line(p, q, Color(0.04, 0.025, 0.02, 0.85 * c.a), w, true)
		draw_circle(q, w * 0.42, Color(0.04, 0.025, 0.02, 0.85 * c.a), true, -1, true)
		_glow("ui/glow", (p + q) / 2, p.distance_to(q) * 2.1, Color(c, c.a * 0.36), (q - p).angle(), Vector2(1, 0.42))
		p = q

## 行军的颠簸：步伐与马步。
func _hop(i: float, high: float, fast := 15.0) -> Vector2:
	return Vector2(0, -absf(sin(_t * fast + i)) * high)

# ---- 曹操 · 令行千军：令旗次第掷下，万卒踏阵而过 ----
func _skill1() -> void:
	_shade(Color(0.16, 0.03, 0.02), 0.36 * _io(0, 0.25))
	for r in 4:
		for i in 7:
			var k := _io(0.16 + r * 0.06 + _s(i + r * 7) * 0.05, 1.12 + r * 0.05)
			if k > 0:
				var at := Vector2(size.x * (i + 0.5 + 0.2 * (r % 2) - 0.1) / 7, lerpf(from.y, _mid.y - _up * 30, k) - _up * r * 84)
				if r == 0:
					_trail(at, Vector2(0, _up), i, Color(0.7, 0.5, 0.36, 0.3), 1)
				_man("spear", at + _hop(i * 1.3 + r, 10), 138, Color(1.25, 0.95, 0.84, minf(k * 9, 1)), true, 0.0, sin(_t * 15 + i) * 0.02)
	for i in 5:
		var land := 0.2 + absf(i - 2.0) * 0.09
		var fall := _k(land - 0.2, land)
		var foot := Vector2(size.x * (0.045 + 0.195 * i), _mid.y - _up * (230 - absf(i - 2) * 50) + 60)
		if fall <= 0:
			continue
		_shadow(foot, 60 + 120 * fall, 0.6 * fall)
		var at := foot - Vector2(0, 900 * (1 - fall * fall * fall)) + Vector2(0, 14 * _hump(land, land + 0.12))
		if fall < 1:
			for j in 2:
				_flag("banner_red", at - Vector2(0, 70 + j * 70), 310, 6, Color(1, 0.8, 0.7, 0.25 - j * 0.1), 0.05, false, -0.12, i)
		_flag("banner_red", at, 310, lerpf(4, 17, _k(land, land + 0.2)), Color(1.05, 0.98, 0.95), 0.05, false, -0.12 * (1 - fall) + _quiver(land, 0.5) * 0.09, i)
		_dust(foot, 330, _k(land, land + 0.6))
		_boom("f%d" % i, land, "stamp", 0.014, foot)
	_boom("go", 0.3, "charge_foot", 0.0)
	_hit(_mid, 0.98, 330, Color(1, 0.72, 0.45))

# ---- 关羽 · 单刀赴约：刀势先收，一轮青月贴地斩出，地裂至敌阵 ----
func _skill4() -> void:
	_shade(Color(0.01, 0.05, 0.05), 0.55 * _io(0, 0.18))
	var goal := foes[0]
	var dir := (goal - from).normalized()
	var turn := dir.angle() + PI / 2
	var draw_ := _k(0, 0.24)
	var e := _i(0.2, 0.52)
	var jade := Color(0.75, 1, 0.9)
	# 蓄势：青光回旋内收
	if draw_ < 1:
		for i in 3:
			_glow("fx/slash", from - Vector2(0, 50), lerpf(760, 300, draw_) + i * 40, Color(jade, 0.5 * _hump(0, 0.26)), turn - 2.4 + draw_ * 2.6 + i * 2.1)
	_shine(from - Vector2(0, 40), 200, Color(0.3, 0.9, 0.7, 0.5 * _hump(0.05, 0.4)))
	if e > 0:
		_crack(from + dir * 70, dir, from.distance_to(goal) - 60, e, Color(0.35, 1, 0.75, 0.8), 3)
		_crack(from + dir * 90, dir.rotated(0.07), from.distance_to(goal) - 130, e, Color(0.35, 1, 0.75, 0.5), 31)
		for i in 9:
			var q := (i + 0.5) / 9.0
			var z := (e - q) * 2.2
			if z > 0 and z < 1:
				_puff(from.lerp(goal, q) + dir.orthogonal() * (i % 2 * 2 - 1) * (30 + 120 * z) - Vector2(0, 40 * z), 44 + 70 * z, Color(0.5, 0.52, 0.46, 0.5 * (1 - z)))
		var gone := 1 - _k(0.54, 0.8)
		for g in 5:
			var q := maxf(e - g * 0.055, 0) + 0.12 * _o(0.52, 0.8)
			_glow("fx/slash", from.lerp(goal, q) + Vector2(0, 30), 560 + 320 * e - g * 30, Color(jade, (0.95 - g * 0.2) * gone), turn - 2.62 + e * 0.45, Vector2(1, 0.92))
		_fx("slash", from.lerp(goal, e) + Vector2(0, 30), 560 + 320 * e, Color(1, 1, 1, 0.6 * gone), turn - 2.62 + e * 0.45, Vector2(1, 0.92))
	_boom("draw", 0.18, "cut_slash", 0.0)
	_boom("hit", 0.52, "skill_force", 0.09, goal)
	_hit(goal, 0.52, 420, Color(0.6, 1, 0.85))
	var z := _k(0.52, 1.1)
	if z > 0:
		for i in 6:
			_crack(goal, Vector2.from_angle(i * TAU / 6 + 0.3) * Vector2(1, 0.55), 280, z * 5, Color(0.4, 1, 0.78, 1 - z), i * 11)

# ---- 赵云 · 长坂往还：一骑白影穿阵三折 ----
func _skill6() -> void:
	_shade(Color(0.06, 0.08, 0.13), 0.46 * _io(0, 0.16))
	var way: Array[Vector2] = [from]
	var order := foes.duplicate()
	order.sort_custom(func(a, b): return a.x < b.x)
	for i in order.size():
		way.append(order[i] + Vector2(-190, 50 * _up))
		way.append(order[i] + Vector2(190, -50 * _up))
	way.append(Vector2(size.x + 200, _mid.y))
	way.append(from + Vector2(260, 0))
	var full := 0.0
	for i in way.size() - 1:
		full += way[i].distance_to(way[i + 1])
	var spot := func(k: float) -> Vector2:
		var left: float = full * k
		for i in way.size() - 1:
			var step_ := way[i].distance_to(way[i + 1])
			if left <= step_:
				return way[i].lerp(way[i + 1], left / maxf(step_, 1))
			left -= step_
		return way[-1]
	# 先勒马昂首，再疾驰
	var k := lerpf(_k(0.1, 0.92), _io(0.1, 0.92), 0.6)
	var up := Vector2(0, -62)
	for i in 30:
		var a: Vector2 = spot.call(maxf(k - i * 0.011, 0))
		var fade := pow(1 - i / 30.0, 1.6)
		if k > 0 and k < 1:
			_shine(a + up, 52 * fade + 8, Color(0.62, 0.8, 1, 0.34 * fade))
			_shine(a + up, 18 * fade + 3, Color(1, 1, 1, 0.5 * fade))
			if i % 5 == 0:
				_puff(a, 34 + i * 2, Color(0.75, 0.78, 0.85, 0.24 * fade))
	var here: Vector2 = spot.call(k)
	var ahead: Vector2 = spot.call(minf(k + 0.01, 1))
	if k > 0 and ahead.distance_to(here) > 1:
		var d := (ahead - here).normalized()
		_thrust(here + up - d * 330, here + up + d * 210, Color(1, 1, 1, 0.9), 1.3)
	for i in range(2, -1, -1):
		_solo("horse", spot.call(maxf(k - i * 0.018, 0)) + _hop(0, 18), 235 + 24 * _hump(0, 0.16), Color(1.45, 1.55, 1.75, (1.0 - i * 0.36) * _k(0, 0.08)), (-1.0 if ahead.y < here.y else 1.0) if k < 1 else -_up)
	var run_ := from.distance_to(way[1])
	for i in order.size():
		var share := run_ + way[1 + i * 2].distance_to(way[2 + i * 2]) / 2
		run_ = share + way[1 + i * 2].distance_to(way[2 + i * 2]) / 2 + way[2 + i * 2].distance_to(way[3 + i * 2])
		if k * full >= share and not _done.has("at%d" % i):
			_done["at%d" % i] = _t
		var when: float = _done.get("at%d" % i, 9.0)
		_boom("p%d" % i, when, "hit_horse", 0.03, order[i])
		_hit(order[i] - Vector2(0, 30), when, 250, Color(0.85, 0.92, 1), i * 13)
		var z := _k(when, when + 0.28)
		if z > 0 and z < 1:
			for j in 3:
				var d := Vector2.from_angle((j - 1) * 0.55 + (0.2 if i % 2 else -0.2))
				_thrust(order[i] - d * (260 - 140 * z) - Vector2(0, 30), order[i] + d * (150 + 200 * z) - Vector2(0, 30), Color(0.9, 0.96, 1, 1 - z), 1.5)

# ---- 诸葛亮 · 石阵疑云：八卦铺地，巨石破土合围 ----
func _skill7() -> void:
	_shade(Color(0.01, 0.05, 0.055), 0.58 * _io(0, 0.28))
	var open := _o(0.02, 0.45)
	var ink := Color(0.42, 0.62, 0.55, 0.42 * open * (0.85 + 0.15 * sin(_t * 9)))
	_shine(_mid, 330 * open, Color(0.16, 0.32, 0.27, 0.4))
	const GUA := [7, 3, 5, 1, 6, 2, 4, 0]
	for i in 8:
		var a := i * TAU / 8 + _t * 0.3 + (1 - open) * 1.6
		for b in 3:
			for side in [-1.0, 1.0]:
				# 每爻两截：阳爻相接，阴爻中断
				var gap := 0.0 if GUA[i] >> b & 1 else 0.16
				var c: Vector2 = Vector2(cos(a), sin(a)) * (212 + b * 44) + Vector2(-sin(a), cos(a)) * side * (0.5 + gap) * (54 + b * 9)
				_glow("ui/glow", _mid + c * Vector2(1, 0.46) * open, 150 + b * 24, Color(ink, ink.a * 0.85), Vector2(-sin(a), cos(a) * 0.46).angle(), Vector2(1, 0.16))
	var stones := []
	for i in 10:
		var a := i * TAU / 10 + 0.31
		stones.append([_mid + Vector2(cos(a) * 425, sin(a) * (175 if _up < 0 else 205) + (100 if _up < 0 else 70)), i])
	stones.sort_custom(func(x, y): return x[0].y < y[0].y)
	for x in stones:
		var i: int = x[1]
		var p: Vector2 = x[0]
		var at := 0.2 + (i * 7 % 10) * 0.045
		var k := _over(at, at + 0.34)
		var busy := _hump(at - 0.1, at + 0.36)
		# 未起先震，土石翻开
		if busy > 0:
			for j in 3:
				_puff(p + Vector2((j - 1) * 56, -busy * 26), 40 + 30 * busy, Color(0.5, 0.46, 0.38, 0.45 * busy))
		if _k(at, at + 0.34) > 0:
			var tall: float = [285, 215, 235][i % 3] * (0.92 + 0.2 * _s(i)) * remap(p.y, _mid.y - 135, _mid.y + 275, 0.6, 1.1)
			_rise("fx/stele%d" % (i % 3 + 1), p + Vector2(_quiver(at, 0.4, 70) * 5, 0), tall, k, Color(0.7, 0.76, 0.72), (_s(i + 90) - 0.5) * 0.1)
			_dust(p + Vector2(0, 4), 300, _k(at, at + 0.6), Color(0.8, 0.8, 0.72))
			_shine(p - Vector2(0, tall * 0.45), 60, Color(0.3, 0.62, 0.5, 0.35 * _k(at + 0.2, at + 0.5)))
		_boom("s%d" % (i % 5), 0.24 + (i % 5) * 0.09, "stamp", 0.012)
	for i in 9:
		var x := fposmod(_s(i) * 1400 + _t * 220 * (0.6 + _s(i + 9)), 1400) - 160
		_puff(Vector2(x, _mid.y + (_s(i + 40) - 0.35) * 380), 150 + _s(i + 5) * 90, Color(0.7, 0.8, 0.77, 0.17 * _io(0.3, 0.8)))
	_boom("lock", 0.92, "hit_shield", 0.05)
	_dust(_mid, 1050, _k(0.9, 1.5), Color(0.75, 0.85, 0.78))

# ---- 周瑜 · 东风纵火：风自东来，火墙横扫 ----
func _skill8() -> void:
	_shade(Color(0.12, 0.03, 0.0), 0.5 * _io(0, 0.25))
	# 风先到，火后至
	for i in 12:
		var k := fmod(_t * (1.3 + _s(i)) + _s(i + 50), 1.0)
		var p := Vector2(lerpf(size.x + 420, -420, k), _mid.y + (_s(i + 20) - 0.5) * 700 + sin(k * 5 + i) * 30)
		_glow("fx/thrust", p, 420 + _s(i) * 260, Color(1, 0.74, 0.45, 0.3 * sin(k * PI) * _k(0, 0.15)), PI + sin(k * 5 + i) * 0.08, Vector2(1, 0.4))
	var front := lerpf(size.x + 200, -160, _io(0.18, 0.95))
	_shine(Vector2(front + 60, _mid.y - 30), 300, Color(1, 0.5, 0.15, 0.6 * _hump(0.15, 1.1)))
	for i in 5:
		var x := size.x * (i + 0.5) / 5
		var age := clampf((x - front) / 260, 0, 1)
		if age > 0:
			_smoke(Vector2(x, _mid.y - 90), 330, Color(0.34, 0.27, 0.24, 0.75 * age), i)
	for r in 3:
		for i in 8:
			var x := size.x * (i + 0.5 * (r % 2) + 0.25 + (_s(i + r * 31) - 0.5) * 0.7) / 8.0
			var y := _mid.y - 20 + r * 74 + (_s(i + r * 13) - 0.5) * 60
			var age := clampf((x - front) / 210, 0, 1)
			if age > 0:
				var big := pow(_s(i + r * 5 + 2), 1.6)
				var tall := (125 + 155 * big) * (1 - pow(1 - age, 3)) * (1 + 0.4 * sin(age * PI)) * (0.94 + 0.1 * sin(_t * (9 + big * 5) + i * 2))
				if (i + r) % 2 == 0:
					_puff(Vector2(x + 30, y - tall * 0.7 - age * 30), 80, Color(0.1, 0.06, 0.05, 0.5 * age))
				_fire(Vector2(x, y), tall, minf(age * 3, 1) * (0.78 + 0.22 * big))
				if r == 2 and i % 2 == 0:
					_shine(Vector2(x, y + 10), 120, Color(1, 0.36, 0.08, 0.3 * age))
	_embers(_io(0.3, 0.7), _mid.y + 130, 26)
	_boom("a", 0.24, "burn", 0.015)
	_boom("b", 0.6, "burn", 0.03)
	_boom("c", 0.93, "burn", 0.05)

# ---- 吕布 · 辕门画戟：影先落地，巨戟贯下，赤雷随之 ----
func _skill14() -> void:
	_shade(Color(0.1, 0.0, 0.0), 0.6 * _io(0, 0.18))
	var goal := foes[0] + Vector2(0, 110 if _up < 0 else 40)
	var k := pow(_k(0.1, 0.42), 2.2)
	var at := goal + Vector2(70, -1500) * (1 - k)
	_shadow(goal, 120 + 260 * _k(0, 0.42), 0.75 * _k(0, 0.42))
	_shine(goal, 260, Color(1, 0.16, 0.06, 0.4 * _hump(0.05, 0.5)))
	var shown := 1 - 0.09 * _k(0.4, 0.44)
	var t := _art("fx/halberd")
	var tall := 700.0
	var w := tall * t.get_width() / t.get_height()
	for g in 4:
		if g > 0 and k >= 1:
			break
		var p := at - Vector2(-6, 130) * g
		draw_set_transform(p, -0.05 + _quiver(0.42, 0.6, 52) * 0.05)
		draw_texture_rect_region(t, Rect2(-w / 2, -tall * shown, w, tall * shown), Rect2(0, 0, t.get_width(), t.get_height() * shown), Color(1.1, 0.95, 0.9, _k(0.08, 0.14) * [1.0, 0.35, 0.2, 0.1][g]))
	draw_set_transform(Vector2.ZERO)
	if k > 0 and k < 1:
		_thrust(at - Vector2(-40, 1250), at + Vector2(0, 90), Color(1, 0.4, 0.22, 0.9), 2.2)
	var z := _k(0.42, 1.1)
	if z > 0:
		var arc := pow(1 - _k(0.42, 0.72), 1.2) * (0.6 + 0.4 * sin(_t * 90))
		_glow("fx/bolt", goal - Vector2(30, 380), 800, Color(1.4, 0.35, 0.22, arc), 0.06)
		_glow("fx/bolt", goal - Vector2(-90, 330), 700, Color(1.4, 0.35, 0.22, arc * 0.6), -0.2, Vector2(-1, 1))
		for i in 8:
			_crack(goal, Vector2.from_angle(i * TAU / 8) * Vector2(1, 0.5), 350, z * 6, Color(1, 0.3, 0.12, 1 - z * 0.6), i * 9)
		_dust(goal, 1100, _k(0.44, 1.1), Color(1, 0.84, 0.74))
	_hit(goal, 0.42, 480, Color(1, 0.6, 0.4))
	_boom("fall", 0.12, "cut_slash", 0.0)
	_boom("hit", 0.42, "skill_force", 0.1, goal)

# ---- 织田信长 · 三段轮射：三列轮替上前，硝烟相接 ----
func _skill25() -> void:
	_shade(Color(0.05, 0.05, 0.07), 0.42 * _io(0, 0.18))
	for r in 3:
		var at := 0.16 + r * 0.26
		# 将发者跨前一步，发毕退回装填
		var fore := _io(at - 0.13, at - 0.02) * (1 - _io(at + 0.08, at + 0.26))
		var y := from.y + _up * (84 + (r - 1) * 58 + fore * 50)
		for i in 7:
			var kick := pow(1 - _k(at + _s(i) * 0.05, at + 0.2), 2) if _t > at + _s(i) * 0.05 else 0.0
			_man("bow", Vector2(size.x * (i + 0.5) / 7, y - _up * kick * 16), 136, Color(0.86, 0.82, 0.95, _io(0, 0.14)) if fore > 0.2 else Color(0.62, 0.6, 0.72, _io(0, 0.14)), fore > 0.4)
		for i in 7:
			var when := at + _s(i + r * 7) * 0.05
			var hole := Vector2(size.x * (i + 0.5) / 7 + 14, y + _up * 60 - 50)
			var goal: Vector2 = foes[i % foes.size()] + Vector2((_s(i + r * 9) - 0.5) * 240, (_s(i + r * 7) - 0.5) * 110 - 20)
			var k := _k(when, when + 0.13)
			_muzzle(hole, 130 + 70 * _s(i + r * 11), _k(when, when + 0.7), i + r * 7)
			if k > 0 and k < 1:
				_thrust(hole.lerp(goal, maxf(k - 0.4, 0)), hole.lerp(goal, k), Color(1, 0.82, 0.5, 1), 0.9)
			var q := _k(when + 0.13, when + 0.36)
			if q > 0 and q < 1:
				_glow("fx/burst", goal, 150 * (0.6 + q), Color(1, 0.75, 0.45, 1 - q), i)
				_puff(goal - Vector2(0, 26 * q), 26 + 34 * q, Color(0.6, 0.54, 0.46, 0.45 * (1 - q)))
		_boom("v%d" % r, at, "hit_bow", 0.018)
		_boom("w%d" % r, at + 0.02, "stamp", 0.024)
	
# ---- 亚历山大 · 伙伴铁骑：楔形骑阵由缓而疾，贯穿敌军 ----
func _skill26() -> void:
	_shade(Color(0.13, 0.09, 0.02), 0.38 * _io(0, 0.2))
	var k := _k(0.02, 1.15)
	var head := from.lerp(_mid + (_mid - from) * 0.24, pow(k, 1.7))
	var dir := (_mid - from).normalized()
	var side := dir.orthogonal()
	var tight := _io(0.05, 0.6)
	var ranks := []
	for r in 5:
		for i in r + 1:
			ranks.append([head - dir * r * lerpf(134, 112, tight) + side * (i - r / 2.0) * lerpf(196, 128, tight) * (1.0 if r < 4 else 0.94), r * 5 + i])
	ranks.sort_custom(func(a, b): return a[0].y < b[0].y)
	for p in ranks:
		if (p[0] - from).dot(dir) > 0:
			_trail(p[0], dir, p[1], Color(0.76, 0.62, 0.42, 0.36))
	for p in ranks:
		_man("horse", p[0] + _hop(p[1], 18), 178, Color(1.35, 1.2, 0.95, minf(k * 8, 1) * smoothstep(-130, 20, (p[0] - from).dot(dir))), true, 0.0, sin(_t * 15 + p[1]) * 0.03)
	var rush := _io(0.35, 0.8) * (1 - _k(0.9, 1.15))
	for i in 5:
		var o := side * (i - 2) * 74 - dir * absf(i - 2) * 80 - Vector2(0, 40)
		_thrust(head + o - dir * 420, head + o + dir * 120, Color(1, 0.84, 0.5, rush * (0.9 - absf(i - 2) * 0.2)), 1.6)
	_shine(head + dir * 60, 170, Color(1, 0.75, 0.35, 0.6 * rush))
	_boom("a", 0.08, "charge_horse", 0.0)
	_boom("b", 0.8, "hit_horse", 0.08)
	for i in foes.size():
		_hit(foes[i], 0.78 + i * 0.03, 330, Color(1, 0.86, 0.55), i * 11)

# ---- 凯撒 · 临河一掷：骰子翻滚落水，军团随之踏河 ----
func _skill27() -> void:
	_shade(Color(0.03, 0.05, 0.1), 0.48 * _io(0, 0.22))
	var y := (from.y + _mid.y) / 2
	var open := _o(0, 0.35)
	_river(y, 165 * open + 1, Color(0.46, 0.36, 0.25), open, -_t * 0.3)
	var m := _io(0.5, 1.35)
	if m > 0:
		for r in 3:
			for i in 6:
				var p := Vector2(size.x * (i + 0.5 + (r % 2 - 0.5) * 0.44) / 6, lerpf(from.y, _mid.y - _up * 70, m) - _up * r * 128)
				_man("shield", p + _hop(i * 0.6 + r, 8, 13), 150, Color(1.3, 1.02, 0.9, minf(m * 14, 1)))
				if absf(p.y - y) < 120:
					_spray(p + Vector2(0, 14), 110, fmod(_t * 2.6 + _s(i + r * 6), 1.0), 0.6)
	# 两跳入水，越滚越慢
	var spot := Vector2(size.x / 2, y + 40)
	var land := _k(0.08, 0.54)
	var ground := from.lerp(spot, 1 - pow(1 - land, 1.5))
	var hop := _k(0.54, 0.8)
	var lift := absf(sin(pow(land, 0.85) * PI * 2)) * 300 * (1 - land * 0.62) + absf(sin(hop * PI)) * 46
	var roll := (1 - pow(land, 0.8)) * 15
	var press := _hump(0.53, 0.64) * 0.2
	_shadow(ground + Vector2(0, 6), 200 + lift * 0.4, 0.75 * (1 - lift / 480))
	if land < 1:
		for j in range(2, 0, -1):
			var b := maxf(land - j * 0.05, 0)
			_prop("fx/die", from.lerp(spot, 1 - pow(1 - b, 1.5)) - Vector2(0, absf(sin(pow(b, 0.85) * PI * 2)) * 300 * (1 - b * 0.62) - 80), 170, Color(1, 0.95, 0.85, 0.22), false, roll + j * 0.6, Vector2.ONE, 0)
	var t := _art("fx/die")
	draw_set_transform(ground - Vector2(0, lift + 76), roll + hop * (1 - hop) * 0.5, Vector2(1 + press + 0.16 * sin(roll * 1.7) * (1 - land), 1 - press - 0.16 * sin(roll * 1.7) * (1 - land)))
	draw_texture_rect(t, Rect2(-90, -95, 180, 190), false, Color(1.04, 1, 0.94, _k(0.04, 0.1)))
	draw_set_transform(Vector2.ZERO)
	for i in 5:
		_spray(spot + Vector2((i - 2) * 84, 20 - absf(i - 2) * 14), 330 - absf(i - 2) * 70, _k(0.54 + absf(i - 2) * 0.03, 1.02), 0.9, (i - 2) * 0.16)
	_fx("dustring", spot, 300 + 620 * _o(0.55, 1.1), Color(0.8, 0.95, 1.1, 0.7 * _k(0.54, 0.58) * (1 - _k(0.6, 1.1))))
	_boom("dice", 0.31, "stamp", 0.01)
	_boom("fall", 0.54, "stamp", 0.05, spot)
	_boom("go", 0.62, "charge_foot", 0.0)

# ---- 拿破仑 · 集群炮火：列炮次第后坐，弹落如雷 ----
func _skill28() -> void:
	_shade(Color(0.05, 0.05, 0.08), 0.46 * _io(0, 0.18))
	var f := Vector2(0, _up)
	var spots := []
	for i in 6:
		spots.append(Vector2(size.x * (0.1 + 0.16 * i), from.y + _up * (70 + 26 * (i % 2)) + 60))
	for i in 9:
		var at := 0.1 + i * 0.055
		var goal: Vector2 = foes[i % foes.size()] + Vector2((_s(i) - 0.5) * 240, (_s(i + 9) - 0.5) * 110)
		_blast(goal, _k(at + 0.32, at + 0.95), 128, i * 5)
		_boom("g%d" % i, at + 0.32, "burn" if i % 2 else "stamp", 0.024, goal)
	for i in 6:
		var kick := 0.0
		for j in [i, i + 6]:
			var at: float = 0.1 + j * 0.055
			if j < 9 and _t > at:
				kick = maxf(kick, pow(1 - _k(at, at + 0.3), 2))
		var p: Vector2 = spots[i] - f * (kick * 34 + (1 - _o(0, 0.16)) * 120)
		# 朝下开火时炮身掉头
		if _up > 0:
			_shadow(p - Vector2(0, 90), 150, 0.6)
			_prop("fx/cannon", p - Vector2(0, 185), 185, Color(0.8, 0.78, 0.8, _k(0, 0.12)), false, 0.0, Vector2(1 + kick * 0.06, -(1 - kick * 0.1)), 0)
		else:
			_prop("fx/cannon", p, 185, Color(0.95, 0.93, 0.95, _k(0, 0.12)), false, 0.0, Vector2(1 + kick * 0.06, 1 - kick * 0.1))
	for i in 9:
		var at := 0.1 + i * 0.055
		var hole: Vector2 = spots[i % 6] + Vector2(0, -130 if _up < 0 else -65)
		var goal: Vector2 = foes[i % foes.size()] + Vector2((_s(i) - 0.5) * 240, (_s(i + 9) - 0.5) * 110)
		_muzzle(hole, 250, _k(at, at + 0.75), i)
		var k := _k(at, at + 0.32)
		if k > 0 and k < 1:
			for j in 5:
				var q := maxf(k - j * 0.045, 0)
				var p := hole.lerp(goal, q) - Vector2(0, sin(q * PI) * 330)
				_shine(p, 26 - j * 4, Color(1, 0.55, 0.2, 0.7 - j * 0.13))
			draw_circle(hole.lerp(goal, k) - Vector2(0, sin(k * PI) * 330), 13, Color(0.07, 0.06, 0.06), true, -1, true)

# ---- 汉尼拔 · 雪岭合围：两翼绕至敌后，雪幕合拢 ----
func _skill30() -> void:
	_shade(Color(0.1, 0.15, 0.22), 0.46 * _io(0, 0.3))
	var men := []
	for s in [-1.0, 1.0]:
		for i in 10:
			var k := _io(0.02 + i * 0.03, 0.72 + i * 0.03)
			if k <= 0:
				continue
			# 先沿侧翼外掠，再折向敌阵之后，末了齐齐收紧
			var a := lerpf(PI / 2, -PI / 2 + i * 0.13, k)
			var close := 1 - 0.13 * _i(0.8, 0.98) + 0.05 * _hump(0.98, 1.2)
			var p := _mid + Vector2(s * cos(a) * 455 * close, -_up * sin(a) * (from.distance_to(_mid) * 0.8 if a > 0 else 235.0 * close))
			men.append([p, "horse" if i < 4 else "shield", minf(k * 12, 1), _up if a > 0 else -_up, i, Vector2(s * sin(a), _up * cos(a))])
	men.sort_custom(func(a, b): return a[0].y < b[0].y)
	for x in men:
		_trail(x[0], x[5].normalized(), x[4], Color(0.86, 0.92, 1, 0.36))
	for x in men:
		_man(x[1], x[0] + _hop(x[4], 12, 14), 146, Color(1.0, 1.1, 1.28, x[2]), true, x[3], sin(_t * 14 + x[4]) * 0.025)
	for i in 46:
		var k := fmod(_t * (0.45 + _s(i) * 0.7) + _s(i + 60), 1.0)
		_puff(Vector2(size.x * _s(i + 20) + sin(_t * 3 + i) * 46 - k * 170, size.y * k), 3 + 6 * _s(i + 90), Color(0.95, 0.98, 1, 0.85 * _k(0, 0.2)))
	for i in 5:
		_puff(Vector2(fposmod(_s(i) * 1500 - _t * 500, 1500) - 200, _mid.y + (_s(i + 7) - 0.5) * 500), 190, Color(0.85, 0.92, 1, 0.15 * _io(0.3, 0.8)))
	_dust(_mid, 1100, _k(0.95, 1.55), Color(1.05, 1.15, 1.3))
	for i in 8:
		var a := i * TAU / 8 + 0.3
		var z := _k(0.93, 1.2)
		if z > 0 and z < 1:
			var d := Vector2(cos(a), sin(a) * 0.55)
			_thrust(_mid + d * (430 - 160 * z), _mid + d * (260 - 220 * z), Color(0.85, 0.94, 1, 1 - z), 1.6)
	_boom("a", 0.08, "charge_horse", 0.0)
	_boom("b", 0.96, "hit_shield", 0.075)

# ---- 司马懿 · 鹰视待时：天色骤暗，双目忽开，黑羽掠下三道爪痕 ----
func _skill53() -> void:
	_shade(NIGHT, 0.88 * _io(0, 0.2) * (1 - 0.55 * _io(0.78, 1.0)))
	var lid := _over(0.18, 0.34) * (1 - _i(0.58, 0.68)) * (1 - 0.85 * _hump(0.42, 0.5))
	var eye := Vector2(size.x / 2, _mid.y + 40)
	if lid > 0.01:
		var near := 1 + 0.12 * _k(0.18, 0.7)
		_glow("fx/eyes", eye, 1000 * near, Color(1.15, 1, 0.9, 1), 0, Vector2(1, 1.25 * lid))
		_glow("fx/eyes", eye, 1000 * near, Color(1, 0.6, 0.3, 0.6), 0, Vector2(1, 1.25 * lid))
		for s in [-1.0, 1.0]:
			_shine(eye + Vector2(s * 235 * near, -52), 130, Color(0.8, 0.32, 0.05, 0.4 * lid))
	# 巨鸦俯冲：先高后低再拉起，侧倾振翅
	var way := func(k: float) -> Vector2:
		return Vector2(lerpf(-330, size.x + 380, k), _mid.y - 330 + 420 * sin(clampf(k * 1.12, 0, 1) * PI))
	var k := _k(0.56, 1.06)
	k = k * k * (2.2 - 1.2 * k)
	if k > 0 and k < 1:
		for g in range(4, -1, -1):
			var q := maxf(k - g * 0.028, 0)
			var p: Vector2 = way.call(q)
			var d: Vector2 = way.call(q + 0.02) - p
			var beat := 0.86 + 0.2 * sin(_t * 17 - g * 0.4)
			if g == 0:
				_shadow(Vector2(p.x, _mid.y + 120), 330, 0.7)
			_bird(p, d.angle() * 0.55 - 0.12, beat, 1.0 if g == 0 else 0.24 - g * 0.045)
	for i in 3:
		var z := _k(0.78 + i * 0.025, 1.02 + i * 0.03)
		if z > 0:
			var y := _mid.y + (i - 1) * 88 - 30
			var e := 1 - pow(1 - z, 3)
			_thrust(Vector2(lerpf(-80, 220, e), y - 90), Vector2(lerpf(120, size.x * 0.88, e), y + 60), Color(0.82, 0.66, 1, (1 - _k(0.98, 1.3)) * 0.8), 2.6)
			_shine(Vector2(lerpf(120, size.x * 0.84, e), y + 40), 70, Color(0.6, 0.4, 1, 0.35 * (1 - z)))
	for i in 14: # 落羽
		var z := _k(0.8 + _s(i) * 0.1, 1.5)
		if z > 0 and z < 1:
			var p := Vector2(size.x * _s(i + 5), _mid.y - 160 + 420 * z * (0.6 + _s(i + 8) * 0.6)) + Vector2(sin(z * 9 + i) * 40, 0)
			draw_set_transform(p, sin(z * 9 + i) * 1.1, Vector2(0.28, 1))
			draw_circle(Vector2.ZERO, 17, Color(0.05, 0.04, 0.07, 0.9 * (1 - z)), true, -1, true)
			draw_set_transform(Vector2.ZERO)
	_boom("eye", 0.2, "omen", 0.0)
	_boom("dive", 0.6, "cut_slash", 0.0)
	_boom("claw", 0.84, "skill_force", 0.075)
	for i in foes.size():
		_hit(foes[i], 0.84 + i * 0.04, 280, Color(0.8, 0.66, 1), i * 9)

func _bird(p: Vector2, spin: float, beat: float, a: float) -> void:
	var t := _art("fx/raven")
	draw_set_transform(p, spin, Vector2(1, beat))
	draw_texture_rect(t, Rect2(-300, -310, 600, 620), false, Color(0.95, 0.92, 1.05, a))
	draw_set_transform(Vector2.ZERO)

# ---- 成吉思汗 · 苍狼合猎：骑射环阵，越收越紧，箭落如雨 ----
func _skill89() -> void:
	_shade(Color(0.1, 0.07, 0.02), 0.44 * _io(0, 0.25))
	var open := _o(0, 0.42)
	var turn := _t * 2.2 + _t * _t * 0.7
	var men := []
	for i in 12:
		var a := i * TAU / 12 + turn
		var tight := 1 - 0.12 * _io(0.6, 1.1)
		men.append([_mid + Vector2(cos(a) * lerpf(900, 455, open), sin(a) * lerpf(620, 255, open)) * Vector2(tight, tight), a, i])
	men.sort_custom(func(a, b): return a[0].y < b[0].y)
	for x in men:
		_trail(x[0], Vector2(-sin(x[1]), cos(x[1]) * 0.5), x[2], Color(0.78, 0.64, 0.42, 0.4), 3)
	for x in men:
		_man("horse", x[0] + _hop(x[2], 16, 16), 158, Color(1.3, 1.16, 0.98, open), true, 1.0 if cos(x[1]) > 0 else -1.0, -sin(x[1]) * 0.09)
	for i in 30:
		var at := 0.28 + _s(i) * 0.6
		var k := _k(at, at + 0.24)
		if k <= 0:
			continue
		var a := _s(i + 40) * TAU
		var src := _mid + Vector2(cos(a) * 430, sin(a) * 240 - 60)
		var goal: Vector2 = foes[i % foes.size()] + Vector2((_s(i + 80) - 0.5) * 240, (_s(i + 110) - 0.5) * 120)
		var p := src.lerp(goal, k) - Vector2(0, sin(k * PI) * 150)
		var q := src.lerp(goal, minf(k + 0.05, 1.0)) - Vector2(0, sin(minf(k + 0.05, 1.0) * PI) * 150)
		var dir := (q - p).normalized() if k < 0.95 else (goal - src).normalized().lerp(Vector2.DOWN, 0.6).normalized()
		var stuck := dir.rotated(_quiver(at + 0.24, 0.25, 80) * 0.12) if k >= 1 else dir
		draw_line(p - stuck * 62, p, Color(0.12, 0.08, 0.05, 0.9), 5, true)
		draw_line(p - stuck * 62, p, Color(0.72, 0.58, 0.38), 2.5, true)
		draw_line(p - stuck * 64, p - stuck * 50, Color(0.86, 0.82, 0.74), 7, true)
		if k < 1:
			_thrust(p - dir * 150, p, Color(1, 0.86, 0.6, 0.45), 0.6)
		else:
			var z := _k(at + 0.24, at + 0.5)
			_puff(goal, 16 + 30 * z, Color(0.75, 0.62, 0.42, 0.45 * (1 - z)))
	_boom("a", 0.05, "charge_horse", 0.0)
	_boom("b", 0.42, "loose", 0.0)
	_boom("c", 0.7, "loose", 0.015)
	_boom("d", 1.06, "hit_bow", 0.06)
	_dust(_mid, 1080, _k(1.02, 1.6))

# ---- 刘备 · 携民渡水：暮色涉水，灯火相随，盾卒断后 ----
func _skill2() -> void:
	_shade(Color(0.03, 0.05, 0.12), 0.52 * _io(0, 0.25))
	var y := from.y + _up * 350
	var open := _o(0, 0.3)
	_river(y, 205 * open + 1, Color(0.3, 0.3, 0.4), open, -_t * 0.16)
	var seen := _io(0, 0.2)
	var crowd := []
	for i in 5:
		crowd.append([Vector2(size.x * (i + 0.5) / 5, y + _up * (200 + 26 * absf(i - 2.0) + 60 * (1 - _o(0.02 * i, 0.4)))), "wall", i])
	for i in 18:
		var k := _io(_s(i) * 0.2, 0.86 + _s(i) * 0.3)
		var goal := allies[i % allies.size()] + Vector2((_s(i + 40) - 0.5) * 300, (_s(i + 80) - 0.3) * 120)
		var a := Vector2(lerpf(size.x * _s(i + 20), goal.x, 0.3), y + _up * (130 + 90 * _s(i + 60)))
		crowd.append([a.lerp(goal, k) + Vector2(sin(k * 5 + i) * 18, 0), "folk", i])
	for i in 4:
		var side := 1.0 if i % 2 else -1.0
		var k := _io(-0.15 + i * 0.05, 1.25 + i * 0.05)
		var goal := allies[i % allies.size()] + Vector2(side * 190, _up * 40)
		crowd.append([Vector2(size.x / 2 + side * (600 - i * 40), y + _up * (60 - i * 46)).lerp(goal, k), "cart", i])
	crowd.sort_custom(func(a, b): return a[0].y < b[0].y)
	for f in crowd:
		var at: Vector2 = f[0]
		var i: int = f[2]
		var wet := absf(at.y - y) < 150
		if f[1] == "wall":
			_man("shield", at + Vector2(0, sin(_t * 5 + i) * 2), 182, Color(0.95, 0.92, 1.0, seen), false)
			continue
		if wet:
			# 足边的水纹
			var z := fmod(_t * 1.5 + _s(i + 11), 1.0)
			_fx("dustring", at, 70 + 90 * z, Color(0.75, 0.9, 1.15, 0.5 * seen * (1 - z)))
		if f[1] == "cart":
			_prop("map/" + ("b_convoy" if i > 1 else "cart"), at + Vector2(0, 10), 156, Color(0.95, 0.86, 0.84, seen), (i % 2 == 1) != (i > 1), sin(_t * 9 + i) * 0.022)
			if wet:
				_spray(at + Vector2(-50 + 100 * _s(i), 14), 90, fmod(_t * 2 + i * 0.4, 1.0), 0.6)
		else:
			_folk(at + _hop(i, 6, 9), 92 + 14 * _s(i + 90), i, Color(0.95, 0.86, 0.84, seen))
		if i % 3 == 0 or f[1] == "cart":
			var lamp := at + Vector2(30, -56 + sin(_t * 8 + i) * 4)
			var burn := seen * (0.85 + 0.15 * sin(_t * 23 + i * 5))
			_shine(lamp, 60, Color(1, 0.5, 0.16, 0.26 * burn))
			_shine(lamp, 13, Color(1, 0.86, 0.6, burn))
			if wet:
				_glow("ui/glow", at + Vector2(30, 56), 60, Color(1, 0.55, 0.2, 0.4 * burn), 0, Vector2(1, 2.6))
	for i in allies.size():
		_shine(allies[i] - Vector2(0, 40), 230, Color(1, 0.66, 0.28, 0.2 * _io(0.65, 1.0)))
		_motes(allies[i], _k(0.62, 1.5), Color(0.7, 0.95, 0.4), i * 14)
	_boom("walk", 0.05, "charge_foot", 0.0)
	_boom("safe", 0.95, "hit_shield", 0.02)

# ---- 张飞 · 当桥一喝：一骑立于桥头，声浪掀水断桥 ----
func _skill5() -> void:
	_shade(Color(0.03, 0.04, 0.06), 0.62 * _io(0, 0.2))
	var goal := foes[0]
	var dir := (goal - from).normalized()
	var side := dir.orthogonal()
	var far := from.distance_to(goal)
	var y := lerpf(from.y, goal.y, 0.46)
	var open := _o(0, 0.2)
	var when := 0.38
	var roar := _k(when, when + 0.4)
	_river(y, 280 * open + 1, Color(0.27, 0.29, 0.3), open, -_t * 0.3, 10 + 30 * sin(roar * PI))
	# 桥：声浪过处整座震颤，远端断开
	var tall := 610.0
	var base := Vector2(size.x / 2 + (from.x - size.x / 2) * 0.6, y + tall * 0.5) + Vector2(_quiver(when, 0.45, 75) * 9, 0)
	var t := _art("fx/bridge")
	var w := tall * t.get_width() / t.get_height()
	var snap := _io(when + 0.16, when + 0.3)
	_puff(base - Vector2(0, tall * 0.4), 230, Color(0.02, 0.02, 0.03, 0.4 * open))
	# 桥随受击一头断去：攻方在下断远端，在上断近端
	var keep := 1 - 0.36 * snap
	var part := Rect2(0, t.get_height() * (1 - keep) if _up < 0 else 0.0, t.get_width(), t.get_height() * keep)
	draw_texture_rect_region(t, Rect2(base.x - w / 2, base.y - tall * (keep if _up < 0 else 1.0), w, tall * keep), part, Color(0.92, 0.92, 0.98, open))
	var man := Vector2(base.x, base.y - tall * (0.2 if _up < 0 else 0.72))
	var mouth := man - Vector2(0, 110)
	# 屏息一瞬，风尘内敛
	var hush := _k(0.1, when)
	if hush > 0 and hush < 1:
		for i in 12:
			var a := i * TAU / 12 + _s(i)
			var q := fmod(hush * 1.5 + _s(i + 4), 1.0)
			var d := Vector2.from_angle(a)
			_thrust(mouth + d * (430 - 300 * q), mouth + d * (290 - 250 * q), Color(1, 0.9, 0.72, 0.5 * sin(q * PI)), 0.7)
	var swell := 1 + 0.07 * _io(0.12, when) - 0.05 * _k(when, when + 0.1)
	_solo("horse", man, 250 * swell, Color(1.15, 1.08, 1.05, open))
	_shine(mouth, 210, Color(1, 0.55, 0.22, 0.3 * hush * (1 - roar) + 0.8 * _hump(when, when + 0.22)))
	_glow("fx/burst", mouth, 560, Color(1, 0.86, 0.66, 0.9 * _hump(when - 0.02, when + 0.2)), _t)
	# 声浪：气环一重重推向敌阵，愈远愈阔
	for i in 6:
		var k := _k(when + i * 0.045, when + 0.32 + i * 0.045)
		if k > 0 and k < 1:
			var e := 1 - pow(1 - k, 2)
			var at := mouth.lerp(goal, e)
			var a := pow(1 - k, 0.8) * minf(k * 6, 1)
			_glow("fx/dustring", at, 260 + 760 * e, Color(0.95, 0.95, 1, 0.42 * a), 0, Vector2(1, 1.25))
			_fx("dustring", at, 260 + 760 * e, Color(1.1, 1.1, 1.15, 0.45 * a), 0, Vector2(1, 1.25))
	# 桥侧水柱沿声浪次第拔起
	for i in 8:
		var at := when + 0.03 + (i / 2) * 0.05
		_spray(Vector2(base.x, y) + dir * ((i / 2) * 118 - 190) + side * (250 + _s(i) * 90) * (1 if i % 2 else -1), 330 + 130 * _s(i + 20), _k(at, at + 0.62), 0.95, (0.1 if i % 2 else -0.1) * -_up)
	# 断板纷飞，取自桥画本身
	if snap > 0:
		for i in 9:
			var z := _k(when + 0.17 + _s(i) * 0.05, 1.3)
			var p := Vector2(base.x + (_s(i + 3) - 0.5) * 260, base.y - tall * (0.76 if _up < 0 else 0.14))
			p += (dir * (60 + 220 * _s(i + 5)) + side * (_s(i + 9) - 0.5) * 640) * (1 - pow(1 - z, 2)) + Vector2(0, -sin(z * PI) * (190 + 170 * _s(i + 13)))
			draw_set_transform(p, z * (5 + 7 * _s(i + 11)) * (1 if i % 2 else -1), Vector2(1, 0.6 + 0.4 * sin(z * 13 + i)))
			draw_texture_rect_region(t, Rect2(-82, -13, 164, 26), Rect2(92, [262, 300, 330][i % 3], 218, 28), Color(1, 0.96, 0.92, 1 - z * z))
		draw_set_transform(Vector2.ZERO)
	_hit(goal, when + 0.34, 430, Color(1, 0.92, 0.78))
	_boom("roar", when, "skill_force", 0.05, man)
	_boom("hit", when + 0.34, "stamp", 0.09, goal)

# ---- 马超 · 西凉突骑：黄沙先至，两队铁骑自左右对穿敌阵 ----
func _skill12() -> void:
	_shade(Color(0.24, 0.15, 0.04), 0.44 * _io(0, 0.25))
	_band(_mid.y + 20, 400 * _o(0, 0.3) + 1, "res://art/terrain/steppe.jpg", Color(0.8, 0.66, 0.48, 0.42 * _io(0, 0.3)), Vector2.ZERO, 0.6, 16)
	for i in 14:
		var k := fmod(_t * (1.2 + _s(i)) + _s(i + 50), 1.0)
		var s := 1.0 if i % 2 else -1.0
		var p := Vector2(size.x / 2 - s * lerpf(760, -760, k), _mid.y + (_s(i + 20) - 0.5) * 620)
		_puff(p, 110 + 80 * _s(i + 3), Color(0.86, 0.68, 0.4, 0.22 * sin(k * PI)))
		_glow("fx/thrust", p, 300, Color(1, 0.8, 0.45, 0.28 * sin(k * PI)), 0.0 if s > 0 else PI, Vector2(1, 0.7))
	var packs := []
	for i in 10:
		var s := 1.0 if i % 2 else -1.0
		var goal := foes[(i % 2) % foes.size()]
		var lane := (i / 2 % 3 - 1) * 92.0
		var at := 0.06 + (i / 2) * 0.06 + _s(i) * 0.02
		var k := _k(at, at + 0.74)
		if k <= 0 or k >= 1:
			continue
		k = lerpf(k, k * k * (3 - 2 * k), 0.35)
		# 斜掠入阵，擦着敌军折出另一侧
		var x := lerpf(size.x / 2 - s * 920, size.x / 2 + s * 920, k)
		var near := 1 - clampf(absf(x - goal.x) / (size.x * 0.75), 0, 1)
		packs.append([Vector2(x, goal.y + lane - _up * 290 * (1 - near * (2 - near)) + 20), s, i])
	packs.sort_custom(func(a, b): return a[0].y < b[0].y)
	for p in packs:
		_trail(p[0] - Vector2(p[1] * 60, 20), Vector2(p[1] * 1.6, 0), p[2], Color(0.88, 0.7, 0.42, 0.5), 5)
	for p in packs:
		var gait: float = _t * 15 + p[2] * 1.7
		_prop("map/cavalry", p[0] + _hop(p[2] * 1.7, 20), 214, Color(1.12, 1.03, 0.92), p[1] < 0, sin(gait * 2) * 0.05 * p[1], Vector2(1 + 0.04 * sin(gait * 2), 1 - 0.04 * sin(gait * 2)))
		_thrust(p[0] + Vector2(p[1] * -60, -110), p[0] + Vector2(p[1] * 250, -78), Color(1, 0.9, 0.68, 0.7), 0.9)
	# 沙尘缠住敌军马脚
	for f in foes:
		for i in 7:
			var a := i * TAU / 7 + _t * 5
			_puff(f + Vector2(cos(a) * 190, sin(a) * 70 - 10), 78, Color(0.9, 0.72, 0.44, 0.34 * _io(0.45, 0.95)))
	for i in foes.size():
		_hit(foes[i], 0.48 + i * 0.12, 330, Color(1, 0.85, 0.55), i * 12)
		_boom("h%d" % i, 0.48 + i * 0.12, "hit_horse", 0.05, foes[i])
	_boom("go", 0.06, "charge_horse", 0.0)

# ---- 郭嘉 · 遗策定北：帛图展开，墨线直指敌营，烛尽而计成 ----
func _skill15() -> void:
	_shade(Color(0.03, 0.03, 0.06), 0.72 * _io(0, 0.22))
	var goal := foes[0]
	var c := Vector2(size.x / 2, lerpf(from.y, goal.y, 0.46))
	var t := _art("fx/silkmap")
	var wide := 940.0
	var u := wide / t.get_width()
	var tall := t.get_height() * u
	var open := _over(0.04, 0.44) if _t > 0.04 else 0.0
	open = clampf(open, 0.0, 1.02)
	var half := (wide / 2 - 45) * open
	var tilt := (1 - _o(0, 0.3)) * -0.06
	_puff(c + Vector2(0, tall * 0.28), 330, Color(0, 0, 0, 0.5 * _k(0, 0.2)))
	draw_set_transform(c + Vector2(0, (1 - _o(0, 0.2)) * 90 * -_up), tilt)
	var warm := 0.72 + 0.28 * (1 - _k(0.86, 1.0))
	var glim := Color(1.0 * warm, 0.93 * warm, 0.84 * warm, _k(0, 0.1))
	# 帛自正中向两轴展出
	draw_texture_rect_region(t, Rect2(-half, -tall / 2, half * 2, tall), Rect2(t.get_width() / 2.0 - half / u, 0, half * 2 / u, t.get_height()), glim)
	draw_texture_rect_region(t, Rect2(-half - 45, -tall / 2, 82, tall), Rect2(0, 0, 82 / u, t.get_height()), glim)
	draw_texture_rect_region(t, Rect2(half - 37, -tall / 2, 82, tall), Rect2(t.get_width() - 82 / u, 0, 82 / u, t.get_height()), glim)
	draw_set_transform(Vector2.ZERO)
	# 行军墨线，蜿蜒至敌营
	var start := c - Vector2(0, _up * tall * 0.3)
	var spot := func(k: float) -> Vector2:
		return start.lerp(goal, k) + Vector2(sin(k * TAU * 1.1) * 240 * sin(k * PI), 0)
	var e := _io(0.3, 0.9)
	for i in 54:
		if i / 54.0 >= e:
			break
		var p: Vector2 = spot.call(i / 54.0)
		var q: Vector2 = spot.call((i + 1) / 54.0)
		var w := 7 + 9 * _s(i / 3) + 4 * sin(i * 0.9)
		draw_line(p, q, Color(0.06, 0.04, 0.04, 0.88), w, true)
		draw_circle(q, w * 0.5, Color(0.06, 0.04, 0.04, 0.88), true, -1, true)
		if i % 6 == 0:
			_shine(p, 30, Color(0.9, 0.22, 0.06, 0.4 * (1 - _k(e - 0.5, e))))
	if e > 0:
		for i in range(2, -1, -1):
			var z := maxf(e - i * 0.06, 0)
			var p: Vector2 = spot.call(z)
			var ahead: Vector2 = spot.call(z + 0.02)
			if i == 0:
				_shine(p - Vector2(0, 50), 110, Color(1, 0.55, 0.2, 0.42 * (1 - _k(0.95, 1.2))))
			_trail(p, (ahead - p).normalized(), i, Color(0.7, 0.6, 0.45, 0.4))
			_prop("map/rider", p + Vector2(0, 14) + _hop(i, 12), 138 - i * 12, Color(1.05, 0.98, 0.94, _k(0.3, 0.36)), ahead.x < p.x, sin(_t * 15 + i) * 0.05)
	# 朱笔一圈，锋起锋收
	var ring := _io(0.8, 1.0)
	if ring > 0:
		for i in 88:
			var q := i / 87.0
			if q > ring:
				break
			var a := q * (TAU + 0.5) - 1.9
			var p := goal + Vector2(cos(a) * (212 + i * 0.35), sin(a) * (122 + i * 0.25) - 30)
			_puff(p, 8 + 9 * sin(q * PI) + 3 * _s(i / 5), Color(0.78, 0.1, 0.05, 0.95))
	# 案上双烛，计成而灭
	var live := 1 - _k(0.86, 0.95)
	for s in [-1.0, 1.0]:
		var foot := Vector2(size.x / 2 + s * 450, c.y - _up * (tall * 0.5 + 60) + (60 if _up < 0 else 130))
		var seen := _io(0, 0.15)
		_prop("fx/candle", foot, 230, Color(0.9, 0.82, 0.74, seen) if live > 0 else Color(0.45, 0.45, 0.5, seen))
		var wick := foot - Vector2(0, 212)
		var flick := 0.85 + 0.15 * sin(_t * 31 + s) + 0.1 * sin(_t * 53)
		_shine(wick, 250 * flick, Color(1, 0.5, 0.16, 0.34 * live * seen))
		_shine(wick, 34 * flick, Color(1, 0.86, 0.55, live * seen))
		if live < 1:
			for j in 5:
				_puff(wick - Vector2(sin(j + _t * 5) * 14, j * 40 * _k(0.88, 1.3)), 16 + j * 7, Color(0.7, 0.72, 0.8, 0.34 * (1 - live) * (1 - j * 0.16)))
	_boom("open", 0.06, "page", 0.0)
	_boom("ride", 0.32, "charge_horse", 0.0)
	_boom("seal", 0.98, "stamp", 0.06, goal)
	_hit(goal, 0.98, 330, Color(1, 0.5, 0.32))

# ---- 张辽 · 逍遥突阵：破晓八百骑，凿穿重重盾墙 ----
func _skill17() -> void:
	var dawn := _io(0.05, 0.85)
	_shade(Color(0.04, 0.06, 0.16).lerp(Color(0.3, 0.13, 0.03), dawn), 0.62 * _io(0, 0.16) * (1 - dawn * 0.45))
	_glow("ui/rays", from - Vector2(0, 60 * _up), 2100, Color(1, 0.5, 0.16, 0.42 * dawn), _t * 0.2)
	_shine(from, 420, Color(1, 0.46, 0.14, 0.45 * dawn))
	var k := _k(0.04, 0.9)
	var span := _mid.y - from.y
	var front := from.y + span * pow(k, 1.7) * 1.03
	var things := []
	for r in 3:
		for i in 7:
			var home := Vector2(size.x * (i + 0.5 + (r % 2 - 0.5) * 0.5) / 7 + (_s(i + r * 8) - 0.5) * 26, from.y + span * (0.36 + r * 0.18) + (_s(i + r * 6) - 0.5) * 34 + sin(_t * 6 + i * 2 + r) * 3)
			# 骑锋过处，盾墙向两侧掀开
			var off := home.x - size.x / 2
			var push := clampf(((front - home.y) * _up + 60) / 330, 0, 1) * clampf(1.3 - absf(off) / 400, 0, 1)
			push = 1 - pow(1 - push, 2)
			var s := signf(off) if absf(off) > 5 else (1.0 if r % 2 else -1.0)
			things.append([home + Vector2(s * push * 230, _up * push * 70 - sin(push * PI) * 190), "shield", s * push * 2.1, 1 - push * push * 0.85, i + r * 7])
	for i in 10:
		var row := i / 2
		var s := 1.0 if i % 2 else -1.0
		var y := front - _up * row * 134
		var beyond := smoothstep(0, 1, clampf((y - lerpf(from.y, _mid.y, 0.76)) * _up / absf(span * 0.34), 0, 1))
		# 穿过盾墙后分作两股，各取一军
		things.append([Vector2(lerpf(size.x / 2 + s * (52 + row * 20), foes[(i % 2) % foes.size()].x, beyond), y), "horse", 0.0, minf(k * 9, 1), i])
	things.sort_custom(func(a, b): return a[0].y < b[0].y)
	for x in things:
		if x[1] == "horse" and (x[0].y - from.y) * _up > 0:
			_trail(x[0], Vector2(0, _up), x[4], Color(0.95, 0.72, 0.48, 0.34))
	for x in things:
		if x[1] == "shield":
			_prop("battle/shield_%s" % ("back" if _up > 0 else "front"), x[0] + Vector2(0, 10), 150, Color(0.7, 0.76, 0.98, x[3] * _io(0, 0.12) * (1 - _k(0.95, 1.25))), false, x[2], Vector2.ONE, 0.5 if absf(x[2]) < 0.1 else 0.0)
		elif (x[0].y - from.y) * _up > -60:
			_man("horse", x[0] + _hop(x[4], 17, 16), 172, Color(1.35, 1.16, 0.95, x[3]), true, 0.0, sin(_t * 16 + x[4]) * 0.03)
	var tip := Vector2(size.x / 2, front + _up * 50 - 50)
	var edge := _io(0.1, 0.35) * (1 - _k(0.72, 0.88))
	_shine(tip, 150, Color(1, 0.66, 0.28, 0.7 * edge))
	for s in [-1.0, 0.0, 1.0]:
		_thrust(tip + Vector2(s * 120, -_up * 330), tip + Vector2(s * 26, _up * 90), Color(1, 0.86, 0.6, edge), 1.8)
	for r in 3:
		var at := 0.42 + r * 0.1
		_dust(Vector2(size.x / 2, from.y + span * (0.36 + r * 0.18)), 560, _k(at, at + 0.5), Color(1, 0.88, 0.72))
		_boom("w%d" % r, at, "hit_shield", 0.02, Vector2(size.x / 2, from.y + span * (0.36 + r * 0.18)))
	for i in foes.size():
		_hit(foes[i], 0.8 + i * 0.05, 320, Color(1, 0.8, 0.5), i * 12)
	_boom("go", 0.05, "charge_horse", 0.0)
	_boom("hit", 0.82, "hit_horse", 0.06)

# ---- 陆逊 · 连营火计：夜色里营寨相连，火头一营一营窜过去 ----
func _skill18() -> void:
	_shade(Color(0.015, 0.02, 0.05), 0.78 * _io(0, 0.22))
	const N := 7
	var camps := []
	for i in N:
		camps.append(Vector2(size.x * (0.12 + i * 0.127), _mid.y + (112 if i % 2 else -26) + sin(i * 1.9) * 18))
	var lit := func(i: float) -> float: return 0.3 + i * 0.1
	var order := range(N)
	order.sort_custom(func(a, b): return camps[a].y < camps[b].y)
	for i in N:
		var k := _io(lit.call(i), lit.call(i) + 0.3)
		if k > 0:
			_smoke(camps[i] - Vector2(0, 80), 300, Color(0.3, 0.25, 0.24, 0.85 * k), i)
	for i in order:
		var at: Vector2 = camps[i]
		var when: float = lit.call(i)
		var k := _io(when, when + 0.22)
		var seen := _io(0.02 * i, 0.16 + 0.02 * i)
		var gust := 1 + 0.07 * _hump(when, when + 0.26)
		if k < 1:
			_prop("fx/camp", at, 176, Color(0.5, 0.56, 0.82, seen).lerp(Color(1.2, 0.8, 0.55, seen), k), false, 0.0, Vector2(gust, gust))
		if k > 0:
			_prop("fx/camp_fire", at, 176 * 377 / 329.0, Color(1.08, 1, 0.94, k), false, 0.0, Vector2(gust, gust * (1 + 0.018 * sin(_t * 19 + i))), 0)
			_shine(at - Vector2(0, 80), 190 * gust, Color(1, 0.4, 0.08, (0.34 + 0.08 * sin(_t * 23 + i * 2)) * k))
			for j in 2:
				_fire(at + Vector2((j - 0.5) * 100, 6), (70 + 50 * _s(i * 2 + j)) * _o(when + 0.05, when + 0.3), 1)
			_shine(at - Vector2(0, 60), 260, Color(1, 0.75, 0.4, 0.8 * _hump(when, when + 0.16)))
	# 营间野草引火
	for i in N - 1:
		var a: float = lit.call(i + 0.3)
		for j in 4:
			var q := (j + 1) / 5.0
			var k := _k(a + q * 0.07, a + q * 0.07 + 0.1)
			if k > 0:
				_fire(camps[i].lerp(camps[i + 1], q) + Vector2(0, 14), (52 + 30 * _s(i * 4 + j)) * k, k)
	# 暗处掷来的火把
	for i in 3:
		var at := 0.04 + i * 0.045
		var k := _k(at, at + 0.26)
		if k > 0 and k < 1:
			for j in 7:
				var q := maxf(k - j * 0.035, 0)
				_shine(from.lerp(camps[0] - Vector2(i * 20 - 20, 70), q) - Vector2(0, sin(q * PI) * (260 + i * 70)), 44 - j * 5, Color(1, 0.55 - j * 0.04, 0.16, 0.9 - j * 0.12))
	_embers(_io(0.4, 0.8), _mid.y + 110, 30)
	_boom("a", 0.3, "burn", 0.015, camps[0])
	_boom("b", 0.6, "burn", 0.025)
	_boom("c", 0.95, "burn", 0.05)

# ---- 贞德 · 白旗在前：白旗引路，立定处天光洒落 ----
func _skill29() -> void:
	_shade(Color(0.1, 0.1, 0.17), 0.52 * _io(0, 0.25))
	var go := _io(0.0, 0.62)
	# 在上方时旗须下移，免得被武将牌遮住
	var base := Vector2(size.x / 2 - 250, lerpf(_mid.y + (160 if _up < 0 else 420), _mid.y + (_up * 170 if _up < 0 else 460.0), go))
	var raise := _hump(0.46, 0.68)
	base.y -= raise * 90
	var plant := 0.68
	var land := _io(plant, plant + 0.16)
	var heart := base + Vector2(250, -480)
	for i in 5: # 天光斜落
		_glow("ui/glow", Vector2(size.x * (0.02 + 0.24 * i) + 60, _mid.y - 260), 230, Color(1, 0.9, 0.62, (0.1 + 0.24 * land) * (0.75 + 0.25 * sin(_t * 3 + i * 2))), 0.16, Vector2(1, 6.4))
	_glow("ui/rays", heart, 1400 + 300 * land, Color(1, 0.84, 0.5, 0.2 + 0.22 * land), _t * 0.22)
	_glow("fx/burst", heart, 900 + 500 * land, Color(1, 0.94, 0.8, 0.16 * go + 0.1 * land + 0.4 * _hump(plant, plant + 0.2)), _t * 0.15)
	var men := []
	for r in 2:
		for i in 6:
			var k := _io(0.02 + r * 0.06 + _s(i) * 0.08, 0.84 + _s(i) * 0.12)
			men.append([Vector2(size.x * (i + 0.5) / 6 + (r - 0.5) * 50, lerpf(_mid.y - _up * ((130 if _up < 0 else 10) + r * 80), _mid.y + _up * (70 - r * 96), k)), i + r * 6, k])
	men.sort_custom(func(a, b): return a[0].y < b[0].y)
	for front in 2:
		for p in men:
			if (p[0].y > base.y) == (front == 1):
				var walk := 1 - _k(0.9, 1.0)
				_man("spear", p[0] + _hop(p[1], 10 * walk, 14), 152, Color(1.15, 1.12, 1.08, _io(0, 0.2)), walk > 0)
		if front == 0:
			_shadow(base, 170, 0.6 * (1 - raise * 0.6))
			_flag("banner_lily", base, 760, 13 + 15 * _hump(0.1, 0.9), Color(1.08, 1.06, 1.02, _io(0, 0.12)), 0.135, false, 0.05 * sin(_t * 5) * (1 - land) - raise * 0.06 + _quiver(plant, 0.5) * 0.035)
	_dust(base, 1000, _k(plant, plant + 0.7), Color(1, 0.96, 0.82))
	for i in allies.size():
		_shine(allies[i] - Vector2(0, 50), 230, Color(1, 0.82, 0.42, 0.4 * land))
		_motes(allies[i], _k(plant, 1.55), Color(1, 0.86, 0.5), i * 17, 16)
	_boom("go", 0.03, "charge_foot", 0.0)
	_boom("plant", plant, "stamp", 0.04, base)

# ---- 萨拉丁 · 沙海仁心：沙丘如潮压向敌阵，身后涌出一泓清泉 ----
func _skill31() -> void:
	_shade(Color(0.05, 0.05, 0.12), 0.62 * _io(0, 0.25))
	var span := _mid.y - from.y
	var rows := []
	for r in 3:
		var k := _io(-0.06 + r * 0.06, 1.0 + r * 0.05)
		rows.append([from.y + span * lerpf(0.14 - r * 0.1, 0.9 - r * 0.28, k) + 150, r, k])
	rows.sort_custom(func(a, b): return a[0] < b[0])
	for x in rows:
		var y: float = x[0]
		var r: int = x[1]
		var k: float = x[2]
		var seen := _k(0.02 + r * 0.04, 0.2 + r * 0.05)
		var tall := (330 + 90 * _hump(0.1, 1.25)) * lerpf(0.75, 1, k)
		_band(y - tall * 0.16, tall * 0.5 + 1, "res://art/terrain/sand.jpg", Color(0.62, 0.45, 0.32, 0.9 * seen), Vector2(r * 0.3, 0), 0.5, 8)
		var riders := []
		for i in 3:
			var a := _t * 2.6 + i * 2.0 + r * 1.3
			var at := Vector2(size.x * (i + 0.5) / 3 + (r % 2 - 0.5) * 170 + cos(a) * 18, y + sin(a) * 15)
			var h := tall * (1 + 0.07 * sin(a + 0.7)) * (0.94 + 0.16 * _s(i + r * 3))
			var flip := (i + r) % 2 == 1
			if r == 0:
				riders.append([at + Vector2((-66 if flip else 66) * h / 272.0, -h * 0.9), i])
			_soft("fx/dune", at, h, Color(0.96, 0.92, 0.72, seen) if r % 2 == 0 else Color(0.8, 0.74, 0.62, seen), flip, sin(a) * 0.02, Vector2(1.5, 1), 0.24)
			# 风卷沙脊
			for j in 2:
				var z := fmod(_t * 1.8 + _s(i * 3 + r * 7 + j), 1.0)
				_puff(at + Vector2((-70 if flip else 70) + z * 150, -h * 0.92 - z * 26), 22 + z * 46, Color(1, 0.86, 0.6, 0.42 * (1 - z) * seen))
		for x_ in riders:
			for j in 2:
				_man("horse", x_[0] + Vector2(j * 120 - 60, 26 + absf(j - 0.5) * 30) + _hop(x_[1] + j, 14, 14), 146, Color(1.2, 1.1, 0.95, seen), true, 0.0, sin(_t * 14 + j) * 0.03)
	for i in foes.size():
		var z := _k(0.9, 1.5)
		_hit(foes[i], 0.92 + i * 0.04, 340, Color(1, 0.84, 0.56), i * 9)
		if z > 0:
			for j in 7:
				var d := Vector2.from_angle(j * TAU / 7 + i) * Vector2(1, 0.5)
				_puff(foes[i] + d * 230 * sqrt(z) - Vector2(0, 80 * z), 120, Color(0.92, 0.75, 0.5, 0.55 * (1 - z)))
	# 清泉随光升起
	var pool := _over(0.4, 0.8)
	if _t > 0.4:
		var at := Vector2(clampf(allies[0].x, 250, size.x - 250), allies[0].y + (130 if _up < 0 else 200))
		var a := _io(0.4, 0.62)
		_shine(at - Vector2(0, 120), 330, Color(0.12, 0.42, 0.34, 0.22 * a))
		_soft("fx/oasis", at, 430, Color(0.82, 0.86, 0.86, a), false, 0.0, Vector2(0.75 + 0.25 * pool, 0.4 + 0.6 * pool), 0.13)
		_glow("ui/glow", at + Vector2(10, -122), 250, Color(0.4, 0.8, 0.8, 0.22 * a * (0.8 + 0.2 * sin(_t * 7))), 0, Vector2(1, 0.45))
		_motes(at - Vector2(0, 60), _k(0.7, 1.5), Color(0.45, 1, 0.75), 40)
	_boom("go", 0.05, "charge_horse", 0.0)
	_boom("sand", 0.5, "rout", 0.0)
	_boom("fall", 0.94, "skill_force", 0.065)

# ---- 李舜臣 · 龟船截浪：铁甲龟船横截怒涛，舷炮齐鸣 ----
func _skill32() -> void:
	_shade(Color(0.02, 0.05, 0.09), 0.6 * _io(0, 0.22))
	var y := lerpf(from.y, _mid.y, 0.42)
	var open := _io(0, 0.26)
	_band(y - 20, 500 * open + 1, "res://art/terrain/sand.jpg", Color(0.1, 0.16, 0.2, open), Vector2(_t * 0.2, 0), 0.35, 18)
	_band(y - 20, 480 * open + 1, "res://art/terrain/water.jpg", Color(0.5, 0.62, 0.72, 0.55 * open), Vector2(_t * 0.3, 0), 0.4, 18)
	const VOLLEY := [0.5, 0.68, 0.86]
	var sail := _o(-0.1, 0.62)
	var kick := 0.0
	var flare := 0.0
	for v in VOLLEY:
		if _t > v:
			kick = maxf(kick, pow(1 - _k(v, v + 0.3), 2))
			flare = maxf(flare, 1 - _k(v + 0.04, v + 0.16))
	# 远浪、僚舰
	_surf(y - 250, 190, 0, -_t * 90, 0.62 * open, Color(0.55, 0.68, 0.78))
	for i in 2:
		var p := Vector2(lerpf(-500, 230 + i * 610, _o(-0.05 + i * 0.05, 0.75 + i * 0.05)), y - 205 + i * 22)
		_ship(p, 185, Color(0.6, 0.68, 0.78, open), i + 1, 0.0, flare * 0.8)
	_surf(y - 95, 175, 1, _t * 130, 0.85 * open, Color(0.68, 0.8, 0.88))
	var main_ := Vector2(lerpf(-640, size.x * 0.5, sail), y + 90 - _up * kick * 16)
	# 炮焰先绘于船后（敌在上方时）
	for front in 2:
		if front == 1:
			_ship(main_, 372, Color(1.02, 1, 0.98, open), 0, kick, flare)
			_wake(main_, 372, sail)
		if (front == 1) == (_up > 0):
			for i in 9:
				var when: float = VOLLEY[i / 3] + (i % 3) * 0.022
				var hole := main_ + Vector2(-250 + (i % 3) * 190 + (i / 3) * 62, -255 if _up < 0 else -150)
				_muzzle(hole, 250, _k(when, when + 0.6), i)
	_surf(y + 190, 250, 2, -_t * 170, 0.94 * open, Color(0.8, 0.9, 0.96))
	_surf(y + 320, 220, 3, _t * 110, 0.6 * open, Color(0.62, 0.74, 0.84))
	for i in 9:
		var when: float = VOLLEY[i / 3] + (i % 3) * 0.022
		var hole := main_ + Vector2(-250 + (i % 3) * 190 + (i / 3) * 62, -255 if _up < 0 else -150)
		var goal := foes[i % foes.size()] + Vector2((_s(i) - 0.5) * 230, (_s(i + 9) - 0.5) * 100)
		var fly := _k(when, when + 0.23)
		if fly > 0 and fly < 1:
			for j in 5:
				var q := maxf(fly - j * 0.06, 0)
				_shine(hole.lerp(goal, q) - Vector2(0, sin(q * PI) * 170), 30 - j * 5, Color(1, 0.58, 0.22, 0.85 - j * 0.16))
		_blast(goal, _k(when + 0.23, when + 0.85), 118, i * 5)
	for i in 3:
		_boom("v%d" % i, VOLLEY[i], "stamp", 0.022, main_)
		_boom("g%d" % i, VOLLEY[i] + 0.23, "burn", 0.05, _mid)
	# 本阵得水幕为盾
	for i in 7:
		var a := i * TAU / 7 + 0.4
		_spray(from + Vector2(cos(a) * 190, sin(a) * 62 + 30), 200, _k(0.72 + i * 0.02, 1.62), 0.62)
	_fx("dustring", from + Vector2(0, 20), 520, Color(0.65, 0.95, 1.2, 0.55 * _hump(0.7, 1.6)))
	_boom("sea", 0.04, "rout", 0.0)

## 龟船：随浪起伏俯仰，开炮时一顿。
func _ship(at: Vector2, tall: float, tint: Color, i: int, kick: float, flare: float) -> void:
	var a := _t * 3.4 + i * 1.9
	var tilt := sin(a) * 0.045 - kick * 0.02
	var foot := at + Vector2(0, sin(a + 0.9) * tall * 0.035)
	_shadow(foot - Vector2(0, tall * 0.1), tall * 2, 0.75 * tint.a)
	_prop("fx/turtle", foot, tall, tint, false, tilt, Vector2.ONE, 0)
	if flare > 0:
		_prop("fx/turtle_fire", foot, tall, Color(tint, tint.a * flare), false, tilt, Vector2.ONE, 0)

## 船首劈浪与舷边白沫。
func _wake(at: Vector2, tall: float, sail: float) -> void:
	var go := 0.55 + 0.45 * (1 - sail)
	for i in 3:
		_spray(at + Vector2(tall * (0.78 - i * 0.12), 12 + i * 8), tall * (0.62 - i * 0.1) * go, fmod(_t * 1.9 + i * 0.34, 1.0), 0.95, 0.35 - i * 0.5)
	for i in 9:
		var z := fmod(_t * 1.4 + i / 9.0, 1.0)
		_puff(at + Vector2(lerpf(tall * 0.85, -tall * 1.15, z), -tall * 0.05 + sin(i * 2.0 + _t * 6) * 6), 20 + 34 * z, Color(0.88, 0.96, 1, 0.5 * sin(z * PI)))

# ---- 孙策 · 江东立帜：轻舟竞渡，大旗掷上对岸 ----
func _skill54() -> void:
	_shade(Color(0.07, 0.06, 0.08), 0.46 * _io(0, 0.22))
	var span := _mid.y - from.y
	var open := _o(0, 0.25)
	_river(from.y + span * 0.36, absf(span) * 0.36 * open + 1, Color(0.42, 0.38, 0.36), open, _t * 0.14, 14)
	var f := Vector2(0, _up)
	var boats := []
	for i in 5:
		var off := i - 2
		var at := 0.0 + absf(off) * 0.05
		var land := 0.64 + absf(off) * 0.055
		var k := _k(at, land)
		# 一桨一冲，非匀速而进
		var pace := clampf(lerpf(k, k * k * (3 - 2 * k), 0.4) + sin(k * TAU * 3) * 0.014 * (1 - k), 0, 1)
		var y := from.y + span * lerpf(-0.02, 0.66 - absf(off) * 0.045, pace) + 130 - _up * 14 * _quiver(land, 0.35, 26)
		boats.append([Vector2(size.x / 2 + off * 205 + sin(_t * 3 + i) * 6, y), k, off, land])
	boats.sort_custom(func(a, b): return a[0].y < b[0].y)
	for b in boats:
		var p: Vector2 = b[0]
		var run_: float = b[1]
		var i: int = b[2] + 2
		for j in 5:
			var z := fmod(_t * 1.8 + j / 5.0, 1.0)
			for s in [-1.0, 1.0]:
				_puff(p - Vector2(0, 40) - f * (z * 210 - 60) + Vector2(s * (46 + z * 66), 0), 14 + 26 * z, Color(0.9, 0.95, 1, 0.42 * (1 - z) * minf(run_ * 6, 1) * (1 - _k(b[3], b[3] + 0.2))))
		var stroke := sin(_t * 13 + i)
		_prop("fx/skiff_" + ("back" if _up < 0 else "front"), p, 262, Color(1.02, 0.96, 0.9, minf(run_ * 7, 1)), false, sin(_t * 4 + i) * 0.03 + _quiver(b[3], 0.35, 30) * 0.04, Vector2(1 + 0.025 * stroke, 1 - 0.02 * stroke))
		var bow := p + (Vector2(0, -250) if _up < 0 else Vector2(0, 6))
		for s in [-1.0, 1.0]:
			_spray(bow + Vector2(s * 34, 44), 100, fmod(_t * 2.4 + i * 0.3 + s * 0.2, 1.0), 0.7 * (1 - run_), s * 0.5)
			_spray(bow + Vector2(s * 44, 40), 220, _k(b[3], b[3] + 0.5), 0.95, s * 0.35)
	for i in 7: # 抢滩
		var m := _io(0.68 + _s(i) * 0.08, 1.4)
		if m > 0:
			var a := Vector2(size.x / 2 + (i - 3) * 140, from.y + span * 0.72)
			var goal := foes[i % foes.size()] + Vector2((i - 3) * 34, -_up * 110)
			_trail(a.lerp(goal, m), f, i, Color(0.7, 0.55, 0.4, 0.35))
			_man("spear", a.lerp(goal, m) + _hop(i, 13), 144, Color(1.2, 1.02, 0.94, minf(m * 9, 1)))
	# 大旗掷过江去
	var stab := 0.74
	var fly := _k(0.32, stab)
	var spot := Vector2(size.x / 2 - 90, _mid.y - _up * 190 + (60 if _up < 0 else 60))
	var arc := func(k: float) -> Vector2:
		return from.lerp(spot, k) - Vector2(0, sin(k * PI) * 170)
	if fly > 0:
		_shadow(from.lerp(spot, fly), 90 + 110 * fly, 0.7 * fly)
		if fly < 1:
			for j in range(3, 0, -1):
				var q := maxf(fly - 0.05 * j, 0)
				_flag("banner_torn", arc.call(q), 430, 6, Color(1, 0.7, 0.5, 0.26 - j * 0.06), 0.2, true, (1 - q) * -2.0)
			_shine(arc.call(fly) - Vector2(0, 180), 220, Color(1, 0.35, 0.1, 0.4))
		else:
			_glow("ui/rays", spot - Vector2(-90, 240), 1050, Color(1, 0.55, 0.2, 0.34 * _io(stab, 0.95)), _t * 0.3)
		_flag("banner_torn", arc.call(fly) + Vector2(0, 16 * _k(stab - 0.01, stab + 0.03)), 430, 7 + 12 * _k(stab, 1.0), Color(1.1, 1, 0.96), 0.2, true, (1 - fly) * -2.0 + _quiver(stab, 0.55, 34) * 0.1)
	if _t > stab:
		for i in 6:
			_crack(spot, Vector2.from_angle(i * TAU / 6 + 0.2) * Vector2(1, 0.5), 230, _k(stab, stab + 0.12), Color(1, 0.4, 0.14, 1 - _k(stab, 1.4)), i * 8)
	_hit(spot, stab, 300, Color(1, 0.75, 0.5))
	_motes(from, _k(stab, 1.5), Color(1, 0.6, 0.24), 70)
	_boom("row", 0.04, "charge_foot", 0.0)
	_boom("flag", stab, "stamp", 0.065, spot)
	_boom("cry", stab + 0.04, "cheer", 0.0)

# ---- 居鲁士 · 万邦来归：琉璃城门洞开，四方之民披光往来，枷锁崩断 ----
func _skill96() -> void:
	_shade(Color(0.1, 0.06, 0.1), 0.56 * _io(0, 0.22))
	# 我方在下，城门在友军身后，人自门中出迎；在上则城门立于阵前，四方之民向门而归
	var base := Vector2(size.x / 2, _mid.y + (-230 if _up < 0 else 740))
	var rise := _o(0, 0.4)
	var ajar := 0.42
	var open := _io(ajar, ajar + 0.3)
	var gold := Color(1, 0.72, 0.3)
	var tall := 690.0
	var door := base - Vector2(0, tall * 0.24)
	_glow("ui/rays", door, 1900, Color(gold, 0.4 * open), _t * 0.16)
	_rise("fx/gate_shut", base + Vector2(_quiver(0.0, 0.42, 80) * 3, 0), tall, rise, Color(0.8, 0.8, 0.92, 1 - _k(ajar + 0.24, ajar + 0.32)))
	if open > 0:
		# 门缝透光，由窄而阔
		var t := _art("fx/gate_open")
		var w := tall * t.get_width() / t.get_height()
		draw_texture_rect(t, Rect2(base.x - w / 2, base.y - tall, w, tall), false, Color(1.02, 0.98, 0.95, open))
		_glow("ui/glow", door, 120 + 320 * open, Color(1, 0.86, 0.55, 0.9 * _hump(ajar - 0.04, ajar + 0.5)), 0, Vector2(0.5 + 0.5 * open, 1.5))
		_shine(door + Vector2(0, 50), 300, Color(gold, 0.45 * open))
	for i in 5:
		_puff(base + Vector2((i - 2) * 190, 0), 110, Color(0.66, 0.56, 0.44, 0.5 * _hump(0.0, 0.7)))
	# 金光铺地
	for i in 3:
		_glow("ui/glow", base + Vector2((i - 1) * 190, 170), 520, Color(gold, 0.3 * open), (1 - i) * 0.5, Vector2(0.7, 1.3))
	var crowd := []
	for i in 16:
		var at := 0.42 + _s(i) * 0.26
		var k := _io(at, at + 0.95)
		if k <= 0:
			continue
		var goal := allies[i % allies.size()] + Vector2((_s(i + 30) - 0.5) * 340, (_s(i + 60) - 0.4) * 170)
		var sill := base + Vector2((_s(i + 9) - 0.5) * 150, 8)
		if _up < 0:
			crowd.append([sill.lerp(goal, k), i, minf(k * 14, 1), 0.7 + 0.3 * k])
		else:
			crowd.append([Vector2(size.x * _s(i + 30), base.y + 280 + 160 * _s(i + 60)).lerp(sill, k), i, minf(minf(k * 14, (1 - k) * 6), 1), 1 - 0.3 * k])
	for s in [-1.0, 1.0]:
		crowd.append([Vector2(size.x / 2 + s * lerpf(840, 395, _o(0.16, 1.05)), _mid.y + 80 if _up < 0 else base.y + 190), -1, _k(0.16, 0.3), s])
	crowd.sort_custom(func(a, b): return a[0].y < b[0].y)
	for x in crowd:
		var i: int = x[1]
		if i < 0:
			_prop("map/c_caravan", x[0], 222, Color(1, 0.94, 0.86, x[2]), x[3] > 0, sin(_t * 7) * 0.012 * (1 - _k(0.8, 1.05)))
		elif i % 4 == 0:
			_man(["spear", "bow", "shield", "horse"][i / 4], x[0] + _hop(i, 9, 11), 146 * x[3], [Color(1.25, 1.1, 0.85, x[2]), Color(1.0, 1.15, 1.0, x[2]), Color(1.2, 1.0, 1.0, x[2]), Color(1.05, 1.05, 1.25, x[2])][i / 4], true, -_up)
		else:
			_folk(x[0] + _hop(i, 7, 10), 104 * x[3], i, Color(1.05, 0.98, 0.88, x[2]), -_up)
	# 旧日枷锁：绷紧、震颤、崩断两截
	var snap := 0.8
	var t_ := _art("fx/chain")
	for i in allies.size():
		var c := allies[i] - Vector2(0, 30)
		var z := _k(snap, snap + 0.6)
		var hold := _io(0.08, 0.3)
		var jerk := Vector2(sin(_t * 71 + i), cos(_t * 63)) * 7 * _io(0.5, snap) * (1 - _k(snap, snap + 0.02))
		_shine(c, 240, Color(gold, 0.45 * _io(snap, 1.0)))
		for half in 2:
			var part := Rect2(0, 178, 190, 110) if half == 0 else Rect2(192, 0, 198, 216)
			var s := -1.0 if half == 0 else 1.0
			var e := 1 - pow(1 - z, 2)
			var p := c + jerk + Vector2(s * (76 + 210 * e), (18 if half == 0 else -10) - sin(z * PI) * 150 + z * z * 130)
			draw_set_transform(p, s * e * 2.4 + (0.0 if half == 0 else 0.62 * (1 - e)), Vector2.ONE * lerpf(1.3, 1, hold))
			draw_texture_rect_region(t_, Rect2(-part.size * 0.5, part.size), part, Color(0.95, 0.92, 0.95, hold * (1 - z * z)))
		draw_set_transform(Vector2.ZERO)
		_hit(c, snap + i * 0.03, 270, Color(1, 0.84, 0.5), i * 7)
		_motes(allies[i], _k(snap, 1.6), Color(1, 0.76, 0.36), i * 19, 14)
	_boom("gate", ajar, "open", 0.02, base)
	_boom("walk", 0.52, "charge_foot", 0.0)
	_boom("free", snap, "hit_shield", 0.045)
