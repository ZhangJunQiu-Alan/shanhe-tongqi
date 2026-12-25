extends Node
## 设置、改名、账号与注销。
var main

const TERMS := "https://github.com/ZhangJunQiu-Alan/shanhe-tongqi/blob/main/docs/PRIVACY.md"

func _account_credentials(binding: bool) -> void:
	var caption := "绑定账号" if binding else "修改密码"
	var sheet := UI.modal(caption, func(b):
		var first: LineEdit
		var form := preload("res://scripts/account/login.gd")
		if binding:
			b.add_child(UI.label("绑定后可在其他设备登录，游戏进度会保留。", 30, UI.DIM, true))
			first = UI.field("用户名", 16, 88, "", true)
			b.add_child(first)
		else:
			first = form.password_field(b, "当前密码")
		var secret := form.password_field(b, "密码" if binding else "新密码")
		var busy := [false]
		b.add_child(UI.button("确认", func():
			if busy[0]:
				return
			busy[0] = true
			var args := {"password": secret.text}
			args["username" if binding else "current"] = first.text.strip_edges() if binding else first.text
			var d = await G.req("account.bind" if binding else "account.password", args)
			busy[0] = false
			if d != null:
				G.update_account(d, binding)
				UI.close_all()
				UI.toast("账号已绑定" if binding else "密码已修改"), true)), 0.5)
	sheet.set_meta("static", true)

func _erase() -> void:
	var sheet := UI.modal("注销账号", func(b):
		b.add_child(UI.label("注销会删除账号和所有区服的角色，无法恢复。请输入当前角色名以确认。", 30, UI.TEXT, true))
		var who := UI.label(G.player.name, 34, UI.BRONZE)
		b.add_child(who)
		var e := UI.field("", 32, 88)
		b.add_child(e)
		b.add_child(UI.button("永久注销", func():
			# 默认名号在英文界面显示为译名，照所见输入亦可
			var typed := e.text.strip_edges()
			if await G.req("account.erase", {"name": G.player.name if typed == Lang.say(G.player.name) else typed}) != null:
				UI.close_all()
				G.return_to_login("", true), true)), 0.55)
	sheet.set_meta("static", true)

func more() -> void:
	UI.modal("设置", func(b):
		var s := G.season
		b.add_child(UI.label("第 %d 赛季 · 第 %d 天 · %s" % [int(s.number), int(s.day), s.phase], 34, UI.BRONZE))
		b.add_child(UI.label("赛季共 %d 天。结束后城池、资源、兵力、科技与武将等级重置；武将、星级、修为、战法、装备、求贤令与保底进度全部保留。" % int(G.cfg.season.days), 28, UI.DIM, true))
		var r := UI.row(b)
		var e := UI.field("", 16, 88, Lang.say(G.player.name), true)
		r.add_child(e)
		r.add_child(UI.button("改名", func():
			var n := e.text.strip_edges()
			e.release_focus()
			if await G.req("player.rename", {"name": n}) != null:
				UI.toast("角色名已更改")))
		var name_: String = G.player.name
		var old_name := name_.length() == 8 and name_.begins_with("城主") and name_.substr(2).is_valid_hex_number()
		b.add_child(UI.label("首次改名免费。" if old_name else "改名消耗 1 张更名帖，现有 %d 张。" % main.panels.bag.has("rename"), 26, UI.DIM, true))
		b.add_child(UI.label("语言 / Language", 34))
		var lr := UI.row(b)
		for k in [["zh", "中文"], ["en", "English"]]:
			var lb := UI.button(k[1], func():
				Lang.use(k[0])
				UI.close_all()
				main.rebuild(), Lang.en == (k[0] == "en"))
			lb.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lr.add_child(lb)
		b.add_child(UI.label("声音与触感", 34))
		for k in [["bgm", "配乐"], ["sfx", "音效"], ["voice", "武将语音"]]:
			var vr := UI.row(b, 20)
			vr.add_child(UI.label(k[1], 30, UI.DIM))
			var sl := HSlider.new()
			sl.max_value = 1.0
			sl.step = 0.05
			sl.value = Sfx.volume[k[0]]
			sl.custom_minimum_size.y = 72
			sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sl.add_theme_stylebox_override("slider", UI.skin("bar", 8))
			for f in ["grabber_area", "grabber_area_highlight"]:
				sl.add_theme_stylebox_override(f, UI.fill("gold"))
			for f in ["grabber", "grabber_highlight"]:
				sl.add_theme_icon_override(f, UI.knob())
			sl.value_changed.connect(func(v): Sfx.set_volume(k[0], v))
			sl.drag_ended.connect(func(_c): Sfx.play("tap"))
			vr.add_child(sl)
		b.add_child(UI.toggle(func(): return "战法特写：%s" % ["每次完整播放", "每将每日完整播放一次", "仅精简播放"][Sfx.show], func():
			Sfx.show = (Sfx.show + 1) % 3
			Sfx.save()))
		b.add_child(UI.toggle(func(): return "消息推送：开" if Sfx.herald else "消息推送：关", func():
			Sfx.herald = not Sfx.herald
			Sfx.save()
			Herald.refresh(true)))
		b.add_child(UI.label("离线时，敌军来袭、同盟集结、建筑建成、队伍返回都会推送手机通知。战况约每15分钟检测一次。", 26, UI.DIM, true))
		UI.share(b, [UI.toggle(func(): return "触感反馈：开" if Sfx.haptic else "触感反馈：关", func():
			Sfx.haptic = not Sfx.haptic
			Sfx.save()
			Sfx.buzz(25)), UI.toggle(func(): return "指引与剧情：开" if Sfx.guide else "指引与剧情：关", func():
			Sfx.guide = not Sfx.guide
			Sfx.save())])
		b.add_child(UI.button("重看序章", func():
			UI.close_all()
			main.prologue()))
		b.add_child(UI.label("语音由人工智能合成，声线均为虚构。", 26, UI.DIM, true))
		b.add_child(UI.toggle(func(): return "协助改进（上报错误）：开" if Watch.on else "协助改进（上报错误）：关", func(): Watch.use(not Watch.on)))
		b.add_child(UI.label("仅在出错或闪退时上报版本、机型、系统、内存、当前界面与错误信息，不含昵称、聊天与账号。", 26, UI.DIM, true))
		b.add_child(UI.label("账号", 34))
		b.add_child(UI.label("%s  ·  %s" % [G.username, G.realm_label(G.realm_number)], 28, UI.DIM))
		UI.share(b, [UI.button("绑定账号", func(): _account_credentials(true)) if G.username.is_empty() else UI.button("修改密码", func(): _account_credentials(false)), UI.button("切换账号", G.switch_account)])
		UI.share(b, [UI.button("隐私与条款", func(): OS.shell_open(TERMS)), UI.button("注销账号", _erase)])
		if G.dev:
			b.add_child(UI.title("试玩工具", 36))
			b.add_child(UI.label("当前时间流速 %d 倍" % int(s.timeScale), 28, UI.DIM))
			b.add_child(UI.button("补给一批物资", func():
				if await G.req("dev.grant") != null:
					UI.toast("物资已送达")))
			var ch := int(G.quest().get("chapter", 0))
			if ch > 0:
				b.add_child(UI.button("直接完成%s" % ("完成前四章，解锁世界" if ch <= 4 else "第 %d 章" % ch), func():
					if await G.req("dev.skipChapter", {"chapter": maxi(ch, 4)}) != null:
						UI.close_all()
						UI.toast("前四章已完成" if ch <= 4 else "本章已完成"))))
