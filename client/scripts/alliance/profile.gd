extends "page.gd"

const Look := preload("look.gd")
const Badge := preload("badge.gd")

func flag(data: Dictionary, size: int) -> Control:
	return Badge.new(data.badge, data.tag, size)

func field(b: Node, s: Dictionary, key: String, hint: String, limit: int) -> void:
	var e := UI.field(hint, limit, 88, s[key], true)
	e.text_changed.connect(func(t): s[key] = t)
	b.add_child(e)

func edit(create := false) -> void:
	var seed := posmod(hash(G.player.id), 900)
	var title: String = ["长风盟", "临江社", "同契会", "青崖盟", "归鸿社", "听涛会"][seed % 6]
	var s := {"name": title + str(seed + 100), "tag": title.left(2), "badge": {"form": 0, "color": 0}, "intro": "", "mode": "open"}
	if not create:
		for k in ["name", "tag", "intro"]:
			s[k] = a[k]
		s.badge = a.badge.duplicate()
	var heading := "创建同盟" if create else "保存资料"
	var cost := int(G.cfg.rules.allianceCost)
	var price := Look.caption("铜钱 %d" % cost, 34, Look.GOLD) if create else null
	var save := Look.button(heading, func(): await _save(s, create), "btn_red", Vector2(566, 104), 49)
	var balance := func():
		if create:
			var short: bool = G.player.resources.get("coin", 0) < cost
			price.add_theme_color_override("font_color", Look.RED if short else Look.GOLD)
			save.disabled = short
	var shell := Look.page(heading if create else "编辑资料", balance)
	var b := UI.scroll(shell.body)
	shell.modal.set_meta("body", b)
	b.name = "GuildProfile"
	b.add_theme_constant_override("separation", 0)
	var scroll: ScrollContainer = b.get_parent()
	scroll.follow_focus = true
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.focus_mode = Control.FOCUS_NONE

	var hall := Look.scene(b, "hall_found", 504)
	var preview := flag(s, 466)
	preview.name = "GuildPreview"
	hall.add_child(preview)
	preview.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	preview.offset_left = -233
	preview.offset_right = 233
	preview.offset_top = -3
	preview.offset_bottom = 463
	var plate := Look.panel("plate", 27, 0)
	hall.add_child(plate)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	plate.offset_left = -187
	plate.offset_right = 187
	plate.offset_top = -65
	plate.offset_bottom = -2
	var nameplate := Look.trim(Look.caption(s.name, 40, Look.TEXT, true))
	UI.center(nameplate)
	plate.add_child(nameplate)

	var form := UI.col(Look.inset(b, 61, 46, 17, 12), 0)
	Look.section(form, "旗帜样式")
	Look.gap(form, 18)
	var choices := UI.row(Look.inset(form, 31, 16), 16)
	var forms: Array[Button] = []
	var swatches: Array[Button] = []
	var radios: Array[Button] = []
	var samples: Array[Control] = []
	var redraw := func():
		preview.style(s.badge, s.tag)
		for i in forms.size():
			Look.button_style(forms[i], "pick_on" if int(s.badge.form) == i else "pick")
			samples[i].style({"form": i, "color": s.badge.color}, "")
		for i in swatches.size():
			_swatch(swatches[i], Color(cfg.badge.colors[i]), int(s.badge.color) == i)
		for i in radios.size():
			_radio(radios[i], MODES.keys()[i] == s.mode)
	for i in int(cfg.badge.forms):
		var pick := Look.button("", func():
			s.badge.form = i
			redraw.call(), "pick", Vector2(0, 122))
		pick.name = "FlagForm%d" % i
		choices.add_child(UI.wide(pick))
		var mid := CenterContainer.new()
		pick.add_child(mid)
		UI.cover(mid)
		var sample := Badge.new({"form": i, "color": s.badge.color}, "", 91)
		mid.add_child(sample)
		forms.append(pick)
		samples.append(sample)
	Look.gap(form, 19)
	Look.section(form, "旗帜颜色")
	Look.gap(form, 13)
	var colors := UI.row(Look.inset(form, 31, 16), 10)
	for i in cfg.badge.colors.size():
		var cell := CenterContainer.new()
		colors.add_child(UI.wide(cell))
		var dot := Look.button("", func():
			s.badge.color = i
			redraw.call(), "", Vector2(78, 78))
		dot.name = "FlagColor%d" % i
		cell.add_child(dot)
		swatches.append(dot)
	Look.gap(form, 19)
	form.add_child(Look.rule())
	var details := UI.col(Look.inset(form, 30, 0, 14), 15)
	var name_edit := _named_field(details, "同盟名称", "GuildName", s.name, 16)
	var tag_edit := _named_field(details, "同盟简称", "GuildTag", s.tag, int(cfg.tag.max))
	name_edit.text_changed.connect(func(t):
		s.name = t
		nameplate.text = t
		nameplate.add_theme_font_size_override("font_size", 40)
		UI.fit(nameplate, 312))
	tag_edit.text_changed.connect(func(t):
		s.tag = t
		preview.style(s.badge, t))
	UI.fit(nameplate, 312)
	Look.gap(details, 1)
	var note := UI.col(details, 5)
	note.add_child(Look.caption("同盟宣言", 34, Look.TEXT, true))
	var intro := TextEdit.new()
	intro.name = "GuildIntro"
	intro.placeholder_text = "向其他玩家介绍同盟"
	intro.text = s.intro
	intro.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	intro.custom_minimum_size.y = 116
	Look.edit_style(intro)
	note.add_child(intro)
	intro.text_changed.connect(func():
		var limit := int(cfg.intro)
		if intro.text.to_utf16_buffer().size() / 2 > limit:
			var line_ := intro.get_caret_line()
			var column := intro.get_caret_column()
			var trimmed := intro.text.left(limit)
			while trimmed.to_utf16_buffer().size() / 2 > limit:
				trimmed = trimmed.left(-1)
			intro.set_text(trimmed)
			intro.set_caret_line(mini(line_, intro.get_line_count() - 1))
			intro.set_caret_column(column)
		s.intro = intro.text)

	if create:
		Look.gap(form, 17)
		Look.section(form, "招募方式")
		Look.gap(form, 11)
		var panel_ := Look.panel("panel", 1, 1)
		Look.inset(form, 30, 0).add_child(panel_)
		var modes := UI.col(panel_, 0)
		for key in MODES:
			if not radios.is_empty():
				modes.add_child(Look.rule(Color("62482e")))
			var r := Look.button("", func():
				s.mode = key
				redraw.call(), "", Vector2(0, 58), 31)
			r.set_meta("label", MODES[key])
			r.alignment = HORIZONTAL_ALIGNMENT_LEFT
			r.add_theme_constant_override("h_separation", 20)
			Look.inset(modes, 44, 12).add_child(r)
			radios.append(r)
		var hint := UI.row(Look.inset(form, 150, 125, 12), 26)
		hint.add_child(UI.wide(Look.rule()))
		hint.add_child(Look.caption("创建后可修改招募条件", 27, Look.GOLD))
		hint.add_child(UI.wide(Look.rule()))
	redraw.call()

	var footer := UI.col(shell.body, 0)
	footer.custom_minimum_size.y = 250 if create else 176
	footer.add_child(Look.rule(Color("503922")))
	if create:
		var money := UI.row(Look.inset(footer, 0, 0, 19, 13), 18)
		money.alignment = BoxContainer.ALIGNMENT_CENTER
		money.add_child(UI.icon("coin", 46))
		money.add_child(price)
		save.add_to_group("g_found")
	else:
		Look.gap(footer, 26)
	save.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	footer.add_child(save)
	balance.call()

