extends Node

const CHANNELS := {"world": "本区", "alliance": "同盟", "war": "战争", "private": "私信"}
const LINKS := {"player": "玩家", "city": "城池", "build": "工事", "rally": "集结", "boss": "世界BOSS", "hunt": "同盟狩猎"}
const GONE := {"player": "该玩家已不存在", "city": "该城池已不存在", "build": "该工事已被拆除", "rally": "该集结已出发、解散或结束", "boss": "该世界BOSS已被击败或已离开", "hunt": "该狩猎目标已被击杀或已换批"}

var main
var card := preload("res://scripts/social/card.gd").new()
var channel := "world"
var peer := {}
var _layer: Control
var _rail: VBoxContainer
var _body: VBoxContainer
var _rows: VBoxContainer
var _field: LineEdit
var _tabs := {}
var _counts := {}
var _latest := {}
var _ticker: PanelContainer
var _strip: HBoxContainer
var _tag: Button
var _serial := 0
var _shown := {}
var _marking := false
var _read_again := false
var _attach := {}
var _pending := {}
var _conversations := {}
var _searching := false
var _loading := false

func _ready() -> void:
	card.main = main
	add_child(card)
	G.pushed.connect(_push)
	G.player_changed.connect(_badges)
	G.alliance_changed.connect(_membership)
	G.connection_changed.connect(func(connected):
		if connected:
			_seed_ticker()
			if _showing():
				_load())

func _membership() -> void:
	_counts.erase("alliance")
	_counts.erase("war")
	if _latest.get("channel") in ["alliance", "war"]:
		_latest = {}
		_draw_ticker(false)
	_badges()
	if _showing() and channel in ["alliance", "war"]:
		while UI.top_modal() != _layer:
			UI.close_modal()
		_load()
	if G.online:
		_seed_ticker()

func ticker() -> Control:
	if is_instance_valid(_ticker):
		return _ticker
	_ticker = PanelContainer.new()
	_ticker.custom_minimum_size.y = 84
	_ticker.clip_contents = true
	_ticker.add_theme_stylebox_override("panel", UI.skin("slab", 4))
	_ticker.tree_entered.connect(func(): _seed_ticker.call_deferred())
	_draw_ticker(false)
	return _ticker

func _seed_ticker() -> void:
	if not is_instance_valid(_ticker) or not G.online or not G.player.has("id"):
		return
	var alliance = G.player.allianceId
	var channels := ["world"]
	if G.player.allianceId != null:
		channels.append("alliance")
	for c in channels:
		var d = await G.req("chat.history", {"channel": c}, true)
		if alliance != G.player.get("allianceId"):
			return
		if d != null and not d.messages.is_empty():
			_preview(d.messages.back(), false)

func _preview(x: Dictionary, animate: bool) -> void:
	if not _latest.is_empty() and (x.id == _latest.id or float(x.at) < float(_latest.at)):
		return
	_latest = x
	_draw_ticker(animate)

func _flat(text: String, action: Callable, height := 56) -> Button:
	var b := UI.button(text, action)
	b.custom_minimum_size = Vector2(0, height)
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return b

