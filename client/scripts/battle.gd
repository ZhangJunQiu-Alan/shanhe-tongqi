extends Control
## 战报回放。

signal closed
const FX := {"burn": "灼烧", "stun": "眩晕", "silence": "封技", "force": "武力升", "force-": "武力降", "mind": "谋略升", "mind-": "谋略降", "guard": "统率升", "guard-": "统率降", "speed": "速度升", "speed-": "速度降", "morale": "战意升", "morale-": "战意降"}
var report := {}
var rewards := {}
var units := {}
var log_label: Label
var round_label: Label
var speed := 1.0
var skipping := false
var area: Control

func _ready() -> void:
	z_index = 40
	Sfx.play("march")
	Sfx.music("bgm_battle", 0.8)
	tree_exited.connect(func(): Sfx.music("bgm_city"))
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := UI.picture("res://art/scenes/battle.jpg", Vector2.ZERO)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	area = Control.new()
	area.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(area)
	round_label = UI.title("两军列阵", 54)
	round_label.set_anchors_and_offsets_preset(PRESET_CENTER)
	round_label.grow_horizontal = GROW_DIRECTION_BOTH
	round_label.offset_top = -90
	area.add_child(round_label)
	log_label = UI.label("", 32, UI.DIM)
	log_label.set_anchors_and_offsets_preset(PRESET_CENTER)
	log_label.grow_horizontal = GROW_DIRECTION_BOTH
	log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	log_label.offset_top = 10
	area.add_child(log_label)
	var mine := int(report.get("side", 0))
	for s in 2:
		var top: bool = s != mine
		for i in 3:
			_unit(s, i, top)
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	bar.offset_top = -130
	bar.offset_bottom = -30
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(bar)
	var sp: Button
	sp = UI.button("一倍速", func():
		speed = 2.0 if speed == 1.0 else 1.0
		sp.text = "二倍速" if speed == 2.0 else "一倍速")
	bar.add_child(sp)
	bar.add_child(UI.button("跳过", func(): skipping = true))
	_play()

func _unit(s: int, i: int, top: bool) -> void:
	var d: Dictionary = report.sides[s][i]
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(300, 0)
	v.add_theme_constant_override("separation", 4)
	area.add_child(v)
	var slot: int = [1, 0, 2][i]
	v.anchor_left = 0.5
	v.anchor_right = 0.5
	v.offset_left = -500 + slot * 350
	v.offset_right = v.offset_left + 300
	var anchor := 0.09 if top else 0.6
	v.anchor_top = anchor
	v.anchor_bottom = anchor
	if i == 0:
		v.offset_top = 40 if top else -40
	var f := UI.hero_card(d.heroId, Vector2(300, 380))
	v.add_child(f)
	var c := G.get_cfg("heroes", d.heroId)
	var hp := UI.bar(d.troops, d.troops, 20)
	hp.add_theme_stylebox_override("fill", UI.fill("green" if not top else "red"))
	v.add_child(hp)
	var morale := UI.bar(30 if i == 0 else 0, 100, 10)
	v.add_child(morale)
	var n := UI.label(str(int(d.troops)), 26, UI.DIM)
	v.add_child(n)
	units["%d-%d" % [s, i]] = {"node": v, "hp": hp, "morale": morale, "count": n, "name": c.name, "face": f, "top": top, "hero": d.heroId}

func _wait(t: float) -> void:
	var left := t / speed
	while left > 0 and not skipping and is_inside_tree():
		await get_tree().process_frame
		left -= get_process_delta_time()

func _float(u: Dictionary, text: String, color: Color, big: bool) -> void:
	var l := UI.title(text, 62 if big else 46, color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 12)
	area.add_child(l)
	l.position = u.node.position + Vector2(80, 130)
	var t := l.create_tween()
	t.tween_property(l, "position:y", l.position.y - 110, 0.75 / speed)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.75 / speed).set_ease(Tween.EASE_IN)
	t.tween_callback(l.queue_free)

