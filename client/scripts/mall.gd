extends Node

const RECRUIT := preload("res://scripts/recruit.gd")
const COUPON := "res://art/ui2/coupon.png"
const PERIODS := [["day", "每日"], ["week", "每周"], ["season", "每季"], ["appearance", "外观"]]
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
		if kind == "season.update" and is_instance_valid(_page):
			_load(_page))

func _entry_daily() -> void:
	if G.player.get("mallDaily", true):
		return
	UI.modal("每日点券", func(b):
		var line := UI.row(b, 14)
		line.add_child(_coupon(54))
		line.add_child(UI.title("%s 点券" % UI.num(G.cfg.mall.daily), 42, UI.BRONZE))
		b.add_child(UI.wide(UI.button("领取", func(): await _claim(UI.top_modal(), true), true, not G.player.mallDaily))), 0.44)

func _coupon(size: int) -> Control:
	return UI.art(COUPON, size) if ResourceLoader.exists(COUPON) else UI.icon("coupon", size)

func open(tab := "") -> void:
	if tab != "":
		_tab = tab
	_preview = str(G.player.get("skin", ""))
	_stock = {}
	_daily_reset = 0
	_page = UI.page("商城", "p_mall", _build, 0.12)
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
	var claimed: bool = G.player.mallDaily
	var page := UI.top_modal()
	top.add_child(UI.button("已领取" if claimed else "领取 %s 点券" % UI.num(G.cfg.mall.daily), func(): await _claim(page), true, not claimed))
	UI.tabs(b, [["packs", "礼包"], ["recharge", "充值"], ["skins", "外观"]], _tab, func(k): _tab = k)
	match _tab:
		"packs":
			UI.tabs(b, PERIODS, _period, func(k): _period = k)
			if _period == "appearance":
				_skins(b)
			else:
				_packs(b)
		"recharge": _recharge(b)
		"skins": _skins(b)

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
		b.add_child(UI.button("刷新", func(): _load(_page, false)))
		return
	for p in G.cfg.mall.packs:
		if p.period != _period:
			continue
		var s: Dictionary = _stock[p.id]
		var line := UI.row(UI.card(b), 12)
		line.add_child(UI.icon(p.gives.keys()[0], 54))
		var details := UI.col(line, 3)
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		details.add_child(UI.label(p.name, 31, UI.TEXT, true))
		var contents: Array = p.gives.keys().map(func(id): return "%s ×%s" % [Lang.say(UI.nm(id)), UI.num(p.gives[id])])
		details.add_child(UI.label(" · ".join(contents), 25, UI.DIM, true))
		details.add_child(UI.label("剩余 %d/%d 次" % [int(s.left), int(p.limit)], 25, UI.DIM))
		if s.resetAt == null:
			details.add_child(UI.label("终身限购", 25, UI.DIM))
		else:
			var date := Time.get_datetime_string_from_unix_time(int(float(s.resetAt) / 1000.0) + 8 * 3600, true)
			details.add_child(UI.label("刷新 %s（北京时间）" % date.left(16), 23, UI.DIM, true))
		if p.gives.has("tokens"):
			details.add_child(UI.button("招募概率", _odds))
		var action := UI.col(line, 4)
		action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var buy := UI.button(UI.num(p.price), func(): _confirm(p), true, int(s.left) > 0)
		buy.custom_minimum_size.x = 135
		if ResourceLoader.exists(COUPON):
			buy.icon = UI.tex(COUPON)
			buy.add_theme_constant_override("icon_max_width", 32)
		action.add_child(buy)
		if int(s.left) <= 0:
			action.add_child(UI.mid(UI.label("已售罄", 25, UI.DIM)))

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
		var v := UI.card(grid)
		var line := UI.row(v, 10)
		line.add_child(_coupon(44))
		line.add_child(UI.label("%s 点券" % UI.num(tier.coupon), 30, UI.BRONZE))
		v.add_child(UI.label("%d 元" % int(tier.yuan), 28))
		v.add_child(UI.button("内测期暂未开放", Callable(), false, false))

func _skin_art(id: String) -> String:
	return "res://art/scenes/city.jpg" if id == "" else "res://art/scenes/city_%s.jpg" % id

func _portrait(b: Node, id: String, height: int) -> void:
	var path := _skin_art(id)
	var ready := ResourceLoader.exists(path)
	var pic := UI.picture(path if ready else "res://art/scenes/f_river.jpg", Vector2(0, height))
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	b.add_child(pic)
	if not ready:
		b.add_child(UI.label("外观预览图暂未开放", 25, UI.DIM))

func _skins(b: Node) -> void:
	UI.tabs(b, G.cfg.skins.map(func(s): return [s.id, s.name]), _preview, func(k): _preview = k)
	var skin := G.find(G.cfg.skins, _preview)
	var id := _preview
	var worn: bool = G.player.skin == id
	var owned: bool = id == "" or id in G.player.skins
	_portrait(b, id, 500)
	if skin.has("from"):
		b.add_child(UI.label(skin.from, 28, UI.BRONZE))
	var line := UI.row(b)
	line.add_child(UI.wide(UI.button("试穿", func(): _try_on(skin))))
	line.add_child(UI.wide(UI.button("已穿戴" if worn else "换上" if owned else "未拥有", func(): await _wear(id), true, owned and not worn)))

func _try_on(skin: Dictionary) -> void:
	UI.modal(skin.name, func(b):
		_portrait(b, skin.id, 685)
		b.add_child(UI.label("试穿仅在此处预览。", 28, UI.DIM)), 0.84)

func _wear(id: String) -> void:
	var page := UI.top_modal()
	if await G.req("skin.wear", {"skinId": id}) != null and UI.top_modal() == page:
		UI.refresh_modal(true)
