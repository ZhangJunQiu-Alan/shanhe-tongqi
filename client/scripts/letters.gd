extends Node
## 往来音信：世界、同盟、私信，随话可附坐标与战报。
var main
var channel := "world"
var peer := {}

func open(which := "world", who := {}) -> void:
	if which == "alliance" and G.player.allianceId == null:
		UI.toast("尚未加入同盟")
		return
	channel = which
	peer = who
	if which == "friends":
		await _friends()
		return
	var args := {"channel": channel}
	if channel == "private":
		args.to = peer.id
	var d = await G.req("chat.history", args)
	if d == null:
		return
	var lines: Array = d.messages
	var here := channel
	var with: String = peer.get("id", "")
	var m := UI.modal(peer.name if channel == "private" else "聊天", func(b):
		_head(b)
		var r := UI.row(b)
		var e := LineEdit.new()
		e.placeholder_text = "说点什么"
		e.max_length = 180
		e.custom_minimum_size.y = 88
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(e)
		var send := func():
			if e.text.strip_edges() == "":
				return
			var out := {"channel": here, "text": e.text.strip_edges()}
			if here == "private":
				out.to = with
			if await G.req("chat.send", out) != null:
				if is_instance_valid(e):
					e.clear()
					e.release_focus()
				UI.refresh_modal(true)
		r.add_child(UI.button("发送", send, true))
		e.text_submitted.connect(func(_t): send.call())
		var recent := lines.slice(-60)
		recent.reverse()
		for x in recent:
			if not x.playerId in G.player.get("blocked", []):
				_message(b, here, x)
		if G.player.get("blocked", []).size():
			b.add_child(UI.button("解除全部屏蔽（%d 人）" % G.player.blocked.size(), func():
				for id in G.player.blocked.duplicate():
					await G.req("player.unblock", {"playerId": id})
				UI.close_modal()
				await open(here, peer))), 0.86)
	var hear := func(kind, msg):
		if kind == "chat.message" and msg.channel == here and (here != "private" or with in [msg.playerId, msg.to]):
			lines.append(msg)
			UI.refresh_modal()
	G.pushed.connect(hear)
	m.tree_exited.connect(func(): G.pushed.disconnect(hear))

func unread() -> int:
	var n := 0
	for x in G.player.get("peers", {}).values():
		n += int(x.unread)
	return n

func _head(b: Node) -> void:
	var n := unread()
	var h := UI.row(b, 6)
	for x in [["world", "世界"], ["alliance", "同盟"], ["friends", "私信 %d" % n if n else "私信"]]:
		var k := UI.button(x[1], func():
			UI.close_modal()
			await open(x[0]), channel == x[0] or (channel == "private" and x[0] == "friends"))
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(k)

func _message(b: Node, here: String, x: Dictionary) -> void:
	var mine: bool = x.playerId == G.player.id
	var h := UI.row(UI.card(b, UI.BRONZE if mine else UI.EDGE), 16)
	var v := UI.col(h, 4)
	v.add_child(UI.label("%s   %s" % [x.name, main.panels._when(x.at)], 26, UI.BRONZE if mine else UI.DIM))
	var said := UI.label(x.text, 32, UI.TEXT, true)
	said.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(said)
	var link = x.get("link")
	if link != null:
		if link.kind == "pos":
			v.add_child(UI.button("前往（%d，%d）" % [int(link.q), int(link.r)], func():
				if not G.map_open():
					UI.toast("尚未出城，不能前往")
					return
				UI.close_all()
				await main.go("world")
				main.screen.focus(Vector2i(int(link.q), int(link.r)))))
		else:
			v.add_child(UI.button("观战：%s · %s" % [Lang.say(link.title), Lang.say({"win": "胜", "loss": "败", "draw": "平"}[link.won])], func():
				var d = await G.req("report.shared", {"id": link.id})
				if d != null:
					UI.close_all()
					main.panels.play(d.report)))
	if not mine:
		var k := UI.button("…", func(): _speaker(here, x))
		k.custom_minimum_size = Vector2(84, 72)
		k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(k)

