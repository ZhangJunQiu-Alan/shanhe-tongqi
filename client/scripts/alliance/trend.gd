extends Node

const Look := preload("look.gd")
const Atlas := preload("res://scripts/world/atlas.gd")
const UNIT := {"gathers": "全区采集", "camps": "击败野怪", "cities": "占领城池", "gates": "占领关隘", "kills": "全区杀敌", "gathersHigh": "高级采集", "great": "攻下四档城池", "throne": "攻下天衡"}

var main
var tier := 1
var data := {}
var map_data := {}
var _page: Control
var _refreshing := false
var _failed := false
var _claiming := {}
var _clock: Label
var _ends_at := 0.0
var _last_second := -1

func _ready() -> void:
	set_process(false)

## 进大地图时取一次，城关可攻档次要用
func load_() -> bool:
	var d = await G.req("trend.list", {}, true)
	if d == null:
		return false
	data = d
	tier = int(d.tier)
	return true

func open() -> void:
	if _page in UI._modals:
		return
	_failed = false
	_page = Look.screen("天下大势", _build).modal
	_page.remove_meta("alliance")
	var body: Control = _page.get_meta("body")
	body.modulate.a = 0.0
	body.create_tween().tween_property(body, "modulate:a", 1.0, 0.14)
	await refresh()

func refresh() -> void:
	if _refreshing or (_page not in UI._modals and main.current != "world"):
		return
	_refreshing = true
	_failed = false
	if _page != null and UI.top_modal() == _page and data.is_empty():
		UI.refresh_modal(true)
	var d = await main.panels.guild.request("trend.list", {}, true)
	_failed = d == null
	if d != null:
		data = d
		tier = int(d.get("tier", 1))
	if _page in UI._modals and _world() != null:
		var map = await main.panels.guild.request("map.powers", {}, true)
		map_data = map if map != null else {}
	_refreshing = false
	if _page != null and UI.top_modal() == _page:
		UI.refresh_modal(true)

func _world() -> WorldMap:
	return main.screen as WorldMap if main.current == "world" else null

func _build(b: Node) -> void:
	if _failed:
		var retry := Look.secondary("读取失败，重试", refresh)
		retry.custom_minimum_size.y = 88
		b.add_child(Look.centered(retry))
	if data.is_empty():
		if not _failed:
			Look.loading(b)
		return
	var rows: Array = data.get("rows", [])
	var index := int(data.get("index", 0))
	var available: Array = rows.filter(func(x): return _claimable(x))
	if rows.is_empty():
		Look.empty(b, "暂无天下大势", "i_trend")
		return
	if index >= 0 and index < rows.size():
		_current(b, rows[index], G.find(G.cfg.trends, rows[index].id), available)
	else:
		var card := Look.card(b, 24, 24)
		card.add_child(Look.caption("天下大势已结束", 38, Look.IVORY, true))
		card.add_child(Look.caption("已开放%d档城关" % tier, 28, Look.MUTED))
		_claim_action(Look.dock(b), available)
	if not map_data.is_empty() and _world() != null:
		Look.link(b, "势力分布", "i_trend", _powers)
	Look.heading(b, "大势进程")
	var road := UI.col(b, 0)
	for i in rows.size():
		var stage: Dictionary = G.find(G.cfg.trends, rows[i].id)
		_stage(road, rows[i], stage, i == index, i == 0, i == rows.size() - 1)

func _current(b: Node, x: Dictionary, stage: Dictionary, available: Array) -> void:
	var card := Look.card(b, 0, 0, "card", 0)
	var art := Control.new()
	art.custom_minimum_size.y = 190
	art.clip_contents = true
	card.add_child(art)
	Look.backdrop_of(art, "s_camp", 0.96, 0)
	var banner := Look.inset(art, 28, 28, 24, 24)
	UI.cover(banner)
	var header := UI.col(banner, 5)
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(Look.caption("当前目标", 27, Look.GOLD))
	header.add_child(Look.trim(Look.caption(stage.get("name", ""), 46, Look.IVORY, true)))
	var intro := Look.note(stage.get("intro", ""), 28, Look.IVORY)
	intro.max_lines_visible = 2
	header.add_child(intro)
	var body := UI.col(Look.inset(card, 24, 24, 20, 24), 12)
	var status := UI.row(body, 14)
	status.add_child(UI.wide(Look.trim(Look.caption(_condition(x, stage), 30, Look.GOLD, true))))
	var current := Look.caption("", 32, Look.IVORY, true)
	status.add_child(Look.number(current, int(x.value), "trend.%s.value" % x.id))
	status.add_child(Look.caption("/ " + UI.num(x.goal), 28, Look.MUTED))
	body.add_child(Look.progress(float(x.value), float(x.goal), 20, "trend.%s.progress" % x.id))
	var terms := UI.row(body, 14)
	_clock = Look.caption("", 28, Look.MUTED)
	_ends_at = float(x.end)
	_last_second = -1
	terms.add_child(_clock)
	_update_clock()
	set_process(_ends_at > G.now())
	UI.spacer(terms)
	var opens := int(stage.get("opens", 0))
	terms.add_child(Look.caption("达成开放%d档城关" % opens if opens > tier else "已开放%d档城关" % tier, 28, Look.GOLD))
	body.add_child(UI.amounts(stage.get("rewards", {})))
	_claim_action(Look.dock(b), available)