func _draw_ticker(animate: bool) -> void:
	if not is_instance_valid(_ticker):
		return
	if is_instance_valid(_strip):
		UI.clear(_ticker)
	_strip = UI.row(_ticker, 8)
	var x := _latest
	var c: String = x.get("channel", "world")
	var visible_message: bool = not x.is_empty() and x.playerId not in G.player.get("blocked", [])
	if not visible_message:
		c = "world"
	var reveal := func():
		if c == "private" and visible_message:
			var other: String = x.get("to", "") if x.playerId == G.player.id else x.playerId
			if other != "":
				await open(c, {"id": other, "name": "" if x.playerId == G.player.id else x.name})
				return
		await open(c)
	_tag = UI.button(CHANNELS[c], reveal, c in ["alliance", "war"])
	for state in ["normal", "hover", "pressed"]:
		_tag.add_theme_stylebox_override(state, UI.skin("tab_on" if c in ["alliance", "war"] else "tab", 8))
	_tag.custom_minimum_size = Vector2(104, 68)
	_tag.add_theme_font_size_override("font_size", 28)
	_strip.add_child(_tag)
	if visible_message and not x.get("system", false):
		var name_button := _flat(x.name, func(): card.open_message(x), 68)
		name_button.custom_minimum_size.x = minf(236, UI.body_font.get_string_size(x.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x + 24)
		name_button.add_theme_color_override("font_color", UI.BRONZE)
		name_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_strip.add_child(name_button)
	var text := _flat("：%s" % x.text if visible_message else "暂无消息", reveal, 68)
	if visible_message:
		text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	text.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_strip.add_child(UI.wide(text))
	_badges()
	if animate and _ticker.is_inside_tree():
		_strip.offset_transform_enabled = true
		var tw := _strip.create_tween().set_parallel()
		tw.tween_property(_strip, "offset_transform_position:y", 0.0, 0.22).from(42.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(_strip, "modulate:a", 1.0, 0.18).from(0.25)

func unread() -> int:
	var n := 0
	for x in G.player.get("peers", {}).values():
		n += int(x.unread)
	return n

func _all_unread() -> int:
	return unread() + int(_counts.get("world", 0)) + int(_counts.get("alliance", 0)) + int(_counts.get("war", 0))

func _badges() -> void:
	if is_instance_valid(_tag):
		UI.badge(_tag, _all_unread())
	if not _showing():
		return
	for key in _tabs:
		UI.badge(_tabs[key], unread() if key == "private" else int(_counts.get(key, 0)))

func _showing() -> bool:
	return is_instance_valid(_layer) and not _layer.is_queued_for_deletion() and _layer in UI._modals

func _input(e: InputEvent) -> void:
	if not _showing() or UI.top_modal() != _layer or not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var panel: Control = _layer.get_child(0)
	if e.position.y < panel.get_global_transform_with_canvas().origin.y:
		UI.close_modal()

func open(which := "world", who := {}) -> void:
	channel = "private" if which == "friends" else which
	peer = who
	if _showing():
		while UI.top_modal() != _layer:
			UI.close_modal()
	else:
		UI.close_all()
		_layer = UI.sheet("聊天", func(_b): pass, 0.54)
		_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layer.set_meta("static", true)
		_layer.set_meta("fit", false)
		var panel: PanelContainer = _layer.get_child(0)
		panel.anchor_top = 0.46
		panel.anchor_bottom = 1.0
		panel.add_theme_stylebox_override("panel", UI.skin("panel", 28))
		var old_scroll: Control = _layer.get_meta("body").get_parent()
		var hand: VBoxContainer = old_scroll.get_parent()
		old_scroll.hide()
		var h := UI.row(hand, 14)
		h.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_rail = UI.col(h, 8)
		_rail.size_flags_horizontal = 0
		_body = UI.col(h, 8)
	await _load()

func _load() -> void:
	if not _showing():
		return
	_serial += 1
	var serial := _serial
	_counts[channel] = 0
	_pending = {}
	_loading = false
	_searching = false
	_conversations = {}
	_shown = {}
	_attach = {}
	UI.clear(_rail)
	UI.clear(_body)
	_tabs = {}
	for key in CHANNELS:
		var tab := UI.button(CHANNELS[key], func(): await open(key), channel == key)
		tab.custom_minimum_size = Vector2(132, 88)
		_rail.add_child(tab)
		_tabs[key] = tab
	var listing: bool = channel == "private" and peer.is_empty()
	var locked: bool = channel in ["alliance", "war"] and G.player.allianceId == null
	if channel == "private":
		if listing:
			var search_row := UI.row(_body, 8)
			var query := UI.field("输入玩家名搜索", 16, 70, "", true)
			search_row.add_child(query)
			var search := func():
				var q := query.text.strip_edges()
				if q == "":
					_searching = false
					await _refresh_people(serial)
					return
				var found = await G.req("player.find", {"name": q})
				if found != null and _showing() and _serial == serial:
					_searching = true
					_people(found.rows, true)
			search_row.add_child(UI.glyph("search", "搜索", search, true, 70))
			query.text_submitted.connect(func(_x): search.call())
		else:
			var bar := UI.row(_body, 8)
			bar.add_child(UI.glyph("back", "返回", func(): await open("private")))
			var name_button := card.name_button(peer.id, peer.get("name", ""))
			bar.add_child(UI.wide(name_button))
	_rows = UI.scroll(_body)
	_badges()
	if locked:
		_rows.add_child(UI.label("尚未加入同盟", 32, UI.DIM))
		return
	var loading := UI.label("正在加载…", 32, UI.DIM)
	loading.name = "status"
	_rows.add_child(loading)
	if listing:
		var list = await G.req("friend.list")
		if _showing() and _serial == serial and not _searching:
			_people(list.rows if list != null else [])
		return
	_make_composer()
	_loading = true
	var d = await G.req("chat.history", _args())
	if not _showing() or _serial != serial:
		return
	_loading = false
	loading.text = "暂无消息"
	var pending := _pending
	_pending = {}
	for x: Dictionary in d.messages if d != null else []:
		_append(x)
	for x: Dictionary in pending.values():
		_append(x)
	_scroll_end()

func _args() -> Dictionary:
	var args := {"channel": channel}
	if channel == "private":
		args.to = peer.id
	return args

func _make_composer() -> void:
	var composer := UI.row(_body, 6)
	_field = UI.field("说点什么", 180, 86, "", true)
	composer.add_child(_field)
	var tools := UI.button("＋", _attachments)
	tools.custom_minimum_size.x = 68
	composer.add_child(tools)
	var send := UI.button("发送", _send, true)
	send.custom_minimum_size.x = 112
	composer.add_child(send)
	_field.text_submitted.connect(func(_s): send.pressed.emit())

func _send() -> void:
	var field := _field
	var text := field.text.strip_edges()
	if text == "" and _attach.is_empty():
		return
	var args := _args()
	var attached := _attach
	if not attached.is_empty():
		args.link = attached
	args.text = text if text != "" else default_text(attached)
	var alliance = G.player.allianceId
	var d = await G.req("chat.send", args)
	if d == null or args.channel in ["alliance", "war"] and alliance != G.player.get("allianceId"):
		return
	if args.has("to"):
		d.message.to = args.to
	_push("chat.message", d.message)
	if _showing() and is_instance_valid(field) and field == _field and field.text.strip_edges() == text and attached == _attach:
		field.clear()
		field.placeholder_text = Lang.say("说点什么")
		_attach = {}

func _attachments() -> void:
	var field := _field
	field.release_focus()
	var home = G.player.get("home")
	var reports = await G.req("report.list")
	if not _showing() or not is_instance_valid(field) or field != _field:
		return
	UI.modal("添加附件", func(b):
		if home != null:
			b.add_child(UI.button("添加主城坐标", func(): _attach_link({"kind": "pos", "q": home.q, "r": home.r})))
		for r in reports.get("reports", []).slice(0, 12) if reports != null else []:
			b.add_child(UI.button(r.title, func(): _attach_link({"kind": "report", "id": r.id}))), 0.52)

func _attach_link(link: Dictionary) -> void:
	_attach = link
	_field.placeholder_text = Lang.say("已添加坐标" if link.kind == "pos" else "已添加战报")
	UI.close_modal()

func _people(rows: Array, search := false) -> void:
	var ids: Array = rows.map(func(x): return x.id)
	for id in _conversations.keys():
		if id not in ids:
			_conversations[id].queue_free()
			_conversations.erase(id)
	var status := _rows.get_node_or_null("status") as Label
	if status != null:
		_rows.remove_child(status)
		status.queue_free()
	if rows.is_empty():
		var empty := UI.label("未找到该玩家" if search else "暂无私信或好友", 32, UI.DIM)
		empty.name = "status"
		_rows.add_child(empty)
	for i in rows.size():
		var x: Dictionary = rows[i]
		var h: HBoxContainer = _conversations.get(x.id)
		if h == null:
			h = UI.row(_rows, 8)
			_conversations[x.id] = h
			h.add_child(UI.wide(card.name_button(x.id, x.name)))
			h.add_child(UI.button("私信", func(): await open("private", x)))
		h.get_child(0).text = x.name
		UI.badge(h.get_child(1), int(x.get("unread", 0)))
		_rows.move_child(h, i)

func _push(kind: String, data) -> void:
	if kind != "chat.message" or not G.player.has("id") or (data.channel in ["alliance", "war"] and G.player.allianceId == null) or (data.playerId != "" and data.playerId in G.player.get("blocked", [])):
		return
	var x: Dictionary = data
	card.remember(x)
	var duplicate: bool = _latest.get("id") == x.id
	_preview(x, true)
	var active: bool = _showing() and x.channel == channel
	if x.channel == "private":
		if active and peer.is_empty():
			if not _searching:
				_refresh_people.call_deferred(_serial)
			return
		active = active and peer.get("id", "") in [x.playerId, x.get("to", "")]
	if active:
		if _loading:
			_pending[x.id] = x
			if _pending.size() > 100:
				_pending.erase(_pending.keys()[0])
		elif not _shown.has(x.id):
			_append(x, true)
			_scroll_end()
		if x.channel == "private" and x.playerId != G.player.id:
			_read_peer.call_deferred()
	elif x.channel != "private" and not duplicate and x.playerId != G.player.id:
		_counts[x.channel] = int(_counts.get(x.channel, 0)) + 1
	_badges()

func _refresh_people(serial: int) -> void:
	var d = await G.req("friend.list", {}, true)
	if d != null and _showing() and _serial == serial and channel == "private" and peer.is_empty() and not _searching:
		_people(d.rows)

func _read_peer() -> void:
	while _showing() and channel == "private" and not peer.is_empty():
		if _marking:
			_read_again = true
			return
		_marking = true
		_read_again = false
		await G.req("chat.history", _args(), true)
		_marking = false
		if not _read_again:
			return

func _append(x: Dictionary, animate := false) -> void:
	if _shown.has(x.id) or x.playerId in G.player.get("blocked", []):
		return
	var status := _rows.get_node_or_null("status")
	if status != null:
		_rows.remove_child(status)
		status.queue_free()
	if x.get("system", false):
		_system(x, animate)
		return
	card.remember(x)
	var mine: bool = x.playerId == G.player.id
	var h := UI.row(_rows, 10)
	_shown[x.id] = h
	if _shown.size() > 100:
		var oldest: String = _shown.keys()[0]
		_shown[oldest].queue_free()
		_shown.erase(oldest)
	var inspect := func(): card.open_message(x)
	var avatar := UI.button("", inspect)
	avatar.custom_minimum_size = Vector2(96, 96)
	avatar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	avatar.add_child(UI.avatar(x, 96))
	if mine:
		UI.spacer(h)
	else:
		h.add_child(avatar)
	# 名字一行在气泡之上：同盟、名字、等级、时辰，点名字即看名片
	var side := UI.col(h, 2)
	side.size_flags_stretch_ratio = 5.0
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := UI.row(side, 8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.alignment = BoxContainer.ALIGNMENT_END if mine else BoxContainer.ALIGNMENT_BEGIN
	var clan = x.get("alliance")
	line.add_child(UI.title_plate(x, 185))
	var who := _flat("[%s] %s" % [clan, x.name] if clan != null and str(clan) != "" else x.name, inspect, 40)
	who.custom_minimum_size.x = minf(222, UI.body_font.get_string_size(who.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 12)
	who.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	who.add_theme_font_size_override("font_size", 28)
	who.add_theme_color_override("font_color", Color("e6c98a") if mine else Color("9cc4d8") if G.player.allianceId == null or x.playerId not in main.panels.members else Color("a9cf8d"))
	line.add_child(who)
	if x.get("role") != null and x.role != "member":
		line.add_child(UI.label(UI.nm(x.role), 24, Color("e08a5a")))
	if x.get("keep", 0) != 0:
		line.add_child(UI.label("%d级" % int(x.keep), 24, UI.BRONZE))
	line.add_child(UI.label(main.panels._when(x.at), 22, Color(UI.DIM, 0.7)))
	var content := PanelContainer.new()
	content.add_theme_stylebox_override("panel", UI.skin("slab_hot" if mine else "silk", 18))
	content.mouse_filter = Control.MOUSE_FILTER_PASS
	content.size_flags_horizontal = Control.SIZE_SHRINK_END if mine else Control.SIZE_SHRINK_BEGIN
	side.add_child(content)
	if mine:
		h.add_child(avatar)
	else:
		UI.spacer(h)
	var v := UI.col(content, 5)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var long: bool = UI.body_font.get_string_size(x.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x > 560
	var said := UI.label(x.text, 32, UI.TEXT if mine else Color("2e2118"), long)
	if long:
		said.custom_minimum_size.x = 560
	said.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(said)
	if x.get("link") != null:
		_link(v, x.link)
	_hold(content, inspect)
	if animate:
		h.create_tween().tween_property(h, "modulate:a", 1.0, 0.14).from(0.45)

## 系统消息：居中一条，不带头像与名字。
func _system(x: Dictionary, animate: bool) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.skin("slip", 14))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_child(p)
	_shown[x.id] = p
	if _shown.size() > 100:
		var oldest: String = _shown.keys()[0]
		_shown[oldest].queue_free()
		_shown.erase(oldest)
	var v := UI.col(p, 4)
	var h := UI.row(v, 10)
	h.add_child(UI.title("战况" if x.channel == "war" else "系统", 26, Color("6e1a12")))
	h.add_child(UI.label(main.panels._when(x.at), 22, Color("3d2d1e")))
	var said := UI.label(x.text, 30, Color("1c130c"), true)
	said.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(said)
	if x.get("link") != null:
		_link(v, x.link)
	if animate:
		p.create_tween().tween_property(p, "modulate:a", 1.0, 0.14).from(0.45)

func default_text(link: Dictionary) -> String:
	if link.kind == "pos":
		return Lang.say("请看此处")
	if LINKS.has(link.kind):
		return "分享%s" % LINKS[link.kind]
	return Lang.say("请看此战")

func _hold(target: Control, action: Callable) -> void:
	var point := {"start": Vector2.ZERO, "stamp": 0}
	target.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			point.stamp += 1
			if e.pressed:
				point.start = e.position
				var stamp: int = point.stamp
				await get_tree().create_timer(0.48).timeout
				if is_instance_valid(target) and point.stamp == stamp and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and UI.top_modal() == _layer:
					action.call()
		elif e is InputEventMouseMotion and point.start.distance_to(e.position) > 14:
			point.stamp += 1)

func _link(parent: Node, link: Dictionary) -> void:
	if link.kind == "pos":
		parent.add_child(UI.button("前往 %s" % G.xy(link.q, link.r), func():
			if G.map_open():
				main.visit(link)
			else:
				UI.toast("尚未出城，不能前往")))
	elif LINKS.has(link.kind):
		var b := UI.button("", func(): await look(link))
		b.custom_minimum_size = Vector2(420, 96)
		var h := UI.row(b, 10)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 16
		h.offset_right = -16
		h.add_child(UI.art("res://art/nav/%s.png" % {"player": "heroes", "city": "city", "build": "build", "rally": "drill", "boss": "sweep", "hunt": "raise"}[link.kind], 64))
		var c := UI.col(h, 0)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.alignment = BoxContainer.ALIGNMENT_CENTER
		var name_ := UI.label(str(link.get("name", "")), 28, UI.TEXT)
		name_.clip_text = true
		name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		c.add_child(name_)
		c.add_child(UI.label("%s · 点击查看现状" % LINKS[link.kind], 22, UI.DIM))
		parent.add_child(b)
	elif link.kind == "scout":
		parent.add_child(UI.button("查看侦察报告", func():
			var serial := _serial
			var d = await G.req("scout.shared", {"id": link.id})
			if d != null and serial == _serial and UI.top_modal() == _layer:
				main.panels.mailbox.report(d.report)))
	else:
		parent.add_child(UI.button("查看战报", func():
			var serial := _serial
			var d = await G.req("report.shared", {"id": link.id})
			if d != null and serial == _serial and UI.top_modal() == _layer:
				UI.close_all()
				main.panels.play(d.report)))

## 分享对象：向服务器取现状；已消失的写明原因，不错指别的对象。
func look(link: Dictionary) -> void:
	var serial := _serial
	var d = await G.req("link.open", {"kind": link.kind, "id": link.id})
	if d == null or serial != _serial or not _showing():
		return
	UI.modal(LINKS[link.kind], func(b): _state(b, link, d), 0.42)

func _state(b: Node, link: Dictionary, d: Dictionary) -> void:
	var h := UI.row(b, 16)
	h.add_child(UI.art("res://art/nav/%s.png" % {"player": "heroes", "city": "city", "build": "build", "rally": "drill", "boss": "sweep", "hunt": "raise"}[link.kind], 110))
	var c := UI.col(h, 6)
	var name_ := UI.title(str(d.get("name", link.get("name", ""))), 40, Color("f3dfae"))
	name_.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	c.add_child(name_)
	if d.gone:
		c.add_child(UI.label(GONE[link.kind], 30, Color("e0705a"), true))
		return
	if d.get("holder") != null or link.kind in ["player", "city", "build"]:
		c.add_child(UI.label(("所属同盟  %s" if link.kind != "player" else "同盟  %s") % (d.holder if d.get("holder") != null else "无"), 28, UI.DIM))
	if d.get("q") != null:
		c.add_child(UI.label("坐标  %s" % G.xy(d.q, d.r), 28, UI.DIM))
	var acts := []
	if link.kind == "player":
		acts.append(UI.button("查看名片", func(): await card.open(link.id)))
	elif link.kind == "city" and G.player.allianceId != null:
		acts.append(UI.button("城池详情", func(): await main.panels.guild.town(link.id)))
	if d.get("q") != null:
		acts.append(UI.button("前往", func():
			if G.map_open():
				main.visit({"q": d.q, "r": d.r})
			else:
				UI.toast("尚未出城，不能前往"), true))
	UI.share(b, acts)

func _scroll_end() -> void:
	var rows := _rows
	await get_tree().process_frame
	if _showing() and is_instance_valid(rows) and rows == _rows:
		var scroll: ScrollContainer = rows.get_parent()
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)

func blocked_changed() -> void:
	if is_instance_valid(_ticker):
		_draw_ticker(false)
	if _showing():
		await _load()

func share(link: Dictionary) -> void:
	var parent := UI.view_id()
	var d = await G.req("friend.list")
	if d == null or UI.view_id() != parent:
		return
	UI.modal("分享至", func(b):
		var e := UI.field("备注", 60, 84)
		b.add_child(e)
		var to := [["world", "本区", ""]]
		if G.player.allianceId != null:
			to.push_front(["war", "战争频道", ""])
			to.push_front(["alliance", "同盟", ""])
		for x in d.rows:
			to.append(["private", x.name, x.id])
		for x in to:
			b.add_child(UI.button(x[1], func():
				var said := e.text.strip_edges()
				var args := {"channel": x[0], "link": link, "text": said if said != "" else default_text(link)}
				if x[2] != "":
					args.to = x[2]
				var modal := UI.top_modal()
				var alliance = G.player.allianceId
				var got = await G.req("chat.send", args)
				if got != null and (x[0] not in ["alliance", "war"] or alliance == G.player.get("allianceId")):
					if args.has("to"):
						got.message.to = args.to
					_push("chat.message", got.message)
					UI.close_if(modal)
					UI.toast("已发送"), x[0] == "alliance")), 0.6)
