extends "page.gd"
## 同盟狩猎：三档野怪、批次倒计时与本盟狩猎集结。战损由服务器真实结算。

const TIERS := [["normal", "普通"], ["elite", "精英"], ["chief", "首领"]]
var data := {}
var tier := "normal"
var picked := ""
var unfolded := false
const NEAR := 8
var _detail_serial := 0

func _load() -> bool:
	var d = await guild.request("hunt.info")
	if d != null:
		data = d
	return d != null

func open() -> void:
	var m := await load_page("同盟狩猎", _build, _load, true)
	if m != null:
		_listen(m)

## 换批、野怪血量与集结变动：页开着便重取。
func _listen(m: Control) -> void:
	m.set_meta("hunt", true)
	var heard := func(kind: String, d):
		if kind == "map.update" and d is Dictionary and d.has("hunt"):
			for i in range(data.get("list", []).size() - 1, -1, -1):
				var x: Dictionary = data.list[i]
				if int(x.q) == int(d.q) and int(x.r) == int(d.r):
					if d.hunt == null:
						data.list.remove_at(i)
					else:
						x.merge(d.hunt, true)
		elif kind in ["hunt.batch", "alliance.update"]:
			if not await _load():
				return
		else:
			return
		if is_instance_valid(m) and UI.top_modal() == m:
			UI.refresh_modal()
	G.pushed.connect(heard)
	m.tree_exiting.connect(func():
		if G.pushed.is_connected(heard):
			G.pushed.disconnect(heard))

func _reload() -> void:
	if await _load() and UI.top_modal() != null and UI.top_modal().has_meta("hunt"):
		UI.refresh_modal(true)

func _build(b: Node) -> void:
	var list: Array = data.get("list", [])
	var bar := UI.row(b, 14)
	bar.custom_minimum_size.y = 48
	bar.add_child(GuildLook.icon("g_hourglass", 42, "时"))
	bar.add_child(UI.wide(GuildLook.clock(float(data.get("end", G.now())), "距换批  ", _reload)))
	bar.add_child(GuildLook.caption("会产生真实战损", 28, GuildLook.AMBER))
	GuildLook.segments(b, TIERS.map(func(t): return [t[0], "%s %d" % [t[1], list.filter(func(x): return x.tier == t[0]).size()]]), tier, func(k):
		tier = k
		unfolded = false
		UI.refresh_modal(true))
	if tier == "rally":
		_rallies(b)
		return
	var shown := list.filter(func(x): return x.tier == tier)
	var home = G.player.home
	if home != null:
		var at := Vector2i(int(home.q), int(home.r))
		shown.sort_custom(func(x, y): return _far(at, x) < _far(at, y))
	if shown.is_empty():
		GuildLook.empty(b, "本批%s野怪已全部击败" % _tier_name(tier), "i_hunt", "换批后会有新的猎物")
		_rallies(b)
		return
	# 默认盯住最近的一只；点下方名单即换
	var on := shown.find_custom(func(x): return x.id == picked)
	_prey(b, shown[maxi(on, 0)])
	_rallies(b)
	if shown.size() > 1:
		GuildLook.heading(b, "其余%s野怪" % _tier_name(tier))
	var rest := range(shown.size()).filter(func(i): return i != maxi(on, 0))
	for i in rest if unfolded else rest.slice(0, NEAR):
		_prey_row(b, shown[i])
	if rest.size() > NEAR and not unfolded:
		b.add_child(GuildLook.secondary("显示其余 %d 只" % (rest.size() - NEAR), func():
			unfolded = true
			UI.refresh_modal(true)))

func _rallies(b: Node) -> void:
	var rallies: Array = data.get("rallies", [])
	if rallies.is_empty() and tier != "rally":
		return
	GuildLook.heading(b, "当前集结")
	if rallies.is_empty():
		b.add_child(GuildLook.caption("暂无狩猎集结，可在野怪卡片中发起。", 27, GuildLook.MUTED))
		return
	for r in rallies:
		rally_card(b, r)

func _tier_name(id: String) -> String:
	for t in TIERS:
		if t[0] == id:
			return t[1]
	return "狩猎"

func _far(at: Vector2i, x: Dictionary) -> int:
	var d := at - Vector2i(int(x.q), int(x.r))
	return maxi(maxi(absi(d.x), absi(d.y)), absi(d.x + d.y))

func camp(id: String) -> String:
	return G.find(G.cfg.camps, id).get("arm", "")

func _where(x: Dictionary) -> String:
	return "距主城 %d 格" % _far(Vector2i(int(G.player.home.q), int(G.player.home.r)), x) if G.player.home != null else G.xy(x.q, x.r)

