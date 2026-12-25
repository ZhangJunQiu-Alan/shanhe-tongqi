extends Node
## 网络连接与玩家数据。所有数值以服务器为准。

signal player_changed
signal pushed(kind: String, data)
signal connection_changed(online: bool)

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

var _ws: WebSocketPeer
var _pending := {}
var _seq := 0
var _dirty := false
var _token := ""
var _retry := 0.0
var _syncing := false

func now() -> float:
	return Time.get_unix_time_from_system() * 1000.0 + offset

func _process(delta: float) -> void:
	if _dirty and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_dirty = false
		player_changed.emit()
	if _ws == null:
		return
	_ws.poll()
	while _ws != null and _ws.get_available_packet_count() > 0:
		_receive(_ws.get_packet().get_string_from_utf8())
	if _ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		if online:
			online = false
			connection_changed.emit(false)
		for id in _pending.keys():
			_resolve(id, {"ok": false, "error": {"code": "NET", "message": "连接已断开"}})
		if _token != "":
			_retry -= delta
			if _retry <= 0.0:
				_retry = 4.0
				_reconnect()

func _receive(text: String) -> void:
	var msg = JSON.parse_string(text)
	if typeof(msg) != TYPE_DICTIONARY:
		return
	if msg.has("push"):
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
		player = p
		_dirty = true

## 返回 data；失败返回 null，并弹出服务器给的原因。
func req(type: String, data := {}, quiet := false):
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		if not quiet:
			UI.toast("尚未连接服务器")
		return null
	_seq += 1
	var id := _seq
	var w := Waiter.new()
	_pending[id] = w
	_ws.send_text(JSON.stringify({"id": id, "type": type, "data": data}))
	get_tree().create_timer(12.0).timeout.connect(func():
		_resolve(id, {"ok": false, "error": {"code": "TIMEOUT", "message": "服务器没有回应"}}))
	var msg = await w.done
	if not msg.ok:
		if not quiet:
			UI.toast(msg.error.message)
		return null
	if typeof(msg.data) == TYPE_DICTIONARY and msg.data.get("player") != null:
		set_player(msg.data.player)
	return msg.data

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
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 21
	_ws.max_queued_packets = 4096
	if _ws.connect_to_url(("wss://%s/ws" if secure else "ws://%s/ws") % host) != OK:
		return false
	for i in 200:
		await get_tree().process_frame
		var s := _ws.get_ready_state()
		if s == WebSocketPeer.STATE_OPEN:
			return true
		if s == WebSocketPeer.STATE_CLOSED:
			return false
		await get_tree().create_timer(0.03).timeout
	return false

## 随包的默认地址；换了服的新包装上后，旧存的地址随之作废。
func default_host() -> String:
	return FileAccess.get_file_as_string("res://server.txt").strip_edges() if FileAccess.file_exists("res://server.txt") else "127.0.0.1:8787"

func saved_host() -> String:
	var f := ConfigFile.new()
	f.load(SAVE)
	return f.get_value("net", "host", "") if f.get_value("net", "default", "") == default_host() else ""

