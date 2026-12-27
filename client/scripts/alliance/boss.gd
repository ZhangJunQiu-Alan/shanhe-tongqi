extends "page.gd"
## 世界BOSS：舆图选目标、目标详情、两榜与出战。伤害和次数仍由服务器裁定。

const SPOTS := {"center": "中心", "nw": "西北", "ne": "东北", "sw": "西南", "se": "东南"}
const STATUS := {"alive": "讨伐中", "killed": "已击杀", "expired": "已结束", "": "待刷新"}
const HOUR := 3600000.0
# m_boss.jpg 五座石台台面的中心，按图宽高之比；兽脚落在此处
const STAND := {"nw": Vector2(0.20, 0.245), "ne": Vector2(0.795, 0.245), "center": Vector2(0.50, 0.52),
	"sw": Vector2(0.195, 0.76), "se": Vector2(0.79, 0.76)}

var info := {}
var detail := {}
var ranking := "all"
var selected_id := ""
var _busy := false
var _select_serial := 0
var _modal: Control

func _bj(at: float) -> String:
	var t := Time.get_datetime_dict_from_unix_time(int(at / 1000) + 8 * 3600)
	return "%d月%d日 %02d:%02d" % [t.month, t.day, t.hour, t.minute]

func hours() -> String:
	var s := int(cfg.boss.start)
	var e := s + int(cfg.boss.hours)
	return "每日北京时间 %02d:00 刷新，%s%02d:00 截止" % [s, "次日 " if e >= 24 else "", e % 24]

func _next() -> float:
	var c = info.get("cycle")
	if c != null and float(c.next) > G.now():
		return float(c.next)
	var day := 24 * HOUR
	var s := floorf((G.now() + 8 * HOUR) / day) * day - 8 * HOUR + float(cfg.boss.start) * HOUR
	return s if s > G.now() else s + day

func _running() -> bool:
	return info.get("list", []).any(func(x): return x.status == "alive")

func _load() -> bool:
	var d = await guild.request("boss.info")
	if d != null:
		info = d
	return d != null

func open(id := "") -> void:
	if id != "":
		if await _load():
			await _open_selected(id)
		return
	var m := await load_page("世界BOSS", _overview, _load, true)
	if m == null:
		return
	_modal = m
	_listen(m)
	await _pick()

## 选中的目标还在本轮就留着，否则改选仍可讨伐的一只。
func _pick() -> void:
	var pick := selected_id
	if pick == "" or not info.get("list", []).any(func(x): return x.id == pick):
		var live: Array = info.get("list", []).filter(func(x): return x.status == "alive")
		pick = live[0].id if not live.is_empty() else info.get("list", [])[0].id if not info.get("list", []).is_empty() else ""
	if pick != "":
		await _select(pick)

func _open_selected(id: String) -> void:
	var m := _modal
	if not is_instance_valid(m) or not m in UI._modals:
		m = page("世界BOSS", _overview, true)
		_modal = m
		_listen(m)
	await _select(id)

## 血量、轮次和榜单推送只更新当前目标，页面重画会保留滚动位置。
func _listen(m: Control) -> void:
	var heard := func(kind: String, data):
		if kind == "boss.update" and data is Dictionary:
			for x in info.get("list", []):
				if x.id == data.get("id"):
					x.merge(data, true)
			if detail.get("boss", {}).get("id", "") == data.get("id", ""):
				await _refetch()
		elif kind == "boss.cycle":
			await _renew()
		else:
			return
		if is_instance_valid(m) and UI.top_modal() == m:
			UI.refresh_modal()
	G.pushed.connect(heard)
	m.tree_exiting.connect(func():
		if G.pushed.is_connected(heard):
			G.pushed.disconnect(heard))

func _reload() -> void:
	if await _renew():
		_redraw()

## 轮次已变：旧详情作废，重取后再选目标。
func _renew() -> bool:
	if not await _load():
		return false
	detail = {}
	await _pick()
	return true

## 只重画 BOSS 页自己，不碰压在上面的窗口。
func _redraw() -> void:
	if is_instance_valid(_modal) and UI.top_modal() == _modal:
		UI.refresh_modal(true)