func _prey(b: Node, x: Dictionary) -> void:
	var base := GuildLook.panel("card", 2, 2)
	b.add_child(base)
	var art := Control.new()
	art.custom_minimum_size.y = 470
	art.clip_contents = true
	base.add_child(art)
	var pic := UI.picture("res://art/boss/hunt_%s.jpg" % x.tier, Vector2.ZERO)
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.add_child(pic)
	UI.cover(pic)
	var tone := Color("120d0a")
	var veil := UI.image(UI.wash([Color(tone, 0), Color(tone, 0.15), Color(tone, 0.97)], [0.0, 0.42, 0.72]))
	art.add_child(veil)
	UI.cover(veil)
	GuildLook.rim(art)
	var v := UI.col(art, 10)
	UI.cover(v)
	v.alignment = BoxContainer.ALIGNMENT_END
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.offset_left = 28
	v.offset_right = -28
	v.offset_bottom = -24
	var top := UI.row(v, 14)
	top.add_child(GuildLook.caption(x.name, 46, GuildLook.GOLD, true))
	top.add_child(GuildLook.status("%d级" % int(x.level), "amber"))
	UI.spacer(top)
	top.add_child(GuildLook.caption(_where(x), 28, GuildLook.IVORY))
	v.add_child(GuildLook.progress(float(x.hp), float(x.max), 24, "hunt.hp.%s" % x.id))
	var facts := UI.row(v, 10)
	facts.add_child(UI.wide(GuildLook.caption("血量 %s / %s" % [UI.num(x.hp), UI.num(x.max)], 28, GuildLook.IVORY)))
	facts.add_child(GuildLook.caption("惧 %s   ·   克 %s" % [camp(x.weak), camp(x.strong)], 28, GuildLook.GREEN))
	v.add_child(GuildLook.caption("单波最高战力 %s" % UI.num(x.power), 27, GuildLook.MUTED))
	var going := _going(x)
	# 名单往下翻时看不见上面的画，底部写明打的是哪一只
	var foot := GuildLook.dock(b)
	foot.add_child(UI.mid(GuildLook.caption("目标   %s %d级   ·   %s" % [x.name, int(x.level), _where(x)], 27, GuildLook.MUTED)))
	var row := UI.row(foot, 14)
	row.add_child(GuildLook.glyph("g_pin", "前往地图", func(): guild.visit(x), 100))
	var go := GuildLook.button("发起集结" if going.is_empty() else "查看集结", func():
		if going.is_empty():
			await _start(x)
		else:
			await detail(x), "btn_red", Vector2(0, 100), 40)
	go.disabled = G.player.allianceId == null
	row.add_child(UI.wide(go))

func _prey_row(b: Node, x: Dictionary) -> void:
	var row := GuildLook.button("", func():
		picked = x.id
		UI.refresh_modal(true), "panel", Vector2(0, 112))
	row.tooltip_text = x.name
	b.add_child(row)
	var inner := GuildLook.inset(row, 18, 20, 8, 8)
	UI.cover(inner)
	var h := UI.row(inner, 16)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(UI.art("res://art/map/hunt_%s.png" % x.tier, 92))
	var c := UI.col(h, 8)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.add_child(GuildLook.caption("%s   %d级" % [x.name, int(x.level)], 31, GuildLook.IVORY, true))
	c.add_child(GuildLook.progress(float(x.hp), float(x.max), 14))
	var note := GuildLook.caption("集结中" if not _going(x).is_empty() else _where(x), 27, GuildLook.AMBER if not _going(x).is_empty() else GuildLook.MUTED)
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(note)
	h.add_child(GuildLook.icon("g_next", 34, "›"))

## 本盟正前往此野怪的集结。
func _going(x: Dictionary) -> Dictionary:
	for r in data.get("rallies", []):
		if r.get("huntId") == x.id:
			return r
	return {}

func _start(x: Dictionary) -> void:
	if main.screen is WorldMap:
		main.screen.hunt_rally(x)
	else:
		await guild.visit(x)

