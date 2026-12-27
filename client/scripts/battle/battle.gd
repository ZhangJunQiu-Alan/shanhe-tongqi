extends Control
## 战报回放。

signal closed
const FX := {"burn": "灼烧", "stun": "眩晕", "silence": "封技", "force": "武力升", "force-": "武力降", "mind": "谋略升", "mind-": "谋略降", "guard": "统率升", "guard-": "统率降", "speed": "速度升", "speed-": "速度降", "morale": "战意升", "morale-": "战意降", "poison": "中毒", "bleed": "流血", "disarm": "缴械", "taunt": "嘲讽", "dodge": "身法", "reduce": "受伤减", "vulner": "破绽", "amp": "增伤", "amp-": "减伤", "regen": "休养", "thorns": "反刺", "combo": "连击", "immune": "不受控", "cleanse": "解厄", "dispel": "驱散", "steal": "夺志", "evade": "闪避", "resist": "未受控", "break": "断势"}
var report := {}
var drill := false
var finish := Callable()
var rewards := {}
var units := {}
var log_label: Label
var _ink: TextureRect ## 回合与战况的墨底
var _tools: HBoxContainer
var round_label: Label
var speed := 1.0
var skipping := false
## 战场：地面、士卒与演出，随镜头推拉；武将牌与数字在其上的 hud，不动
var area: Control
var hud: Control
var field: Control
var army: Army
var mid := 0.0
var _zoom := 1.0
var _look := Vector2.ZERO
var _goal := 1.0
var _goal_at := Vector2.ZERO
var _pull := 3.0 ## 镜头跟随的快慢
var _kick := 0.0
var _kick_at := Vector2.ZERO
var _sway := 0.0
var more := []
static var _seen := {} ## 今日已演过全幅特写的武将
var _cut: CutIn

func _ready() -> void:
	z_index = 40
	Sfx.play("march")
	Sfx.music("bgm_battle", 0.8)
	Sfx.ambience("amb_battle")
	tree_exited.connect(func():
		Engine.time_scale = 1.0
		Sfx.music("bgm_city")
		Sfx.ambience(""))
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var place := "res://art/scenes/f_%s.jpg" % report.get("ground", "plain")
	var bg := UI.picture(place if ResourceLoader.exists(place) else "res://art/scenes/battle.jpg", Vector2.ZERO)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.modulate = Color(0.9, 0.88, 0.88)
	area = Control.new()
	area.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(area)
	area.add_child(bg)
	hud = Control.new()
	UI.cover(hud)
	add_child(hud)
	size = get_parent().size
	field = Control.new()
	UI.cover(field)
	area.add_child(field)
	var inset: Vector2 = get_parent().insets() if get_parent().has_method("insets") else Vector2.ZERO
	army = Army.new()
	army.ground = report.get("ground", "plain")
	army.top = inset.x + 440
	army.bottom = size.y - 610
	army.wide = size.x
	mid = (army.top + army.bottom) / 2 + 14
	army.mid = mid
	field.add_child(army)
	_look = size / 2
	_goal_at = _look
	UI.motes(area, Color(0.8, 0.6, 0.4, 0.35), 26, 60)
	# 回合与战况收在武将牌与按钮之间，让出战场
	_ink = CutIn.ink()
	_ink.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_ink.offset_top = -232
	_ink.offset_bottom = -166
	hud.add_child(_ink)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 26)
	line.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	line.offset_top = -232
	line.offset_bottom = -166
	hud.add_child(line)
	round_label = UI.title("两军列阵", 38)
	UI.outline(round_label, 10, Color(0.05, 0.03, 0.02, 0.9))
	line.add_child(round_label)
	log_label = UI.label("", 32, UI.DIM)
	UI.outline(log_label, 10, Color(0.05, 0.03, 0.02, 0.9))
	line.add_child(log_label)
	var mine := int(report.get("side", 0))
	for s in 2:
		var top: bool = s != mine
		for i in 3:
			_unit(s, i, top)
	_omens(mine)
	_warm()
	_tools = HBoxContainer.new()
	_tools.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_tools.offset_top = -156
	_tools.offset_bottom = -48
	_tools.alignment = BoxContainer.ALIGNMENT_CENTER
	_tools.add_theme_constant_override("separation", 28)
	add_child(_tools)
	var sp: Button
	speed = Sfx.pace
	var names := {1.0: "一倍速", 2.0: "二倍速", 4.0: "四倍速"}
	sp = UI.button(names[speed], func():
		speed = {1.0: 2.0, 2.0: 4.0, 4.0: 1.0}[speed]
		Sfx.pace = speed
		Sfx.save()
		sp.text = names[speed])
	_tools.add_child(sp)
	_tools.add_child(UI.button("跳过", func():
		skipping = true
		if is_instance_valid(_cut):
			_cut.rush = true))
	for b in _tools.get_children():
		b.custom_minimum_size = Vector2(230, 108)
	_play()

