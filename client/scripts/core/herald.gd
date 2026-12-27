extends Node
## 军情传报：把凭据与已知的完工、归营时刻交给安卓端（native/Herald.java），由它在离线时提醒。

var _java
var _marches := {}
var _due := 0.0
var _asked := false

func _ready() -> void:
	set_process(false)
	if OS.get_name() != "Android":
		return
	_java = JavaClassWrapper.wrap("com.shanhe.tongqi.Herald")
	if _java == null:
		return
	G.pushed.connect(func(kind, data):
		if kind == "march.update" and data.playerId == G.player.get("id"):
			_marches[data.id] = data
			if data.status == "done":
				_marches.erase(data.id)
			_soon())
	G.player_changed.connect(_soon)
	G.connection_changed.connect(_linked)
	set_process(true)

func _activity():
	return Engine.get_singleton("AndroidRuntime").getActivity()

func _notification(what: int) -> void:
	if _java != null and what == NOTIFICATION_APPLICATION_RESUMED:
		_java.clear(_activity())

func _linked(on: bool) -> void:
	if not on:
		return
	_java.clear(_activity())
	var home = G.player.get("home")
	if home == null:
		return
	var d = await G.req("map.view", {"q": home.q, "r": home.r, "radius": 0}, true)
	if d != null:
		_marches.clear()
		for m in d.marches:
			if m.playerId == G.player.id:
				_marches[m.id] = m
		_soon()

func _soon() -> void:
	if _due <= 0.0:
		_due = 3.0

func _process(delta: float) -> void:
	if _due > 0.0:
		_due -= delta
		if _due <= 0.0:
			refresh()

func reset() -> void:
	_marches.clear()
	_due = 0.0
	stop()

func stop() -> void:
	if _java != null:
		_java.disarm(_activity())

func refresh(ask := false) -> void:
	if _java == null:
		return
	if not Sfx.herald:
		stop()
		return
	var s := G.session()
	if s.token == "" or G.player.is_empty():
		return
	# 玩出些眉目后才请求通知权限，不在开场打扰
	if not _asked and (ask or G.player.quests.size() >= 14):
		_asked = true
		OS.request_permission("android.permission.POST_NOTIFICATIONS")
	_java.arm(_activity(), s.base, s.token, "en" if Lang.en else "zh", Lang.say("山河同契"), str(int(G.now())), JSON.stringify(notices()))

## 服务器时刻换算为本机时刻，按先后取前八件。
func notices() -> Array:
	var out := []
	for j in G.player.queues:
		match j.kind:
			"build":
				_add(out, j.end, "%s扩建完工" % G.get_cfg("buildings", j.target).get("name", ""))
			"train":
				_add(out, j.end, "%s训练完成" % Corps.unit_name(j.target))
			"heal":
				_add(out, j.end, "伤兵已痊愈")
			"corps":
				_add(out, j.end, "%s晋升完成" % Corps.unit_name(j.target))
			"research":
				_add(out, j.end, "%s研究完成" % G.get_cfg("techs", j.target).get("name", ""))
	for m in _marches.values():
		if m.status == "returning":
			_add(out, m.end, "第%s队已返回，可再次出征" % m.teamId)
		elif m.status == "working":
			_add(out, m.end, "第%s队已完成任务" % m.teamId)
	var r: Dictionary = G.cfg.rules
	if G.player.stamina < r.staminaCap:
		var left: float = (r.staminaCap - G.player.stamina) * r.staminaSeconds * 1000.0 / maxf(1.0, float(G.season.get("timeScale", 1)))
		_add(out, G.player.staminaAt + left, "体力已满，请及时使用")
	out.sort_custom(func(a, b): return a.at < b.at)
	return out.slice(0, 8)

func _add(out: Array, at: float, text: String) -> void:
	if at > G.now() + 20000:
		out.append({"at": int(at - G.offset), "text": Lang.say(text)})
