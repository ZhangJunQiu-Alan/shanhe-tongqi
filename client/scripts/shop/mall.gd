extends Node

const RECRUIT := preload("res://scripts/recruit/recruit.gd")
const COUPON := "res://art/ui2/coupon.png"
const PERIODS := [["day", "每日"], ["week", "每周"], ["season", "每季"]]
var main
var _tab := "packs"
var _period := "day"
var _stock := {}
var _daily_reset := 0.0
var _preview := ""
var _page: Control

func _ready() -> void:
	G.game_entered.connect(_entry_daily, CONNECT_DEFERRED)
	G.pushed.connect(func(kind, _data):
		if kind in ["cosmetic.update", "player.update"] and _tab == "cosmetics" and is_instance_valid(_page) and UI.top_modal() == _page:
			UI.refresh_modal(true)
		if kind == "season.update" and is_instance_valid(_page):
			_load(_page))

func _entry_daily() -> void:
	# 初入游戏的头几件任务不打断
	if G.player.get("mallDaily", true) or G.player.quests.size() < 12:
		return
	UI.modal("每日点券", func(b):
		var seal := CenterContainer.new()
		seal.add_child(_coupon(170))
		b.add_child(seal)
		b.add_child(UI.mid(UI.title("%s 点券" % UI.num(G.cfg.mall.daily), 56, UI.BRONZE)))
		b.add_child(UI.mid(UI.label("每天可领一次，零点刷新。可在商城购买礼包。", 28, UI.DIM, true)))
		b.add_child(UI.wide(UI.button("领取", func(): await _claim(UI.top_modal(), true), true, not G.player.mallDaily))), 0.5)

func _coupon(size: int) -> Control:
	return UI.art(COUPON, size) if ResourceLoader.exists(COUPON) else UI.icon("coupon", size)

func open(tab := "") -> void:
	if tab != "":
		_tab = tab
	_preview = str(G.player.get("skin", ""))
	_stock = {}
	_daily_reset = 0
	_page = UI.page("商城", "p_event", _build, 0.12)
	_load(_page)

func _load(page: Control, quiet := true) -> void:
	var d = await G.req("mall.info", {}, quiet)
	if d == null or not is_instance_valid(page) or page != _page:
		return
	_stock.clear()
	for p in d.packs:
		_stock[p.id] = p
	_daily_reset = float(d.dailyResetAt)
	if UI.top_modal() == page:
		UI.refresh_modal(true)

func _process(_delta: float) -> void:
	if is_instance_valid(_page) and UI.top_modal() == _page and _daily_reset > 0 and G.now() >= _daily_reset:
		_daily_reset = 0
		_load(_page)

func _build(b: Node) -> void:
	var top := UI.row(UI.card(b, UI.BRONZE), 14)
	top.add_child(_coupon(48))
	top.add_child(UI.title("%s 点券" % UI.num(G.player.coupon), 34, UI.BRONZE))
	UI.spacer(top)
	var page := UI.top_modal()
	if G.player.mallDaily:
		top.add_child(UI.label("今日已领", 28, UI.GREEN))
	elif _tab == "packs":
		UI.dock(b).add_child(UI.button("领取今日 %s 点券" % UI.num(G.cfg.mall.daily), func(): await _claim(page), true))
	UI.tabs(b, [["packs", "礼包"], ["recharge", "充值"], ["skins", "外观"], ["cosmetics", "称号与头像框"]], _tab, func(k): _tab = k)
	match _tab:
		"packs":
			UI.tabs(b, PERIODS, _period, func(k): _period = k)
			_packs(b)
		"recharge": _recharge(b)
		"skins": _skins(b)
		"cosmetics": _cosmetics(b)

func _claim(origin: Control, close := false) -> void:
	var d = await G.req("mall.daily")
	if d != null:
		if UI.top_modal() == origin:
			if close:
				UI.close_modal()
			else:
				UI.refresh_modal(true)
		UI.reward_toast(d.rewards)
	elif is_instance_valid(_page):
		_load(_page)