func _process(_delta: float) -> void:
	if not is_instance_valid(_clock) or _page == null or UI.top_modal() != _page or not _clock.is_visible_in_tree() or not get_window().has_focus():
		set_process(false)
		return
	_update_clock()
	if G.now() >= _ends_at:
		set_process(false)
		refresh()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and is_instance_valid(_clock) and _page != null and UI.top_modal() == _page:
		set_process(true)

func _update_clock() -> void:
	var seconds := maxi(0, ceili((_ends_at - G.now()) / 1000.0))
	if seconds == _last_second:
		return
	_last_second = seconds
	if seconds == 0:
		_clock.text = "结算中"
	elif seconds >= 86400:
		_clock.text = "剩余 %d天 %02d:%02d:%02d" % [seconds / 86400, seconds / 3600 % 24, seconds / 60 % 60, seconds % 60]
	else:
		_clock.text = "剩余 " + UI.duration(seconds * 1000.0)

func _stage(parent: Node, x: Dictionary, stage: Dictionary, active: bool, first: bool, last: bool) -> void:
	var row := UI.row(parent, 14)
	var done = x.get("done")
	var reached: bool = done != null and done.get("ok", false)
	var tone := Look.GOLD if reached or active else Look.MUTED
	var marker := Control.new()
	marker.custom_minimum_size.x = 52
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(marker)
	marker.draw.connect(func():
		var at := Vector2(26, 61)
		marker.draw_line(Vector2(26, at.y if first else 0.0), Vector2(26, at.y if last else marker.size.y), Color(tone, 0.7), 2)
		marker.draw_circle(at, 24, Look.GROUND)
		marker.draw_arc(at, 23, 0, TAU, 32, tone, 2, true))
	marker.resized.connect(marker.queue_redraw)
	var symbol := Look.icon("g_check" if reached else "g_lock" if done == null and not active else "g_hourglass" if active else "g_minus", 40, "◆")
	marker.add_child(symbol)
	symbol.position = Vector2(6, 41)
	symbol.modulate = tone
	var cell := UI.col(row, 0)
	var button := Look.button("", _detail.bind(x.id), "row_on" if active else "panel", Vector2(0, 122))
	button.tooltip_text = str(stage.get("name", ""))
	cell.add_child(button)
	var frame := Look.inset(button, 24, 24, 8, 8)
	UI.cover(frame)
	var line := UI.row(frame, 12)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var copy := UI.col(line, 3)
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.add_child(Look.trim(Look.caption(str(stage.get("name", "")), 32, Look.IVORY if active else tone, true)))
	var condition := "%s %s" % [_condition(x, stage), UI.num(x.goal)]
	copy.add_child(Look.trim(Look.caption(condition, 27, Look.MUTED)))
	line.add_child(Look.icon("g_next", 40, "›"))
	if not last:
		Look.gap(cell, 8)

func _condition(_x: Dictionary, stage: Dictionary) -> String:
	return UNIT.get(stage.get("metric", ""), str(stage.get("name", "")))

func _detail(id: String) -> void:
	Look.popup(str(G.find(G.cfg.trends, id).get("name", "")), func(b):
		var x := G.find(data.get("rows", []), id)
		if x.is_empty():
			Look.empty(b, "目标已结束", "i_trend")
			return
		var stage := G.find(G.cfg.trends, id)
		var card := Look.card(b, 24, 24)
		card.add_child(Look.note(stage.get("intro", ""), 29, Look.IVORY))
		card.add_child(Look.note("%s %s" % [_condition(x, stage), UI.num(x.goal)], 28))
		var done = x.get("done")
		if done != null:
			card.add_child(Look.caption("已达成" if done.ok else "未达成", 29, Look.GOLD if done.ok else Look.MUTED))
		if int(stage.get("opens", 0)) > 0:
			card.add_child(Look.note("达成开放%d档城关" % int(stage.opens), 28, Look.GOLD))
		card.add_child(UI.amounts(stage.get("rewards", {})))
		if x.get("claimed", false):
			card.add_child(Look.caption("奖励已领取", 28, Look.GREEN))
		elif _claimable(x):
			_claim_button(card, x.id, "领取奖励"), 0.54)

func _claimable(x: Dictionary) -> bool:
	var done = x.get("done")
	return done != null and done.get("ok", false) and not x.get("claimed", false)

func _claim_action(parent: Node, available: Array) -> void:
	if available.size() == 1:
		_claim_button(parent, available[0].id, "领取大势奖励")
	elif available.size() > 1:
		var rewards := Look.button("大势奖励（%d）" % available.size(), _reward_list, "btn_red", Vector2(0, 88), 34)
		parent.add_child(rewards)