## 列阵时先把特写要用的图、声、着色器备好，免得头一回出招时卡顿。
func _warm() -> void:
	var paths := []
	for u in units.values():
		paths.append("res://art/masks/%s.png" % u.hero)
		paths.append("res://art/battle/%s_back_act.png" % Crest.kin(u.troop))
	for p in paths:
		UI.tex(p)
	for id in ["cut_in", "cut_slash", "stamp", "skill_force", "skill_mind", "skill_heal"]:
		Sfx.ready_up(id)
	for path in ["res://shaders/cut_in.gdshader", "res://shaders/crescent.gdshader"]:
		var r := ColorRect.new()
		var m := ShaderMaterial.new()
		m.shader = load(path)
		if path.contains("cut_in"):
			m.set_shader_parameter("grain", CutIn.grain())
		r.material = m
		r.size = Vector2(2, 2)
		r.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(r)
		r.create_tween().tween_callback(r.queue_free).set_delay(0.6)

## 武将立于阵后，士卒列于阵前。
func _unit(s: int, i: int, top: bool) -> void:
	var d: Dictionary = report.sides[s][i]
	var x: float = size.x / 2 + [0, -348, 348][i]
	var inset: Vector2 = get_parent().insets() if get_parent().has_method("insets") else Vector2.ZERO
	var card_y: float = inset.x + 28 if top else size.y - 236 - 372
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(236, 0)
	v.add_theme_constant_override("separation", 3)
	v.position = Vector2(x - 118, card_y)
	hud.add_child(v)
	var f := UI.hero_card(d.heroId, Vector2(236, 288))
	v.add_child(f)
	var c := G.get_cfg("heroes", d.heroId)
	var hp := UI.bar(d.troops, d.troops, 30)
	hp.add_theme_stylebox_override("fill", UI.fill("gold" if not top else "blue"))
	v.add_child(hp)
	var morale := UI.bar(30 if i == 0 else 0, 100, 10)
	v.add_child(morale)
	var arm: String = d.get("troop", c.troop)
	var n := UI.label("%s %d" % [G.get_cfg("troops", arm).name, int(d.troops)], 28, UI.TEXT)
	UI.outline(n, 8)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(n)
	var q := Squad.new()
	q.troop = arm
	q.foe = top
	q.rank = int(d.get("rank", 1))
	var deep := (army.bottom - army.top) * 0.235
	q.home = Vector2(x, mid + (-deep if top else deep))
	q.position = q.home
	field.add_child(q)
	army.join(q)
	units["%d-%d" % [s, i]] = {"node": v, "hp": hp, "morale": morale, "count": n, "name": c.name, "face": f, "top": top, "hero": d.heroId, "squad": q, "home": q.home, "full": float(d.troops), "troop": arm, "cast": false, "dealt": 0, "lost": 0, "healed": 0}

## 地利：开场在各自一侧以小字题出。
func _omens(mine: int) -> void:
	for s in 2:
		var row := 0
		for x in report.get("terrain", []):
			if int(x.side) != s:
				continue
			var l := UI.label(x.text, 34, Color("f0c9a0") if s == mine else Color("b9d2ea"))
			UI.outline(l, 12, Color(0.05, 0.03, 0.02, 0.95))
			hud.add_child(l)
			l.reset_size()
			l.position = Vector2(size.x / 2 - l.size.x / 2, mid + (16 + row * 46 if s == mine else -66 - row * 46))
			row += 1
			var t := l.create_tween()
			t.tween_property(l, "modulate:a", 1.0, 0.3 / speed).from(0.0)
			_fade(l, t, 1.3)

## 战场上的一点，此刻在屏上何处。
func _on(at: Vector2) -> Vector2:
	return area.position + at * area.scale

## 镜头缓缓移向一处；near 为倍数，pull 愈大愈快。
func _frame(at: Vector2, near: float, pull := 3.0) -> void:
	_goal_at = at
	_goal = near
	_pull = pull

## 人愈战愈少，镜头愈战愈近。
func _near() -> float:
	var left := 0.0
	var most := 0.0
	for u in units.values():
		left += u.hp.value
		most += u.full
	return lerpf(1.36, 1.1, left / maxf(most, 1))

func _process(d: float) -> void:
	army.speed = speed
	var k := 1.0 - exp(-d * _pull * speed)
	_zoom = lerpf(_zoom, _goal, k)
	_look = _look.lerp(_goal_at, k)
	_kick *= exp(-d * 8.0 * speed)
	_sway += d
	var z := _zoom + _kick
	var at := _look.lerp(_kick_at, clampf(_kick * 5, 0, 0.5)) + Vector2(sin(_sway * 0.5) * 8, sin(_sway * 0.37) * 6)
	at += Vector2(sin(_sway * 91), cos(_sway * 77)) * _kick * 90
	area.scale = Vector2.ONE * z
	area.position = (size / 2 - at * z).clamp(size * (1 - z), Vector2.ZERO)

