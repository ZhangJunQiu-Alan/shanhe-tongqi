extends Node
## 版本检查与错误上报。上报只含版本、机型、系统、内存、所在界面与错误文本，不带账号；关掉开关便什么都不收。

## 引擎与脚本报错都经过这里，可能来自任何线程，故只记不发，也绝不在此报错。
class Catch extends Logger:
	const MOST := 20
	var lock := Mutex.new()
	var on := true
	var count := {}
	var fresh := []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, traces: Array[ScriptBacktrace]) -> void:
		if not on or type == ERROR_TYPE_WARNING:
			return
		var at := "%s:%d %s" % [file, line, function]
		var top := ""
		if not traces.is_empty() and traces[0].get_frame_count() > 0:
			top = "%s:%d" % [traces[0].get_frame_file(0), traces[0].get_frame_line(0)]
		var key := at + top
		lock.lock()
		if count.has(key):
			count[key] += 1
		elif count.size() < MOST:
			count[key] = 1
			var stack := PackedStringArray([at])
			for t in traces:
				for i in mini(t.get_frame_count(), 12):
					var f := "%s:%d %s" % [t.get_frame_file(i), t.get_frame_line(i), t.get_frame_function(i)]
					if f != at:
						stack.append(f)
			fresh.append({"key": key, "kind": {ERROR_TYPE_SCRIPT: "script", ERROR_TYPE_SHADER: "shader"}.get(type, "engine"), "text": rationale if rationale != "" else code, "stack": "\n".join(stack)})
		lock.unlock()

const HOLD := 30 ## 离线时至多攒这么多条
const BATCH := 5
var version := str(ProjectSettings.get_setting("application/config/version", "0"))
var on := true
var _catch := Catch.new()
var _pending: Array = []
var _seen := "" ## 已提示过的新版
var _where := "login"
var _path := "user://watch"
var _mark_in := 0.0
var _send_in := 8.0
var _wait := 10.0
var _busy := false
var _masks: Array[RegEx] = []

func _enter_tree() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--save="):
			_path = "user://watch-" + a.trim_prefix("--save=")
	for x in ["[\u3400-\u9fff]+", "\\b(?=[\\w-]*\\d)[\\w-]{24,}", "\\b\\d{1,3}(\\.\\d{1,3}){3}(:\\d+)?\\b"]:
		_masks.append(RegEx.create_from_string(x))
	var f := ConfigFile.new()
	f.load(_path + ".cfg")
	on = f.get_value("watch", "on", true)
	_seen = str(f.get_value("watch", "seen", ""))
	_pending = f.get_value("watch", "pending", [])
	_catch.on = on
	OS.add_logger(_catch)
	# 上次的记号仍是“在前台”，便是没来得及收尾就没了；退到后台后被系统收回的不算
	var last = JSON.parse_string(FileAccess.get_file_as_string(_path + ".run")) if FileAccess.file_exists(_path + ".run") else null
	if on and last is Dictionary and last.get("state") == "running":
		last.erase("state")
		_keep(last.merged({"kind": "exit", "text": "", "stack": ""}))
		_save()
	_mark("running")

func _exit_tree() -> void:
	OS.remove_logger(_catch)
	DirAccess.remove_absolute(_path + ".run")
	_save()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_mark("paused")
		_save()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_mark("running")

func _process(delta: float) -> void:
	if not _catch.fresh.is_empty():
		_take()
	_mark_in -= delta
	_send_in -= delta
	if _mark_in <= 0.0 or _where != _screen():
		_where = _screen()
		_mark("running")
	if _send_in <= 0.0:
		_send_in = _wait
		if G.online:
			_send()

func use(yes: bool) -> void:
	on = yes
	_catch.on = yes
	if not yes:
		_pending.clear()
		_catch.lock.lock()
		_catch.fresh.clear()
		_catch.lock.unlock()
	_mark("running")
	_save()

func _screen() -> String:
	var m = UI.root
	return m.current if is_instance_valid(m) and m.current != "" else "login"

func _state() -> Dictionary:
	var m := OS.get_memory_info()
	return {"version": version, "model": OS.get_model_name(), "os": "%s %s" % [OS.get_name(), OS.get_version()], "screen": _where, "n": 1,
		"vram": int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0), "mem": int(maxf(0, m.available) / 1048576.0), "total": int(maxf(0, m.physical) / 1048576.0)}

func _mark(state: String) -> void:
	_mark_in = 30.0
	if not on:
		DirAccess.remove_absolute(_path + ".run")
		return
	var f := FileAccess.open(_path + ".run", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_state().merged({"state": state})))

func _save() -> void:
	_recount()
	var f := ConfigFile.new()
	f.set_value("watch", "on", on)
	f.set_value("watch", "seen", _seen)
	f.set_value("watch", "pending", _pending)
	f.save(_path + ".cfg")

func _keep(x: Dictionary) -> void:
	_pending.append(x)
	if _pending.size() > HOLD:
		_pending = _pending.slice(-HOLD)