## 地图上的详情：立绘、克制、血量、换批时刻与本盟集结。
func detail(x: Dictionary) -> void:
	var token := _detail_serial + 1
	_detail_serial = token
	var parent := UI.view_id()
	if not await _load() or token != _detail_serial or UI.view_id() != parent:
		return
	_listen(page(x.name, func(b):
		UI.modal_of(b).set_meta("alliance", true)
		if token != _detail_serial:
			return
		var top := Control.new()
		top.custom_minimum_size.y = 340
		top.clip_contents = true
		b.add_child(top)
		var pic := UI.picture("res://art/boss/hunt_%s.jpg" % x.tier, Vector2.ZERO)
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		top.add_child(pic)
		var tag := UI.title("%s野怪   %d级" % [_tier_name(x.tier), int(x.level)], 40, Color("f3dfae"))
		UI.outline(tag, 12)
		tag.anchor_top = 1
		tag.anchor_bottom = 1
		tag.offset_left = 22
		tag.offset_top = -76
		tag.offset_bottom = -14
		top.add_child(tag)
		var now: Array = data.list.filter(func(y): return y.id == x.id)
		if now.is_empty():
			UI.stamp(top, "已击败")
			b.add_child(GuildLook.caption("此野怪已被击败或已换批", 30, GuildLook.MUTED))
			return
		var y: Dictionary = now[0]
		b.add_child(GuildLook.caption("%s   克制 %s   被克制 %s" % [G.xy(y.q, y.r), camp(y.weak), camp(y.strong)], 29, GuildLook.BRONZE))
		var hp := GuildLook.progress(float(y.hp), float(y.max), 20, "hunt.hp.%s" % y.id)
		GuildLook.sheen(hp)
		b.add_child(hp)
		var detail_hp := UI.row(b, 4)
		detail_hp.add_child(GuildLook.caption("生命", 29, GuildLook.TEXT))
		var detail_value := GuildLook.caption("", 29, GuildLook.TEXT)
		GuildLook.number(detail_value, int(y.hp), "hunt.hp.detail.%s" % y.id)
		detail_hp.add_child(detail_value)
		detail_hp.add_child(GuildLook.caption(" / %s    单波最高战力 %s" % [UI.num(y.max), UI.num(y.power)], 29, GuildLook.TEXT))
		var status := UI.slot(b, 58)
		status.add_child(GuildLook.clock(float(data.end), "距换批  ", _reload))
		b.add_child(GuildLook.note("会产生真实战损，未击杀时剩余血量保留到本批结束。", 27, GuildLook.AMBER))
		var r := _going(y)
		if r.is_empty():
			GuildLook.dock(b).add_child(GuildLook.button("发起集结", func(): _start(y), "btn_red", Vector2(0, 100), 40))
		else:
			rally_card(b, r, GuildLook.dock(b))))

## 一支狩猎集结：发起人、参与人数、兵力、出发或抵达倒计时，以及加入／退出／解散。
func rally_card(b: Node, r: Dictionary, foot: Node = null) -> void:
	var v := GuildLook.card(b, 24, 18)
	var x: Dictionary = r.get("hunt", {})
	var tier_name: String = _tier_name(str(x.get("tier", ""))) if not x.is_empty() else ""
	v.add_child(GuildLook.caption("狩猎%s  %s" % ["·" + tier_name if tier_name != "" else "", x.get("name", "目标已消失")], 32, GuildLook.IVORY, true))
	if r.get("target") != null:
		v.add_child(GuildLook.caption(G.xy(r.target.q, r.target.r), 26, GuildLook.MUTED))
	var people: Array = r.get("participants", [r.leader])
	v.add_child(GuildLook.caption("发起人  %s    参与人数  %d    部队兵力  %s" % [guild.who(r.leader), people.size(), UI.num(r.get("size", 0))], 27, GuildLook.TEXT))
	if not x.is_empty():
		v.add_child(GuildLook.caption("目标生命  %s / %s" % [UI.num(x.hp), UI.num(x.max)], 27, GuildLook.MUTED))
	var waiting: bool = G.now() < float(r.depart)
	var status := UI.slot(v, 62)
	var countdown := UI.countdown(float(r.at), float(r.depart), "出发倒计时  ", _reload) if waiting else UI.countdown(float(r.depart), float(r.end), "行军中  距抵达  ", _reload)
	status.add_child(countdown)
	if countdown.get_child_count() > 1 and countdown.get_child(1) is ProgressBar:
		GuildLook.sheen(countdown.get_child(1))
	v.add_child(GuildLook.note("真实战损，到点自动出发" if waiting else "真实战损，行军中", 26, GuildLook.AMBER))
	var participants := GuildLook.secondary("参与者", func(): guild.pages.war._names(people, []))
	var line := UI.row(v if foot == null else foot, 10)
	line.add_child(GuildLook.glyph("g_pin", "前往地图", func(): guild.visit(r.target), 76))
	var action: Button = guild.pages.war.rally_button(r, waiting)
	action.custom_minimum_size.y = 76
	action.add_theme_font_size_override("font_size", 31)
	GuildLook.button_style(action, "btn_red" if action.text == "加入集结" else "btn_dark")
	for k in [participants, action]:
		line.add_child(UI.wide(k))

