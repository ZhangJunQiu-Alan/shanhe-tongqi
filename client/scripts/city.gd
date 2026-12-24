extends GameScreen
## 城内：整幅城池可左右拖动，木牌挂在画中对应的建筑下，红牌为当前指引目标。

# 在城池画上的位置（0-1）
const SPOTS := {
	"keep": Vector2(0.555, 0.185), "quarry": Vector2(0.88, 0.165), "mine": Vector2(0.86, 0.222),
	"academy": Vector2(0.31, 0.262), "store": Vector2(0.77, 0.288), "barracks": Vector2(0.29, 0.375),
	"hall": Vector2(0.7, 0.366), "drill": Vector2(0.24, 0.432), "forge": Vector2(0.84, 0.44),
	"houses": Vector2(0.2, 0.545), "clinic": Vector2(0.73, 0.52), "embassy": Vector2(0.78, 0.605),
	"wall": Vector2(0.42, 0.7), "forest": Vector2(0.14, 0.775), "farm": Vector2(0.68, 0.79)}
var pan := -1.0
var _goal := 0.0
var _speed := 0.0
var _drag := false
var plates := {}
var queue_box: VBoxContainer

func setup() -> void:
	mouse_filter = MOUSE_FILTER_PASS
	for id in SPOTS:
		var b := UI.button("", func(): main.panels.building(id))
		b.custom_minimum_size = Vector2(196, 76)
		b.add_theme_font_override("font", UI.title_font)
		b.add_theme_font_size_override("font_size", 31)
		add_child(b)
		move_child(b, 0)
		plates[id] = b
	queue_box = UI.col(body, 6)
	queue_box.size_flags_horizontal = SIZE_SHRINK_BEGIN
	queue_box.custom_minimum_size.x = 400
	gui_input.connect(_on_input)

func _on_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_drag = e.pressed
		if e.pressed:
			_speed = 0
	elif e is InputEventMouseMotion and _drag:
		_goal -= e.relative.x
		_speed = -e.velocity.x * 0.5

## 镜头移到某座建筑，指引与换页时使用。
func focus(id: String) -> void:
	_speed = 0
	_goal = SPOTS[id].x * main.bg.size.x - main.size.x / 2

func step(delta: float) -> void:
	var room: float = maxf(main.bg.size.x - main.size.x, 0)
	if pan < 0:
		focus(_guide() if _guide() != "" else "keep")
		pan = clampf(_goal, 0, room)
	if not _drag:
		_goal += _speed * delta
		_speed = lerpf(_speed, 0, minf(delta * 5, 1))
	_goal = clampf(_goal, 0, room)
	pan = lerpf(pan, _goal, minf(delta * 14, 1))
	for id in plates:
		var b: Button = plates[id]
		b.position = SPOTS[id] * main.bg.size - Vector2(pan, 0) - global_position - b.size / 2

func _guide() -> String:
	var q := G.quest()
	return q.metric if SPOTS.has(q.get("metric", "")) else ""

func refresh() -> void:
	if not is_instance_valid(queue_box):
		return
	UI.clear(queue_box)
	var working := {}
	for j in G.player.queues:
		var nm := ""
		match j.kind:
			"build":
				working[j.target] = true
				nm = G.get_cfg("buildings", j.target).name + "扩建"
			"train": nm = "征兵 · " + G.get_cfg("troops", j.target).name
			"heal": nm = "疗伤 · " + G.get_cfg("troops", j.target).name
			"research": nm = "研习 · " + G.get_cfg("techs", j.target).name
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UI.skin("tab", 16))
		p.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(UI.countdown(j.start, j.end, nm + "  "))
		queue_box.add_child(p)
	for id in plates:
		var c := G.get_cfg("buildings", id)
		var lv := int(G.player.buildings[id])
		var b: Button = plates[id]
		var open: bool = G.keep() >= int(c.unlock)
		b.text = "%s %d" % [c.name, lv] if open else "%s 未开" % c.name
		b.modulate.a = 1.0 if open else 0.55
		var next: bool = open and lv < c.levels.size() and (id == "keep" or lv < G.keep()) and not working.has(id) and UI.affordable(c.levels[lv].cost)
		var target: bool = G.quest().get("metric", "") == id and G.quest_value(G.quest()) < int(G.quest().target)
		b.add_theme_color_override("font_color", UI.BRONZE if working.has(id) else UI.TEXT)
		for k in ["normal", "hover"]:
			b.add_theme_stylebox_override(k, UI.skin("red" if target else "slab_hot" if next else "tab", 14))
		if target and not b.has_meta("pulse"):
			b.set_meta("pulse", b.create_tween().set_loops())
			b.get_meta("pulse").tween_property(b, "modulate", Color(1.35, 1.25, 1.1), 0.7).set_trans(Tween.TRANS_SINE)
			b.get_meta("pulse").tween_property(b, "modulate", Color.WHITE, 0.7).set_trans(Tween.TRANS_SINE)
		elif not target and b.has_meta("pulse"):
			b.get_meta("pulse").kill()
			b.remove_meta("pulse")
			b.modulate = Color.WHITE
