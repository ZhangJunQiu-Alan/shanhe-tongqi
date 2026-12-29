extends "page.gd"
## 科技树与详情共用真实配置，捐献资源与同盟贡献严格分开。

const STATE := {
	"locked": ["未解锁", Color("d9826c"), "chip_gray"],
	"open": ["可捐献", Color("9fc57a"), "chip_green"],
	"busy": ["研究中", Color("f0c46a"), "chip_blue"],
	"done": ["已完成", Color("b9a888"), "chip_amber"]}
const ART := {"harvest": "icons/food", "gather": "map/cart", "capacity": "map/b_depot", "build": "map/scaffold", "clinic": "icons/elixir",
	"force": "icons/spear", "siege": "map/catapult", "guard": "icons/shield", "march": "map/rider", "rally": "map/b_drum"}
const NODE_H := 278
const GAP := 62
var selected := ""

func open(id := "") -> void:
	if id == "":
		page("同盟科技", build, true)
		return
	var tech: Dictionary = G.find(cfg.techs, id)
	if tech.is_empty():
		return
	selected = id
	page("科技详情", func(b): _detail(b, tech), true)

func build(b: Node) -> void:
	var legend := UI.row(b, 12)
	for key in ["open", "busy", "done", "locked"]:
		var n: int = cfg.techs.filter(func(t): return state(t) == key).size()
		legend.add_child(GuildLook.status("%s %d" % [STATE[key][0], n], STATE[key][2]))
	UI.spacer(legend)
	legend.add_child(GuildLook.caption("今日可捐 %d 次" % donations_left(), 27, GuildLook.AMBER if donations_left() > 0 else GuildLook.MUTED))
	_tree(b)

func state(t: Dictionary) -> String:
	if a.research.has(t.id):
		return "busy"
	if int(a.techs.get(t.id, 0)) >= int(t.maxLevel):
		return "done"
	return "open" if _ready_for(t) else "locked"

func _tier(t: Dictionary) -> int:
	var tier := 0
	for need in t.needs:
		var parent: Dictionary = G.find(cfg.techs, need.id)
		if not parent.is_empty():
			tier = maxi(tier, _tier(parent) + 1)
	return tier

## 每条科技线自成一列；一项有几项后续时，头一项接在正下方，其余另起一列。
func _place(t: Dictionary, lane: int, at: Dictionary) -> int:
	at[t.id] = Vector2i(lane, _tier(t))
	var last := lane
	var first := true
	for x in cfg.techs:
		if not at.has(x.id) and x.needs.any(func(n): return n.id == t.id):
			last = _place(x, lane if first else last + 1, at)
			first = false
	return last

func _tree(b: Node) -> void:
	var at := {}
	var lanes := 0
	for t in cfg.techs:
		if t.needs.is_empty():
			lanes = _place(t, lanes, at) + 1
	var rows := 0
	for id in at:
		rows = maxi(rows, at[id].y + 1)
	var wrap := Control.new()
	wrap.custom_minimum_size.y = rows * (NODE_H + GAP) - GAP
	b.add_child(wrap)
	var nodes := {}
	for t in cfg.techs:
		nodes[t.id] = _node(t, state(t))
		wrap.add_child(nodes[t.id])
	var layout := func():
		var width := wrap.size.x / lanes
		for id in nodes:
			nodes[id].position = Vector2(at[id].x * width + 6, at[id].y * (NODE_H + GAP))
			nodes[id].size = Vector2(width - 12, NODE_H)
		wrap.queue_redraw()
	wrap.resized.connect(layout)
	wrap.draw.connect(func():
		var width := wrap.size.x / lanes
		for t in cfg.techs:
			for need in t.needs:
				if not at.has(need.id):
					continue
				var from := Vector2((at[need.id].x + 0.5) * width, at[need.id].y * (NODE_H + GAP) + NODE_H)
				var to := Vector2((at[t.id].x + 0.5) * width, at[t.id].y * (NODE_H + GAP))
				var met: bool = int(a.techs.get(need.id, 0)) >= int(need.level)
				var tone: Color = GuildLook.BRONZE if met else Color("5c4c3a")
				var middle := (from.y + to.y) * 0.5
				wrap.draw_polyline(PackedVector2Array([from, Vector2(from.x, middle), Vector2(to.x, middle), to]), tone, 3.0, true)
				if not met:
					wrap.draw_string(UI.body_font, Vector2(to.x + 10, to.y - 6), "%d级" % int(need.level), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, GuildLook.MUTED))
	layout.call_deferred()

