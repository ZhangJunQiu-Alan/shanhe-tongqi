extends GameScreen
## 招贤馆：案上发牌，逐张揭晓。
var box: VBoxContainer

func setup() -> void:
	UI.spacer(body)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.skin("silk", 40))
	body.add_child(p)
	box = UI.col(p)

func refresh() -> void:
	UI.clear(box)
	var ink := Color("2e2118")
	var g: Dictionary = G.cfg.gacha
	var p := G.player
	var h := UI.row(box)
	h.add_child(UI.title("招贤令", 64, ink))
	UI.spacer(h)
	h.add_child(UI.icon("tokens", 56))
	h.add_child(UI.title(str(G.have("tokens")), 52, Color("8a3a26")))
	box.add_child(UI.label("再招 %d 次内必得「绝」，再招 %d 次内必得「优」以上。保底跨赛季保留。" % [int(g.pity["绝"]) - int(p.pity["绝"]), int(g.pity["优"]) - int(p.pity["优"])], 29, Color("5a4632"), true))
	box.add_child(UI.label("概率公示  绝 %d%%  ·  优 %d%%  ·  良 %d%%" % [int(g.rates["绝"]), int(g.rates["优"]), int(g.rates["良"])], 26, Color("7a6448")))
	var r := UI.row(box)
	var one := UI.button("再访一人" if p.freeUsed else "今日免费", func(): await _recruit(1, not p.freeUsed), not p.freeUsed, not p.freeUsed or G.have("tokens") >= int(g.single))
	var ten := UI.button("广招十贤", func(): await _recruit(10, false), true, G.have("tokens") >= int(g.ten))
	for b in [one, ten]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 124
		b.add_theme_font_size_override("font_size", 40)
		r.add_child(b)

func _recruit(n: int, free: bool) -> void:
	var args := {"count": n}
	if free:
		args.free = true
	var d = await G.req("recruit.draw", args)
	if d == null:
		return
	var s = preload("res://scripts/reveal.gd").new()
	s.results = d.results
	main.add_child(s)
