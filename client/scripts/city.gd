extends GameScreen
## 城内：建筑以木牌标示，红牌为当前指引目标。

# 在城池画上的位置（0-1）
const SPOTS := {
	"keep": Vector2(0.5, 0.2), "hall": Vector2(0.26, 0.3), "academy": Vector2(0.74, 0.3),
	"embassy": Vector2(0.24, 0.39), "drill": Vector2(0.76, 0.39), "barracks": Vector2(0.77, 0.48),
	"clinic": Vector2(0.23, 0.48), "forge": Vector2(0.75, 0.57), "store": Vector2(0.25, 0.57),
	"houses": Vector2(0.5, 0.52), "wall": Vector2(0.5, 0.64), "farm": Vector2(0.22, 0.72),
	"forest": Vector2(0.78, 0.66), "quarry": Vector2(0.78, 0.74), "mine": Vector2(0.5, 0.73)}
var plates := {}
var queue_box: VBoxContainer

func setup() -> void:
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
	resized.connect(_place)
	_place.call_deferred()

func _place() -> void:
	for id in plates:
		var b: Button = plates[id]
		b.position = Vector2(SPOTS[id].x * size.x, SPOTS[id].y * size.y + 40) - b.size / 2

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
	_place.call_deferred()