func _node(t: Dictionary, st: String) -> Button:
	var cell := GuildLook.button("", open.bind(t.id), "card", Vector2(0, NODE_H))
	cell.tooltip_text = t.name
	var inset := GuildLook.inset(cell, 8, 8, 14, 12)
	UI.cover(inset)
	var v := UI.col(inset, 5)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pic := UI.icon_of(ART.get(t.id, "icons/book"), 78 if st == "busy" else 104)
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if st == "locked":
		pic.modulate = Color(0.45, 0.43, 0.42)
	v.add_child(GuildLook.centered(pic))
	v.add_child(UI.mid(GuildLook.caption(t.name, 31, GuildLook.IVORY if st != "locked" else GuildLook.MUTED, true)))
	v.add_child(UI.mid(GuildLook.caption("%d / %d级" % [int(a.techs.get(t.id, 0)), int(t.maxLevel)], 26, GuildLook.MUTED)))
	if st == "busy":
		var r: Dictionary = a.research[t.id]
		var span := maxf(1.0, float(r.end) - float(r.start))
		v.add_child(GuildLook.sheen(GuildLook.progress(G.now() - float(r.start), span, 16)))
		v.add_child(UI.mid(GuildLook.clock(float(r.end), "", guild.changed)))
	else:
		v.add_child(GuildLook.centered(GuildLook.status(STATE[st][0], STATE[st][2])))
	if st == "locked":
		var lock := GuildLook.icon("g_lock", 40, "锁")
		cell.add_child(lock)
		lock.position = Vector2(12, 12)
	if t.id in a.advice:
		var tip := GuildLook.status("推荐", "red")
		cell.add_child(tip)
		tip.position = Vector2(6, 6)
	return cell

func _picture(t: Dictionary, side: int) -> Control:
	return UI.icon_of(ART.get(t.id, "icons/book"), side)

func _needs(t: Dictionary) -> String:
	return "、".join(t.needs.map(func(x):
		var parent: Dictionary = G.find(cfg.techs, x.id)
		return "%s%d级" % [parent.get("name", x.id), int(x.level)]))

func _ready_for(t: Dictionary) -> bool:
	return int(a.level) >= int(t.level) and t.needs.all(func(n): return int(a.techs.get(n.id, 0)) >= int(n.level))