func _named_field(b: Node, label_: String, key: String, value: String, limit: int) -> LineEdit:
	var r := UI.row(b, 18)
	var l := Look.caption(label_, 34, Look.TEXT, true)
	l.custom_minimum_size.x = 185
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r.add_child(l)
	var e := Look.field(label_, limit, value)
	e.name = key
	r.add_child(e)
	return e

func _swatch(b: Button, color: Color, active: bool) -> void:
	var edge := Color("ffd385") if active else Color("ba8c58")
	var style := UI.box(color.darkened(0.14), edge, 5 if active else 2, 40)
	if active:
		style.shadow_color = Color("d5963e74")
		style.shadow_size = 8
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, style)

func _radio(b: Button, active: bool) -> void:
	b.icon = Look.texture("radio_on" if active else "radio")
	var label_: String = b.get_meta("label")
	b.text = label_ if b.icon != null else ("◉  " if active else "○  ") + label_

func _save(s: Dictionary, create: bool) -> void:
	var modal := UI.top_modal()
	var args := {"name": s.name.strip_edges(), "tag": s.tag.strip_edges(), "intro": s.intro.replace("\r\n", " ").replace("\n", " ").replace("\r", " ").replace("\t", " ").strip_edges(), "badge": s.badge}
	if create:
		args.mode = s.mode
		if await G.req("alliance.create", args) != null:
			await guild.pages.seek.enter()
		return
	if args.name != a.name or args.tag != a.tag or args.badge != a.badge or args.intro != a.intro:
		if not guild.can("profile"):
			UI.toast("你已没有修改资料的权限，未保存")
			return
		if not await guild.act("alliance.profile", args):
			return
	if modal == UI.top_modal():
		UI.close_modal()
	UI.toast("资料已保存")
