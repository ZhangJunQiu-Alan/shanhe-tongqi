class_name Prologue extends Control
## 序章：敌军渡河 → 城破 → 破晓残城 → 曹仁与荀彧禀报 → 接掌城印。画景与前景分层推移，火、烟、箭与震动皆实时演出。

var skipping := false ## 主界面据此名认出它是铺满全屏之物
var _stage: Control
var _line: Label
var _fading: Tween
var _skip: Button
var _shake := 0.0
var _mats := []
var _t := 0.0
var _taken := false
signal _passed

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 58
	var ink := ColorRect.new()
	ink.color = Color("0a0706")
	UI.cover(ink)
	add_child(ink)
	_stage = Control.new()
	UI.cover(_stage)
	add_child(_stage)
	var veil := UI.image(UI.wash([Color(0.03, 0.02, 0.016, 0), Color(0.03, 0.02, 0.016, 0.95)], [0.0, 0.7]))
	UI.cover(veil)
	veil.anchor_top = 0.7
	add_child(veil)
	_line = UI.label("", 42, Color("f0e2c6"), true)
	_line.add_theme_constant_override("line_spacing", 16)
	UI.outline(_line, 10)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_line.anchor_top = 0.84
	_line.offset_left = 80
	_line.offset_right = -80
	add_child(_line)
	_skip = UI.button("跳过", func():
		skipping = true
		_passed.emit())
	_skip.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	_skip.offset_left = -200
	_skip.offset_right = -36
	_skip.offset_top = get_parent().safe_top() + 60
	_skip.offset_bottom = _skip.offset_top + 80
	add_child(_skip)
	_run()

func _process(delta: float) -> void:
	_t += delta
	_mats = _mats.filter(func(m): return is_instance_valid(m))
	for m in _mats:
		m.set_shader_parameter("clock", _t)
	_shake = maxf(_shake - delta * 26, 0)
	_stage.position = Vector2(sin(_t * 71), cos(_t * 57)) * _shake

func _run() -> void:
	for f in [_host, _siege, _dawn, _report]:
		await f.call()
		if skipping or not is_inside_tree():
			break
	if not is_inside_tree():
		return
	if not skipping:
		await _seal()
	if is_inside_tree():
		await _title()

## 等 t 秒，或玩家跳过。
func _rest(t: float) -> void:
	var left := t
	while left > 0 and not skipping and is_inside_tree():
		await get_tree().process_frame
		left -= get_process_delta_time()

func _narrate(id: String, least: float) -> float:
	if _fading != null:
		_fading.kill()
	_line.text = Lines.text(id)
	_line.visible_ratio = 0
	_line.modulate.a = 1
	var long := Lines.say(id)
	create_tween().tween_property(_line, "visible_ratio", 1.0, long * 0.9)
	return maxf(long + 0.7, least)

## 换幕：旧幕隐去，新幕自墨色中现出。
func _shot() -> Control:
	_fading = create_tween()
	_fading.tween_property(_line, "modulate:a", 0.0, 0.25)
	for c in _stage.get_children():
		var t := c.create_tween()
		t.tween_property(c, "modulate:a", 0.0, 0.5)
		t.tween_callback(c.queue_free)
	var s := Control.new()
	UI.cover(s)
	_stage.add_child(s)
	s.modulate.a = 0
	s.create_tween().tween_property(s, "modulate:a", 1.0, 0.8)
	return s

## 一层画：铺满屏高再放大 more 倍，at 为所取横向位置（0 左 1 右）。
func _layer(shot: Control, art: String, more: float, at: float, fiery := false) -> TextureRect:
	var p := UI.image(UI.tex("res://art/opening/" + art))
	var h := maxf(size.y, size.x * 1.5) * more
	p.size = Vector2(h / 1.5, h)
	p.pivot_offset = p.size / 2
	p.position = Vector2(-(p.size.x - size.x) * at, (size.y - h) / 2)
	if fiery:
		p.material = UI.shader("blaze")
		_mats.append(p.material)
	shot.add_child(p)
	return p

func _pan(p: Control, to: Vector2, scale_: float, time: float) -> void:
	var t := p.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(p, "position", p.position + to, time)
	t.tween_property(p, "scale", Vector2.ONE * scale_, time)

