extends Node
## 网络连接与玩家数据。所有数值以服务器为准。

signal player_changed
signal alliance_changed
signal pushed(kind: String, data)
signal connection_changed(online: bool)
signal game_entered

class Waiter extends RefCounted:
	signal done(msg)

var SAVE := _save_path()

## 试玩脚本可用 --save=名 另开账号，互不干扰。
func _save_path() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--save="):
			return "user://%s.cfg" % a.trim_prefix("--save=")
	return "user://account.cfg"
var cfg := {}
var index := {}
var player := {}
var season := {}
var host := ""
var secure := false
var offset := 0.0
var online := false
var dev := false
var username := ""
var realm_number := 0
var login_notice := ""
var manual_login := false
var auto_used := false
var fresh_used := false

var _ws: WebSocketPeer
var _pending := {}
var _seq := 0
var _dirty := false
var _token := ""
var _retry_at := 0
var _backoff := 2
var _recovering := false
var _retry_requested := false
var _in_game := false
var _ping_at := 0
var _syncing := false

## 对人说的坐标：横、竖。
func xy(q, r) -> String:
	return "(%d, %d)" % [int(q) + floori(int(r) / 2.0), int(r)]

func now() -> float:
	return Time.get_unix_time_from_system() * 1000.0 + offset

## 软键盘弹出时整屏上移，使正在填的一栏连同所在的框露在键盘之上。
func _lift(delta: float) -> void:
	var root := get_tree().root
	var up := 0.0
	var focus := root.gui_get_focus_owner()
	var keys := float(DisplayServer.virtual_keyboard_get_height()) if focus is LineEdit or focus is TextEdit else 0.0
	if keys > 0.0:
		var tall := root.get_visible_rect().size.y
		var line := tall - keys * tall / maxf(1.0, root.size.y) - 20.0
		var field := focus.get_global_rect()
		var bottom := field.end.y
		var box := focus.get_parent()
		while box is Control:
			if box is PanelContainer:
				bottom = maxf(bottom, box.get_global_rect().end.y)
				break
			box = box.get_parent()
		up = clampf(bottom - line, 0.0, maxf(field.end.y - line, field.position.y - 260.0))
	var now := -root.global_canvas_transform.origin.y
	if is_equal_approx(now, up):
		return
	now = lerpf(now, up, 1.0 - exp(-delta * 18.0))
	root.global_canvas_transform = Transform2D(0.0, Vector2(0, -(up if absf(up - now) < 0.5 else now)))

func _process(delta: float) -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		_lift(delta)
	if _dirty and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_dirty = false
		player_changed.emit()
	if _ws != null:
		var peer := _ws
		peer.poll()
		while _ws == peer and peer.get_available_packet_count() > 0:
			_receive(peer.get_packet().get_string_from_utf8())
		if _ws == peer and peer.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			if online:
				_offline()
			else:
				_drop()
	if not _in_game:
		return
	var t := Time.get_ticks_msec()
	if online and t >= _ping_at:
		_ping_at = t + 10000
		_heartbeat()
	elif not online and not _recovering and t >= _retry_at:
		_reconnect()

func _offline() -> void:
	online = false
	_backoff = 2
	_retry_at = Time.get_ticks_msec() + 2000
	_drop()
	connection_changed.emit(false)

func _heartbeat() -> void:
	var peer := _ws
	var r := await _rpc("net.ping", {}, 5.0)
	if peer != _ws or r.ok:
		return
	if r.error.code == "AUTH":
		return_to_login("登录已过期，请重新登录")
	elif r.error.code != "RATE":
		_offline()

func _receive(text: String) -> void:
	var msg = JSON.parse_string(text)
	if typeof(msg) != TYPE_DICTIONARY:
		return
	if msg.has("push"):
		if msg.push == "kicked":
			return_to_login(msg.data.message)
			return
		if msg.push == "cosmetic.update" and not player.is_empty():
			player.title = msg.data.title
			player.frame = msg.data.frame
			_dirty = true
		if msg.push == "player.update":
			set_player(msg.data)
		pushed.emit(msg.push, msg.data)
	elif msg.get("id") != null:
		_resolve(int(msg.id), msg)