## 掉血处留一段白痕，稍停再收尽。
func _trail(hp: ProgressBar, left: float) -> void:
	var lost := hp.value - left
	if lost <= 0:
		return
	var w := hp.size.x - 6
	var g := ColorRect.new()
	g.color = Color(1, 0.96, 0.88, 0.9)
	g.mouse_filter = MOUSE_FILTER_IGNORE
	g.position = Vector2(3 + w * left / hp.max_value, 5)
	g.size = Vector2(w * lost / hp.max_value, hp.size.y - 10)
	hp.add_child(g)
	var t := g.create_tween()
	t.tween_interval(0.22 / speed)
	t.tween_property(g, "size:x", 0.0, 0.3 / speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(g.queue_free)

func _wait(t: float) -> void:
	var left := t / speed
	while left > 0 and not skipping and is_inside_tree():
		await get_tree().process_frame
		left -= get_process_delta_time()

## 伤害数字：毛笔字猛然放大再收住，随后飘散。
func _float(u: Dictionary, text: String, color: Color, big: bool) -> void:
	var l := UI.title(text, 104 if big else 66, color)
	l.add_theme_font_override("font", UI.brush_font)
	UI.outline(l, 20 if big else 14, Color(0.07, 0.025, 0.015))
	hud.add_child(l)
	l.reset_size()
	l.pivot_offset = l.size / 2
	l.position = _on(u.home + Vector2(randf_range(-24, 24), -30 if u.top else -90)).clamp(Vector2(110, army.top + 60), Vector2(size.x - 110, army.bottom - 60)) - l.size / 2
	l.scale = Vector2(2.1, 2.1) if big else Vector2(1.5, 1.5)
	var t := l.create_tween()
	t.tween_property(l, "scale", Vector2.ONE, 0.13 / speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.22 / speed)
	t.tween_property(l, "position:y", l.position.y - 90, 0.5 / speed)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.5 / speed).set_ease(Tween.EASE_IN)
	t.tween_callback(l.queue_free)

## 战法特写：首次出手全屏，再次为斜幅短版。
func _cut_in(u: Dictionary, tactic: Dictionary) -> void:
	var c := CutIn.new()
	c.hero = u.hero
	c.title = tactic.name
	c.kind = tactic.get("kind", "force")
	c.troop = Crest.kin(u.troop)
	c.foe = u.top
	var day: String = str(G.player.get("day", 0)) + u.hero
	c.full = not u.cast and Sfx.show < 2 and (Sfx.show == 0 or not _seen.has(day))
	_seen[day] = true
	c.speed = speed
	u.cast = true
	c.words = Voice.text(u.hero, "cast" if c.full else "again")
	add_child(c)
	if speed <= 2.0:
		Voice.say(u.hero, "cast" if c.full else "again")
	_cut = c
	await c.run()

## 兵刃破空：一道收束的刃光，受击者后仰泛白，火星迸散。
func _slash(u: Dictionary, big: bool, fire: bool, bow := false) -> void:
	var at: Vector2 = u.home + Vector2(0, -30)
	u.squad.hit(big)
	UI.sparks(_on(at), Color("ff8a3c") if fire else Color("f0c07a"), 34 if big else 14)
	if big:
		_ring(u)
	if fire or bow:
		return
	for i in 3 if big else 1:
		var arc := ColorRect.new()
		var m := UI.shader("crescent")
		arc.material = m
		arc.mouse_filter = MOUSE_FILTER_IGNORE
		arc.size = Vector2(760, 620) if big else Vector2(430, 350)
		arc.pivot_offset = arc.size / 2
		arc.position = at - arc.size / 2
		arc.rotation = [-0.45, 0.6, 3.0][i] + randf_range(-0.2, 0.2) + (PI if u.top else 0.0)
		area.add_child(arc)
		var t := arc.create_tween()
		t.tween_interval(i * 0.07 / speed)
		t.tween_method(func(v): m.set_shader_parameter("progress", v), 0.0, 1.0, (0.34 if big else 0.24) / speed).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		t.tween_callback(arc.queue_free)

## 地面震开的尘环。
func _ring(u: Dictionary) -> void:
	var r := Control.new()
	r.mouse_filter = MOUSE_FILTER_IGNORE
	r.position = u.home
	r.modulate = Color(0.9, 0.74, 0.5, 0.8)
	r.scale = Vector2(0.2, 0.09)
	r.draw.connect(func():
		for i in 6:
			r.draw_arc(Vector2.ZERO, 300 - i * 9, 0, TAU, 64, Color(1, 1, 1, 0.5 - i * 0.08), 16))
	field.add_child(r)
	var t := r.create_tween().set_parallel()
	t.tween_property(r, "scale", Vector2(1.25, 0.5), 0.45 / speed).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	t.tween_property(r, "modulate:a", 0.0, 0.45 / speed)
	t.chain().tween_callback(r.queue_free)