## 火星与飞灰。
func _embers(shot: Control, color: Color, amount: int, rise: float) -> void:
	var m := UI.motes(shot, color, amount, rise)
	m.lifetime = 5.0
	m.preprocess = 5.0
	m.scale_amount_max = 0.11
	m.position = Vector2(size.x / 2, size.y * 0.6)

func _host() -> void:
	Sfx.music("bgm_world", 1.0)
	Sfx.ambience("amb_battle", -20.0)
	var s := _shot()
	var bg := _layer(s, "host.jpg", 1.08, 0.72, true)
	var wall := _layer(s, "wall.png", 1.16, 0.35, true)
	wall.position.y -= size.y * 0.075
	_embers(s, Color(1, 0.6, 0.25, 0.5), 30, 70)
	var long := _narrate("host", 6.5)
	_pan(bg, Vector2(size.x * 0.1, 0), 1.1, long + 1.5)
	_pan(wall, Vector2(-size.x * 0.12, 26), 1.2, long + 1.5)
	Sfx.play("march")
	await _rest(long * 0.62)
	if skipping:
		return
	# 火箭升空，扑面而来
	var v := FireRain.new()
	UI.cover(v)
	s.add_child(v)
	Sfx.play("loose")
	await _rest(0.5)
	Sfx.play("loose")
	await _rest(long * 0.38 - 0.1)

func _siege() -> void:
	Sfx.music("bgm_battle", 0.6)
	Sfx.ambience("amb_battle", -7.0)
	var s := _shot()
	var bg := _layer(s, "siege.jpg", 1.06, 0.5, true)
	var fight := _layer(s, "fight.png", 1.14, 0.45)
	fight.position.y -= size.y * 0.03
	_embers(s, Color(1, 0.55, 0.2, 0.85), 110, 330)
	var v := FireRain.new()
	v.fall = true
	UI.cover(v)
	s.add_child(v)
	s.move_child(v, 1)
	_blast()
	var long := _narrate("siege", 5.4)
	_pan(bg, Vector2.ZERO, 1.2, long + 1)
	_pan(fight, Vector2(size.x * 0.05, 30), 1.1, long + 1)
	var left := long
	while left > 0 and not skipping and is_inside_tree():
		Sfx.play(["hit_shield", "hit_spear", "charge_foot", "hit_bow"].pick_random(), 0.08, -6.0)
		_shake = maxf(_shake, randf_range(4, 9))
		if left < long * 0.5 and not s.has_meta("fell"):
			s.set_meta("fell", true)
			_blast()
		var gap := randf_range(0.32, 0.6)
		left -= gap
		await _rest(gap)

func _blast() -> void:
	Sfx.play("burn", 0.02)
	Sfx.play("rout", 0.02, -4.0)
	Sfx.buzz(60)
	_shake = 24
	var f := ColorRect.new()
	f.color = Color(1, 0.62, 0.28, 0.6)
	UI.cover(f)
	add_child(f)
	move_child(f, 2)
	var t := f.create_tween()
	t.tween_property(f, "color:a", 0.0, 0.5)
	t.tween_callback(f.queue_free)

func _dawn() -> void:
	Sfx.music("bgm_city", 2.0)
	Sfx.ambience("")
	var s := _shot()
	var bg := _layer(s, "ruin.jpg", 1.04, 0.5)
	var gate := _layer(s, "gate.png", 1.1, 0.5)
	_embers(s, Color(0.75, 0.72, 0.68, 0.3), 40, 40)
	var long := _narrate("ruin", 6.5)
	_pan(bg, Vector2.ZERO, 1.12, long + 1)
	# 穿过残门走进城里
	var t := gate.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_property(gate, "scale", Vector2.ONE * 1.9, long * 0.8)
	t.tween_property(gate, "modulate:a", 0.0, long * 0.3).set_delay(long * 0.5)
	await _rest(long)

func _report() -> void:
	_line.text = ""
	_skip.hide()
	var lines := ["report1", "report2", "plan"].map(func(k): return {"who": Lines.who(k), "text": Lines.text(k), "say": k})
	await Story.play(self, lines, "opening/ruin")
	if is_inside_tree():
		_skip.show()