func _resolve(id: int, msg: Dictionary) -> void:
	if _pending.has(id):
		var w: Waiter = _pending[id]
		_pending.erase(id)
		w.done.emit(msg)

func set_player(p) -> void:
	if typeof(p) == TYPE_DICTIONARY:
		var changed: bool = not player.is_empty() and player.get("allianceId") != p.get("allianceId")
		player = p
		if changed:
			alliance_changed.emit()
		_dirty = true

func _fail(code: String, message: String) -> Dictionary:
	return {"ok": false, "error": {"code": code, "message": message}}

func _drop() -> void:
	var peer := _ws
	_ws = null
	if peer != null:
		peer.close()
	for id in _pending.keys():
		_resolve(id, _fail("NET", "连接已断开"))

func _rpc(type: String, data := {}, seconds := 12.0, op := "") -> Dictionary:
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return _fail("NET", "尚未连接服务器")
	_seq += 1
	var id := _seq
	var w := Waiter.new()
	_pending[id] = w
	var msg := {"id": id, "type": type, "data": data}
	if op != "":
		msg.op = op
	if _ws.send_text(JSON.stringify(msg)) != OK:
		_pending.erase(id)
		return _fail("NET", "连接已断开")
	get_tree().create_timer(seconds).timeout.connect(func():
		_resolve(id, _fail("TIMEOUT", "服务器没有回应")))
	return await w.done

## 花费次数或物资的请求带操作号：断线未得回应时，重连后以同一操作号重发一次，服务器只认一回。
const ONCE := ["boss.attack", "alliance.buy", "alliance.donate", "alliance.study", "alliance.fund", "town.donate", "town.fund"]

func req(type: String, data := {}, quiet := false):
	var op := Crypto.new().generate_random_bytes(12).hex_encode() if type in ONCE else ""
	var msg := await _rpc(type, data, 12.0, op)
	if op != "" and not msg.ok and msg.error.code in ["NET", "TIMEOUT"] and await _back_online(30.0):
		msg = await _rpc(type, data, 12.0, op)
	if not msg.ok:
		if msg.error.code == "AUTH" and _in_game and not type.begins_with("account."):
			return_to_login("登录已过期，请重新登录")
		elif not quiet and (online or not manual_login):
			UI.toast(msg.error.message)
		return null
	if typeof(msg.data) == TYPE_DICTIONARY and msg.data.get("player") != null:
		set_player(msg.data.player)
	return msg.data