## 连接并登录，返回错误文字；成功返回空串。
func login(address: String, code := "") -> String:
	host = address.strip_edges().trim_suffix("/")
	secure = host.begins_with("https://") or host.begins_with("wss://")
	for x in ["https://", "http://", "wss://", "ws://"]:
		host = host.trim_prefix(x)
	_token = ""
	# 问安与取配置同时进行，省一趟往返
	var got := []
	var fetch := func(): got.append(await _config())
	fetch.call()
	var health = await _http("/health")
	if health == null:
		return "连不上服务器，请检查地址，并确认手机和电脑在同一个 Wi-Fi"
	offset = float(health.now) - Time.get_unix_time_from_system() * 1000.0
	var stale: String = await Watch.gate()
	if stale != "":
		return stale
	while got.is_empty():
		await get_tree().process_frame
	var c = got[0]
	if c == null:
		return "游戏数据下载失败，请重试"
	_index(c)
	if not await _open():
		return "登录通道没有打开，请重试"
	var f := ConfigFile.new()
	f.load(SAVE)
	if OS.is_debug_build() and "--fresh" in OS.get_cmdline_user_args():
		f.clear()
	var device: String = f.get_value("account", "device", "")
	if device == "" or code != "":
		device = Crypto.new().generate_random_bytes(16).hex_encode()
	var args := {"deviceId": device}
	var section := "secret:" + host
	var secret: String = f.get_value(section, "value", "")
	var d = null
	if code != "":
		# 凭迁移码接管旧设备上的账号
		args.code = code
		d = await req("auth.redeem", args)
		if d == null:
			return "迁移码无效或已过期"
	elif secret != "":
		args.secret = secret
	if d == null:
		d = await req("auth.guest", args, args.has("secret"))
	if d == null and args.has("secret"):
		# 服务器上已无此账号（例如测试服重置）时，按新玩家注册；账号仍在则会被服务器拒绝
		args.erase("secret")
		d = await req("auth.guest", args)
	if d == null:
		return "登录失败"
	f.set_value("account", "device", device)
	f.set_value(section, "value", d.secret)
	f.set_value("net", "default", default_host())
	f.set_value("net", "host", ("https://" if secure else "") + host)
	f.save(SAVE)
	_token = d.token
	await _after_login()
	return ""

func session() -> Dictionary:
	return {"base": ("https://" if secure else "http://") + host, "token": _token}

func _after_login() -> void:
	online = true
	var s = await req("season.info", {}, true)
	if s != null:
		season = s.season
	connection_changed.emit(true)

## 注销后抹去本机凭据，回到登录画面。
func forget() -> void:
	Herald.stop()
	online = false
	_token = ""
	_ws.close()
	var f := ConfigFile.new()
	f.load(SAVE)
	f.erase_section("account")
	if f.has_section("secret:" + host):
		f.erase_section("secret:" + host)
	f.save(SAVE)
	player = {}
	get_tree().reload_current_scene()

func _reconnect() -> void:
	var token := _token
	if await _open():
		var d = await req("auth.resume", {"token": token}, true)
		if d != null:
			await _after_login()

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

## 我在同盟中的职级：0 盟主 1 副盟主 2 官员 3 成员
func rank_of(role: String) -> int:
	return ["leader", "deputy", "officer", "member"].find(role)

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

## 按兵种把可用兵力平均分给队伍，并受单将带兵上限约束。
func fill_troops(team_id: String, ids: Array) -> Array:
	var free: Dictionary = player.troops.duplicate()
	for t in player.teams.values():
		if t.teamId != team_id:
			for i in 3:
				free[get_cfg("heroes", t.heroIds[i]).troop] -= t.troops[i]
	var share := {}
	for id in ids:
		var k: String = get_cfg("heroes", id).troop
		share[k] = share.get(k, 0) + 1
	var cap := int(effect("keep").unitCap)
	return ids.map(func(id):
		var k: String = get_cfg("heroes", id).troop
		return clampi(int(free[k]) / int(share[k]), 0, cap))

## branches 为各将所选分支；不给则沿用原先所选。
func save_team(team_id: String, ids: Array, formation: String, branches = null) -> bool:
	var troops := fill_troops(team_id, ids)
	if troops.min() < 1:
		UI.toast("兵力不足，请先征兵或治疗伤兵")
		return false
	var d := {"teamId": team_id, "heroIds": ids, "formation": formation, "troops": troops}
	if branches != null:
		d.branches = branches
	return await req("team.save", d) != null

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

## 出征前自动补满；兵力没变就不发请求。
func refill(team_id: String) -> bool:
	var t: Dictionary = player.teams[team_id]
	var want := fill_troops(team_id, t.heroIds)
	for i in 3:
		if want[i] > int(t.troops[i]):
			return await save_team(team_id, t.heroIds, t.formation)
	return true