## 接印：玩家亲手接过，方成一城之主。
func _seal() -> void:
	var s := _shot()
	var bg := _layer(s, "seal.jpg", 1.02, 0.5)
	_embers(s, Color(1, 0.8, 0.5, 0.35), 24, 40)
	_pan(bg, Vector2.ZERO, 1.1, 12.0)
	_narrate("seal", 0)
	var b := UI.button("接掌城印", func():
		_taken = true
		_passed.emit(), true)
	b.add_theme_font_size_override("font_size", 44)
	b.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	b.offset_left = -190
	b.offset_right = 190
	b.offset_top = -size.y * 0.095
	b.offset_bottom = b.offset_top + 116
	b.modulate.a = 0
	add_child(b)
	b.create_tween().tween_property(b, "modulate:a", 1.0, 0.4).set_delay(1.0)
	var beat := b.create_tween().set_loops()
	beat.tween_property(b, "self_modulate", Color(1.3, 1.2, 1.05), 0.7)
	beat.tween_property(b, "self_modulate", Color.WHITE, 0.7)
	await _passed
	b.queue_free()
	if not _taken or not is_inside_tree():
		return
	Sfx.hush()
	Sfx.play("stamp", 0)
	Sfx.buzz(70)
	_shake = 14
	bg.create_tween().tween_property(bg, "scale", Vector2.ONE * 1.32, 0.9).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	UI.sparks(size * Vector2(0.5, 0.45), Color("f0c878"), 90)
	await get_tree().create_timer(0.7).timeout

## 章名落定，再化入残城。
func _title() -> void:
	Sfx.hush()
	Sfx.ambience("")
	Sfx.music("bgm_city", 1.2)
	_skip.hide()
	_shot().modulate.a = 0
	_line.hide()
	var v := VBoxContainer.new()
	UI.cover(v)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 26)
	add_child(v)
	var name_ := "" if G.player.is_empty() else str(G.player.name)
	var i := 0
	for x in [["第一章", 48, UI.BRONZE], ["重建城池", 120, Color("f3dfae")], ["新任城主  %s" % name_, 36, UI.DIM]]:
		var l := UI.mid(UI.title(x[0], x[1], x[2]))
		l.modulate.a = 0
		v.add_child(l)
		l.create_tween().tween_property(l, "modulate:a", 1.0, 0.5).set_delay(0.25 + i * 0.35)
		i += 1
	await get_tree().create_timer(0.6).timeout
	Sfx.play("level", 0)
	await get_tree().create_timer(2.0).timeout
	var out := create_tween()
	mouse_filter = MOUSE_FILTER_IGNORE
	get_parent().uncover()
	out.tween_property(self, "modulate:a", 0.0, 0.9)
	out.tween_callback(queue_free)

## 火箭如雨：升空时自敌阵抛向城头，落下时斜贯全屏。
class FireRain extends Control:
	var fall := false
	var _shots := []
	var _t := 0.0
	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		for i in (26 if fall else 34):
			var from := Vector2(randf_range(0.1, 1.5), -0.1) if fall else Vector2(randf_range(0.25, 1.0), randf_range(0.42, 0.52))
			var to := Vector2(from.x - randf_range(0.5, 0.7), randf_range(0.45, 0.75)) if fall else Vector2(randf_range(-0.3, 1.3), randf_range(-0.1, 1.15))
			_shots.append([from, to, randf_range(0, 4.0 if fall else 0.9), randf_range(0.6, 0.85) if fall else randf_range(1.2, 1.7)])
	func _process(d: float) -> void:
		_t += d
		queue_redraw()
	func _at(s: Array, k: float) -> Vector2:
		return (s[0].lerp(s[1], k) - Vector2(0, (0.0 if fall else 0.34) * sin(k * PI))) * size
	func _draw() -> void:
		for s in _shots:
			var k: float = (_t - s[2]) / s[3]
			if k <= 0 or k >= 1:
				continue
			var grow := 1.0 if fall else lerpf(0.25, 2.6, k * k) # 迎面飞来，越近越大
			var p := _at(s, k)
			var back := _at(s, maxf(k - 0.05, 0))
			for j in 5:
				var f := j / 5.0
				draw_line(p.lerp(back, f), p.lerp(back, f + 0.2), Color(1.0, 0.62 - f * 0.3, 0.2, 0.85 * (1 - f)), (5.0 - j * 0.8) * grow, true)
			draw_circle(p, 5.5 * grow, Color(1.0, 0.86, 0.5, 0.95), true, -1, true)
			draw_circle(p, 13 * grow, Color(1.0, 0.5, 0.15, 0.24), true, -1, true)
