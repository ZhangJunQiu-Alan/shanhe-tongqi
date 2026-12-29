extends Control

signal entered

var address := ""
var top_inset := 0.0
var _box: VBoxContainer
var _panel: VBoxContainer
var _status: Label
var _stage := "title"
var _tab := "auth.login"
var _busy := false:
	set(value):
		if value == _busy:
			return
		_busy = value
		if _panel == null:
			return
		for b in _panel.find_children("*", "Button", true, false):
			if value:
				b.set_meta("was_disabled", b.disabled)
				b.disabled = true
			elif b.has_meta("was_disabled"):
				b.disabled = b.get_meta("was_disabled")
				b.remove_meta("was_disabled")
var _auto := false
var _realms: Array = []
var _realm := {}
var _cinema: Control
var _typed_username := ""

func _ready() -> void:
	UI.cover(self)
	add_child(_clouds())
	_box = VBoxContainer.new()
	_box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_box.offset_left = 80
	_box.offset_right = -80
	_box.offset_top = 65 + top_inset
	_box.offset_bottom = -110
	add_child(_box)
	var header := UI.row(_box)
	var space := Control.new()
	space.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(space)
	var language := UI.button("中文" if Lang.en else "English", func():
		Lang.use("zh" if Lang.en else "en")
		language_label())
	language.name = "Language"
	language.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	header.add_child(language)
	UI.spacer(_box)
	var title := Control.new()
	title.custom_minimum_size.y = 180
	_box.add_child(title)
	var ink := UI.mid(UI.title("山河同契", 128, Color("f0ddb2")))
	ink.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	UI.cover(ink)
	UI.outline(ink, 7)
	ink.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var brush := UI.shader("title_ink")
	ink.material = brush
	ink.resized.connect(func(): brush.set_shader_parameter("width", ink.size.x))
	title.add_child(ink)
	var reveal := create_tween()
	reveal.tween_method(func(v: float): brush.set_shader_parameter("progress", v), 0.0, 1.0, 0.92).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	reveal.tween_callback(func(): ink.material = null)
	var hold := Button.new()
	hold.flat = true
	hold.focus_mode = FOCUS_NONE
	hold.mouse_default_cursor_shape = CURSOR_ARROW
	hold.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	title.add_child(hold)
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = 2.0
	hold.add_child(timer)
	hold.button_down.connect(func():
		if not _busy:
			timer.start())
	hold.button_up.connect(timer.stop)
	timer.timeout.connect(_address)
	var subtitle := UI.mid(UI.label("The Covenant", 36, UI.BRONZE))
	subtitle.name = "Subtitle"
	subtitle.visible = Lang.en
	_box.add_child(subtitle)
	UI.spacer(_box)
	_panel = UI.col(_box, 12)
	_status = UI.mid(UI.label("", 30, Color("f7cf9d"), true))
	_box.add_child(_status)
	_status.custom_minimum_size.y = 48
	UI.outline(_status, 5)
	var notice := G.login_notice
	G.login_notice = ""
	_view("form" if G.manual_login else "title")
	_status.text = notice
	if not address.is_empty() and notice.is_empty() and not G.manual_login:
		_restore.call_deferred()

func language_label() -> void:
	_box.find_child("Language", true, false).text = "中文" if Lang.en else "English"
	_box.get_node("Subtitle").visible = Lang.en
	if _stage == "realms" and not _busy:
		_view("realms")

func _clouds() -> ColorRect:
	var v := ColorRect.new()
	UI.cover(v)
	var cloud := NoiseTexture2D.new()
	cloud.width = 256
	cloud.height = 256
	cloud.seamless = true
	var noise := FastNoiseLite.new()
	noise.frequency = 0.013
	cloud.noise = noise
	var mat := UI.shader("sky")
	mat.set_shader_parameter("cloud", cloud)
	v.material = mat
	return v

func _view(next: String) -> void:
	_stage = next
	UI.clear(_panel)
	if next == "title":
		_panel.add_child(UI.button("点击进入", func():
			if not _busy:
				_view("form"), true))
	elif next == "form":
		_form()
	elif next == "bind":
		_bind()
	elif next == "realms":
		if not G.username.is_empty():
			_panel.add_child(UI.mid(UI.label(Lang.say("账号 {0}").replace("{0}", G.username), 34, UI.BRONZE)))
		# 只有一个区时不必选
		if _realms.size() > 1:
			_panel.add_child(UI.button(_realm_text(_realm), _choose))
		_panel.add_child(UI.button("开始游戏", _start, true, _available(_realm)))
		_panel.add_child(UI.button("切换账号", func():
			if not _busy:
				G.switch_account()))