func _take() -> void:
	_catch.lock.lock()
	var list := _catch.fresh
	_catch.fresh = []
	_catch.lock.unlock()
	for x in list:
		x.text = _clean(x.text).left(400)
		x.stack = _clean(x.stack).left(1500)
		_keep(_state().merged(x))
	_save()

func _recount() -> void:
	_catch.lock.lock()
	for x in _pending:
		if x.has("key") and _catch.count.has(x.key):
			x.n = _catch.count[x.key]
	_catch.lock.unlock()

## 抹去名号、汉字（多半是玩家所起或所说）、长串凭据与网络地址；服务器收下时还会再抹一遍。
func _clean(s: String) -> String:
	for x in [str(G.player.get("name", "")), G.host]:
		if x.length() > 1:
			s = s.replace(x, "…")
	for m in _masks:
		s = m.sub(s, "…", true)
	return s

func _call(path: String, body := "", limit := 10.0) -> Array:
	var h := HTTPRequest.new()
	h.timeout = limit
	h.body_size_limit = 16384
	add_child(h)
	var r := [HTTPRequest.RESULT_CANT_CONNECT, 0, [], PackedByteArray()]
	if h.request(G.session().base + path, ["Content-Type: application/json"], HTTPClient.METHOD_GET if body == "" else HTTPClient.METHOD_POST, body) == OK:
		r = await h.request_completed
	h.queue_free()
	return [r[1] if r[0] == HTTPRequest.RESULT_SUCCESS else 0, r[3].get_string_from_utf8()]

func _send() -> void:
	if _busy or _pending.is_empty() or not on:
		return
	_busy = true
	_recount()
	var part := _pending.slice(0, BATCH)
	var r := await _call("/crash", JSON.stringify({"reports": part.map(func(x):
		var y: Dictionary = x.duplicate()
		y.erase("key")
		return y)}))
	_busy = false
	# 收下了，或服务器说这批内容不合用，都不再留；其余情形隔久些再送
	if r[0] in [200, 400, 413]:
		_pending = _pending.filter(func(x): return not part.has(x))
		_wait = 10.0
		_save()
	else:
		_wait = minf(_wait * 2, 600.0)
	_send_in = _wait

static func newer(a: String, b: String) -> bool:
	var x := a.split(".")
	var y := b.split(".")
	for i in 4:
		var d := (int(x[i]) if i < x.size() else 0) - (int(y[i]) if i < y.size() else 0)
		if d != 0:
			return d > 0
	return false

## 登录前问一次版本。返回空串即可继续；问不到、答得不对都放行。
func gate() -> String:
	var r := await _call("/version", "", 3.0)
	var d = JSON.parse_string(r[1]) if r[0] == 200 else null
	if not d is Dictionary or not d.get("min") is String or not d.get("latest") is String:
		return ""
	if newer(d.min, version):
		await _notice(d, true)
		return "请先更新，再进入游戏"
	if newer(d.latest, version) and _seen != d.latest:
		_seen = d.latest
		_save()
		await _notice(d, false)
	return ""

func _notice(d: Dictionary, must: bool) -> void:
	var url := str(d.get("url", ""))
	if not (url.begins_with("https://") or url.begins_with("http://")):
		url = ""
	var shade := UI.modal("需更新后进入" if must else "发现新版本", func(b):
		var line := UI.row(b, 20)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		for x in [["当前版本", version, UI.DIM], ["→", "", UI.BRONZE], ["最新版本", d.latest, Color("f0ddb2")]]:
			if x[1] == "":
				line.add_child(UI.label(x[0], 44, x[2]))
				continue
			var v := UI.card(line)
			v.add_child(UI.mid(UI.label(x[0], 26, UI.DIM)))
			v.add_child(UI.mid(UI.title(x[1], 52, x[2])))
		b.add_child(UI.label("当前版本已无法连接服务器。城池与进度保存在服务器，更新后可继续游玩。" if must else "进度都存在服务器上，更新后接着玩。", 30, UI.TEXT, true))
		var notes = d.get("notes")
		var said := str(notes.get("en" if Lang.en else "zh", "")) if notes is Dictionary else ""
		if said != "":
			b.add_child(UI.label("本次更新", 30, UI.BRONZE))
			var l := UI.label(said, 28, UI.DIM, true)
			l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			b.add_child(l)
		b.add_child(UI.label("下载后直接覆盖安装即可。" if url != "" else "请向发包给你的人索取新包，直接覆盖安装即可。", 30, UI.TEXT, true))
		b.add_child(UI.label("请直接覆盖安装。旧版进度需在新版绑定账号后才能换机，切勿先卸载旧版。", 28, Color("e0a552"), true))
		var acts := []
		if not must:
			acts.append(UI.button("稍后", UI.close_modal))
		if url != "":
			acts.append(UI.button("前往下载", func(): OS.shell_open(url), true))
		elif must:
			acts.append(UI.button("知道了", UI.close_modal, true))
		UI.share(b, acts), 0.7)
	await shade.tree_exited
