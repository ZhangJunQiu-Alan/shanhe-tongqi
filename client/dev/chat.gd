extends "res://dev/tour.gd"
## --auto --drive=截图目录 --chat [--player-id=同区角色]

func _ready() -> void:
	await ready_up(1.0, "city")
	var letters = main.panels.letters
	var ticker: Control = letters.ticker()
	if ticker.get_parent() == null:
		main.hud.add_child(ticker)
		main.hud.move_child(ticker, main.nav.get_index())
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
	await shot("chat-realm", 0.35)
	letters.card.show_card(other, second)
	await shot("chat-card", 0.45)
	await letters.open("private")
	await shot("chat-private-list", 0.3)
	if id != G.player.id:
		await letters.open("private", {"id": id, "name": other.name})
		await shot("chat-conversation", 0.3)
	get_tree().quit()
