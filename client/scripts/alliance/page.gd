extends RefCounted

const GuildLook := preload("look.gd")

var guild
var main
var a: Dictionary:
	get: return guild.info.alliance
var cfg: Dictionary:
	get: return G.cfg.alliance

func _init(owner) -> void:
	guild = owner
	main = owner.main

func line(text: String, color := UI.TEXT, size := 30) -> Label:
	var l := UI.label(text, size, color)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

func title_line(text: String, width: int, size := 34) -> Label:
	var l := line(text, Color("f3dfae"), size)
	l.custom_minimum_size.y = size * 1.5
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	while size > 18 and UI.body_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 1
	l.add_theme_font_size_override("font_size", size)
	return l

func date(at: float) -> String:
	var t := Time.get_datetime_dict_from_unix_time(int(at / 1000) + int(Time.get_time_zone_from_system().bias) * 60)
	return "%d年%d月%d日 %02d:%02d" % [t.year, t.month, t.day, t.hour, t.minute]

func timer(b: Node, start: float, end: float, prefix := "") -> void:
	if end <= G.now():
		b.add_child(UI.label("结算中", 28, UI.DIM))
		return
	b.add_child(UI.countdown(start, end, prefix, guild.changed))

func confirm(title: String, text: String, action: Callable) -> void:
	GuildLook.confirm(title, text, action)

func page(title: String, builder: Callable, live := false) -> Control:
	var p := GuildLook.screen(title, builder)
	p.modal.set_meta("guild_live", live)
	return p.modal

func load_page(title: String, builder: Callable, load_data: Callable, live := false) -> Control:
	var s := {"loading": true, "loaded": false, "retry": Callable()}
	var m := page(title, func(b):
		if s.loaded:
			builder.call(b)
		elif s.loading:
			GuildLook.loading(b)
		else:
			GuildLook.retry(b, s.retry), live)
	s.retry = func():
		if s.loading:
			return
		s.loading = true
		UI.refresh_modal()
		s.loaded = await load_data.call()
		s.loading = false
		if is_instance_valid(m) and UI.top_modal() == m:
			UI.refresh_modal()
	m.tree_exiting.connect(func(): s.retry = Callable())
	s.loaded = await load_data.call()
	s.loading = false
	if is_instance_valid(m) and UI.top_modal() == m:
		UI.refresh_modal()
	return m if is_instance_valid(m) and m in UI._modals else null

func donations_left() -> int:
	return maxi(0, int(G.cfg.rules.donationLimit) - int(G.player.daily.get("donate", 0)))

func stocked(cost: Dictionary) -> bool:
	for k in cost:
		if int(a.funds if k == "coin" else a.stores.get(k, 0)) < int(cost[k]):
			return false
	return true

func stat(key: String) -> String:
	return {"study": "研究速度", "rally": "集结行军速度"}.get(key, UI.nm(key))

func member(id: String, text: String) -> Button:
	var b: Button = main.panels.letters.card.name_button(id, text)
	GuildLook.button_style(b, "btn_dark")
	return b

func board(b: Node, rows: Array, key: String) -> void:
	var sorted := rows.duplicate()
	sorted.sort_custom(func(x, y): return x[key] > y[key])
	for i in sorted.size():
		var x = sorted[i]
		var h := GuildLook.table_row(b, [], x.id == G.player.id)
		h.custom_minimum_size.y = 76
		h.add_child(GuildLook.medal(i + 1))
		h.add_child(UI.wide(GuildLook.trim(GuildLook.caption(x.name, 31, GuildLook.IVORY, true))))
		h.add_child(GuildLook.caption("贡献 %s" % UI.num(x[key]), 29, GuildLook.GOLD))
	if sorted.is_empty():
		b.add_child(UI.label("暂无贡献记录", 28, UI.DIM))

const MODES := {"open": "自由加入", "direct": "达标直接加入", "review": "达标申请加入"}

func mode_name(r) -> String:
	return MODES.get(r.get("mode", "review") if r is Dictionary else "review", "达标申请加入")

func terms(r) -> String:
	if not r is Dictionary or r.mode == "open":
		return "不设条件"
	var t := PackedStringArray()
	if int(r.power):
		t.append("战力 %s 以上" % UI.num(r.power))
	if int(r.keep):
		t.append("主城 %d 级以上" % int(r.keep))
	return "   ".join(t) if t.size() else "不设条件"

func ago(at: float) -> String:
	var s := int(maxf(G.now() - at, 0) / 1000)
	if s < 3600:
		return "%d分钟前" % maxi(1, s / 60)
	if s < 86400:
		return "%d小时前" % (s / 3600)
	return "%d天前" % mini(s / 86400, 99)

func role_tag(role: String, size := 30) -> Control:
	var champion := role == "champion"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if champion:
		h.add_child(UI.icon_of("icons/war", size + 12))
	var l := UI.title(UI.nm(role), size, Color("ffcf6a") if champion else Color("e6b36a") if role == "leader" else UI.BRONZE)
	if champion:
		UI.outline(l, 8, Color("5a1408"))
	h.add_child(l)
	return h

## 盟主继任的不在线时长（现实小时）
func succession_hours() -> int:
	var s: Dictionary = G.cfg.logistics.get("succession", {})
	return maxi(int(s.get("hours", 0)), maxi(int(s.get("realHours", 0)), int(s.get("gameHours", 72))))

## 窗中分页读取：读到的存在 s 里，窗体随角色数据重画时直接用，不再重读，也不闪「正在读取」。
## 未读到或 b 已被重画替下时返回 null。
func fetch(b: Control, s: Dictionary, type: String, query: Dictionary):
	if s.get("query") == query and s.get("got") != null:
		return s.got
	GuildLook.loading(b)
	s.query = query
	s.got = null
	var d = await guild.request(type, query)
	if s.query == query and d != null:
		s.got = d
	if not is_instance_valid(b) or not b.is_inside_tree():
		return null
	UI.clear(b)
	if d == null:
		GuildLook.retry(b, func(): UI.refresh_modal(true))
	return d