## 战法特写：墨带横贯，武将探身，战法名压在墨上。
func _cut_in(u: Dictionary, text: String) -> void:
	var c := Control.new()
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.clip_contents = true
	c.size = Vector2(size.x, 340)
	c.position = Vector2(0, size.y * 0.5 - 190)
	add_child(c)
	var ink := UI.picture("res://art/ui/ink.png", Vector2.ZERO)
	ink.stretch_mode = TextureRect.STRETCH_SCALE
	ink.size = Vector2(size.x * 1.2, 340)
	c.add_child(ink)
	var pic := TextureRect.new()
	var side := -1.0 if u.top else 1.0
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.size = Vector2(520, 340)
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.texture = UI.tex("res://art/heroes/%s.jpg" % u.hero)
	var soft := ShaderMaterial.new()
	soft.shader = preload("res://shaders/feather.gdshader")
	pic.material = soft
	c.add_child(pic)
	var l := UI.title(text, 84, Color("f3dfae"))
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02))
	l.add_theme_constant_override("outline_size", 14)
	c.add_child(l)
	l.position.y = 118
	Sfx.play("draw", 0.02)
	round_label.modulate.a = 0
	log_label.modulate.a = 0
	var home := 20.0 if side > 0 else size.x - 540
	var tx := 540.0 if side > 0 else 60.0
	var k := 1.0 / speed
	var t := c.create_tween().set_parallel().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	t.tween_property(ink, "position:x", -size.x * 0.1, 0.2 * k).from(-size.x * 1.3 * side)
	t.tween_property(pic, "position:x", home, 0.3 * k).from(home - 420 * side)
	t.tween_property(l, "position:x", tx, 0.3 * k).from(tx + 360 * side)
	await _wait(0.72)
	if not is_inside_tree():
		return
	round_label.modulate.a = 1
	log_label.modulate.a = 1
	var o := c.create_tween()
	o.tween_property(c, "modulate:a", 0.0, 0.12 * k)
	o.tween_callback(c.queue_free)

## 兵刃破空：一道收束的刃光，受击者后仰泛白，火星迸散。
func _slash(u: Dictionary, big: bool, fire: bool) -> void:
	var at: Vector2 = u.node.position + Vector2(150, 190)
	var n: Control = u.face
	n.modulate = Color(2.2, 1.9, 1.6)
	n.create_tween().tween_property(n, "modulate", Color.WHITE, 0.28 / speed)
	n.pivot_offset = n.size / 2
	n.rotation = randf_range(0.03, 0.06) * (1 if u.top else -1)
	n.create_tween().tween_property(n, "rotation", 0.0, 0.35 / speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	UI.sparks(area.position + at, Color("ff8a3c") if fire else Color("f0c07a"), 34 if big else 14)
	if fire:
		return
	for i in 3 if big else 1:
		var line := Line2D.new()
		var ang := randf_range(-0.9, -0.5) + i * 0.75
		var dir := Vector2.from_angle(ang) * (260 if big else 190)
		var bend := dir.orthogonal() * 0.16
		for j in 13:
			var f := j / 12.0
			line.add_point(at + dir * (f * 2 - 1) + bend * (1 - pow(f * 2 - 1, 2)))
		var curve := Curve.new()
		curve.add_point(Vector2(0, 0))
		curve.add_point(Vector2(0.6, 1))
		curve.add_point(Vector2(1, 0))
		line.width_curve = curve
		line.width = 30 if big else 18
		line.default_color = Color(1, 0.93, 0.78, 0.95)
		area.add_child(line)
		var t := line.create_tween()
		t.tween_interval(i * 0.05 / speed)
		t.tween_property(line, "width", 0.0, 0.24 / speed).set_ease(Tween.EASE_IN)
		t.tween_callback(line.queue_free)

func _aura(u: Dictionary, color: Color) -> void:
	var g := UI.picture("res://art/ui/glow.png", Vector2.ZERO)
	g.stretch_mode = TextureRect.STRETCH_SCALE
	g.size = Vector2(460, 560)
	g.position = u.node.position + Vector2(-80, -90)
	g.modulate = Color(color, 0)
	area.add_child(g)
	area.move_child(g, 0)
	var t := g.create_tween()
	t.tween_property(g, "modulate:a", 0.8, 0.15 / speed)
	t.tween_property(g, "modulate:a", 0.0, 0.5 / speed)
	t.tween_callback(g.queue_free)

## 战法落下时镜头一震。
func _shake() -> void:
	var t := area.create_tween()
	for i in 5:
		t.tween_property(area, "position", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (16 - i * 3), 0.035)
	t.tween_property(area, "position", Vector2.ZERO, 0.05)

func _tag(u: Dictionary, text: String) -> void:
	var l := UI.label(text, 28, Color("d9c48f"))
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 10)
	area.add_child(l)
	l.position = u.node.position + Vector2(20, 280)
	var t := l.create_tween()
	t.tween_interval(0.7 / speed)
	t.tween_property(l, "modulate:a", 0.0, 0.3 / speed)
	t.tween_callback(l.queue_free)