func _packs(b: Node) -> void:
	if _stock.is_empty():
		b.add_child(UI.glyph("refresh", "刷新", func(): _load(_page, false)))
		return
	var reset := ""
	for p in G.cfg.mall.packs:
		if p.period != _period:
			continue
		var s: Dictionary = _stock[p.id]
		if reset == "" and s.resetAt != null:
			reset = Time.get_datetime_string_from_unix_time(int(float(s.resetAt) / 1000.0) + 8 * 3600, true).substr(5, 11)
		var v := UI.card(b, UI.BRONZE if int(s.left) > 0 else UI.EDGE)
		var head := UI.row(v, 14)
		head.add_child(UI.title(p.name, 38, Color("f3dfae")))
		var left := UI.label("限购 %d/%d" % [int(s.left), int(p.limit)], 26, UI.DIM)
		left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(left)
		UI.spacer(head)
		if p.gives.has("tokens"):
			var odds := UI.button("概率", _odds)
			odds.custom_minimum_size = Vector2(96, 56)
			odds.add_theme_font_size_override("font_size", 25)
			head.add_child(odds)
		var line := UI.row(v, 10)
		for id in p.gives:
			line.add_child(_goods(id, p.gives[id]))
		UI.spacer(line)
		var buy := UI.button("已售罄" if int(s.left) <= 0 else UI.num(p.price), func(): _confirm(p), true, int(s.left) > 0)
		buy.custom_minimum_size = Vector2(190, 92)
		buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if ResourceLoader.exists(COUPON) and int(s.left) > 0:
			buy.icon = UI.tex(COUPON)
			buy.add_theme_constant_override("icon_max_width", 40)
		line.add_child(buy)
	if reset != "":
		b.add_child(UI.label("%s 刷新（北京时间）" % reset, 26, UI.DIM))

## 礼包里的一样东西：方格图标，右下角记数量，轻点看名称。
func _goods(id: String, n) -> Control:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(116, 116)
	p.add_theme_stylebox_override("panel", UI.skin("tab", 10))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(UI.icon(id, 84))
	var l := UI.label("×%s" % UI.num(n), 27, Color("fff1cf"))
	UI.outline(l, 8)
	l.size_flags_horizontal = Control.SIZE_SHRINK_END
	l.size_flags_vertical = Control.SIZE_SHRINK_END
	p.add_child(l)
	p.gui_input.connect(func(e):
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			UI.toast("%s ×%s" % [Lang.say(UI.nm(id)), UI.num(n)]))
	return p

func _odds() -> void:
	UI.modal("招募概率", func(b):
		for pool in G.cfg.pools:
			b.add_child(UI.button(pool.name, func(): RECRUIT._odds(pool))))

func _confirm(p: Dictionary) -> void:
	UI.modal("确认购买", func(b):
		b.add_child(UI.title(p.name, 37, UI.BRONZE))
		b.add_child(UI.amounts(p.gives))
		b.add_child(UI.label("花费 %s 点券" % UI.num(p.price), 30, UI.DIM))
		var affordable := int(G.player.coupon) >= int(p.price)
		if not affordable:
			b.add_child(UI.label("点券不足", 28, UI.DIM))
		var r := UI.row(b)
		r.add_child(UI.wide(UI.button("取消", UI.close_modal)))
		var confirm := UI.button("确认", func():
			var dialog := UI.top_modal()
			var page := _page
			var d = await G.req("mall.buy", {"packId": p.id})
			if d != null:
				UI.reward_toast(d.rewards)
			if not is_instance_valid(page) or page != _page:
				return
			if d != null:
				_stock[p.id].left = d.left
				if UI.top_modal() == dialog:
					UI.close_modal()
				_load(page)
			else:
				if UI.top_modal() == dialog:
					UI.close_modal()
				_load(page), true, affordable)
		r.add_child(UI.wide(confirm)), 0.64)

func _recharge(b: Node) -> void:
	b.add_child(UI.label("内测期暂未开放，每日可免费领 %d 点券" % int(G.cfg.mall.daily), 29, UI.DIM, true))
	var grid := UI.grid(b, 2, 12)
	for tier in G.cfg.mall.tiers:
		var v := UI.card(grid, UI.BRONZE)
		var c := _coupon(110)
		c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(c)
		var l := UI.title("%s 点券" % UI.num(tier.coupon), 38, Color("f3dfae"))
		UI.center(l)
		v.add_child(l)
		var k := UI.button("¥ %d" % int(tier.yuan), func(): UI.toast("内测期暂未开放"))
		k.modulate = Color(0.75, 0.72, 0.68)
		v.add_child(k)

func _skin_art(id: String) -> String:
	return "res://art/scenes/city2.jpg" if id == "" else "res://art/scenes/city2_%s.jpg" % id

