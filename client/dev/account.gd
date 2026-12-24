extends Node
## 换机迁移与注销，全程真连服务器。不打进安装包。
var main
var out := ""

func _shot(n: String) -> void:
	await get_tree().create_timer(0.5).timeout
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])

func _ready() -> void:
	await get_tree().process_frame
	if get_tree().root.has_meta("erased"):
		await _shot("3-login")
		print("BACK AT LOGIN ", G.online == false)
		get_tree().quit()
		return
	while not G.online or main.current == "":
		await get_tree().create_timer(0.2).timeout
	UI.close_all()
	var id: String = G.player.id
	await main.panels._transfer()
	await _shot("1-code")
	var d = await G.req("account.code")
	print("BAD ", await G.login(G.host, "AAAA-AAAA-AAAA"))
	print("MOVED ", await G.login(G.host, d.code) == "", " SAME ", G.player.id == id)
	UI.close_all()
	main.panels._erase()
	await _shot("2-erase")
	var e: LineEdit = UI._modals.back().find_children("*", "LineEdit", true, false)[0]
	e.text = G.player.name
	get_tree().root.set_meta("erased", true)
	for b in UI._modals.back().find_children("*", "Button", true, false):
		if b.text == "永久注销":
			b.pressed.emit()
