extends Control
## 情境引导：荀彧随任务出言，聚光落在下一步该点的控件上。平时只提示；首章「重建城池」由 opening/rebuild.gd 逐步带路，只放行该点的那一处。
## 台词与录音在 opening/lines.gd。

# 前几章处处有箭头；此后玩家自会行路，只留任务条
const UNTIL := 6
const PATHS := {
	"draw": ["reveal", "draw", "quest"],
	"team": ["save", "auto", "team", "quest"],
	"stage": ["back", "march", "fight", "save", "auto", "team", "stage", "quest"],
	"level": ["level", "hero", "quest"],
	"join": ["enlist", "found", "quest"], "donate": ["donate", "quest"],
	"train": ["train", "quest"], "research": ["tech", "quest"], "forgeCount": ["forge", "quest"],
	"scout": ["march", "scout", "seek", "find", "quest"], "gather": ["march", "gather", "seek", "quest"], "camp": ["march", "attack", "seek", "quest"]}
var main
var shade: Shade
var rebuild := preload("res://scripts/opening/rebuild.gd").new()
var led := false ## 首章带路中，别处点不动
var hand: TextureRect
var leave: Button
var tail: Label
var _typing: Tween
var talk: PanelContainer
var line: Label
var target: Control
var said := ""
var speaking := false
var _rect := Rect2()
var _wait := 0.0
var _calm := 0.0
var _look := 0.0
var _marked := false ## 箭头还画在屏上

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 75
	rebuild.main = main
	shade = Shade.new()
	shade.guide = self
	UI.cover(shade)
	shade.mouse_filter = MOUSE_FILTER_STOP # 不带路时 _has_point 一概放行
	shade.show_behind_parent = true
	shade.material = UI.shader("spot")
	shade.material.set_shader_parameter("dark", 0.0)
	add_child(shade)
	talk = PanelContainer.new()
	talk.add_theme_stylebox_override("panel", UI.skin("silk", 36))
	talk.mouse_filter = MOUSE_FILTER_IGNORE
	talk.anchor_left = 0.03
	talk.anchor_right = 0.97
	talk.visible = false
	add_child(talk)
	var r := UI.row(talk, 26)
	r.add_child(UI.hero_card("h11", Vector2(190, 268)))
	var v := UI.col(r, 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_child(UI.title("荀彧 · 军师", 34, Color("8a3b22")))
	line = UI.label("", 34, Color("2e2118"), true)
	line.custom_minimum_size.y = 150
	v.add_child(line)
	tail = UI.label("轻触任意处继续", 24, Color("8a7352"))
	v.add_child(tail)
	hand = UI.image(UI.tex("res://art/opening/hand.png"), TextureRect.STRETCH_KEEP_ASPECT)
	hand.size = Vector2(170, 170)
	hand.visible = false
	add_child(hand)
	leave = UI.button("跳过指引", func():
		rebuild.free = true
		_hush())
	leave.custom_minimum_size = Vector2(170, 68)
	leave.add_theme_font_size_override("font_size", 28)
	leave.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	leave.offset_left = -190
	leave.offset_right = -20
	leave.offset_top = main.safe_top() + 78
	leave.offset_bottom = leave.offset_top + 68
	leave.visible = false
	add_child(leave)

## 压暗的一层。带路时连点按一并拦下，只在该点的那一处留出空来。
class Shade extends ColorRect:
	var guide
	func _has_point(p: Vector2) -> bool:
		return guide.led and not guide.gap().has_point(p)
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			guide.stray(e.position)
			accept_event()

func gap() -> Rect2:
	return target.get_global_rect() if is_instance_valid(target) else Rect2()

## 点在描金的建筑上也算点中它的木牌；点在别处则把落点再亮一亮。
func stray(at: Vector2) -> void:
	if target is Button and _rect.has_point(at) and _rect.size.x > target.size.x + 40:
		target.button_down.emit()
		target.button_up.emit()
		target.pressed.emit()
	elif is_instance_valid(target):
		_nudge = 1.0
		Sfx.play("deny", 0.04, -10.0)

func _input(e: InputEvent) -> void:
	if speaking and not led and _wait > 0.5 and ((e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed)):
		_hush()

func _hush() -> void:
	speaking = false
	Sfx.hush()
	var t := create_tween().set_parallel()
	t.tween_property(talk, "modulate:a", 0.0, 0.18)
	if not led:
		t.tween_property(shade.material, "shader_parameter/dark", 0.0, 0.25)
	t.chain().tween_callback(func(): talk.visible = speaking)

func _speak(id: String) -> void:
	said = id
	speaking = true
	_wait = 0.0
	line.text = Lines.text(id)
	tail.text = "请点击高亮处" if led else "轻触任意处继续"
	var long := Lines.say(id)
	line.visible_ratio = 0
	talk.visible = true
	talk.modulate.a = 0
	var low := _rect.get_center().y > size.y * 0.5
	talk.anchor_top = (0.085 if led and UI.has_modal() else 0.13 if led else 0.2) if low else 0.76 if led and UI.has_modal() else 0.62
	talk.anchor_bottom = talk.anchor_top
	Sfx.play("page")
	if _typing != null:
		_typing.kill()
	var t := create_tween().set_parallel()
	_typing = t
	t.tween_property(talk, "modulate:a", 1.0, 0.25)
	t.tween_property(line, "visible_ratio", 1.0, minf(long * 0.9, 6.0))
	t.tween_property(shade.material, "shader_parameter/dark", 0.62, 0.3)

## 当前最上层；只有它里面的控件才点得到。
func _layer() -> Node:
	var top: Node = null
	for c in main.get_children():
		if c != self and c is Control and c.visible and (c.get("results") != null or c.get("skipping") != null or c is Story):
			top = c
	return top if top != null else UI._modals.back() if UI.has_modal() else null

## 有工在身时不叫玩家干等：可免费了结的指「完工」，太久的指「加速」，再教他配齐使用。
func _hasten(j: Dictionary) -> Control:
	var due: bool = main.panels.haste.due(j)
	if not due and G.have("speedups") < 1:
		return null
	var layer := _layer()
	for k in ["use", "fill", "finish"]:
		for n in get_tree().get_nodes_in_group("g_" + k):
			if not n.is_visible_in_tree() or n.is_queued_for_deletion() or n.disabled or layer != null and not layer.is_ancestor_of(n):
				continue
			if k != "finish" or n.get_meta("job").id == j.id:
				return n
	return null

func _find() -> Control:
	var q := G.quest()
	if q.is_empty() or int(q.chapter) > UNTIL or not Sfx.guide or main.current == "" or main.current == "world" and main.screen != null and main.screen.get("arriving"):
		return null
	var done: bool = G.quest_value(q) >= int(q.target)
	var keys: Array = ["ok"]
	if done:
		keys += ["reveal", "back", "quest"]
	elif G.player.buildings.has(q.metric):
		for j in G.player.queues:
			if j.kind == "build" and j.target in [q.metric, G.first_step(q.metric)]:
				return _hasten(j)
		keys += ["upgrade", "ahead", "quest"]
	else:
		for j in G.player.queues:
			if j.kind == q.metric:
				return _hasten(j)
		if main.current == "world" and main.screen != null and main.screen.get("marches") != null:
			for m in main.screen.marches.values():
				if m.playerId == G.player.id and m.action == q.metric and m.status in (["outbound", "working", "returning"] if q.metric == "gather" else ["outbound"]):
					return null
		# 已有队伍便不再指向编队，否则「调整」与「保存」会来回指个没完
		keys += PATHS.get(q.metric, ["quest"]).filter(func(k): return q.metric != "stage" or G.player.teams.is_empty() or not k in ["save", "auto", "team"])
	if done:
		keys.append("close")
	# 任务条只在城内与大地图；在别的页面便先指回城
	if main.current not in ["city", "world"]:
		keys.append("home")
	var layer := _layer()
	for k in keys:
		for n in get_tree().get_nodes_in_group("g_" + k):
			if n.is_visible_in_tree() and not n.is_queued_for_deletion() and not (n is BaseButton and n.disabled) and (layer == null or layer.is_ancestor_of(n)):
				return n
	return null

## 首章带路：压暗全场，只亮一处；修建时一概不许点，免得错过动画。
func _lead(delta: float) -> bool:
	var s: Dictionary = rebuild.step(delta)
	var before := led
	led = not s.is_empty()
	leave.visible = led
	if before and not led:
		create_tween().tween_property(shade.material, "shader_parameter/dark", 0.0, 0.3) # 放手时把灯亮回来
	if not led:
		return false
	if get_index() != main.get_child_count() - 1:
		main.move_child(self, -1) # 后开的弹窗也要在其下
	var was = target if is_instance_valid(target) else null
	target = s.get("target")
	var goal := Rect2()
	if target != null:
		goal = s.get("rect", target.get_global_rect().grow(10))
		_rect = goal if was == null or _rect.size == Vector2.ZERO else Rect2(_rect.position.lerp(goal.position, minf(delta * 14, 1)), _rect.size.lerp(goal.size, minf(delta * 14, 1)))
	var dark: float = shade.material.get_shader_parameter("dark")
	shade.material.set_shader_parameter("dark", move_toward(dark, 0.6 if target != null and not s.has("bare") else 0.0, delta * 2.4))
	shade.material.set_shader_parameter("hole", Vector4(_rect.position.x, _rect.position.y, _rect.size.x, _rect.size.y))
	shade.material.set_shader_parameter("screen", size)
	shade.visible = true
	var say: String = s.get("say", "")
	if speaking and say != said:
		_hush()
	if say != "" and say != said:
		_calm += delta
		if _calm > 0.45:
			_calm = 0.0
			_speak(say)
	_plain = s.has("rect")
	_point()
	queue_redraw()
	return true

var _plain := false ## 描金已画在建筑上，不再画框
var _nudge := 0.0

## 手指一起一落，点在目标上。
func _point() -> void:
	hand.visible = target != null
	if target == null:
		return
	var r := target.get_global_rect()
	var tip := r.get_center() + Vector2(minf(r.size.x * 0.12, 40), minf(r.size.y * 0.14, 20))
	var right := tip.x > size.x - 190
	var t := fposmod(Time.get_ticks_msec() / 1000.0, 1.15)
	var lift := 1.0 - (smoothstep(0.35, 0.55, t) - smoothstep(0.72, 1.0, t))
	hand.flip_h = right
	hand.pivot_offset = Vector2(165 if right else 5, 5)
	hand.scale = Vector2.ONE * (0.94 + lift * 0.1 + _nudge * 0.25)
	hand.position = tip - hand.pivot_offset + Vector2(-1 if right else 1, 1) * lift * 26

func _process(delta: float) -> void:
	_wait += delta
	_nudge = maxf(_nudge - delta * 3, 0)
	if _lead(delta):
		return
	hand.visible = false
	var was = target if is_instance_valid(target) else null
	# 每秒找十次足矣；目标一旦收起或失效便立刻重找
	_look -= delta
	if _look <= 0 or target != null and (was == null or was.is_queued_for_deletion() or not was.is_visible_in_tree()):
		_look = 0.1
		target = _find()
	shade.visible = speaking or float(shade.material.get_shader_parameter("dark")) > 0.005
	if target == null:
		if speaking:
			_hush()
		_rect = Rect2()
		if _marked:
			queue_redraw()
		_marked = false
		return
	_marked = true
	var goal := target.get_global_rect().grow(14)
	_rect = goal if was == null or _rect.size == Vector2.ZERO else Rect2(_rect.position.lerp(goal.position, minf(delta * 16, 1)), _rect.size.lerp(goal.size, minf(delta * 16, 1)))
	shade.material.set_shader_parameter("hole", Vector4(_rect.position.x, _rect.position.y, _rect.size.x, _rect.size.y))
	shade.material.set_shader_parameter("screen", size)
	var q := G.quest()
	# 等奖励飞完、弹窗收起再开口
	# 事已办成便不必再嘱咐
	if G.quest_value(q) >= int(q.target) or not Lines.LIST.has(q.id):
		said = q.id
	_calm = _calm + delta if said != q.id and _layer() == null and not UI.has_modal() else 0.0
	if _calm > 1.7:
		_calm = 0.0
		_speak(q.id)
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(target):
		return
	if led:
		# 指尖落下时漾开一圈
		var beat := fposmod(Time.get_ticks_msec() / 1000.0 - 0.52, 1.15)
		var at := target.get_global_rect().get_center()
		if beat < 0.6:
			draw_arc(at, 20 + beat * 130, 0, TAU, 48, Color(1.0, 0.86, 0.5, 0.9 * (1 - beat / 0.6)), 8 * (1 - beat / 0.6) + 1, true)
		if _plain:
			return
	var t := Time.get_ticks_msec() / 1000.0
	var r := _rect.grow(6 + sin(t * 4.5) * 6)
	var c := Color("f0c878")
	var l := minf(38, r.size.y * 0.4)
	for i in 4:
		var x := Vector2(r.position.x if i % 2 == 0 else r.end.x, r.position.y if i < 2 else r.end.y)
		var dx := Vector2(l if i % 2 == 0 else -l, 0)
		var dy := Vector2(0, l if i < 2 else -l)
		draw_polyline(PackedVector2Array([x + dx, x, x + dy]), Color(0.06, 0.04, 0.03, 0.8), 13)
		draw_polyline(PackedVector2Array([x + dx, x, x + dy]), c, 7)
	if led:
		return
	# 落点处一圈圈漾开，远远便看得见
	for k in 2:
		var w := fposmod(t * 0.8 + k * 0.5, 1.0)
		draw_rect(_rect.grow(4 + w * 44), Color(1.0, 0.86, 0.5, 0.7 * (1 - w)), false, 6 * (1 - w) + 1)
	# 描金箭簇
	var up := _rect.position.y > 190
	var tip := Vector2(r.get_center().x, (r.position.y - 16) if up else (r.end.y + 16))
	tip.y += (-1 if up else 1) * absf(sin(t * 3.2)) * 22
	var s := -1.0 if up else 1.0
	for k in [[1.3, Color(0.35, 0.07, 0.04, 0.95)], [1.0, Color("ffd98a")]]:
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(30, 40 * s) * k[0], tip + Vector2(0, 28 * s) * k[0], tip + Vector2(-30, 40 * s) * k[0]]), k[1])
