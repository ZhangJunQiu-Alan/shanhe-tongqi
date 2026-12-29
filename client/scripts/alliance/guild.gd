extends Node
## 地图、聊天和同盟页共用这一份成员与战况。
const Look := preload("look.gd")
const TABS := [["home", "首页"], ["people", "成员"], ["grow", "发展"], ["arms", "军事"], ["season", "赛季"]]
const TITLES := {"home": "同盟", "people": "成员", "grow": "同盟发展", "arms": "同盟军事", "season": "同盟赛季"}
const NAV_SPARE := {"home": "⌂", "people": "人", "grow": "穗", "arms": "⚔", "season": "⚑"}
const SUBPAGE := {
	"resources": ["grow", "resources"], "warehouse": ["grow", "resources"], "purse": ["grow", "purse"],
	"donate": ["home", "donate"], "help": ["home", "help"], "tasks": ["home", "tasks"],
	"shop": ["home", "shop"], "hunt": ["home", "hunt"], "boss": ["home", "boss"],
	"notice": ["home", "notice"], "about": ["home", "about"], "profile": ["home", "about"],
	"recruit": ["people", "recruit"], "mail": ["people", "mail"],
	"history": ["season", "history"], "logs": ["season", "logs"],
	"trend": ["season", "trend"], "chronicle": ["season", "chronicle"]}
const ARMS := {"land": "land", "build": "land", "cities": "cities", "war": "war", "order": "war"}
const PAGES := {
	"home": preload("home.gd"), "people": preload("people.gd"), "tech": preload("tech.gd"),
	"resources": preload("resources.gd"), "land": preload("land.gd"), "cities": preload("cities.gd"),
	"war": preload("war.gd"), "season": preload("season.gd"), "seek": preload("seek.gd"),
	"logs": preload("logs.gd"), "town": preload("town.gd"), "profile": preload("profile.gd"),
	"notice": preload("notice.gd"), "shop": preload("shop.gd"), "tasks": preload("tasks.gd"),
	"boss": preload("boss.gd"), "hunt": preload("hunt.gd"), "grow": preload("grow.gd"),
	"arms": preload("arms.gd"), "donate": preload("donate.gd"), "purse": preload("purse.gd"),
	"help": preload("help.gd"), "recruit": preload("recruit.gd"), "member": preload("member.gd"),
	"mail": preload("mail.gd"), "chronicle": preload("chronicle.gd"), "about": preload("about.gd"), "history": preload("history.gd")}
var main
var tab := "home"
var info := {}
var war := {}
var notices := []
var league := {}
var league_failed := false
var pages := {}
var _window: Control
var _pending := false
var _loading := false
var _writing := false
var _opening := false
var _shell := {}
var _offsets := {}
var _display_key := ""
var _stamp := []
var _resume := false
var _ready_data := false
var _events_loading := false
var _event_revision := 0
var _shown_events := -1

func _ready() -> void:
	G.alliance_changed.connect(_membership)
	for key in PAGES:
		pages[key] = PAGES[key].new(self)
	G.pushed.connect(func(kind, d):
		var activity: bool = kind in ["boss.cycle", "boss.update", "hunt.batch"] or kind == "map.update" and d is Dictionary and d.has("hunt")
		if activity and _window in UI._modals and tab == "home":
			_event_revision += 1
			changed())

func _membership() -> void:
	var was_joined := is_instance_valid(_window) and _window in UI._modals
	for modal in UI._modals:
		if modal == _window or modal == pages.town.window or modal.has_meta("alliance"):
			while modal in UI._modals:
				UI.close_modal()
			break
	info = {}
	war = {}
	notices = []
	league = {}
	league_failed = false
	main.panels.members = {}
	pages.help.helped.clear()
	pages.tasks.data = {}
	pages.hunt.data = {}
	pages.boss.info = {}
	_offsets.clear()
	_resume = false
	_ready_data = false
	_event_revision += 1
	pages.cities.reset()
	pages.cities.offsets = {"cities": 0, "land": 0}
	pages.tech.selected = ""
	pages.town.data = {}
	pages.town.window = null
	_window = null
	if G.player.allianceId != null:
		changed()
	elif was_joined:
		pages.seek.open.call_deferred()

