class_name Show extends Control
## 引弓、特写、海报、群龙诸演出的共同底子：一块着色画面、随时可略过的等待、参数渐变与抖动。

var speed := 1.0
var rush := false ## 点按略过：余下的渐变与等待一律免去
var _mat := ShaderMaterial.new()
var _clock := 0.0

static func rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

func _drive(what: String, a: float, b: float, t: float, trans := Tween.TRANS_QUART, ease_ := Tween.EASE_OUT, m := _mat) -> void:
	m.set_shader_parameter(what, b if rush else a)
	if not rush:
		create_tween().tween_method(func(v): m.set_shader_parameter(what, b if rush else v), a, b, t / speed).set_trans(trans).set_ease(ease_)

func _pause(t: float) -> void:
	var left := t / speed
	while left > 0 and not rush and is_inside_tree():
		await get_tree().process_frame
		left -= get_process_delta_time()

func _jolt(amount: float, times := 4, step := 0.028, fade := 0.22) -> void:
	if rush:
		return
	var t := create_tween()
	for i in times:
		t.tween_property(self, "position", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * amount * (1 - i * fade), step)
	t.tween_property(self, "position", Vector2.ZERO, 0.03)

## 铺满全屏、照 _mat 着色的画面。
func _sheet() -> ColorRect:
	var s := ColorRect.new()
	UI.cover(s)
	s.material = _mat
	add_child(s)
	return s

func _layer_of(parent: Node) -> Control:
	var c := Control.new()
	UI.cover(c)
	parent.add_child(c)
	return c

## 沿线铺开的带子：v 为两侧交替的顶点。
static func ribbon(on: Control, v: PackedVector2Array, col: PackedColorArray, uv: PackedVector2Array, look: Texture2D) -> void:
	var idx := PackedInt32Array()
	for b in range(2, v.size(), 2):
		idx.append_array([b - 2, b - 1, b, b, b - 1, b + 1])
	RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(), idx, v, col, uv, PackedInt32Array(), PackedFloat32Array(), look.get_rid())