func _aura(u: Dictionary, color: Color) -> void:
	var g := UI.picture("res://art/ui/glow.png", Vector2.ZERO)
	g.stretch_mode = TextureRect.STRETCH_SCALE
	g.size = Vector2(460, 560)
	g.position = u.home - Vector2(230, 300)
	g.modulate = Color(color, 0)
	area.add_child(g)
	area.move_child(g, 1)
	var t := g.create_tween()
	t.tween_property(g, "modulate:a", 0.8, 0.15 / speed)
	t.tween_property(g, "modulate:a", 0.0, 0.5 / speed)
	t.tween_callback(g.queue_free)

## 落招一震：镜头朝受击处一推，再收回。
func _punch(at: Vector2, amount: float) -> void:
	_kick_at = at
	_kick = maxf(_kick, amount)

## 顿帧：落招的一瞬时光一滞，力道才吃得住。
func _stall(t: float) -> void:
	if speed > 2.0 or Engine.time_scale < 1.0:
		return
	Engine.time_scale = 0.06
	get_tree().create_timer(t / speed, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)

## 合势：己方战法接连而出，题字报数。
func _chain(u: Dictionary, n: int) -> void:
	var l := UI.title("合势 +%d%%" % (n * int(G.cfg.rules.chainBonus)), 74, Color("f0cf8c"))
	UI.outline(l, 22, Color(0.3, 0.07, 0.03))
	l.z_index = 8
	add_child(l)
	l.reset_size()
	l.pivot_offset = l.size / 2
	l.position = Vector2(size.x / 2 - l.size.x / 2, size.y * (0.4 if u.top else 0.6))
	var t := l.create_tween()
	t.tween_property(l, "scale", Vector2.ONE, 0.16 / speed).from(Vector2.ONE * 2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_fade(l, t, 0.7)

## 非主动战法：阵前竖起题字，不打断战局。
func _shout(u: Dictionary, text: String) -> void:
	var l := UI.title(text, 58, Color("f0ddb2"))
	UI.outline(l, 18, Color(0.24, 0.08, 0.04))
	hud.add_child(l)
	l.reset_size()
	l.position = _on(u.home + Vector2(0, 60 if u.top else -190)) - Vector2(l.size.x / 2, 0)
	l.position.x = clampf(l.position.x, 10, size.x - l.size.x - 10)
	var t := l.create_tween()
	t.tween_property(l, "modulate:a", 1.0, 0.12 / speed).from(0.0)
	_fade(l, t, 0.6)

## 题字停留片刻，淡去。
func _fade(l: Control, t: Tween, hold: float) -> void:
	t.tween_interval(hold / speed)
	t.tween_property(l, "modulate:a", 0.0, 0.3 / speed)
	t.tween_callback(l.queue_free)

func _tag(u: Dictionary, text: String) -> void:
	var l := UI.label(text, 28, Color("d9c48f"))
	UI.outline(l, 10, Color.BLACK)
	hud.add_child(l)
	l.position = _on(u.home + Vector2(-110, 50)).clamp(Vector2(10, army.top), Vector2(size.x - 260, army.bottom - 50))
	_fade(l, l.create_tween(), 0.7)

## 火攻：目标阵中腾起烈焰与浓烟。
func _blaze(u: Dictionary, big: bool) -> void:
	for i in 5 if big else 2:
		var f := UI.picture("res://art/map/%s.png" % ("smoke" if i == 4 else "fire"), Vector2.ZERO)
		f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		f.size = Vector2(150, 150) * randf_range(0.8, 1.25)
		f.position = u.home + Vector2(randf_range(-130, 130), randf_range(-60, 40)) - f.size * Vector2(0.5, 0.8)
		f.pivot_offset = f.size * Vector2(0.5, 1)
		f.scale = Vector2.ZERO
		field.add_child(f)
		var t := f.create_tween()
		t.tween_interval(i * 0.05 / speed)
		t.tween_property(f, "scale", Vector2.ONE, 0.16 / speed).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(f, "scale", Vector2(0.9, 1.15), 0.3 / speed)
		t.parallel().tween_property(f, "modulate:a", 0.0, 0.5 / speed).set_delay(0.1 / speed)
		t.tween_callback(f.queue_free)

## 专属演出须有纵深：矮屏上两军相距过近，演出仍按足够的间隔铺开。
func _stage(u: Dictionary) -> Vector2:
	return Vector2(u.home.x, mid + maxf(absf(u.home.y - mid), 290) * (-1 if u.top else 1))

## 出手：骑步冲阵，弓手抛射，谋士纵火。返回时恰好交锋。
func _advance(u: Dictionary, foes: Array, skill: bool, kind: String, tactic := "", allies := []) -> void:
	var q: Squad = u.squad
	if skill and Signature.has(tactic) and (foes.size() or (kind == "heal" and allies.size())):
		var g := Signature.new()
		g.tactic = tactic
		g.from = _stage(u)
		g.foes.assign(foes.map(_stage))
		g.allies.assign(allies.map(_stage))
		g.top = u.top
		g.speed = speed
		g.shake = _punch
		q.acting = true
		# 铺在士卒之上、武将牌之下
		area.add_child(g)
		area.move_child(g, field.get_index() + 1)
		# 士卒暂隐一层，让演出的兵马清楚
		army.create_tween().tween_property(army, "modulate:a", 0.5, 0.12 / speed)
		# 高倍速下一卡顿，演出或已自行撤去：不可等在它自己的协程上，否则战局永远停住
		while is_instance_valid(g) and g._t < Signature.BEAT[tactic] and not skipping and is_inside_tree():
			await get_tree().process_frame
		if not is_inside_tree():
			return
		army.create_tween().tween_property(army, "modulate:a", 1.0, 0.25 / speed)
		q.acting = false
		return
	if foes.is_empty() or kind == "heal":
		return
	var goal := Vector2.ZERO
	for x in foes:
		goal += x.home
	goal /= foes.size()
	if kind == "mind" and skill:
		Sfx.play("loose", 0.06)
		for x in foes:
			var v := _volley(u.home, x.home)
			v.fire = true
		await _wait(0.5)
		for x in foes:
			_blaze(x, true)
		return
	if q.far:
		q.acting = true
		await _wait(0.16)
		for i in 3 if skill else 1:
			q.loose()
			for x in foes:
				_volley(u.home, x.home, q.engine)
			Sfx.play("loose", 0.06)
			await _wait(0.12 if skill else 0.0)
		await _wait(0.4 if skill else 0.5)
		q.acting = false
		return
	q.acting = true
	Sfx.play("charge_horse" if q.rider else "charge_foot", 0.06, -3.0)
	# 前排直撞入受击者的前阵
	var dir := 1.0 if u.top else -1.0
	var stop: Vector2 = Vector2(goal.x, goal.y - dir * (army.reach(q) - 30))
	var run: float = {"horse": 0.4, "shield": 0.54}.get(u.troop, 0.46)
	q.go(stop, run / speed, Tween.TRANS_QUAD, Tween.EASE_IN)
	await _wait(run)
	if not is_instance_valid(q) or skipping:
		return
	q.clash = true
	# 骑兵势头不收，直贯敌阵
	if u.troop == "horse":
		q.go(stop + Vector2(0, dir * 130), 0.42 / speed, Tween.TRANS_QUAD, Tween.EASE_OUT)
	elif u.troop == "shield":
		q.go(stop + Vector2(0, dir * 60), 0.5 / speed, Tween.TRANS_SINE, Tween.EASE_OUT)
	await _wait(0.16)

func _volley(a: Vector2, b: Vector2, stone := false) -> Volley:
	var v := Volley.new()
	v.stone = stone
	if stone:
		v.many = 5
	v.from = a - Vector2(0, 60)
	v.to = b
	v.time = 0.5 / speed
	v.army = army
	field.add_child(v)
	return v

func _retreat(u: Dictionary) -> void:
	var q: Squad = u.squad
	if not q.acting:
		return
	q.clash = false
	q.turned = u.troop == "horse" and q.position.distance_to(u.home) > 120
	q.go(u.home, (0.5 if u.troop == "horse" else 0.62) / speed).tween_callback(func():
		q.acting = false
		q.turned = false)

## 开场：远景中两军相向推进，镜头随之推近，前锋接战。
func _open() -> void:
	for u in units.values():
		var q: Squad = u.squad
		q.position = u.home + Vector2(0, -330 if u.top else 330)
		for line in q.files:
			for m in line:
				m.y += q.position.y - u.home.y
		q.go(u.home, 1.7 / speed, Tween.TRANS_SINE, Tween.EASE_IN)
	Sfx.play("charge_foot", 0.04, -6.0)
	_frame(Vector2(size.x / 2, mid), 1.1, 1.1)
	await _wait(1.72)
	if not is_inside_tree():
		return
	army.engaged = true
	if skipping:
		return
	Sfx.play("hit_shield", 0.05, -3.0)
	_punch(Vector2(size.x / 2, mid), 0.035)
	for i in 26:
		army.puff(randf_range(20, size.x - 20), mid + randf_range(-40, 60), 46, randf_range(-60, 60), -20)
	await _wait(0.35)

## 新一回合：战线上一题，随即隐去。
func _herald(text: String) -> void:
	var back := CutIn.ink()
	back.size = Vector2(760, 110)
	back.position = Vector2(size.x / 2 - 380, mid - 70)
	hud.add_child(back)
	var l := UI.title(text, 60)
	UI.outline(l, 14, Color(0.05, 0.03, 0.02, 0.9))
	l.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	back.add_child(l)
	var t := back.create_tween()
	t.tween_property(back, "modulate:a", 1.0, 0.1 / speed).from(0.0)
	_fade(back, t, 0.25)

## 决胜：败方弃旗溃走，胜方举兵追击。
func _finale() -> void:
	if skipping or report.result == "draw" or report.rounds.is_empty():
		return
	var won := 0 if report.result == "win" else 1
	var down := (int(report.get("side", 0)) != won) # 败者在下手
	_frame(Vector2(size.x / 2, mid + (120 if down else -120)), _near() + 0.06, 2.4)
	Sfx.play("rout", 0.05)
	Sfx.play("cheer", 0.02, -5.0)
	for k in units:
		var q: Squad = units[k].squad
		q.acting = false
		q.turned = false
		q.clash = false
		if k.begins_with(str(won)):
			q.cheer = true
			q.go(q.home + Vector2(0, 230 if q.foe else -230), 1.3 / speed, Tween.TRANS_SINE, Tween.EASE_OUT)
		else:
			q.flee()
	army.engaged = false
	await _wait(1.0)
	_frame(Vector2(size.x / 2, mid), 1.12, 1.8)
	await _wait(1.0)

func _play() -> void:
	await _open()
	for i in report.rounds.size():
		round_label.text = "第 %d 回合" % (i + 1)
		if not skipping:
			_herald(round_label.text)
		await _wait(0.35)
		for a in report.rounds[i].actions:
			if not is_inside_tree():
				return
			var u: Dictionary = units[a.actor]
			var skill: bool = a.type == "tactic"
			# 开阵、追击与反击也是战法，只是不出全屏特写
			var minor: bool = a.type in ["open", "follow", "riposte", "tide", "brink", "slay"]
			var hitting: bool = skill or minor or a.type in ["normal", "combo"]
			var tactic: Dictionary = G.get_cfg("tactics", a.tacticId) if skill or minor else {}
			match a.type:
				"tactic": log_label.text = "%s 发动「%s」" % [u.name, tactic.name]
				"open", "follow", "riposte", "tide", "brink", "slay": log_label.text = "%s %s「%s」" % [u.name, {"open": "开阵", "follow": "追击", "riposte": "反击", "tide": "循环", "brink": "背水", "slay": "乘胜"}[a.type], tactic.name]
				"burn": log_label.text = "%s 受灼烧所困" % u.name
				"poison": log_label.text = "%s 毒发" % u.name
				"bleed": log_label.text = "%s 血流不止" % u.name
				"regen": log_label.text = "%s 收拢伤卒" % u.name
				"disarmed": log_label.text = "%s 兵刃被缴，无法进击" % u.name
				"stunned": log_label.text = "%s 军心震动，未能行动" % u.name
				_: log_label.text = "%s %s" % [u.name, {"bow": "放箭", "horse": "突骑", "shield": "推盾", "spear": "进枪", "crossbow": "发弩", "horsebow": "骑射", "cart": "驱车", "ram": "冲撞", "catapult": "投石"}[u.troop]]
			if skill and not skipping:
				if int(a.get("chain", 0)) > 0:
					_chain(u, int(a.chain))
				await _cut_in(u, tactic)
			elif minor and not skipping:
				_shout(u, tactic.name)
			log_label.add_theme_color_override("font_color", UI.BRONZE if skill else UI.TEXT)
			var foes := []
			var allies := []
			for t in a.targets:
				if int(t.damage) > 0 and t.id != a.actor:
					foes.append(units[t.id])
				if int(t.heal) > 0 or int(t.shield) > 0:
					allies.append(units[t.id])
			# 满员时无人可救，仍为受益的友军演完
			if allies.is_empty() and tactic.get("kind", "") == "heal":
				allies = a.targets.map(func(t): return units[t.id]).filter(func(x): return x.top == u.top)
			if not skipping and hitting:
				var eye := Vector2.ZERO
				for x in foes if foes.size() else [u]:
					eye += x.home / maxi(foes.size(), 1)
				eye = eye.lerp(Vector2(size.x / 2, mid), 0.45)
				_frame(eye, _near() + (0.07 if skill else 0.02), 4.0 if skill else 2.2)
				if skill:
					u.face.modulate = Color(1.5, 1.3, 1.0)
					u.face.create_tween().tween_property(u.face, "modulate", Color.WHITE, 0.6 / speed)
				await _advance(u, foes, skill or minor, tactic.get("kind", "force"), a.tacticId if skill else "", allies)
			if not is_inside_tree():
				return
			if not skipping:
				if a.type == "burn":
					Sfx.play("burn", 0.06, -3.0)
				elif a.type in ["poison", "bleed"]:
					Sfx.play("burn", 0.1, -8.0)
				elif skill:
					Sfx.play("skill_" + tactic.get("kind", "force"), 0.03)
					Sfx.duck(0.5)
				elif foes.size():
					Sfx.play("hit_" + {"crossbow": "bow", "horsebow": "bow", "cart": "shield", "ram": "shield", "catapult": "shield"}.get(u.troop, u.troop), 0.07, -2.0)
				if foes.size() and hitting:
					var at := Vector2.ZERO
					for x in foes:
						at += x.home / foes.size()
					_punch(at, 0.07 if skill else 0.02)
					_stall(0.07 if skill else 0.035)
					if skill:
						Sfx.buzz(45)
			for t in a.targets:
				var x: Dictionary = units[t.id]
				if not skipping:
					_trail(x.hp, t.troopsLeft)
				x.hp.value = t.troopsLeft
				x.count.text = "%s %d" % [G.get_cfg("troops", x.troop).name, int(t.troopsLeft)]
				x.squad.thin(t.troopsLeft, x.full)
				x.lost += int(t.damage)
				if hitting and t.id != a.actor:
					u.dealt += int(t.damage)
				u.healed += int(t.heal)
				if int(t.troopsLeft) == 0:
					if not skipping and x.node.modulate == Color.WHITE:
						Sfx.play("rout", 0.05)
					x.node.modulate = Color(0.42, 0.4, 0.4)
				x.morale.value = t.morale
				if skipping:
					continue
				if int(t.damage) > 0:
					_slash(x, skill, a.type == "burn" or (skill and tactic.get("kind", "force") == "mind"), u.troop in Crest.ARCHERS)
					if a.type == "burn":
						_blaze(x, false)
				if int(t.heal) > 0 or int(t.shield) > 0:
					_aura(x, Color("a9c37e") if int(t.heal) > 0 else Color("8fb0c4"))
				if int(t.damage) > 0:
					_float(x, "-%d" % int(t.damage), Color("f0a070"), skill)
				if int(t.heal) > 0:
					_float(x, "+%d" % int(t.heal), Color("b9d38e"), skill)
				var words := PackedStringArray()
				if int(t.shield) != 0:
					words.append("护盾 +%d" % int(t.shield) if int(t.shield) > 0 else "抵挡 %d" % -int(t.shield))
				for f in t.fx:
					if FX.has(f):
						words.append(FX[f])
				if words.size():
					_tag(x, "  ".join(words))
			u.morale.value = a.moraleAfter
			await _wait(0.2)
			_retreat(u)
			if skill:
				_frame(Vector2(size.x / 2, mid), _near(), 2.2)
			await _wait(0.45 if skill else 0.26)
	await _wait(0.3)
	if is_inside_tree():
		await _finale()
	_result()

func _faction(mine: int) -> Array:
	var out := []
	for k in units:
		if k.begins_with(str(mine)):
			out.append(units[k])
	return out

## 首功：鎏金签斜压在牌的右上角。
func _laurel(card: Control) -> void:
	var p := PanelContainer.new()
	var s := UI.skin("slip", 0)
	s.modulate_color = Color(1.5, 1.22, 0.78)
	s.content_margin_left = 20
	s.content_margin_right = 20
	s.content_margin_top = 6
	s.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(UI.title("首功", 28 if Lang.en else 38, Color("4a1408")))
	card.add_child(p)
	# 自右上角向左撑开：译文长短不一
	p.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	p.grow_horizontal = GROW_DIRECTION_BEGIN
	p.offset_left = -2
	p.offset_right = -2
	p.offset_top = -20
	p.offset_bottom = -20
	p.rotation = 0.03

## 战果：胜负旗、两军折损对比、各将战绩与首功。
func _result() -> void:
	if not is_inside_tree():
		return
	var mine := int(report.get("side", 0))
	var r: String = report.result
	if mine == 1 and r != "draw":
		r = "loss" if r == "win" else "win"
	Sfx.ambience("")
	Sfx.play("win" if r == "win" or report.get("sim", false) else "lose", 0)
	if r == "win":
		Sfx.play("cheer", 0.02, -3.0)
	_tools.visible = false
	_ink.visible = false
	round_label.visible = false
	log_label.visible = false
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.015, 0.93)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.z_index = 5
	add_child(shade)
	if r == "win":
		var rays := UI.picture("res://art/ui/rays.png", Vector2.ZERO)
		rays.size = Vector2(1300, 1300)
		rays.pivot_offset = rays.size / 2
		rays.position = Vector2(size.x / 2 - 650, size.y * 0.2 - 650)
		rays.modulate = Color(0.85, 0.6, 0.3, 0.4)
		shade.add_child(rays)
		rays.create_tween().set_loops().tween_property(rays, "rotation", TAU, 60).from(0.0)
	var v := UI.col(shade, 20)
	v.anchor_left = 0.05
	v.anchor_right = 0.95
	v.anchor_top = 0.5
	v.anchor_bottom = 0.5
	v.grow_vertical = GROW_DIRECTION_BOTH
	var emblem := UI.picture("res://art/orn/%s.png" % ("banner_win" if r == "win" or report.get("sim", false) else "banner_loss"), Vector2(0, 260))
	emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	v.add_child(emblem)
	var sim: bool = report.get("sim", false) # 世界BOSS的模拟出战：伤亡只在推演里，真实兵力不动
	var t := UI.title("讨伐结束" if sim else {"win": "大捷", "loss": "败退", "draw": "胜负未分"}[r], 120, Color("f0cf8c") if r == "win" or sim else UI.DIM)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.outline(t, 16)
	v.add_child(t)
	# 两军兵力此消彼长
	var sums := {}
	for s in [mine, 1 - mine]:
		var full := 0.0
		var lost := 0.0
		for x in report.losses:
			if x.id.begins_with(str(s)):
				lost += x.lost
		for d in report.sides[s]:
			full += d.troops
		sums[s] = [full, lost]
	for s in [mine, 1 - mine]:
		var h := UI.row(v, 14)
		var tag := UI.label(("模拟" if sim else "") + ("我军" if s == mine else "敌军"), 32, UI.BRONZE if s == mine else Color("c98a7c"))
		tag.custom_minimum_size.x = 148 if sim else 84
		h.add_child(tag)
		var left := UI.bar(sums[s][0], sums[s][0], 34)
		left.size_flags_vertical = SIZE_SHRINK_CENTER
		left.add_theme_stylebox_override("fill", UI.fill("gold" if s == mine else "blue"))
		h.add_child(left)
		left.create_tween().tween_property(left, "value", sums[s][0] - sums[s][1], 0.9).set_delay(0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var num := UI.label("%d → %d" % [int(sums[s][0]), int(sums[s][0] - sums[s][1])], 30)
		num.custom_minimum_size.x = 220
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(num)
	var ours := _faction(mine)
	var best: Dictionary = ours[0]
	var top := 1.0
	for u in units.values():
		top = maxf(top, u.dealt)
	for u in ours:
		if u.dealt + u.healed > best.dealt + best.healed:
			best = u
	var line := UI.row(v, 34)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	for u in ours:
		var c := UI.col(line, 6)
		var card := UI.hero_card(u.hero, Vector2(300, 330))
		if u == best and r != "loss":
			_laurel(card)
		card.size_flags_horizontal = SIZE_SHRINK_CENTER
		c.add_child(card)
		var hit := UI.bar(0, top, 16)
		hit.add_theme_stylebox_override("fill", UI.fill("gold"))
		c.add_child(hit)
		hit.create_tween().tween_property(hit, "value", u.dealt, 0.7).set_delay(0.6).set_ease(Tween.EASE_OUT)
		for x in [["伤害" if sim else "杀敌", u.dealt, Color("ecc27c")], ["模拟战损" if sim else "战损", u.lost, Color("d59a88")], ["治疗", u.healed, Color("aec48a")]]:
			var h := UI.row(c, 8)
			h.add_child(UI.label(x[0], 28, Color(x[2], 0.8)))
			var n := UI.label(UI.num(x[1]), 30, x[2])
			n.size_flags_horizontal = SIZE_EXPAND_FILL
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			h.add_child(n)
	if r == "win" and not sim:
		var star: Array = ([best] + ours).filter(func(u): return Voice.LINES.has(u.hero))
		if star.size():
			get_tree().create_timer(1.3).timeout.connect(func(): if is_inside_tree(): Voice.say(star[0].hero, "win"))
			v.add_child(UI.mid(UI.label("%s：“%s”" % [star[0].name, Voice.text(star[0].hero, "win")], 30, UI.BRONZE, true)))
	var dead := 0
	var hurt := 0
	for x in report.losses:
		if x.id.begins_with(str(mine)):
			dead += int(x.dead)
			hurt += int(x.wounded)
	if sim:
		var c := UI.card(v, UI.GREEN)
		c.add_child(UI.mid(UI.label("造成伤害 %s    模拟伤亡 %s" % [UI.num(sums[1 - mine][1]), UI.num(sums[mine][1])], 32, Color("f3dfae"))))
		c.add_child(UI.mid(UI.label("真实兵力损失：0", 36, UI.GREEN.lightened(0.3))))
		c.add_child(UI.mid(UI.label("世界BOSS为模拟出战，部队不扣兵、不产生伤兵", 27, UI.DIM)))
	else:
		v.add_child(UI.mid(UI.label("演武切磋，不计伤亡" if drill else "阵亡 %d，伤兵 %d，伤兵可在医馆治疗" % [dead, hurt] if G.keep() >= int(G.get_cfg("buildings", "clinic").unlock) else "阵亡 %d，伤兵 %d，乡勇将自动补员" % [dead, hurt], 28, UI.DIM)))
	if rewards.size():
		var p := UI.card(v, UI.BRONZE)
		p.add_child(UI.label("缴获", 32, UI.BRONZE))
		p.add_child(UI.amounts(rewards))
	if r != "win" and not sim:
		v.add_child(UI.label("可尝试：提升武将等级、调整兵种克制（盾克弓，弓克枪，枪克骑，骑克盾）、征补兵员。", 28, UI.DIM, true))
	var on := UI.row(v)
	for x in more:
		if x[2] == "" or (x[2] == "win") == (r == "win"):
			var b := UI.button(x[1], func():
				finish.call(x[0])
				queue_free(), true)
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			b.custom_minimum_size.y = 112
			on.add_child(b)
	on.visible = on.get_child_count() > 0
	var foot := UI.row(v)
	var again := UI.button("重看此战", func():
		var b = load("res://scripts/battle/battle.gd").new()
		b.report = report
		b.rewards = rewards
		b.drill = drill
		b.more = more
		b.finish = finish
		get_parent().add_child(b)
		queue_free())
	var back := UI.button("返回", func():
		closed.emit()
		if finish.is_valid():
			finish.call()
		queue_free(), not on.visible)
	for b in [again, back]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 104
		foot.add_child(b)
	UI.cascade(v, 0.09)
