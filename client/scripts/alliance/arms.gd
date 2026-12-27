extends "page.gd"

const SECTIONS := [["land", "领土"], ["cities", "城池"], ["war", "战争"]]
var section := "land"

func navigation(b: Node) -> HBoxContainer:
	return GuildLook.segments(b, SECTIONS, section, guild.military)

func build(b: Node) -> void:
	# 军事页只保留一层分段，内容页自己收纳低频入口。
	guild.pages[section].build(b)

func icon_button(art: String, label: String, action: Callable) -> Button:
	var button := GuildLook.button("", action, "btn_dark", Vector2(88, 88))
	button.tooltip_text = label
	var icon := GuildLook.icon(art, 44, "◇")
	button.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	icon.offset_left = -22
	icon.offset_right = 22
	icon.offset_top = -22
	icon.offset_bottom = 22
	return button

func detail_row(parent: Node, label: String, action: Callable, height: int) -> HBoxContainer:
	var button := GuildLook.button("", action, "panel", Vector2(0, height))
	button.tooltip_text = label
	parent.add_child(button)
	var inset := GuildLook.inset(button, 24, 24, 12, 12)
	UI.cover(inset)
	var row := UI.row(inset, 16)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return row

func timed(parent: Control, start: float, end: float, prefix: String, key: String) -> void:
	var total := maxf(1, end - start)
	var bar := GuildLook.progress(clampf(G.now() - start, 0, total), total, 12, key)
	if end > G.now():
		GuildLook.sheen(bar)
	var label := GuildLook.trim(GuildLook.caption("", 27, GuildLook.MUTED))
	parent.add_child(label)
	parent.add_child(bar)
	var ticker := Timer.new()
	ticker.wait_time = 1
	ticker.autostart = true
	parent.add_child(ticker)
	var tick := func():
		var remaining := end - G.now()
		label.text = prefix + UI.duration(maxf(0, remaining))
		bar.value = clampf(G.now() - start, 0, total)
		if remaining <= 0:
			ticker.stop()
			guild.changed()
	label.text = prefix + UI.duration(maxf(0, end - G.now()))
	if end <= G.now():
		ticker.autostart = false
	ticker.timeout.connect(func():
		var active := parent.is_visible_in_tree() and UI.modal_of(parent) == UI.top_modal()
		if bar.get_child_count():
			bar.get_child(0).visible = active
		if active:
			tick.call())
