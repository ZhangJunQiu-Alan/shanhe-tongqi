extends "res://dev/tour.gd"
## 游客绑定与注销，全程真连服务器。不打进安装包。

func _ready() -> void:
	delay = 0.5
	await get_tree().process_frame
	if get_tree().root.has_meta("erased"):
		await shot("3-login")
		print("BACK AT LOGIN ", G.online == false)
		get_tree().quit()
		return
	while not G.online or main.current == "":
		await wait(0.2)
	UI.close_all()
	var id: String = G.player.id
	main.panels._account_credentials(true)
	await shot("1-bind")
	var d = await G.req("account.bind", {"username": "tour_" + str(randi()), "password": Crypto.new().generate_random_bytes(16).hex_encode()})
	if d != null:
		G.update_account(d, true)
	print("BOUND ", d != null, " SAME ", G.player.id == id)
	UI.close_all()
	main.panels._erase()
	await shot("2-erase")
	var e: LineEdit = UI._modals.back().find_children("*", "LineEdit", true, false)[0]
	e.text = G.player.name
	get_tree().root.set_meta("erased", true)
	for b in UI._modals.back().find_children("*", "Button", true, false):
		if b.text == "永久注销":
			b.pressed.emit()