func _select(id: String) -> void:
	if id == "":
		return
	var token := _select_serial + 1
	_select_serial = token
	var d = await guild.request("boss.detail", {"bossId": id}, true)
	if token != _select_serial or d == null:
		return
	if selected_id != id:
		ranking = "all"
	selected_id = id
	detail = d
	_redraw()

func view(id: String) -> void:
	await open(id)

func _refetch() -> void:
	if selected_id == "":
		return
	var id := selected_id
	var d = await guild.request("boss.detail", {"bossId": id}, true)
	if d != null and selected_id == id and detail.get("boss", {}).get("id", "") == id:
		detail = d
		_redraw()

func _overview(b: Node) -> void:
	_build_map(b)
	var c = info.get("cycle")
	var open_now: bool = c != null and float(c.end) > G.now() and _running()
	var bar := UI.row(b, 14)
	bar.custom_minimum_size.y = 48
	bar.add_child(GuildLook.icon("g_hourglass", 42, "时"))
	bar.add_child(UI.wide(GuildLook.clock(float(c.end), "本轮剩余  ", _reload) if open_now else GuildLook.clock(_next(), "距下次开放  ", _reload)))
	bar.add_child(GuildLook.icon("g_swords", 42, "战"))
	bar.add_child(GuildLook.caption("剩余挑战 %d/%d" % [int(info.get("left", 0)), int(info.get("limit", cfg.boss.times))], 30, GuildLook.AMBER if int(info.get("left", 0)) > 0 else GuildLook.MUTED))
	var x := _selected_boss()
	if x.is_empty():
		GuildLook.empty(b, "神兽尚未现世", "i_boss", hours())
	else:
		_selected_detail(b, x)

func _build_map(parent: Node) -> void:
	var map := Control.new()
	map.clip_contents = true
	parent.add_child(map)
	var bg := UI.image(GuildLook.texture("m_boss", "jpg"))
	map.add_child(bg)
	UI.cover(bg)
	var stands := {}
	for spot in ["nw", "ne", "center", "sw", "se"]:
		stands[spot] = _map_target(map, spot)
	GuildLook.rim(map)
	var place := func():
		map.custom_minimum_size.y = roundf(map.size.x * 0.5556)
		for spot in stands:
			var k: Button = stands[spot]
			k.position = Vector2(map.size.x, map.custom_minimum_size.y) * STAND[spot] - Vector2(k.size.x / 2, k.size.y - 62)
	map.resized.connect(place)
	place.call_deferred()

func _map_target(map: Control, spot: String) -> Button:
	var x: Dictionary = _target(spot)
	var active: bool = not x.is_empty() and x.id == selected_id
	var alive: bool = x.get("status", "") == "alive"
	var side := 230 if spot == "center" else 156
	var k := GuildLook.button("", func(): await _select(str(x.get("id", ""))), "", Vector2(side + 40, side + 40))
	k.size = k.custom_minimum_size
	k.tooltip_text = str(_spec(spot).get("name", SPOTS[spot]))
	map.add_child(k)
	if active:
		var halo := UI.image(load("res://art/ui/glow.png"))
		halo.modulate = Color(1.0, 0.72, 0.3, 0.6)
		k.add_child(halo)
		UI.cover(halo)
		var breath := halo.create_tween().set_loops()
		breath.tween_property(halo, "modulate:a", 0.3, 1.4).set_trans(Tween.TRANS_SINE)
		breath.tween_property(halo, "modulate:a", 0.6, 1.4).set_trans(Tween.TRANS_SINE)
	var beast := UI.art("res://art/map/boss_%s.png" % spot, side)
	beast.position = Vector2(20, 0)
	beast.size = Vector2(side, side)
	beast.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if not alive:
		beast.modulate = Color(0.42, 0.42, 0.45)
	k.add_child(beast)
	var plate := GuildLook.status(k.tooltip_text if alive or x.is_empty() else "%s·%s" % [k.tooltip_text, "已伏诛" if x.status == "killed" else "已离去"], "red" if active else "gray")
	k.add_child(plate)
	plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	return k

func _target(spot: String) -> Dictionary:
	for x in info.get("list", []):
		if x.spot == spot:
			return x
	return {}

func _spec(spot: String) -> Dictionary:
	for x in cfg.boss.list:
		if x.spot == spot:
			return x
	return {}

func _selected_boss() -> Dictionary:
	if selected_id != "" and detail.get("boss", {}).get("id", "") == selected_id:
		return detail.boss
	for x in info.get("list", []):
		if x.id == selected_id:
			return x
	return {}

