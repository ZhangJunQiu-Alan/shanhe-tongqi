extends GameScreen
var box: VBoxContainer

func setup() -> void:
	UI.spacer(body)
	box = UI.card(body)

func refresh() -> void:
	UI.clear(box)
	var g: Dictionary = G.cfg.gacha
	var p := G.player
	box.add_child(UI.title("招贤纳士", 52))
	box.add_child(UI.label("概率公示：绝 %d%%   优 %d%%   良 %d%%" % [int(g.rates["绝"]), int(g.rates["优"]), int(g.rates["良"])], 28, UI.DIM))
	box.add_child(UI.label("再招 %d 次内必得「优」或更高，再招 %d 次内必得「绝」。保底跨赛季保留。" % [int(g.pity["优"]) - int(p.pity["优"]), int(g.pity["绝"]) - int(p.pity["绝"])], 28, UI.DIM, true))
	box.add_child(UI.label("求贤令 %d" % G.have("tokens"), 34, UI.BRONZE))
	var r := UI.row(box)
	var one := UI.button("招募一次" if p.freeUsed else "今日免费", func(): await _recruit(1, not p.freeUsed), not p.freeUsed, not p.freeUsed or G.have("tokens") >= int(g.single))
	var ten := UI.button("招募十次", func(): await _recruit(10, false), true, G.have("tokens") >= int(g.ten))
	for b in [one, ten]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 108
		r.add_child(b)

func _recruit(n: int, free: bool) -> void:
	var args := {"count": n}
	if free:
		args.free = true
	var d = await G.req("recruit.draw", args)
	if d == null:
		return
	var results: Array = d.results
	UI.modal("群贤应召", func(b):
		if n == 1:
			var id: String = results[0].heroId
			var c := G.get_cfg("heroes", id)
			b.add_child(UI.picture("res://art/heroes/%s.jpg" % id, Vector2(0, 980)))
			var t := UI.title("%s · %s" % [results[0].quality, c.name], 60, UI.QUALITY[results[0].quality])
			t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.add_child(t)
			if results[0].duplicate:
				b.add_child(UI.label("已结识此人，化作一枚专属将印，可用于升星。", 28, UI.DIM, true))
		else:
			var g := GridContainer.new()
			g.columns = 4
			b.add_child(g)
			for i in results.size():
				var x: Dictionary = results[i]
				var v := UI.col(g, 4)
				v.add_child(UI.face(x.heroId, Vector2(218, 250)))
				v.add_child(UI.label("%s %s" % [x.quality, G.get_cfg("heroes", x.heroId).name], 26, UI.QUALITY[x.quality]))
				v.add_child(UI.label("将印 +1" if x.duplicate else "新结识", 24, UI.DIM if x.duplicate else UI.GREEN)), 0.8)