func open(which := "") -> void:
	if G.keep() < int(G.cfg.rules.gate.alliance):
		UI.toast("主城 %d 级后开放同盟" % int(G.cfg.rules.gate.alliance))
		return
	if G.player.allianceId == null:
		await pages.seek.open()
		return
	if _opening:
		return
	var destination: Array = SUBPAGE.get(which, [])
	var resume := which == "" and _resume
	var next: String = tab if resume else destination[0] if not destination.is_empty() else "arms" if ARMS.has(which) else "grow" if which == "tech" else which
	_resume = false
	if not TITLES.has(next):
		next = "home"
	var active := is_instance_valid(_window) and _window in UI._modals
	if active:
		while UI.top_modal() != _window:
			UI.close_modal()
	else:
		_shell = Look.screen(TITLES[next])
		_window = _shell.modal
		_window.set_meta("refresh", _render)
		_display_key = ""
		_stamp = []
		_mount_nav()
	_save_offset()
	if ARMS.has(which) or which == "arms":
		pages.arms.section = ARMS.get(which, "land")
		if which in ["war", "order"]:
			pages.war.section = "orders" if which == "order" else "rally"
	tab = next
	_opening = true
	_render()
	if not active or not _ready_data or next in ["home", "season"] and league.is_empty():
		await refresh()
	_opening = false
	_render()
	if not destination.is_empty() and is_instance_valid(_window) and UI.top_modal() == _window and _ready_data:
		var key: String = destination[1]
		match key:
			"trend": await main.panels.trend.open()
			"logs": pages.logs.open("event")
			_: await pages[key].open()

func request(type: String, args := {}, quiet := false):
	return await G.req(type, args, quiet)

func _load() -> bool:
	var id = G.player.allianceId
	if id == null:
		return false
	var data = await request("alliance.info")
	if data == null or G.player.get("allianceId") != id:
		return false
	var state = await request("war.info")
	if state == null or G.player.get("allianceId") != id:
		return false
	var board = await request("alliance.notices", {}, true)
	if G.player.get("allianceId") != id:
		return false
	info = data
	war = state
	if board != null:
		notices = board.notices
	_ready_data = true
	main.panels.members = {}
	for m in info.members:
		main.panels.members[m.id] = m
	return true

func _league() -> void:
	var id = G.player.allianceId
	var d = await request("league.info")
	if id != null and G.player.get("allianceId") == id:
		league_failed = d == null
		if d != null:
			league = d

func tasks_ready() -> bool:
	return not pages.tasks.data.is_empty()

func can(action: String) -> bool:
	return info.get("alliance", {}).get("id") == G.player.allianceId and action in info.get("can", [])

func rank() -> int:
	return G.rank_of(info.alliance.roles.get(G.player.id, "member")) if info.has("alliance") else 4

func who(id: String) -> String:
	return main.panels.members[id].name if main.panels.members.has(id) else "已离盟"

func town(city_id: String) -> void:
	if G.player.allianceId != null and info.get("alliance", {}).get("id") != G.player.allianceId:
		if not await _load():
			return
	await pages.town.open(city_id)

func act(type: String, args := {}) -> bool:
	if _writing:
		return false
	_writing = true
	var result = await request(type, args)
	if result != null:
		if result.has("points"):
			UI.toast("贡献 +%d" % int(result.points))
		if result.has("rewards"):
			UI.reward_toast(result.rewards)
		await refresh()
	_writing = false
	return result != null

func watched() -> bool:
	return _window in UI._modals

# 同一操作可能同时推送作战任务、同盟与玩家变化。
func changed() -> void:
	if _pending:
		return
	_pending = true
	await get_tree().create_timer(0.25).timeout
	if not _pending:
		return
	_pending = false
	if G.player.get("allianceId") == null:
		return
	if _writing or _loading:
		changed()
	elif _window in UI._modals or pages.town.window in UI._modals or main.current in ["world", "city"] or not info.is_empty():
		await refresh()

func refresh() -> void:
	if _loading:
		changed()
		return
	_loading = true
	_pending = false
	var loaded := G.player.get("allianceId") != null and await _load()
	if loaded:
		await pages.cities.reload()
		if _window in UI._modals and tab in ["home", "season"]:
			await _league()
		if (_window in UI._modals and tab == "home") or pages.tasks.window in UI._modals:
			await pages.tasks.load_data()
	_refresh_secondary(loaded)
	_loading = false
	if UI.top_modal() == _window and _window != null:
		_render()
		if loaded and tab == "home":
			_load_events()

func _refresh_secondary(loaded: bool) -> void:
	var top := UI.top_modal()
	if not loaded or top == null or top == _window:
		return
	if top.get_meta("guild_live", false) and not Look.editing(top):
		UI.refresh_modal()

func _key() -> String:
	return "arms/" + pages.arms.section if tab == "arms" else tab

func _save_offset() -> void:
	if not _display_key.is_empty() and is_instance_valid(_shell.get("scroll")):
		_offsets[_display_key] = _shell.scroll.scroll_vertical