static func password_field(box: Container, hint: String) -> LineEdit:
	var row := UI.row(box)
	var field := UI.field(hint, 64, 88, "", true)
	field.secret = true
	field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD # 免得输入法记住密码
	row.add_child(field)
	var toggle := UI.glyph("g_eye", "显示密码", func():
		field.secret = not field.secret
		row.get_child(1).icon = UI.tex("res://art/guild/%s.png" % ("g_eye" if field.secret else "g_eye_off")))
	row.add_child(toggle)
	return field

func _form() -> void:
	var card := UI.card(_panel)
	UI.tabs(card, [["auth.login", "登录"], ["auth.register", "注册"]], _tab, func(k):
		if not _busy:
			_tab = k
			_view("form"))
	var user := UI.field("用户名", 16, 88, _typed_username if not _typed_username.is_empty() else G.saved_username(address), true)
	user.name = "Username"
	card.add_child(user)
	var password := password_field(card, "密码")
	var remember := [G.remember_username(address)]
	card.add_child(UI.toggle(func(): return "记住账号：开" if remember[0] else "记住账号：关", func(): remember[0] = not remember[0]))
	if _tab == "auth.register":
		card.add_child(UI.label("用户名可用中文、字母或数字，至多 8 个汉字或 16 个字母，也是你在游戏里的名字。密码用 8–64 个字符。", 28, UI.DIM, true))
	var submit := func():
		user.release_focus()
		password.release_focus()
		_typed_username = user.text
		_auth(_tab, {"username": user.text.strip_edges(), "password": password.text}, remember[0])
	password.text_submitted.connect(func(_text): submit.call())
	card.add_child(UI.button("登录" if _tab == "auth.login" else "注册", submit, true))

## 旧版本的设备存档：设好用户名和密码方可继续。
func _bind() -> void:
	var card := UI.card(_panel)
	card.add_child(UI.title("绑定账号", 38, UI.BRONZE))
	card.add_child(UI.label("请为现有角色设置用户名和密码，游戏进度会保留。", 28, UI.DIM, true))
	var user := UI.field("用户名", 16, 88, _typed_username, true)
	user.name = "Username"
	card.add_child(user)
	var password := password_field(card, "密码")
	card.add_child(UI.label("用户名可用中文、字母或数字，至多 8 个汉字或 16 个字母，也是你在游戏里的名字。密码用 8–64 个字符。", 28, UI.DIM, true))
	var submit := func():
		if _busy:
			return
		user.release_focus()
		password.release_focus()
		_typed_username = user.text
		_busy = true
		_status.text = "正在连接……"
		var r := await G.lobby("account.bind", {"username": user.text.strip_edges(), "password": password.text})
		if r.ok:
			G.update_account(r.data, true)
			await _enter_lobby(true)
		else:
			_busy = false
			_status.text = r.error.message
	password.text_submitted.connect(func(_text): submit.call())
	card.add_child(UI.button("确认", submit, true))
	card.add_child(UI.button("使用其他账号", func():
		if not _busy:
			G.switch_account()))

func _enter_lobby(at_once: bool) -> void:
	var r := await G.lobby("realm.list")
	_busy = false
	if not r.ok:
		_lobby_error(r)
		return
	_realms = r.data.realms
	_realm = G.find(_realms, r.data.selected)
	_status.text = ""
	_view("realms")
	if _auto or at_once and _realms.size() == 1:
		await _start()

func _address() -> void:
	UI.modal("服务器地址", func(b):
		var field := UI.field("服务器地址", 200, 88, address, true)
		b.add_child(field)
		b.add_child(UI.button("确认", func():
			if field.text.strip_edges().is_empty():
				return
			address = field.text.strip_edges()
			_typed_username = ""
			UI.close_all()
			_view("form")
			_status.text = "", true)), 0.42)

func _restore() -> void:
	if _busy:
		return
	await _auth("auto" if _auto else "saved")

func _auth(method: String, data := {}, remember := true) -> void:
	if _busy:
		return
	_busy = true
	_status.text = "正在连接……"
	var r := await G.sign_in(address, method, data, remember)
	if r.ok and G.username.is_empty() and not G.dev:
		_busy = false
		_status.text = ""
		_view("bind")
	elif r.ok:
		await _enter_lobby(method in ["auth.login", "auth.register"])
	else:
		_busy = false
		_status.text = "" if r.error.code == "EMPTY" else ("登录已过期，请重新登录" if method == "saved" and r.error.code == "AUTH" else r.error.message)
		if method == "auto" or method == "saved" and r.error.code != "EMPTY":
			_view("form")

func _available(r: Dictionary) -> bool:
	return not r.is_empty() and (r.status != "full" or r.role != null)

func _realm_text(r: Dictionary) -> String:
	if r.is_empty():
		return "选择区服"
	var status: String = {"open": "流畅", "busy": "拥挤", "full": "满员"}[r.status]
	return "%s  ·  %s  ·  %d/%d" % [G.realm_label(int(r.number)), Lang.say(status), int(r.count), int(r.cap)]