func _selected_detail(b: Node, x: Dictionary) -> void:
	var alive: bool = x.get("status", "") == "alive"
	var base := GuildLook.panel("card", 2, 2)
	b.add_child(base)
	var art := Control.new()
	art.custom_minimum_size.y = 400
	art.clip_contents = true
	base.add_child(art)
	var pic := UI.picture("res://art/boss/%s.jpg" % x.get("spot", "center"), Vector2.ZERO)
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.add_child(pic)
	# 画幅比框高，偏上取景，头脸才露得出来
	var frame := func(): pic.set_deferred("size", Vector2(art.size.x, art.size.x * 760.0 / 1080.0)); pic.position.y = -(art.size.x * 760.0 / 1080.0 - art.size.y) * 0.18
	art.resized.connect(frame)
	var tone := Color("120d0a")
	var veil := UI.image(UI.wash([Color(tone, 0), Color(tone, 0.1), Color(tone, 0.95)], [0.0, 0.4, 0.85]))
	art.add_child(veil)
	UI.cover(veil)
	GuildLook.rim(art)
	var v := UI.col(art, 8)
	UI.cover(v)
	v.alignment = BoxContainer.ALIGNMENT_END
	v.offset_left = 28
	v.offset_right = -28
	v.offset_bottom = -20
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := UI.row(v, 14)
	top.add_child(GuildLook.caption(str(x.get("name", "")), 46, GuildLook.GOLD, true))
	top.add_child(GuildLook.status("%d级" % int(x.get("level", 0)), "amber"))
	UI.spacer(top)
	top.add_child(GuildLook.caption("%s / %s" % [UI.num(x.get("hp", 0)), UI.num(x.get("max", 0))] if alive else STATUS.get(x.get("status", ""), ""), 30, GuildLook.IVORY))
	v.add_child(GuildLook.progress(float(x.get("hp", 0)), float(x.get("max", 1)), 26, "boss.hp.%s" % x.id))
	GuildLook.segments(b, [["all", "全服伤害榜"], ["guild", "同盟伤害榜"]], ranking, func(k):
		ranking = k
		UI.refresh_modal(true))
	_ranking(b)
	var foot := UI.foot(b, 212)
	var mine = detail.get("mine")
	foot.add_child(UI.mid(GuildLook.caption("尚未挑战，模拟战损，不扣真实兵力" if mine == null else "我的伤害 %s   ·   %s   ·   模拟战损，不扣真实兵力" % [UI.num(mine.n), "未上榜" if mine.place == null else "第%d名" % int(mine.place)], 27, GuildLook.MUTED)))
	var row := UI.row(foot, 14)
	for y in [["奖励", _rewards], ["地图", func(): guild.visit(x)]]:
		var k := GuildLook.secondary(y[0], y[1])
		k.custom_minimum_size = Vector2(190, 104)
		row.add_child(k)
	var left := int(info.get("left", 0))
	var go := GuildLook.button("选择部队攻击" if alive and left > 0 else "次数已用完" if alive else "已不可挑战", func(): await attack(x.id, str(x.name)), "btn_red", Vector2(0, 104), 42)
	go.disabled = not alive or left <= 0
	row.add_child(UI.wide(go))

func _ranking(b: Node) -> void:
	var rows: Array = detail.get("all", []) if ranking == "all" else detail.get("guild", [])
	if ranking == "guild" and G.player.allianceId == null:
		GuildLook.empty(b, "加入同盟后可查看同盟伤害榜", "i_empty")
		return
	if rows.is_empty():
		GuildLook.empty(b, "暂无伤害记录", "i_empty")
		return
	for r in rows:
		var p := GuildLook.card(b, 24, 18, "row_on" if r.id == G.player.id else "panel")
		var h := UI.row(p, 10)
		h.add_child(GuildLook.medal(int(r.place)))
		h.add_child(UI.avatar(r, 76))
		var c := UI.col(h, 2)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_child(GuildLook.trim(GuildLook.caption(str(r.name), 29, GuildLook.GREEN if r.id == G.player.id else GuildLook.TEXT, true)))
		if ranking == "all":
			c.add_child(GuildLook.trim(GuildLook.caption(str(r.get("alliance", "无同盟")) if str(r.get("alliance", "")) != "" else "无同盟", 26, GuildLook.MUTED)))
		h.add_child(GuildLook.trim(GuildLook.caption(UI.num(r.n), 31, GuildLook.IVORY)))