func select(which: String) -> void:
	_save_offset()
	tab = which
	_render()
	if tab == "home" and _ready_data:
		_load_events()
	if tab in ["home", "season"] and league.is_empty() and not _loading:
		await refresh()

func military(which: String) -> void:
	_save_offset()
	pages.arms.section = which
	_render()

func visit(at: Dictionary, orders := true) -> void:
	if _window in UI._modals:
		_save_offset()
		_resume = true
	await main.visit(at, orders)

func _load_events() -> void:
	if _events_loading or _shown_events == _event_revision:
		return
	_events_loading = true
	var id = G.player.allianceId
	var revision := _event_revision
	var boss: bool = await pages.boss._load()
	if G.player.allianceId != id:
		_events_loading = false
		return
	var hunt: bool = await pages.hunt._load()
	_events_loading = false
	if G.player.allianceId == id:
		if boss and hunt:
			_shown_events = revision
		if _window in UI._modals and UI.top_modal() == _window and tab == "home":
			_render()
	if revision != _event_revision:
		changed()

func _mount_nav() -> void:
	var gear := Look.button("", pages.about.open, "", Vector2(96, 74), 34)
	gear.tooltip_text = "同盟资料"
	gear.name = "GuildSettings"
	gear.add_child(Look.centered(Look.icon("g_gear", 50, "⚙")))
	UI.cover(gear.get_child(0))
	_shell.head.add_child(gear)
	gear.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	gear.offset_left = -110
	gear.offset_right = -14
	var military_nav := Look.inset(_shell.body, 16, 16, 12)
	military_nav.name = "MilitaryNav"
	_shell.body.move_child(military_nav, 0)
	pages.arms.navigation(military_nav)
	var floor_ := PanelContainer.new()
	var base := UI.box(Color("150e0a", 0.93), Look.BRONZE, 0)
	base.border_width_top = 2
	floor_.add_theme_stylebox_override("panel", base)
	_shell.body.add_child(floor_)
	var nav := UI.row(floor_, 0)
	_shell["nav"] = nav
	nav.name = "GuildNav"
	for entry in TABS:
		var k: String = entry[0]
		var b := Look.button("", select.bind(k), "", Vector2(0, 122))
		b.name = k
		b.tooltip_text = entry[1]
		b.set_meta("tab", true)
		nav.add_child(UI.wide(b))
		var v := UI.col(b, 2)
		UI.cover(v)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(Look.centered(Look.icon("nav_" + k, 62, NAV_SPARE[k])))
		v.add_child(UI.mid(Look.caption(entry[1], 30, Look.IVORY, true)))

func _render() -> void:
	if not is_instance_valid(_window) or UI.top_modal() != _window or Look.editing(_window):
		return
	var key := _key()
	var stamp := [key, _ready_data, not _ready_data and (_loading or _opening), info, war, notices, league, league_failed, G.player.get("daily"),
		G.player.get("resources"), G.player.get("items")]
	match tab:
		"home": stamp.append_array([pages.help.helped, pages.tasks.data, pages.boss.info, pages.hunt.data])
		"arms": stamp.append_array([pages.cities.cache, pages.cities.offsets, pages.war.section])
	if stamp == _stamp:
		return
	var at: int = _shell.scroll.scroll_vertical if _display_key == key else _offsets.get(key, 0)
	if _display_key != key:
		_shell.content.modulate.a = 0.0
		_shell.content.create_tween().tween_property(_shell.content, "modulate:a", 1.0, 0.16)
	_display_key = key
	_stamp = stamp.duplicate(true)
	_shell.title.text = TITLES[tab]
	_shell.head.get_node("GuildSettings").visible = tab == "home" and _ready_data
	var military_nav: MarginContainer = _shell.body.get_node("MilitaryNav")
	military_nav.visible = tab == "arms"
	if military_nav.visible:
		var buttons: Array = military_nav.get_child(0).get_children()
		for i in buttons.size():
			Look.button_style(buttons[i], "nav_on" if pages.arms.SECTIONS[i][0] == pages.arms.section else "btn_dark")
	for button in _shell.nav.get_children():
		Look.button_style(button, "nav_on" if button.name == tab else "")
		button.get_child(0).modulate = Color.WHITE if button.name == tab else Color(0.8, 0.74, 0.66)
	Look.redraw(_shell.content, _build, at)

func _build(b: Control) -> void:
	if not _ready_data:
		if _loading or _opening:
			Look.loading(b)
		else:
			Look.retry(b, refresh)
		return
	pages[tab].build(b)
