extends Node
## 战报、天下大事与榜单。
var main

## 天下大事：结盟、宣战、破城，全区可见。
func chronicle() -> void:
	await main.panels.guild.pages.chronicle.open()

func reports() -> void:
	UI.page("战报", "council", func(b):
		if G.player.reports.is_empty():
			UI.empty(b, "res://art/icons/spear.png", "暂无战报")
		for x in G.player.reports.slice(0, 40):
			var won: String = x.get("won", x.result)
			var r := UI.row(UI.card(b), 20)
			var seal := UI.icon("quality", 96)
			seal.get_child(0).text = {"win": "胜", "loss": "败", "draw": "平"}[won]
			seal.modulate = {"win": Color("d8a04a"), "loss": Color("8b5148"), "draw": Color("8d8778")}[won]
			var sim: bool = x.get("sim", false) # 世界BOSS的模拟出战：只有模拟伤亡，真实兵力不动
			if sim:
				seal.get_child(0).text = "模拟"
				seal.get_child(0).add_theme_font_size_override("font_size", 28)
				seal.modulate = Color("6f93b8")
			r.add_child(seal)
			if x.get("foe") != null:
				r.add_child(UI.face(x.foe, Vector2(100, 112)))
			var v := UI.col(r, 4)
			v.add_child(UI.label(x.title, 34, UI.TEXT if won != "loss" else Color("d9a297")))
			if sim:
				v.add_child(UI.label("模拟伤亡 %s   伤害 %s" % [UI.num(x.get("lost", 0)), UI.num(x.get("killed", 0))], 28, UI.BRONZE))
				v.add_child(UI.label("真实兵力损失：0", 28, UI.GREEN.lightened(0.25)))
			elif x.has("lost"):
				v.add_child(UI.label("折损 %s   杀敌 %s" % [UI.num(x.lost), UI.num(x.killed)], 28, UI.BRONZE))
			if x.has("arms"):
				v.add_child(UI.label("敌军 %s" % Corps.roll(x.arms[1]), 25, UI.DIM, true))
			v.add_child(UI.label(_when(x.at), 25, UI.DIM))
			var two := UI.col(r, 8)
			two.size_flags_horizontal = Control.SIZE_SHRINK_END
			two.add_child(UI.button("观战", func():
				var modal := UI.view_id()
				var d = await G.req("report.get", {"reportId": x.id})
				if UI.view_id() == modal and d != null and d.get("report") != null:
					UI.close_all()
					main.panels.play(d.report)))
			two.add_child(UI.glyph("g_share", "分享", func(): main.panels.letters.share({"kind": "report", "id": x.id}))), 0.16)

func _when(at: float) -> String:
	var z := int(Time.get_time_zone_from_system().bias) * 60
	var t := Time.get_datetime_dict_from_unix_time(int(at / 1000) + z)
	return ("%d/%d %02d:%02d" if Lang.en else "%d月%d日 %02d:%02d") % [t.month, t.day, t.hour, t.minute]

func ranks() -> void:
	await _ranks("power")

func _ranks(kind: String) -> void:
	var parent := UI.view_id()
	var d = await G.req("rank.list", {"kind": kind})
	if d == null or UI.view_id() != parent:
		return
	UI.page("榜单", "p_rank", func(b):
		var h := UI.grid(b, 3, 10)
		for k in [["power", "个人战力"], ["might", "同盟战力"], ["player", "个人功勋"], ["alliance", "州郡积分"]]:
			h.add_child(UI.button(k[1], func():
				UI.close_modal()
				await _ranks(k[0]), k[0] == kind))
		if d.rows.is_empty():
			UI.empty(b, "res://art/icons/laurel.png", "暂无上榜者")
		h.add_child(UI.button("天下大事", chronicle))
		for k in h.get_children():
			k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for i in d.rows.size():
			var x: Dictionary = d.rows[i]
			var r := UI.row(UI.card(b, UI.BRONZE if i < 3 else UI.EDGE), 22)
			var medal := UI.art("res://art/orn/boss.png", 84)
			medal.self_modulate = [Color(1.25, 1.1, 0.8), Color(0.95, 1, 1.05), Color(0.95, 0.72, 0.55)][i] if i < 3 else Color(0.42, 0.4, 0.38)
			r.add_child(medal)
			var n := UI.title("%d" % (i + 1), 44 if i < 3 else 34, Color("fff0cf") if i < 3 else UI.DIM)
			n.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			UI.center(n)
			UI.outline(n, 10, Color(0.1, 0.06, 0.03))
			medal.add_child(n)
			if kind in ["power", "player"]:
				r.add_child(main.panels.letters.card.name_button(x.id, x.name))
			else:
				r.add_child(UI.label(x.name, 34))
			UI.spacer(r)
			r.add_child(UI.title(UI.num(x.score), 38)), 0.16)