func _detail(b: Node, t: Dictionary) -> void:
	var n := int(a.techs.get(t.id, 0))
	var st := state(t)
	var hero := GuildLook.panel("card", 2, 2)
	b.add_child(hero)
	var art := Control.new()
	art.custom_minimum_size.y = 236
	art.clip_contents = true
	hero.add_child(art)
	GuildLook.backdrop_of(art, "h_1", 0.9, 5)
	GuildLook.rim(art)
	var h := UI.row(art, 24)
	UI.cover(h)
	h.offset_left = 30
	h.offset_right = -30
	h.add_child(_picture(t, 150))
	var copy := UI.col(h, 10)
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var head := UI.row(copy, 14)
	head.add_child(GuildLook.caption(t.name, 42, GuildLook.GOLD, true))
	head.add_child(GuildLook.status(STATE[st][0], STATE[st][2]))
	copy.add_child(GuildLook.caption("等级 %d / %d" % [n, int(t.maxLevel)], 29, GuildLook.IVORY))
	copy.add_child(GuildLook.caption("%s +%d%%%s" % [stat(t.stat), n * int(t.bonus), "" if st == "done" else "  →  +%d%%" % ((n + 1) * int(t.bonus))], 30, GuildLook.GREEN))
	var foot := GuildLook.dock(b)
	var manage := []
	if guild.can("advise"):
		manage.append(GuildLook.secondary("取消推荐" if t.id in a.advice else "设为推荐", func():
			await guild.act("alliance.advise", {"techId": t.id, "on": not t.id in a.advice})))
		manage[0].custom_minimum_size.y = 96
	# 前置都满足就不必再占一节
	if not _ready_for(t):
		GuildLook.section(b, "解锁条件")
		var gate := GuildLook.card(b, 28, 20)
		if int(a.level) < int(t.level):
			gate.add_child(GuildLook.caption("同盟达到%d级（当前%d级）" % [int(t.level), int(a.level)], 29, GuildLook.RED))
		for x in t.needs:
			var got := int(a.techs.get(x.id, 0))
			gate.add_child(GuildLook.caption("%s 达到%d级（当前%d级）" % [G.find(cfg.techs, x.id).get("name", x.id), int(x.level), got], 29, GuildLook.GREEN if got >= int(x.level) else GuildLook.RED))

	if st == "busy":
		GuildLook.section(b, "研究进度")
		var r: Dictionary = a.research[t.id]
		var duration := maxf(1.0, float(r.end) - float(r.start))
		var progress := GuildLook.progress(clampf((G.now() - float(r.start)) / duration, 0.0, 1.0), 1.0, 24, "tech.detail.%s" % t.id)
		GuildLook.sheen(progress)
		b.add_child(progress)
		b.add_child(GuildLook.clock(float(r.end), "剩余 ", guild.changed))
		b.add_child(GuildLook.caption("研究完成后才可继续捐献下一级", 28, GuildLook.MUTED))
		if manage.size():
			UI.share(foot, manage)
		return
	if st == "done":
		GuildLook.section(b, "研究结果")
		b.add_child(GuildLook.caption("已完成，当前效果已对全盟生效", 30, GuildLook.GREEN))
		if manage.size():
			UI.share(foot, manage)
		return

	GuildLook.section(b, "捐献进度")
	var study: Dictionary = a.study.get(t.id, {})
	var gifts := []
	for k in t.cost:
		var need := int(t.cost[k]) * (n + 1)
		var got := int(study.get(k, 0))
		var row := UI.row(b, 12)
		row.add_child(GuildLook.icon(k, 58, "物"))
		var details := UI.col(row, 4)
		details.add_child(GuildLook.caption("%s   %s / %s" % [UI.nm(k), UI.num(got), UI.num(need)], 29, GuildLook.TEXT))
		var bar := GuildLook.progress(got, need, 18, "study.%s.%s" % [t.id, k])
		details.add_child(bar)
		var amount := mini(need - got, int(cfg.donate[k].amount))
		var give := GuildLook.secondary("捐献 %s %s" % [UI.nm(k), UI.num(amount)] if amount > 0 else "%s已筹齐" % UI.nm(k), func(): await guild.act("alliance.study", {"techId": t.id, "kind": k}), st == "open" and amount > 0 and donations_left() > 0 and G.have(k) >= amount and guild.can("donate"))
		give.custom_minimum_size.y = 96
		give.add_theme_font_size_override("font_size", 34 if t.cost.size() < 3 else 28)
		gifts.append(give)
	foot.add_child(UI.mid(GuildLook.caption("满足解锁条件后可捐献" if st == "locked" else "今日还可捐献 %d 次" % donations_left(), 27, GuildLook.MUTED)))
	UI.share(foot, gifts, 12)
	if guild.can("spend"):
		var remaining := {}
		for k in t.cost:
			remaining[k] = maxi(0, int(t.cost[k]) * (n + 1) - int(study.get(k, 0)))
		var fund := GuildLook.button("仓库补足并开工", func():
			confirm("仓库补足", "动用同盟仓库补齐「%s」所缺资源并开始研究？" % t.name, func(): await guild.act("alliance.fund", {"techId": t.id})), "btn_red", Vector2(0, 96), 36)
		fund.disabled = st != "open" or not stocked(remaining)
		manage.append(fund)
	if manage.size():
		var last := UI.share(foot, manage, 12)
		last.get_child(-1).size_flags_stretch_ratio = 2.0