## 左为城内，右为大地图上的模样，都照实际的动画走
func _views(b: Node, id: String) -> void:
	var r := UI.row(b, 18)
	var city := UI.picture(_skin_art(id), Vector2(560, 840))
	r.add_child(UI.wide(city))
	var v := UI.col(r, 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var frame := PanelContainer.new()
	frame.clip_contents = true
	frame.custom_minimum_size = Vector2(360, 400)
	var grass := UI.picture("res://art/terrain/meadow.jpg", Vector2(360, 400))
	frame.add_child(grass)
	var home := UI.image(UI.tex("res://art/map2/%s.png" % ("home_" + id if id != "" else "home5")))
	home.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if id != "":
		home.material = UI.shader("skin")
		home.material.set_shader_parameter("mask", UI.tex("res://art/map2/home_%s_mask.png" % id))
	frame.add_child(home)
	v.add_child(frame)
	v.add_child(UI.mid(UI.label("大地图上的主城" if id != "" else "主城越高，外观越好", 26, UI.DIM, true)))
	v.add_child(UI.mid(UI.label("花树随风开合，瀑布与水渠一直在流。城内与大地图同时更换。" if id != "" else "城内建筑随等级从茅屋变为瓦房、殿阁。", 27, UI.TEXT, true)))

func _skins(b: Node) -> void:
	UI.tabs(b, G.cfg.skins.map(func(s): return [s.id, s.name]), _preview, func(k): _preview = k)
	var skin := G.find(G.cfg.skins, _preview)
	var id := _preview
	var worn: bool = G.player.skin == id
	var owned: bool = id == "" or id in G.player.skins
	_views(b, id)
	if skin.has("from"):
		b.add_child(UI.label(skin.from, 28, UI.BRONZE))
	UI.dock(b).add_child(UI.wide(UI.button("已穿戴" if worn else "换上" if owned else "未拥有", func(): await _wear(id), true, owned and not worn)))

func _wear(id: String) -> void:
	var page := UI.top_modal()
	if await G.req("skin.wear", {"skinId": id}) != null and UI.top_modal() == page:
		UI.refresh_modal(true)

func _cosmetics(b: Node) -> void:
	var slot := UI.slot(b, 116)
	var d := G.player
	var heroes := G.sorted_heroes()
	var current := UI.row(slot)
	current.add_child(UI.avatar({"hero": heroes.front() if not heroes.is_empty() else "", "frame": d.frame}, 108))
	current.add_child(UI.title_plate(d, 255))
	var names := UI.col(current, 4)
	names.add_child(UI.label("称号  " + UI.cosmetic(d.title).get("name", "未佩戴"), 29, UI.BRONZE))
	names.add_child(UI.label("头像框  " + UI.cosmetic(d.frame).get("name", "未佩戴"), 27, UI.DIM))
	for kind in ["title", "frame"]:
		b.add_child(UI.title("称号" if kind == "title" else "头像框", 34, UI.BRONZE))
		var owned: Dictionary = d[kind + "s"]
		for spec in G.cfg.alliance.cosmetics[kind + "s"]:
			var x: Dictionary = spec.duplicate()
			x.until = owned.get(x.id, 0)
			x.owned = owned.has(x.id) and (x.until == 0 or x.until > G.now())
			x.worn = x.owned and d[kind] == x.id
			var row := UI.row(UI.card(b, UI.BRONZE if x.owned else UI.EDGE), 12)
			var preview := CenterContainer.new()
			preview.custom_minimum_size = Vector2(235, 124)
			row.add_child(preview)
			preview.add_child(UI.title_plate({"title": x.id}) if kind == "title" else UI.image_of(UI.cosmetic_art(x.id), 120))
			var text := UI.slot(row, 170, 4)
			text.add_child(UI.label(str(x.name), 31, UI.TEXT if x.owned else UI.DIM))
			text.add_child(UI.label(str(x.desc), 25, UI.DIM, true))
			var term := "永久"
			if int(x.days) > 0:
				term = "剩余" + UI.duration(x.until - G.now()) if x.owned else "获得后有效%d天" % int(x.days)
			text.add_child(UI.label("%s · %s" % [x.category, term], 24, UI.DIM))
			var worn := bool(x.worn)
			var toggle := UI.button("卸下" if worn else "佩戴" if x.owned else "未获得", _cosmetic_wear.bind(str(x.id), worn), true, x.owned)
			toggle.custom_minimum_size.x = 168
			toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(toggle)

func _cosmetic_wear(id: String, worn: bool) -> void:
	var page := UI.top_modal()
	var result = await G.req("cosmetic.remove" if worn else "cosmetic.wear", {"id": id})
	if result != null and UI.top_modal() == page:
		UI.refresh_modal(true)