## 对某人的发言：私信、结交、屏蔽或举报。
func _speaker(here: String, x: Dictionary) -> void:
	UI.modal(x.name, func(b):
		b.add_child(UI.label("“%s”" % x.text, 32, UI.TEXT, true))
		person(b, {"id": x.playerId, "name": x.name})
		b.add_child(UI.label("举报缘由", 28, UI.BRONZE))
		var g := UI.grid(b, 3)
		for reason in ["辱骂", "广告", "诈骗", "色情", "其他"]:
			var k := UI.button(reason, func():
				var args := {"channel": here, "messageId": x.id, "reason": reason}
				if here == "private":
					args.to = x.playerId
				if await G.req("chat.report", args) != null:
					UI.close_modal()
					UI.toast("已收到举报，管理员会复核"))
			k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g.add_child(k)
		b.add_child(UI.label("屏蔽后不再看到此人发言，对方不会得知。", 28, UI.DIM, true))
		b.add_child(UI.button("屏蔽此人", func():
			if await G.req("player.block", {"playerId": x.playerId}) != null:
				UI.close_modal()
				UI.refresh_modal(true)
				UI.toast("已屏蔽 %s" % x.name), true)), 0.66)

func person(b: Node, who: Dictionary) -> void:
	var r := UI.row(b)
	var known: bool = who.id in G.player.get("friends", [])
	for k in [UI.button("私信", func():
		UI.close_modal()
		await open("private", who), true), UI.button("绝交" if known else "结交", func():
		if await G.req("friend.remove" if known else "friend.add", {"playerId": who.id}) != null:
			UI.toast("已不再往来" if known else "已结为好友")
			UI.refresh_modal(true))]:
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(k)

func _friends() -> void:
	var d = await G.req("friend.list")
	if d == null:
		return
	var s := {"rows": d.rows, "found": null, "name": ""}
	UI.modal("聊天", func(b):
		_head(b)
		var r := UI.row(b)
		var e := LineEdit.new()
		e.text = s.name
		e.placeholder_text = "按名号寻人"
		e.max_length = 16
		e.custom_minimum_size.y = 88
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(e)
		r.add_child(UI.button("寻访", func():
			s.name = e.text.strip_edges()
			if s.name == "":
				return
			var x = await G.req("player.find", {"name": s.name})
			if x != null:
				s.found = x.rows
				UI.refresh_modal(true), true))
		if s.found != null:
			b.add_child(UI.title("寻得", 36))
			if s.found.is_empty():
				b.add_child(UI.label("查无此人", 30, UI.DIM))
			for x in s.found:
				_card(b, x)
		b.add_child(UI.title("往来之人", 36))
		if s.rows.is_empty():
			b.add_child(UI.label("还没有往来之人。可在聊天中点「…」结交，或按名号寻访。", 30, UI.DIM, true))
		for x in s.rows:
			_card(b, x), 0.86)

func _card(b: Node, x: Dictionary) -> void:
	var n := int(x.get("unread", 0))
	var v := UI.card(b, UI.BRONZE if n else UI.EDGE)
	var h := UI.row(v)
	h.add_child(UI.label(x.name, 34, UI.BRONZE if n else UI.TEXT))
	if n:
		h.add_child(UI.label("未读 %d" % n, 26, Color("e0a552")))
	UI.spacer(h)
	h.add_child(UI.label("%s   功勋 %s" % [x.alliance if x.alliance != null else "未入盟", UI.num(x.merit)], 26, UI.DIM))
	person(v, x)

## 把坐标或战报发到某处。
func share(link: Dictionary) -> void:
	var d = await G.req("friend.list")
	if d == null:
		return
	UI.modal("传告何处", func(b):
		var e := LineEdit.new()
		e.placeholder_text = "附言"
		e.max_length = 60
		e.custom_minimum_size.y = 84
		b.add_child(e)
		var to := [["world", "世界", ""]]
		if G.player.allianceId != null:
			to.push_front(["alliance", "同盟", ""])
		for x in d.rows:
			to.append(["private", x.name, x.id])
		for x in to:
			b.add_child(UI.button(x[1], func():
				var said := e.text.strip_edges()
				var args := {"channel": x[0], "link": link, "text": said if said != "" else Lang.say("请看此处" if link.kind == "pos" else "请看此战")}
				if x[2] != "":
					args.to = x[2]
				if await G.req("chat.send", args) != null:
					UI.close_modal()
					UI.toast("已送达"), x[0] == "alliance")), 0.6)