func _play() -> void:
	await _wait(0.8)
	for i in report.rounds.size():
		round_label.text = "第 %d 回合" % (i + 1)
		await _wait(0.35)
		for a in report.rounds[i].actions:
			if not is_inside_tree():
				return
			var u: Dictionary = units[a.actor]
			var skill: bool = a.type == "tactic"
			match a.type:
				"tactic": log_label.text = "%s 发动「%s」" % [u.name, G.get_cfg("tactics", a.tacticId).name]
				"burn": log_label.text = "%s 受灼烧所困" % u.name
				"stunned": log_label.text = "%s 军心震动，未能行动" % u.name
				_: log_label.text = "%s 进击" % u.name
			if skill and not skipping:
				await _cut_in(u, G.get_cfg("tactics", a.tacticId).name)
			log_label.add_theme_color_override("font_color", UI.BRONZE if skill else UI.DIM)
			if not skipping and a.type in ["tactic", "normal"]:
				var n: Control = u.node
				var y := n.position.y
				var tw := n.create_tween()
				tw.tween_property(n, "position:y", y + (46 if u.top else -46), 0.12 / speed)
				tw.tween_property(n, "position:y", y, 0.16 / speed)
				if skill:
					u.face.modulate = Color(1.5, 1.3, 1.0)
					u.face.create_tween().tween_property(u.face, "modulate", Color.WHITE, 0.6 / speed)
			await _wait(0.16)
			if not skipping:
				Sfx.play("skill" if skill else "hit", 0.08)
				if skill:
					Sfx.buzz(30)
					_shake()
			for t in a.targets:
				var x: Dictionary = units[t.id]
				x.hp.value = t.troopsLeft
				x.count.text = str(int(t.troopsLeft))
				if int(t.troopsLeft) == 0:
					x.node.modulate = Color(0.4, 0.4, 0.4)
				x.morale.value = t.morale
				if skipping:
					continue
				if int(t.damage) > 0:
					_slash(x, skill, a.type == "burn")
				if int(t.heal) > 0 or int(t.shield) > 0:
					_aura(x, Color("a9c37e") if int(t.heal) > 0 else Color("8fb0c4"))
				if int(t.damage) > 0:
					_float(x, "-%d" % int(t.damage), Color("e08a62"), skill)
				if int(t.heal) > 0:
					_float(x, "+%d" % int(t.heal), Color("a9c37e"), skill)
				var words := PackedStringArray()
				if int(t.shield) != 0:
					words.append("护盾 +%d" % int(t.shield) if int(t.shield) > 0 else "抵挡 %d" % -int(t.shield))
				for f in t.fx:
					if FX.has(f):
						words.append(FX[f])
				if words.size():
					_tag(x, "  ".join(words))
			u.morale.value = a.moraleAfter
			await _wait(0.55 if skill else 0.36)
	_result()

func _result() -> void:
	if not is_inside_tree():
		return
	var mine := int(report.get("side", 0))
	var r: String = report.result
	if mine == 1 and r != "draw":
		r = "loss" if r == "win" else "win"
	Sfx.play("win" if r == "win" else "lose", 0)
	round_label.visible = false
	log_label.visible = false
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(shade)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.skin("panel", 50))
	p.anchor_left = 0.08
	p.anchor_right = 0.92
	p.anchor_top = 0.5
	p.anchor_bottom = 0.5
	p.grow_vertical = GROW_DIRECTION_BOTH
	shade.add_child(p)
	var v := UI.col(p, 22)
	var t := UI.title({"win": "大捷", "loss": "败退", "draw": "胜负未分"}[r], 92, UI.BRONZE if r == "win" else UI.DIM)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var dead := 0
	var hurt := 0
	for x in report.losses:
		if x.id.begins_with(str(mine)):
			dead += int(x.dead)
			hurt += int(x.wounded)
	v.add_child(UI.label("我军阵亡 %d，伤兵 %d（可在医馆治疗）" % [dead, hurt], 30, UI.DIM, true))
	if rewards.size():
		v.add_child(UI.label("缴获", 30, UI.BRONZE))
		v.add_child(UI.amounts(rewards))
	if r != "win":
		v.add_child(UI.label("可尝试：提升武将等级、调整兵种克制（盾克弓，弓克枪，枪克骑，骑克盾）、征补兵员。", 28, UI.DIM, true))
	v.add_child(UI.button("返回", func():
		closed.emit()
		queue_free(), true))
