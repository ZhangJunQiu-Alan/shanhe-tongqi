extends "res://dev/tour.gd"
## 版本拦截与提示、故意出错并上报。须连真服务器（node src/main.ts），借本机的 server/data/release.json 换公告。
## --die 进城后就地强退，下次启动应报闪退；--die=paused 先退到后台再强退，不应报。

var _file := ProjectSettings.globalize_path("res://") + "../server/data/release.json"

func _release(d: Dictionary) -> void:
	var f := FileAccess.open(_file, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()

func _press(text: String) -> void:
	for b in main.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			b.pressed.emit()
			return
	print("MISSING ", text)

func _dialog(name_: String) -> void:
	for i in 100:
		if UI.has_modal():
			break
		await wait(0.1)
	await shot(name_)
	print("DIALOG ", name_, " ", UI.has_modal(), " online ", G.online)

func _ready() -> void:
	delay = 0.9
	if has("die") or arg("die") != "":
		_release({})
		await ready_up(2.0)
		if arg("die") == "paused":
			get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
		OS.kill(OS.get_process_id())
		return
	Watch._seen = ""
	var notes := {"zh": "一、大地图添了山川与渡口。\n二、修正集结到时不发兵。", "en": "1. Mountains and fords on the world map.\n2. Rallies now depart on time."}
	_release({"latest": "9.9.9", "min": "9.0.0", "notes": notes})
	await _dialog("1-must-ask")
	UI.close_modal()
	await shot("2-login", 0.5)
	_release({"latest": "9.9.9", "min": "9.0.0", "url": "https://example.com/shanhe.apk", "notes": notes})
	_press("进入游戏")
	await _dialog("3-must-url")
	UI.close_modal()
	await wait(0.5)
	_release({"latest": "9.9.9", "url": "https://example.com/shanhe.apk", "notes": notes})
	_press("进入游戏")
	await _dialog("4-new-url")
	Watch._seen = ""
	UI.close_modal()
	await ready_up(1.0)
	print("ONLINE ", G.online)
	_release({"latest": "9.9.9"})
	Watch.gate()
	await _dialog("5-new-ask")
	UI.close_all()
	print("AGAIN ", await Watch.gate() == "", " ", UI.has_modal())
	for i in 3:
		_blunder()
	push_error("probe %s token %s at %s 粮草" % [G.player.name, G.session().token, G.host])
	Watch._send_in = 6.0
	await wait(0.2)
	print("PENDING ", Watch._pending)
	main.panels.more()
	await wait(0.6)
	var s: ScrollContainer = UI.top_modal().find_children("*", "ScrollContainer", true, false)[0]
	s.scroll_vertical = 900
	await shot("6-setting", 0.6)
	while not Watch._pending.is_empty():
		await wait(0.5)
	print("SENT")
	DirAccess.remove_absolute(_file)
	get_tree().quit()

func _blunder() -> void:
	var d := {}
	d.nothing.here()