func _rewards() -> void:
	var r: Dictionary = detail.get("rewards", {})
	GuildLook.popup("奖励档位 · %s" % detail.get("boss", {}).get("name", "世界BOSS"), func(b):
		b.add_child(GuildLook.caption("个人名次奖励", 34, GuildLook.GOLD, true))
		var from := 1
		for t in r.get("rank", []):
			var c := UI.card(b, UI.BRONZE)
			c.add_child(line("其余参与者" if t.top == null else "第%d名" % int(t.top) if from == int(t.top) else "第%d–%d名" % [from, int(t.top)], GuildLook.BRONZE, 30))
			c.add_child(UI.amounts(t.rewards))
			if t.top != null:
				from = int(t.top) + 1
		if not r.get("extra", []).is_empty():
			b.add_child(GuildLook.caption("高名次额外奖励", 34, GuildLook.GOLD, true))
			for t in r.extra:
				var c := UI.card(b, UI.BRONZE)
				c.add_child(line("前%d名另得" % int(t.top), GuildLook.BRONZE, 30))
				c.add_child(UI.amounts(t.rewards))
		b.add_child(GuildLook.caption("通关奖励", 34, GuildLook.GOLD, true))
		var clear := UI.card(b, UI.BRONZE)
		clear.add_child(UI.label("被击杀后，攻击过此只且攻击时在同盟中的玩家可得", 27, GuildLook.TEXT, true))
		clear.add_child(UI.amounts(r.get("clear", {})))
		clear.add_child(UI.label("同盟贡献 +%d，记入攻击时所在、现仍在的同盟" % int(r.get("contribution", 0)), 27, GuildLook.MUTED, true))
		for x in ["未击杀到期，两榜名次奖励%s" % ("规则待定" if r.get("rankOnExpire") == null else "照常发放" if r.rankOnExpire else "不发放"),
			"同一轮内，同一称号或头像框只发一次", "伤害相同时，先达到者名次在前"]:
			b.add_child(UI.label(x, 27, GuildLook.MUTED, true)), 0.82)

func attack(id: String, name_: String) -> void:
	var from := UI.view_id()
	if info.is_empty() and not await _load():
		return
	main.panels.pick_team("挑战 · %s" % name_, func(team):
		if _busy:
			return
		_busy = true
		var modal := UI.top_modal()
		var d = await guild.request("boss.attack", {"bossId": id, "teamId": team})
		_busy = false
		if d == null:
			return
		info.left = int(d.left)
		for x in info.get("list", []):
			if x.id == id:
				x.merge(d.boss, true)
		UI.close_if(modal)
		await _refetch()
		if UI.view_id() == from:
			_result(d, name_)
		else:
			UI.toast("讨伐%s：本次伤害 %s" % [name_, UI.num(d.damage)]))

func _result(d: Dictionary, name_: String) -> void:
	GuildLook.popup("讨伐结果", func(b):
		var t := GuildLook.caption("本次伤害  %s" % UI.num(d.damage), 46, GuildLook.IVORY, true)
		UI.center(t)
		b.add_child(t)
		var c := UI.card(b, UI.BRONZE)
		c.add_child(line("模拟伤亡  %s" % UI.num(d.report.get("lost", 0)), GuildLook.TEXT, 31))
		c.add_child(line("真实兵力损失：0", GuildLook.GREEN, 34))
		c.add_child(UI.label("世界BOSS为模拟出战，部队不扣兵、不产生伤兵。", 27, GuildLook.MUTED, true))
		b.add_child(line("剩余挑战次数  %d/%d" % [int(d.left), int(info.get("limit", cfg.boss.times))], GuildLook.BRONZE, 30))
		if d.boss.status == "killed":
			b.add_child(line("%s已被击败！" % name_, GuildLook.GREEN, 32))
		UI.share(b, [GuildLook.secondary("查看战报", func():
			UI.close_all()
			await main.panels.play(d.report)
			await open(d.boss.id)), GuildLook.button("确定", UI.close_modal, "btn_red", Vector2(0, 76), 34)], 12), 0.5)

