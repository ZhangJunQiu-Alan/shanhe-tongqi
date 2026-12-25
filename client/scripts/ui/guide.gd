extends Control
## 情境引导：荀彧随任务出言，聚光落在下一步该点的控件上。只提示、不拦操作。

# 任务 → 荀彧的话。未写在此的任务只有箭头，没有言语。
const LINES := {
	"q1-1": "主公，仓库快空了。先把城里的物资收进来。",
	"q1-2": "我们缺人手。去招贤馆招募一位武将。",
	"q1-3": "三名武将可以编成一队，配合起来更强。",
	"q1-4": "渡口有流寇，派队伍去打一仗。",
	"q1-5": "渡口安全了。把主城升到 2 级，就能出城。",
	"q2-1": "城门开了，出城看看。",
	"q2-2": "附近有野怪出没。派一队过去，打赢有奖励。",
	"q2-3": "刚拿到的阅历可以给武将升级。",
	"q3-1": "城外有农田和林场，派队伍去采集，运回来就是我们的。",
	"q3-2": "渡口还有几关没打。出战前留意兵种克制。",
	"q4-1": "加入一个同盟，盟友可以互相帮忙。",
	"q4-3": "步兵营可以训练士兵了，伤亡也从这里补。",
	"q4-4": "太史院可以开始研究了，选择一项科技。",
	"q5-1": "打之前先派人侦察，看看对方有多少兵。",
	"q5-3": "去铁匠铺打造一件装备。",
	"q6-1": "周围的玩家越来越多，先把城墙修好。"}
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
var shade: ColorRect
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
	shade = ColorRect.new()
	UI.cover(shade)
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
	line = UI.label("", 34, Color("2e2118"), true)
	v.add_child(line)
	v.add_child(UI.label("轻触任意处继续", 24, Color("8a7352")))

func _input(e: InputEvent) -> void:
	if speaking and _wait > 0.5 and ((e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed)):
		_hush()

func _hush() -> void:
	speaking = false
	var t := create_tween().set_parallel()
	t.tween_property(talk, "modulate:a", 0.0, 0.18)
	t.tween_property(shade.material, "shader_parameter/dark", 0.0, 0.25)
	t.chain().tween_callback(func(): talk.visible = speaking)

func _speak(id: String) -> void:
	said = id
	speaking = true
	_wait = 0.0
	line.text = LINES[id]
	line.visible_ratio = 0
	talk.visible = true
	talk.modulate.a = 0
	var low := _rect.get_center().y > size.y * 0.5
	talk.anchor_top = 0.2 if low else 0.62
	talk.anchor_bottom = talk.anchor_top
	Sfx.play("page")
	var t := create_tween().set_parallel()
	t.tween_property(talk, "modulate:a", 1.0, 0.25)
	t.tween_property(line, "visible_ratio", 1.0, LINES[id].length() * 0.035)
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

func _process(delta: float) -> void:
	_wait += delta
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
	if G.quest_value(q) >= int(q.target) or not LINES.has(q.id):
		said = q.id
	_calm = _calm + delta if said != q.id and _layer() == null and not UI.has_modal() else 0.0
	if _calm > 1.7:
		_calm = 0.0
		_speak(q.id)
	queue_redraw()

func _draw() -> void:
	if target == null:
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