func _back_online(seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	if not online:
		retry_now()
	while _in_game and not online and Time.get_ticks_msec() < end:
		await get_tree().create_timer(0.2).timeout
	return _in_game and online

func sync() -> void:
	if _syncing:
		return
	_syncing = true
	await req("state.get", {}, true)
	_syncing = false

func _http(path: String):
	var h := HTTPRequest.new()
	h.timeout = 15.0
	add_child(h)
	if h.request(("https://%s%s" if secure else "http://%s%s") % [host, path]) != OK:
		h.queue_free()
		return null
	var r = await h.request_completed
	h.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		return null
	return JSON.parse_string(r[3].get_string_from_utf8())

## 游戏数据存本机一份，服务器说没变就不再下载。
func _config():
	const FILE := "user://config.json"
	var kept := FileAccess.get_file_as_string(FILE) if FileAccess.file_exists(FILE) else ""
	var cut := kept.find("\n")
	var tag := kept.left(cut) if cut > 0 else ""
	var h := HTTPRequest.new()
	h.timeout = 30.0
	h.use_threads = true
	add_child(h)
	if h.request(("https://%s/config" if secure else "http://%s/config") % host, ["If-None-Match: " + tag] if tag != "" else []) != OK:
		h.queue_free()
		return null
	var r = await h.request_completed
	h.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS:
		return null
	if r[1] == 304:
		return JSON.parse_string(kept.substr(cut + 1))
	if r[1] != 200:
		return null
	var text: String = r[3].get_string_from_utf8()
	var c = JSON.parse_string(text)
	for x in r[2]:
		if c != null and x.to_lower().begins_with("etag:"):
			var f := FileAccess.open(FILE, FileAccess.WRITE)
			if f != null:
				f.store_string(x.substr(5).strip_edges() + "\n" + text)
	return c

func _open() -> bool:
	var peer := WebSocketPeer.new()
	_ws = peer
	peer.inbound_buffer_size = 1 << 21
	peer.max_queued_packets = 4096
	if peer.connect_to_url(("wss://%s/ws" if secure else "ws://%s/ws") % host) != OK:
		return false
	var until := Time.get_ticks_msec() + 7500
	while peer == _ws and Time.get_ticks_msec() < until:
		var s := peer.get_ready_state()
		if s == WebSocketPeer.STATE_OPEN:
			return true
		if s == WebSocketPeer.STATE_CLOSED:
			return false
		await get_tree().process_frame
	return false

func default_host() -> String:
	return FileAccess.get_file_as_string("res://server.txt").strip_edges() if FileAccess.file_exists("res://server.txt") else "127.0.0.1:8787"

func saved_file() -> ConfigFile:
	var f := ConfigFile.new()
	f.load(SAVE)
	return f

func saved_host() -> String:
	var f := saved_file()
	return f.get_value("net", "host", "") if f.get_value("net", "default", "") == default_host() else ""

func _section() -> String:
	return "login:" + session().base

func realm_label(number: int) -> String:
	if Lang.en:
		return "Server %d" % number
	const NUMBERS := ["", "一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
	return (NUMBERS[number] if number > 0 and number < NUMBERS.size() else str(number)) + "区"

func saved_username(address: String) -> String:
	return saved_file().get_value("login:" + _base(address), "username", "")

func remember_username(address: String) -> bool:
	return saved_file().get_value("login:" + _base(address), "remember", true)

func _base(address: String) -> String:
	var value := address.strip_edges().trim_suffix("/")
	return ("https://" if value.begins_with("https://") or value.begins_with("wss://") else "http://") + value.trim_prefix("https://").trim_prefix("http://").trim_prefix("wss://").trim_prefix("ws://")

func _connect(address: String) -> String:
	var base := _base(address)
	if base == session().base and _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		return ""
	_drop()
	secure = base.begins_with("https://")
	host = base.trim_prefix("https://").trim_prefix("http://")
	var got := []
	var fetch := func(): got.append(await _config())
	fetch.call()
	var health = await _http("/health")
	if health == null:
		return "连不上服务器，请重试"
	offset = float(health.now) - Time.get_unix_time_from_system() * 1000.0
	dev = bool(health.get("dev", false))
	var stale: String = await Watch.gate()
	if stale != "":
		return stale
	while got.is_empty():
		await get_tree().process_frame
	if got[0] == null:
		return "游戏数据下载失败，请重试"
	_index(got[0])
	if not await _open():
		_drop()
		return "登录通道没有打开，请重试"
	return ""

func _guest_args(f: ConfigFile, automatic: bool) -> Dictionary:
	var device: String = f.get_value(_section(), "device", "")
	var secret: String = f.get_value(_section(), "secret", "")
	if device == "" and (saved_host() == "" and _base(default_host()) == session().base or _base(saved_host()) == session().base):
		device = f.get_value("account", "device", "")
		secret = f.get_value("secret:" + host, "value", "")
	if automatic and secret == "":
		return {}
	if device == "" or secret == "":
		device = Crypto.new().generate_random_bytes(16).hex_encode()
	var args := {"deviceId": device}
	if secret != "":
		args.secret = secret
	return args

func sign_in(address: String, method: String, data := {}, remember := true) -> Dictionary:
	var f := saved_file()
	var fresh := OS.is_debug_build() and "--fresh" in OS.get_cmdline_user_args() and not fresh_used
	if method == "saved" and not fresh and f.get_value("login:" + _base(address), "token", "") == "":
		var legacy: String = f.get_value("net", "host", default_host())
		var plain := _base(address).trim_prefix("https://").trim_prefix("http://")
		if _base(legacy) != _base(address) or not f.has_section_key("secret:" + plain, "value"):
			return _fail("EMPTY", "")
	if fresh:
		fresh_used = true
		f.clear()
		f.save(SAVE)
	var error := await _connect(address)
	if error != "":
		return _fail("NET", error)
	var args := data
	var type := method
	if method == "saved" or method == "auto":
		var saved: String = f.get_value(_section(), "token", "")
		if saved != "" and (method != "auto" or f.get_value(_section(), "guest", false)):
			type = "auth.resume"
			args = {"token": saved}
		else:
			type = "auth.guest"
			args = _guest_args(f, method == "saved")
			if args.is_empty():
				return _fail("EMPTY", "")
	var r := await _rpc(type, args)
	if not r.ok and type == "auth.guest" and args.has("secret") and r.error.code == "AUTH" and method == "auto":
		args = {"deviceId": Crypto.new().generate_random_bytes(16).hex_encode()}
		r = await _rpc(type, args)
	if not r.ok and method == "auto" and type == "auth.resume" and r.error.code == "AUTH":
		type = "auth.guest"
		args = _guest_args(f, false)
		r = await _rpc(type, args)
		if not r.ok and args.has("secret") and r.error.code == "AUTH":
			args = {"deviceId": Crypto.new().generate_random_bytes(16).hex_encode()}
			r = await _rpc(type, args)
	if not r.ok:
		if method == "saved" and r.error.code == "AUTH":
			if f.has_section_key(_section(), "token"):
				f.erase_section_key(_section(), "token")
			f.save(SAVE)
		return r
	manual_login = false
	_token = r.data.get("token", args.get("token", ""))
	username = r.data.username
	dev = r.data.dev
	f.set_value(_section(), "token", _token)
	f.set_value(_section(), "guest", username == "")
	if type == "auth.guest":
		f.set_value(_section(), "device", args.deviceId)
		f.set_value(_section(), "secret", r.data.secret)
		if f.has_section("secret:" + host):
			f.erase_section("secret:" + host)
	elif type in ["auth.register", "auth.login"]:
		f.set_value(_section(), "username", username if remember else "")
		f.set_value(_section(), "remember", remember)
	f.set_value("net", "default", default_host())
	f.set_value("net", "host", session().base)
	f.save(SAVE)
	return r

func lobby(type: String, data := {}) -> Dictionary:
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		_drop()
		if not await _open():
			return _fail("NET", "连不上服务器，请重试")
		var resumed := await _rpc("auth.resume", {"token": _token})
		if not resumed.ok:
			return resumed
	return await _rpc(type, data)

func enter_game(d: Dictionary, number: int) -> void:
	realm_number = number
	set_player(d.player)
	season = d.season
	_in_game = true
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_connected()
	else:
		_offline()
	game_entered.emit()

func session() -> Dictionary:
	return {"base": ("https://" if secure else "http://") + host, "token": _token}

func _connected() -> void:
	online = true
	_ping_at = Time.get_ticks_msec() + 10000
	connection_changed.emit(true)

func update_account(d: Dictionary, binding: bool) -> void:
	_token = d.token
	username = d.username
	var f := saved_file()
	f.set_value(_section(), "token", _token)
	if binding:
		f.set_value(_section(), "guest", false)
		f.set_value(_section(), "username", username)
		f.set_value(_section(), "remember", true)
		for k in ["device", "secret"]:
			if f.has_section_key(_section(), k):
				f.erase_section_key(_section(), k)
	f.save(SAVE)
	Herald.refresh()

func switch_account() -> void:
	if online or not _token.is_empty():
		await _rpc("account.logout", {}, 2.0)
	return_to_login()

func return_to_login(message := "", erased := false) -> void:
	if manual_login:
		return
	manual_login = true
	login_notice = message
	Herald.reset()
	online = false
	_in_game = false
	_token = ""
	var f := saved_file()
	if f.has_section_key(_section(), "token"):
		f.erase_section_key(_section(), "token")
	if erased and f.has_section(_section()):
		f.erase_section(_section())
	f.save(SAVE)
	_drop()
	player = {}
	_dirty = false
	UI.close_all()
	get_tree().reload_current_scene.call_deferred()

func retry_now() -> void:
	if not _in_game or online:
		return
	_retry_at = 0
	if _recovering:
		_retry_requested = true
		_drop()

func _reconnect() -> void:
	_recovering = true
	var token := _token
	var d := _fail("NET", "连接已断开")
	if await _open():
		d = await _rpc("auth.resume", {"token": token}, 8.0)
	_recovering = false
	var immediate := _retry_requested
	_retry_requested = false
	if not _in_game or token != _token:
		return
	if d.ok and d.data.get("player") != null:
		set_player(d.data.player)
		season = d.data.season
		dev = d.data.dev
		_connected()
	elif d.ok or d.error.code == "AUTH":
		return_to_login("登录已过期，请重新登录")
	else:
		_drop()
		if not immediate:
			_backoff = mini(_backoff * 2, 8)
			_retry_at = Time.get_ticks_msec() + 1000 * _backoff

func _index(c: Dictionary) -> void:
	cfg = c
	index = {}
	for kind in ["buildings", "heroes", "tactics", "formations", "troops", "equipment", "techs", "campaign", "quests", "legends", "events", "items"]:
		var m := {}
		for x in c[kind]:
			m[x.id] = x
		index[kind] = m

# ---- 便捷读取 ----
## 品第之名：良才、优才、绝世、天命、神话。
func rank(q: String) -> String:
	return find(cfg.gacha.ranks, q).name

func get_cfg(kind: String, id) -> Dictionary:
	return index[kind].get(id, {})

func hero_base(id: String) -> String:
	return get_cfg("heroes", id).get("base", id)

func find(list: Array, id) -> Dictionary:
	for x in list:
		if x.id == id:
			return x
	return {}

## 玩家持有的某件装备；没有则为空。
func gear(id) -> Dictionary:
	return find(player.equipment, id) if id != null else {}

func gear_bonus(g: Dictionary) -> int:
	return roundi(get_cfg("equipment", g.recipeId).bonus * (100 + g.level * cfg.gear.rules.perLevel) / 100.0)

func wearer(id: String) -> String:
	for k in player.heroes:
		if id in player.heroes[k].equipment:
			return k
	return ""

func ms(seconds: float) -> float:
	return seconds * 1000.0 / float(season.get("timeScale", 1))

## 同盟职位的品级：0 盟主，1 副盟主与战神，2 官员，3 精英成员，4 成员
func rank_of(role: String) -> int:
	return int(cfg.alliance.ranks.get(role, 4))

func keep() -> int:
	return int(player.buildings.keep)

func effect(b: String) -> Dictionary:
	return get_cfg("buildings", b).levels[int(player.buildings[b]) - 1].effect

func have(id: String) -> int:
	return int(player.resources.get(id, player.items.get(id, player.get("bag", {}).get(id, 0))))

## 新手保护期内出征省力；挂免战牌的不算。
func rookie() -> bool:
	var s = player.get("shield")
	return float(player.protectedUntil) > now() and (s == null or float(s.from) > now())

func quest() -> Dictionary:
	var i: int = player.quests.size()
	return cfg.quests[i] if i < cfg.quests.size() else {}

func quest_value(q: Dictionary) -> int:
	return int(player.buildings.get(q.metric, player.stats.get(q.metric, 0)))

func map_open() -> bool:
	if keep() < int(cfg.rules.gate.map):
		return false
	var n := 0
	for q in cfg.quests:
		if int(q.chapter) <= int(cfg.rules.gate.quest):
			n += 1
	return player.quests.size() >= n

func hero_power(id: String) -> int:
	return int(player.get("power", {}).get("heroes", {}).get(id, 0))

func sorted_heroes() -> Array:
	var ids: Array = player.heroes.keys()
	ids.sort_custom(func(a, b): return hero_power(a) > hero_power(b))
	return ids

func hero_team(id: String) -> String:
	for t in player.teams.values():
		if id in t.heroIds:
			return t.teamId
	return ""

## 该将带此兵种的攻击与生命加成 %；不擅长为零。
func affinity(id: String, troop: String) -> int:
	var c := get_cfg("heroes", id)
	var camp: String = get_cfg("troops", troop).camp
	if camp != Corps.camp_of(c.troop).id and not (camp == "workshop" and id in cfg.rules.engineers):
		return 0
	return int(cfg.rules.affinity.quality[c.quality]) + int(player.get("heroes", {}).get(id, {}).get("stars", 0)) * int(cfg.rules.affinity.star)

func away(team_id: String) -> bool:
	return team_id in player.get("away", [])

## 各将所带兵种：编队里选定的沿用，否则带本职。
func arms_of(team_id: String, ids: Array) -> Array:
	var t: Dictionary = player.teams.get(team_id, {})
	return ids.map(func(id):
		var i: int = t.get("heroIds", []).find(id)
		return t.arms[i] if i >= 0 else get_cfg("heroes", id).troop)

## 可分得的兵力：同种兵平分，受单将带兵上限约束。先带高级兵由服务器配。
func fill_troops(team_id: String, arms: Array) -> Array:
	var free := {}
	for k in player.troops:
		var kind: String = Corps.parse(k)[0]
		free[kind] = int(free.get(kind, 0)) + int(player.troops[k])
	for t in player.teams.values():
		if t.teamId != team_id:
			for i in 3:
				free[t.arms[i]] = int(free.get(t.arms[i], 0)) - int(t.troops[i])
	var cap := int(effect("keep").unitCap)
	return arms.map(func(k): return clampi(int(free.get(k, 0)) / arms.count(k), 0, cap))

## arms 为各将所带兵种；不给则沿用原先所选。
func save_team(team_id: String, ids: Array, formation: String, arms := []) -> bool:
	if arms.is_empty():
		arms = arms_of(team_id, ids)
	var i := fill_troops(team_id, arms).find(0)
	if i >= 0:
		UI.toast("%s兵力不足，请先训练或改带其他兵种" % Lang.say(get_cfg("troops", arms[i]).name))
		return false
	return await req("team.save", {"teamId": team_id, "heroIds": ids, "formation": formation, "arms": arms}) != null

## 武将体力：服务器只记何时恢复满，当前值由此推算。
func vigor(id: String) -> int:
	var v: Dictionary = cfg.rules.vigor
	return maxi(0, floori(float(v.cap) - maxf(0, float(player.heroes[id].get("rest", 0)) - now()) / ms(v.seconds)))

func team_vigor(t: Dictionary) -> int:
	return t.heroIds.map(vigor).min()

func hour(at: float) -> String:
	var z := int(Time.get_time_zone_from_system().bias) * 60
	var t := Time.get_datetime_dict_from_unix_time(int(at / 1000) + z)
	return "%02d:%02d" % [t.hour, t.minute]

func town(at: Vector2i) -> Dictionary:
	for c in cfg.map.cities:
		if int(c.q) == at.x and int(c.r) == at.y:
			return c
	return {}

## 出征前自动补满，并换上更高级的兵；已是最好便不发请求。
func refill(team_id: String) -> bool:
	var t: Dictionary = player.teams[team_id]
	if int(t.get("ready", 0)) > int(t.get("power", 0)):
		return await save_team(team_id, t.heroIds, t.formation, t.arms)
	return true

## 升下一级还差哪些前置建筑：[{id, level}]。规则写在建筑表里，与服务器同一份。
func lacking(id: String) -> Array:
	var ls: Array = get_cfg("buildings", id).levels
	var lv := int(player.buildings[id])
	if lv >= ls.size():
		return []
	if id != "keep":
		return [{"id": "keep", "level": lv + 1}] if keep() <= lv else []
	return ls[lv].needs.filter(func(x): return int(player.buildings[x.id]) < int(x.level))

## 要升这座建筑，眼下该先动手的是哪一座；都齐了便是它自己。
func first_step(id: String) -> String:
	var need := lacking(id)
	return id if need.is_empty() or id != "keep" else first_step(need[0].id)
