extends "res://dev/tour.gd"
## --auto --drive=截图目录 --chat [--player-id=同区角色]

func _ready() -> void:
	await ready_up(1.0, "city")
	await rich(4)
	await wait(5.0)
	UI.close_all()
	var letters = main.panels.letters
	var ticker: Control = letters.ticker()
	var id := arg("player-id", G.player.id)
	var other = await G.req("player.card", {"playerId": id})
	if other == null:
		get_tree().quit(1)
		return
	var avatar: String = other.heroes[0].id if not other.heroes.is_empty() else ""
	var sample := {"channel": "world", "playerId": id, "name": other.name, "keep": other.keep, "hero": avatar, "at": G.now()}
	sample.merge({"id": "tour-chat-1", "text": "有人一起打野怪吗？"})
	letters._push("chat.message", sample)
	await shot("chat-ticker", 0.35)
	await letters.open("world")
	var second := sample.duplicate()
	second.merge({"id": "tour-chat-2", "text": "我在这附近。", "link": {"kind": "pos", "q": 30, "r": 40}, "at": G.now()}, true)
	letters._push("chat.message", second)
	for x in [["孟青", 14, "leader", "h3", "晚上八点集结打烟萝关，能来的在同盟里报名。"], ["阿九", 11, "member", "h13", "收到"], ["石头", 8, null, "h22", "新人求带，主城 8 级，每天都在线。"]]:
		letters._push("chat.message", {"id": x[0], "channel": "world", "playerId": x[0], "name": x[0], "keep": x[1], "alliance": "长风" if x[2] != null else null, "role": x[2], "hero": x[3], "text": x[4], "at": G.now()})
	await shot("chat-realm", 0.6)
	letters.card.show_card(other, second)
	await shot("chat-card", 0.45)
	await letters.open("private")
	await shot("chat-private-list", 0.3)
	if id != G.player.id:
		await letters.open("private", {"id": id, "name": other.name})
		await shot("chat-conversation", 0.3)
	get_tree().quit()