func _reward_list() -> void:
	Look.popup("大势奖励", func(b):
		var rows: Array = data.get("rows", []).filter(func(x): return _claimable(x))
		if rows.is_empty():
			Look.empty(b, "奖励已领完", "i_trend")
		for x in rows:
			var stage := G.find(G.cfg.trends, x.id)
			var card := Look.card(b, 24, 24)
			card.add_child(Look.trim(Look.caption(str(stage.get("name", "")), 32, Look.IVORY, true)))
			card.add_child(UI.amounts(stage.get("rewards", {})))
			_claim_button(card, x.id, "领取奖励"), 0.64)

func _claim_button(parent: Node, id: String, title: String) -> void:
	var button := Look.button(title, _claim.bind(id), "btn_red", Vector2(0, 88), 34)
	button.disabled = _claiming.has(id)
	parent.add_child(button)

func _claim(id: String) -> void:
	var row := G.find(data.get("rows", []), id)
	if _claiming.has(id) or not _claimable(row):
		return
	var modal := UI.top_modal()
	_claiming[id] = true
	UI.refresh_modal(true)
	var d = await main.panels.guild.request("trend.claim", {"id": id})
	_claiming.erase(id)
	if d != null:
		var current := G.find(data.get("rows", []), id)
		if not current.is_empty():
			current.claimed = true
		UI.reward_toast(d.rewards)
		if is_instance_valid(modal) and UI.top_modal() == modal:
			UI.sparks(modal.size * Vector2(0.5, 0.46), Look.GOLD, 18)
	if is_instance_valid(modal) and UI.top_modal() == modal:
		UI.refresh_modal(true)

func _powers() -> void:
	var world := _world()
	if world == null or map_data.is_empty():
		return
	var map := map_data
	var view := {"mode": "power", "zoom": 1.0, "off": Vector2.ZERO, "draw": null, "color": 0, "hunt": false}
	Look.popup("势力分布", func(b):
		var atlas := Atlas.new()
		atlas.world = world
		atlas.powers = map
		atlas.s = view
		atlas.custom_minimum_size.y = 520
		b.add_child(atlas)
		var controls := UI.row(b, 12)
		for step in [["缩小", 0.625], ["放大", 1.6]]:
			var factor := float(step[1])
			var zoom := Look.secondary(step[0], func(): atlas._magnify(factor, atlas.size / 2))
			zoom.custom_minimum_size.y = 88
			controls.add_child(UI.wide(zoom))
		_rank_stats(b, map), 0.88)

func _rank_stats(b: Node, map: Dictionary) -> void:
	var owned := {}
	var cities: Dictionary = map.get("cities", {})
	var gates := 0
	for id in cities:
		var ally = cities[id]
		owned[ally] = int(owned.get(ally, 0)) + 1
		if G.find(G.cfg.map.cities, id).get("kind", "") == "gate":
			gates += 1
	var rows: Array = map.get("alliances", []).duplicate()
	b.add_child(Look.note("同盟 %d  ·  已占城池 %d  ·  已占关隘 %d" % [rows.size(), cities.size() - gates, gates], 28))
	rows.sort_custom(func(x, y): return int(owned.get(x.id, 0)) > int(owned.get(y.id, 0)))
	for i in mini(5, rows.size()):
		var x: Dictionary = rows[i]
		var row := UI.row(Look.card(b, 24, 12, "row_on" if x.id == G.player.allianceId else "panel"), 12)
		row.add_child(Look.icon("g_castle", 40, "◇"))
		row.add_child(UI.wide(Look.trim(Look.caption("【%s】%s" % [x.tag, x.name], 29, Look.IVORY, true))))
		row.add_child(Look.caption("%d座" % int(owned.get(x.id, 0)), 28, Look.GOLD))

## 武勋：与人交战即得，胜败皆计，每周结算。
func valor(b: Node) -> void:
	var p := G.player
	var now := int(p.weekly.get("valor", 0))
	var got := int(p.get("valorClaimed", 0))
	var list: Array = G.cfg.war.valor
	var v := UI.card(b, UI.BRONZE)
	var h := UI.row(v)
	h.add_child(UI.title("本周武勋", 38))
	UI.spacer(h)
	h.add_child(UI.title(UI.num(now), 44, Color("f0cf8c")))
	v.add_child(UI.label("与其他玩家交战，按杀敌与战损结算武勋，战败也可获得。", 27, UI.DIM, true))
	if got >= list.size():
		v.add_child(UI.label("本周武勋已领完。", 28, UI.GREEN))
		return
	var x: Dictionary = list[got]
	v.add_child(UI.bar(mini(now, int(x.need)), float(x.need), 14))
	var r := UI.row(v)
	r.add_child(UI.label("第 %d 档 · %s" % [got + 1, UI.num(x.need)], 28))
	UI.spacer(r)
	v.add_child(UI.amounts(x.rewards))
	r.add_child(UI.button("领取", func(): await main.panels.ledger._claim("valor.claim", {}), true, now >= int(x.need)))

func ready() -> bool:
	var got := int(G.player.get("valorClaimed", 0))
	return got < G.cfg.war.valor.size() and int(G.player.weekly.get("valor", 0)) >= int(G.cfg.war.valor[got].need)