func _choose() -> void:
	if _busy:
		return
	_busy = true
	_status.text = "正在连接……"
	var result := await G.lobby("realm.list")
	_busy = false
	if not result.ok:
		_lobby_error(result)
		return
	_status.text = ""
	_realms = result.data.realms
	UI.modal("选择区服", func(b):
		for r in _realms:
			var row := UI.card(b)
			row.add_child(UI.button(_realm_text(r), func():
				_realm = r
				UI.close_modal()
				_view("realms"), r.id == _realm.id, _available(r)))
			row.add_child(UI.label("第 %d 赛季 · 第 %d 天" % [int(r.season), int(r.day)], 28, UI.DIM))
			if r.role != null:
				var role := UI.label("%s  ·  %s" % [r.role.name, Lang.say("主城 {0} 级").replace("{0}", str(int(r.role.keep)))], 28, UI.BRONZE)
				role.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
				row.add_child(role))

func _lobby_error(r: Dictionary) -> void:
	if r.error.code == "AUTH":
		G.return_to_login("登录已过期，请重新登录")
	else:
		_status.text = r.error.message

func _start() -> void:
	if _busy or not _available(_realm):
		return
	_busy = true
	_status.text = "正在连接……"
	var d := await G.lobby("realm.enter", {"realmId": _realm.id})
	_busy = false
	if not d.ok:
		_lobby_error(d)
	elif d.data.get("needsName", false):
		_status.text = ""
		if _auto:
			await _create_role("P" + Crypto.new().generate_random_bytes(4).hex_encode().left(7))
		else:
			_name_role()
	else:
		_arrive(d.data)

static func random_name() -> String:
	if Lang.en:
		return ["Oak", "Fox", "Iron", "Ash", "Red", "Grey", "Ice", "Gold", "Mist"].pick_random() + ["Oak", "Ash", "Sky", "Sun", "Fox", "Bay", "Elm", "Dew", "Owl", "Ray"].pick_random() + str(randi_range(0, 9))
	return ["林", "周", "陈", "江", "沈", "顾", "许", "陆"].pick_random() + ["云", "明", "清", "雨", "子", "晓", "若", "长"].pick_random() + ["山", "川", "舟", "安", "阳", "远", "宁", "秋", "月"].pick_random()

func _name_role() -> void:
	UI.modal("创建角色", func(b):
		b.add_child(UI.label("用户名已被本区其他角色使用，请另取一个角色名。至多 8 个汉字或 16 个字母、数字。", 30, UI.DIM, true))
		var row := UI.row(b)
		var field := UI.field("角色名", 16, 88, "", true)
		row.add_child(field)
		row.add_child(UI.button("随机取名", func(): field.text = random_name()))
		var error := UI.label("", 28, Color("f7cf9d"), true)
		b.add_child(error)
		var confirm := func():
			field.release_focus()
			error.text = "正在连接……"
			await _create_role(field.text.strip_edges(), error)
		field.text_submitted.connect(func(_text): confirm.call())
		b.add_child(UI.button("确认", confirm, true)), 0.43)

func _create_role(text: String, error: Label = null) -> void:
	if _busy:
		return
	_busy = true
	var d := await G.lobby("realm.enter", {"realmId": _realm.id, "name": text})
	_busy = false
	if d.ok:
		UI.close_all()
		_arrive(d.data)
	elif d.error.code in ["AUTH", "FULL"] or not is_instance_valid(error):
		UI.close_all()
		_lobby_error(d)
	else:
		error.text = d.error.message

func _arrive(d: Dictionary) -> void:
	_busy = true
	_box.hide()
	if _auto:
		_finish(d)
		return
	Sfx.play("open", 0.0)
	_cinema = Control.new()
	_cinema.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_cinema.mouse_filter = MOUSE_FILTER_STOP
	add_child(_cinema)
	var city := UI.picture("res://art/scenes/city2_low.jpg", Vector2.ZERO)
	UI.cover(city)
	_cinema.add_child(city)
	city.pivot_offset = size / 2.0
	city.scale = Vector2.ONE * 1.02
	var mist := _clouds()
	_cinema.add_child(mist)
	var shutter := ColorRect.new()
	shutter.color = Color(0.07, 0.05, 0.035)
	UI.cover(shutter)
	_cinema.add_child(shutter)
	var skip := UI.button("跳过", func(): _finish(d))
	_cinema.add_child(skip)
	skip.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	skip.position -= Vector2(195, 135)
	_cinema.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_finish(d))
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(shutter, "modulate:a", 0.0, 0.65)
	t.tween_property(mist, "modulate:a", 0.0, 1.15)
	t.tween_property(city, "scale", Vector2.ONE * 1.14, 1.5)
	t.finished.connect(func(): _finish(d))

func _finish(d: Dictionary) -> void:
	if is_queued_for_deletion():
		return
	G.enter_game(d, int(_realm.number))
	queue_free()
	entered.emit()
